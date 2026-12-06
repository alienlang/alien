// [Alien pure view (rust) | 16 fns, 0 structs | 0 effectful]

/// Part 1 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
/// `rt_w1d_bytes_byte_slow` .. `rt_b_bytes_u32_at` (9 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_bytes_part_01() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_bytes_byte_slow",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                    vec![
                        sym("n"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("w"), 7], 0],
                            vec![sym("sar"), sym("w"), 3],
                            vec![sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
                        ]
                    ],
                    vec![sym("b"), sym("i64"), vec![sym("and"), sym("n"), 255]],
                    vec![sym("tbl"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "rt_d_byte_strs"]]]
                ],
                vec![
                    sym("ret"),
                    vec![sym("i64->val"), vec![sym("or"), vec![sym("+"), sym("tbl"), vec![sym("*"), sym("b"), 24]], 2]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_byte",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 0],
                    vec![sym("tailcall"), "rt_w1d_bytes_byte_slow", sym("x")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("b"), sym("i64"), vec![sym("and"), vec![sym("sar"), sym("w"), 3], 255]],
                        vec![sym("tbl"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "rt_d_byte_strs"]]]
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("i64->val"), vec![sym("or"), vec![sym("+"), sym("tbl"), vec![sym("*"), sym("b"), 24]], 2]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_bytes_u32_slow",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                    vec![
                        sym("v"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("w"), 7], 0],
                            vec![sym("sar"), sym("w"), 3],
                            vec![sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
                        ]
                    ],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", 24]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, 6160],
                vec![sym("store"), sym("i64"), sym("pp"), 8, 4],
                vec![sym("store"), sym("i64"), sym("pp"), 16, vec![sym("and"), sym("v"), 4294967295]],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 2]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_u32",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 0],
                    vec![sym("tailcall"), "rt_w1d_bytes_u32_slow", sym("x")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                        vec![sym("lim"), sym("i64"), vec![sym("hl-get")]],
                        vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), 24]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("u<"), sym("nxt"), sym("cur")], vec![sym("u>"), sym("nxt"), sym("lim")]],
                        vec![sym("tailcall"), "rt_w1d_bytes_u32_slow", sym("x")]
                    ],
                    vec![sym("hp-set"), sym("nxt")],
                    vec![
                        sym("let"),
                        vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                        vec![sym("store"), sym("i64"), sym("pp"), 0, 6160],
                        vec![sym("store"), sym("i64"), sym("pp"), 8, 4],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("pp"),
                            16,
                            vec![sym("and"), vec![sym("sar"), sym("w"), 3], 4294967295]
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_bytes_u64_slow",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                    vec![
                        sym("v"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("w"), 7], 0],
                            vec![sym("sar"), sym("w"), 3],
                            vec![sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
                        ]
                    ],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", 32]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, 8208],
                vec![sym("store"), sym("i64"), sym("pp"), 8, 8],
                vec![sym("store"), sym("i64"), sym("pp"), 16, sym("v")],
                vec![sym("store"), sym("i64"), sym("pp"), 24, 0],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 2]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_u64",
            vec![vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 0],
                    vec![sym("tailcall"), "rt_w1d_bytes_u64_slow", sym("x")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("cur"), sym("i64"), vec![sym("hp-get")]],
                        vec![sym("lim"), sym("i64"), vec![sym("hl-get")]],
                        vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("cur"), 32]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("u<"), sym("nxt"), sym("cur")], vec![sym("u>"), sym("nxt"), sym("lim")]],
                        vec![sym("tailcall"), "rt_w1d_bytes_u64_slow", sym("x")]
                    ],
                    vec![sym("hp-set"), sym("nxt")],
                    vec![
                        sym("let"),
                        vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                        vec![sym("store"), sym("i64"), sym("pp"), 0, 8208],
                        vec![sym("store"), sym("i64"), sym("pp"), 8, 8],
                        vec![sym("store"), sym("i64"), sym("pp"), 16, vec![sym("sar"), sym("w"), 3]],
                        vec![sym("store"), sym("i64"), sym("pp"), 24, 0],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_concat",
            vec![vec![sym("lst"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_w1d_string_join_sb", sym("lst"), vec![sym("data"), "rt_d_empty"]]
            ],
            vec![sym("tailcall"), "rt_w1d_join_nosep", sym("lst")]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_find_non_ascii",
            vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wi"), sym("i64"), vec![sym("val->i64"), sym("start")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]],
                        vec![sym("pos"), sym("i64"), vec![sym("sar"), sym("wi"), 3]],
                        vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]],
                        vec![sym("mask"), sym("i64"), -9187201950435737472]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("pos"), 0], vec![sym(">"), sym("pos"), sym("n")]],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("pos"), sym("n")],
                        vec![
                            sym("let"),
                            vec![vec![sym("end"), sym("i64"), sym("n")]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("sb"), 2],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_w1d_sb_charge", 1],
                                    vec![
                                        sym("if"),
                                        vec![sym("u>"), vec![sym("-"), sym("n"), sym("pos")], 64],
                                        vec![sym("set!"), sym("end"), vec![sym("+"), sym("pos"), 64]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("p"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("s")], 14]]
                                    ]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("u>="), vec![sym("-"), sym("end"), sym("pos")], 32],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("q"), sym("ptr"), vec![sym("ptr+"), sym("p"), sym("pos")]],
                                            vec![
                                                sym("a"),
                                                sym("i64"),
                                                vec![
                                                    sym("or"),
                                                    vec![sym("load"), sym("i64"), sym("q"), 0],
                                                    vec![sym("load"), sym("i64"), sym("q"), 8]
                                                ]
                                            ],
                                            vec![
                                                sym("b"),
                                                sym("i64"),
                                                vec![
                                                    sym("or"),
                                                    vec![sym("load"), sym("i64"), sym("q"), 16],
                                                    vec![sym("load"), sym("i64"), sym("q"), 24]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("a"), sym("b")], sym("mask")], 0],
                                            vec![sym("break")]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 32]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("u>="), vec![sym("-"), sym("end"), sym("pos")], 8],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("and"),
                                                vec![sym("load"), sym("i64"), vec![sym("ptr+"), sym("p"), sym("pos")], 0],
                                                sym("mask")
                                            ],
                                            0
                                        ],
                                        vec![sym("break")]
                                    ],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 8]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("pos"), sym("end")],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("u>="),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), sym("pos")]],
                                            128
                                        ],
                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                                    ],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("n"), 3]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_u32_at",
            vec![vec![sym("s"), sym("val")], vec![sym("off"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("off")]]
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
                        vec![sym("o"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("o"), 0],
                            vec![sym(">"), sym("o"), vec![sym("-"), sym("slen"), 4]]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("fix-word"),
                            vec![
                                sym("shl"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("o")]], 14]
                                ],
                                3
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 2 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
/// `rt_b_bytes_u64_at` .. `rt_b_bytes_patch_u32` (6 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_bytes_part_02() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_bytes_u64_at",
            vec![vec![sym("s"), sym("val")], vec![sym("off"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("off")]]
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
                        vec![sym("o"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("o"), 0],
                            vec![sym(">"), sym("o"), vec![sym("-"), sym("slen"), 8]]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("u"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("o")]], 14]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("shr"), sym("u"), 60], 0],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("u"), 3]]]
                        ],
                        vec![sym("tailcall"), "rt_w1d_alloc_big2", 1, sym("u")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_i64_at",
            vec![vec![sym("s"), sym("val")], vec![sym("off"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("off")]]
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
                        vec![sym("o"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("o"), 0],
                            vec![sym(">"), sym("o"), vec![sym("-"), sym("slen"), 8]]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("v"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("o")]], 14]
                            ],
                            vec![sym("sv"), sym("i64"), vec![sym("shl"), sym("v"), 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("sar"), sym("sv"), 3], sym("v")],
                            vec![sym("ret"), vec![sym("fix-word"), sym("sv")]]
                        ],
                        vec![sym("tailcall"), "rt_w1d_i64_to_val", sym("v")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_bytes_patch_u32_slow",
            vec![vec![sym("s"), sym("val")], vec![sym("o"), sym("i64")], vec![sym("val_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("slen"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("s")]], 6]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("slen"), 6]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]],
                        vec![
                            sym("uv"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("wv"), 7], 0],
                                vec![sym("sar"), sym("wv"), 3],
                                vec![sym("call"), "rt_w1d_val_to_low_u64", sym("val_v")]
                            ]
                        ],
                        vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc_any", sym("slen")]],
                        vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]],
                        vec![sym("os"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]]
                    ],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]],
                        sym("slen")
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("oo"), 16], sym("o")]],
                        0,
                        vec![sym("trunc"), sym("i32"), sym("uv")]
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_bytes_patch_copy_long",
            vec![
                vec![sym("cur"), sym("i64")],
                vec![sym("ws"), sym("i64")],
                vec![sym("slen"), sym("i64")],
                vec![sym("o"), sym("i64")],
                vec![sym("uv"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("memcpy"),
                vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]],
                vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 14]],
                sym("slen")
            ],
            vec![
                sym("store"),
                sym("i32"),
                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("cur"), 16], sym("o")]],
                0,
                vec![sym("trunc"), sym("i32"), sym("uv")]
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
        ],
        vec![
            sym("routine"),
            "rt_w1d_bytes_patch_fill",
            vec![
                vec![sym("cur"), sym("i64")],
                vec![sym("ws"), sym("i64")],
                vec![sym("slen"), sym("i64")],
                vec![sym("o"), sym("i64")],
                vec![sym("uv"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]]],
                    vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 14]]],
                    vec![sym("rem"), sym("i64"), sym("slen")]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("rem"), 8],
                    vec![
                        sym("progn"),
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("dp"),
                            vec![sym("-"), sym("rem"), 8],
                            vec![sym("load"), sym("i64"), sym("sp"), vec![sym("-"), sym("rem"), 8]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym(">"), sym("rem"), 8],
                            vec![sym("store"), sym("i64"), sym("dp"), 0, vec![sym("load"), sym("i64"), sym("sp"), 0]],
                            vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 8]],
                            vec![sym("set!"), sym("sp"), vec![sym("ptr+"), sym("sp"), 8]],
                            vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 8]]
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i32"), sym("dp"), 0, vec![sym("load"), sym("i32"), sym("sp"), 0]],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("dp"),
                            vec![sym("-"), sym("rem"), 4],
                            vec![sym("load"), sym("i32"), sym("sp"), vec![sym("-"), sym("rem"), 4]]
                        ]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("cur"), 16], sym("o")]],
                    0,
                    vec![sym("trunc"), sym("i32"), sym("uv")]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_patch_u32",
            vec![vec![sym("s"), sym("val")], vec![sym("off"), sym("val")], vec![sym("val_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("off")]],
                    vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]]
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
                        vec![sym("o"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("o"), 0],
                            vec![sym(">"), sym("o"), vec![sym("-"), sym("slen"), 4]]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wv"), 7], 0],
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_bytes_patch_u32_slow",
                            vec![sym("i64->val"), sym("ws")],
                            sym("o"),
                            vec![sym("i64->val"), sym("wv")]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("totb"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("slen"), 24], -8]],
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
                            vec![
                                sym("tailcall"),
                                "rt_w1d_bytes_patch_u32_slow",
                                vec![sym("i64->val"), sym("ws")],
                                sym("o"),
                                vec![sym("i64->val"), sym("wv")]
                            ]
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                            vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16]],
                            vec![sym("store"), sym("i64"), sym("pp"), 8, sym("slen")],
                            vec![
                                sym("store"),
                                sym("i8"),
                                sym("pp"),
                                vec![sym("+"), 16, sym("slen")],
                                vec![sym("trunc"), sym("i8"), 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u>"), sym("slen"), 64],
                            vec![
                                sym("tailcall"),
                                "rt_w1d_bytes_patch_copy_long",
                                sym("cur"),
                                sym("ws"),
                                sym("slen"),
                                sym("o"),
                                vec![sym("sar"), sym("wv"), 3]
                            ]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_bytes_patch_fill",
                            sym("cur"),
                            sym("ws"),
                            sym("slen"),
                            sym("o"),
                            vec![sym("sar"), sym("wv"), 3]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Fixnum word loads and integer appends: little-endian u16/u56 and big-endian u16/u32 string loads, and the
/// low 2, 4, 7 or 8 bytes of an exact integer appended to a strbuf with strbuf-push-byte! ownership semantics.
// local
fn xa_air_rt_w1d_bytes_word() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_bytes_u16_at",
            vec![vec![sym("s"), sym("val")], vec![sym("off"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("off")]]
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
                        vec![sym("o"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("o"), 0],
                            vec![sym(">"), sym("o"), vec![sym("-"), sym("slen"), 2]]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("fix-word"),
                            vec![
                                sym("shl"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("o")]], 14]
                                ],
                                3
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_u56_at",
            vec![vec![sym("s"), sym("val")], vec![sym("off"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("off")]]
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
                        vec![sym("o"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("o"), 0],
                            vec![sym(">"), sym("o"), vec![sym("-"), sym("slen"), 7]]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("fix-word"),
                            vec![
                                sym("shl"),
                                vec![
                                    sym("shr"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("o")]], 13],
                                    8
                                ],
                                3
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_u16be_at",
            vec![vec![sym("s"), sym("val")], vec![sym("off"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("off")]]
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
                        vec![sym("o"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("o"), 0],
                            vec![sym(">"), sym("o"), vec![sym("-"), sym("slen"), 2]]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("fix-word"),
                            vec![
                                sym("shl"),
                                vec![
                                    sym("and"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![
                                            sym("bswap32"),
                                            vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("o")]], 12]
                                        ]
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
        vec![
            sym("routine"),
            "rt_b_bytes_u32be_at",
            vec![vec![sym("s"), sym("val")], vec![sym("off"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("off")]]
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
                        vec![sym("o"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("o"), 0],
                            vec![sym(">"), sym("o"), vec![sym("-"), sym("slen"), 4]]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("fix-word"),
                            vec![
                                sym("shl"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![
                                        sym("bswap32"),
                                        vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("o")]], 14]
                                    ]
                                ],
                                3
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_word_commit",
            vec![
                vec![sym("out"), sym("val")],
                vec![sym("v"), sym("i64")],
                vec![sym("k"), sym("i64")],
                vec![sym("n"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("out")]]]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("k"), 8],
                    vec![sym("store"), sym("i64"), sym("p"), vec![sym("+"), sym("n"), 19], sym("v")],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("k"), 7],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("p"),
                                vec![sym("+"), sym("n"), 19],
                                vec![sym("trunc"), sym("i32"), sym("v")]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("p"),
                                vec![sym("+"), sym("n"), 22],
                                vec![sym("trunc"), sym("i32"), vec![sym("shr"), sym("v"), 24]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("k"), 4],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("p"),
                                vec![sym("+"), sym("n"), 19],
                                vec![sym("trunc"), sym("i32"), sym("v")]
                            ],
                            vec![
                                sym("store"),
                                sym("i16"),
                                sym("p"),
                                vec![sym("+"), sym("n"), 19],
                                vec![sym("trunc"), sym("i16"), sym("v")]
                            ]
                        ]
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("k")]],
                vec![sym("ret"), sym("out")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_push_word",
            vec![
                vec![sym("sb"), sym("val")],
                vec![sym("x"), sym("val")],
                vec![sym("k"), sym("i64")],
                vec![sym("unique"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("v"), sym("i64"), vec![sym("call"), "rt_w1d_val_to_low_u64", sym("x")]]],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("out"), sym("val")], vec![sym("n"), sym("i64")]],
                    vec![sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("k"), sym("unique")],
                    vec![sym("tailcall"), "rt_w1d_strbuf_word_commit", sym("out"), sym("v"), sym("k"), sym("n")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_push_word_fbip",
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")], vec![sym("k"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wx"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("sb")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wx"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 5],
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                    ],
                    vec![sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), sym("k"), 1]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("ws")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        vec![sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), sym("k"), 1]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 3]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("u>"), vec![sym("+"), sym("n"), sym("k")], vec![sym("load"), sym("i64"), sym("p"), 11]],
                                vec![sym("=="), vec![sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                            ],
                            vec![sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), sym("k"), 1]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_strbuf_word_commit",
                            sym("sb"),
                            vec![sym("sar"), sym("wx"), 3],
                            sym("k"),
                            sym("n")
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_push_u16",
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), 2, 0]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_push_u16",
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_strbuf_push_word_fbip", sym("sb"), sym("x"), 2]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_push_u32",
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), 4, 0]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_push_u32",
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_strbuf_push_word_fbip", sym("sb"), sym("x"), 4]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_push_u56",
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), 7, 0]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_push_u56",
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_strbuf_push_word_fbip", sym("sb"), sym("x"), 7]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_push_u64",
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), 8, 0]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_push_u64",
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_strbuf_push_word_fbip", sym("sb"), sym("x"), 8]
        ]
    ]
}

/// Part 3 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
/// `rt_w1d_find_byte_words` .. `rt_w1d_find_byte_short` (2 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_bytes_part_03() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_find_byte_words",
            vec![
                vec![sym("sp"), sym("ptr")],
                vec![sym("start"), sym("i64")],
                vec![sym("slen"), sym("i64")],
                vec![sym("target"), sym("i64")]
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
                            sym("and"),
                            vec![sym(">="), vec![sym("-"), sym("slen"), sym("start")], 64],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                0
                            ]
                        ],
                        vec![sym("tailcall"), "rt_w1x_find_byte_avx", sym("sp"), sym("start"), sym("slen"), sym("target")]
                    ],
                    vec![sym("tailcall"), "rt_w1x_find_byte_sse", sym("sp"), sym("start"), sym("slen"), sym("target")]
                ],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("if"),
                        vec![sym(">="), vec![sym("-"), sym("slen"), sym("start")], 16],
                        vec![sym("tailcall"), "rt_w1x_find_byte_sse", sym("sp"), sym("start"), sym("slen"), sym("target")]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("pos"), sym("i64"), sym("start")],
                            vec![sym("lim"), sym("i64"), vec![sym("-"), sym("slen"), 8]],
                            vec![sym("ones"), sym("i64"), 72340172838076673],
                            vec![sym("highs"), sym("i64"), -9187201950435737472],
                            vec![sym("pat"), sym("i64"), vec![sym("*"), sym("target"), sym("ones")]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<="), sym("pos"), sym("lim")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("x"),
                                        sym("i64"),
                                        vec![sym("xor"), vec![sym("load"), sym("i64"), sym("sp"), sym("pos")], sym("pat")]
                                    ],
                                    vec![
                                        sym("hz"),
                                        sym("i64"),
                                        vec![
                                            sym("and"),
                                            vec![sym("and"), vec![sym("-"), sym("x"), sym("ones")], vec![sym("xor"), sym("x"), -1]],
                                            sym("highs")
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("hz"), 0],
                                    vec![
                                        sym("ret"),
                                        vec![
                                            sym("fix-word"),
                                            vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("shr"), vec![sym("ctz"), sym("hz")], 3]], 3]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 8]]
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("pos"), sym("slen")],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                    sym("target")
                                ],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), -8]]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("pos"), sym("i64"), sym("start")],
                            vec![sym("lim"), sym("i64"), vec![sym("-"), sym("slen"), 8]],
                            vec![sym("ones"), sym("i64"), 72340172838076673],
                            vec![sym("highs"), sym("i64"), -9187201950435737472],
                            vec![sym("pat"), sym("i64"), vec![sym("*"), sym("target"), sym("ones")]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<="), sym("pos"), sym("lim")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("x"),
                                        sym("i64"),
                                        vec![sym("xor"), vec![sym("load"), sym("i64"), sym("sp"), sym("pos")], sym("pat")]
                                    ],
                                    vec![
                                        sym("hz"),
                                        sym("i64"),
                                        vec![
                                            sym("and"),
                                            vec![sym("and"), vec![sym("-"), sym("x"), sym("ones")], vec![sym("xor"), sym("x"), -1]],
                                            sym("highs")
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("hz"), 0],
                                    vec![
                                        sym("ret"),
                                        vec![
                                            sym("fix-word"),
                                            vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("shr"), vec![sym("ctz"), sym("hz")], 3]], 3]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 8]]
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("pos"), sym("slen")],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                    sym("target")
                                ],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), -8]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_find_byte_short",
            vec![
                vec![sym("sp"), sym("ptr")],
                vec![sym("p1"), sym("i64")],
                vec![sym("slen"), sym("i64")],
                vec![sym("target"), sym("i64")]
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
                        vec![sym("<="), vec![sym("+"), sym("p1"), 16], sym("slen")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("vt"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], sym("target")]
                                ],
                                vec![
                                    sym("m0"),
                                    sym("i64"),
                                    vec![
                                        sym("vmask"),
                                        vec![
                                            sym("veq"),
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("p1")],
                                            sym("vt")
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("m0"), 0],
                                vec![
                                    sym("ret"),
                                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("p1"), vec![sym("ctz"), sym("m0")]], 3]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("pos"), sym("i64"), vec![sym("+"), sym("p1"), 16]],
                                    vec![sym("cap"), sym("i64"), vec![sym("+"), sym("p1"), 144]]
                                ],
                                vec![sym("if"), vec![sym(">"), sym("cap"), sym("slen")], vec![sym("set!"), sym("cap"), sym("slen")]],
                                vec![
                                    sym("while"),
                                    vec![sym("<="), vec![sym("+"), sym("pos"), 32], sym("cap")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("v0"),
                                                vec![sym("vec"), sym("i8"), 16],
                                                vec![
                                                    sym("veq"),
                                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")],
                                                    sym("vt")
                                                ]
                                            ],
                                            vec![
                                                sym("v1"),
                                                vec![sym("vec"), sym("i8"), 16],
                                                vec![
                                                    sym("veq"),
                                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), vec![sym("+"), sym("pos"), 16]],
                                                    sym("vt")
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("vmask"), vec![sym("vor"), sym("v0"), sym("v1")]], 0],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("ma"), sym("i64"), vec![sym("vmask"), sym("v0")]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("ma"), 0],
                                                    vec![
                                                        sym("ret"),
                                                        vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("ma")]], 3]]
                                                    ],
                                                    vec![
                                                        sym("ret"),
                                                        vec![
                                                            sym("fix-word"),
                                                            vec![
                                                                sym("shl"),
                                                                vec![sym("+"), vec![sym("+"), sym("pos"), 16], vec![sym("ctz"), vec![sym("vmask"), sym("v1")]]],
                                                                3
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 32]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("cap")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("m1"),
                                                sym("i64"),
                                                vec![
                                                    sym("vmask"),
                                                    vec![
                                                        sym("veq"),
                                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")],
                                                        sym("vt")
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("m1"), 0],
                                            vec![
                                                sym("ret"),
                                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m1")]], 3]]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                                    ]
                                ],
                                vec![sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("pos"), sym("slen"), sym("target")]
                            ]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p1"), sym("slen"), sym("target")]
                ],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("if"),
                        vec![sym("<="), vec![sym("+"), sym("p1"), 16], sym("slen")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("vt"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], sym("target")]
                                ],
                                vec![
                                    sym("e0"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![
                                        sym("veq"),
                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], vec![sym("ptr+"), sym("sp"), sym("p1")], 0],
                                        sym("vt")
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("vred"), sym("min"), sym("e0")], 0],
                                vec![
                                    sym("ret"),
                                    vec![
                                        sym("fix-word"),
                                        vec![sym("shl"), vec![sym("+"), sym("p1"), vec![sym("ctz"), vec![sym("vmask"), sym("e0")]]], 3]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("p2"), sym("i64"), vec![sym("+"), sym("p1"), 16]]],
                                vec![
                                    sym("if"),
                                    vec![sym("<="), vec![sym("+"), sym("p2"), 16], sym("slen")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("e1"),
                                                vec![sym("vec"), sym("i8"), 16],
                                                vec![
                                                    sym("veq"),
                                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], vec![sym("ptr+"), sym("sp"), sym("p2")], 0],
                                                    sym("vt")
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("vred"), sym("min"), sym("e1")], 0],
                                            vec![
                                                sym("ret"),
                                                vec![
                                                    sym("fix-word"),
                                                    vec![sym("shl"), vec![sym("+"), sym("p2"), vec![sym("ctz"), vec![sym("vmask"), sym("e1")]]], 3]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("tailcall"),
                                            "rt_w1d_find_byte_words",
                                            sym("sp"),
                                            vec![sym("+"), sym("p2"), 16],
                                            sym("slen"),
                                            sym("target")
                                        ]
                                    ]
                                ],
                                vec![sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p2"), sym("slen"), sym("target")]
                            ]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p1"), sym("slen"), sym("target")]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("if"),
                        vec![sym(">"), vec![sym("+"), sym("p1"), 8], sym("slen")],
                        vec![sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p1"), sym("slen"), sym("target")]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ones"), sym("i64"), 72340172838076673],
                            vec![sym("pat"), sym("i64"), vec![sym("*"), sym("target"), sym("ones")]],
                            vec![
                                sym("x0"),
                                sym("i64"),
                                vec![sym("xor"), vec![sym("load"), sym("i64"), sym("sp"), sym("p1")], sym("pat")]
                            ],
                            vec![
                                sym("hz0"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![sym("and"), vec![sym("-"), sym("x0"), sym("ones")], vec![sym("xor"), sym("x0"), -1]],
                                    -9187201950435737472
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("hz0"), 0],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("fix-word"),
                                    vec![sym("shl"), vec![sym("+"), sym("p1"), vec![sym("shr"), vec![sym("ctz"), sym("hz0")], 3]], 3]
                                ]
                            ]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_find_byte_words",
                            sym("sp"),
                            vec![sym("+"), sym("p1"), 8],
                            sym("slen"),
                            sym("target")
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 4 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
/// `rt_b_bytes_find_byte` .. `rt_b_bytes_skip_ws` (2 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_bytes_part_04() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_bytes_find_byte",
            vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")], vec![sym("byte_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wstart"), sym("i64"), vec![sym("val->i64"), sym("start")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("byte_v")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("or"), vec![sym("+"), sym("ws"), 6], vec![sym("or"), sym("wstart"), sym("wb")]],
                                7
                            ],
                            0
                        ],
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1d_bytes_find_byte_full",
                        vec![sym("i64->val"), sym("ws")],
                        vec![sym("i64->val"), sym("wstart")],
                        vec![sym("i64->val"), sym("wb")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("pos"), sym("i64"), vec![sym("sar"), sym("wstart"), 3]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>="), sym("pos"), sym("slen")],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("pos"), 0],
                            vec![
                                sym("tailcall"),
                                "rt_w1d_bytes_find_byte_full",
                                vec![sym("i64->val"), sym("ws")],
                                vec![sym("i64->val"), sym("wstart")],
                                vec![sym("i64->val"), sym("wb")]
                            ],
                            vec![sym("ret"), vec![sym("i64->val"), -8]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 14]]],
                            vec![sym("target"), sym("i64"), vec![sym("and"), vec![sym("sar"), sym("wb"), 3], 255]]
                        ],
                        vec![
                            sym("impl"),
                            vec![
                                sym("x86-64"),
                                vec![
                                    sym("if"),
                                    vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("slen")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("vt"),
                                                vec![sym("vec"), sym("i8"), 16],
                                                vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], sym("target")]
                                            ],
                                            vec![
                                                sym("m0"),
                                                sym("i64"),
                                                vec![
                                                    sym("vmask"),
                                                    vec![
                                                        sym("veq"),
                                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")],
                                                        sym("vt")
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("m0"), 0],
                                            vec![
                                                sym("ret"),
                                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m0")]], 3]]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("p"), sym("i64"), vec![sym("+"), sym("pos"), 16]],
                                                vec![sym("cap"), sym("i64"), vec![sym("+"), sym("pos"), 144]]
                                            ],
                                            vec![sym("if"), vec![sym(">"), sym("cap"), sym("slen")], vec![sym("set!"), sym("cap"), sym("slen")]],
                                            vec![
                                                sym("while"),
                                                vec![sym("<="), vec![sym("+"), sym("p"), 32], sym("cap")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("v0"),
                                                            vec![sym("vec"), sym("i8"), 16],
                                                            vec![
                                                                sym("veq"),
                                                                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("p")],
                                                                sym("vt")
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("v1"),
                                                            vec![sym("vec"), sym("i8"), 16],
                                                            vec![
                                                                sym("veq"),
                                                                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), vec![sym("+"), sym("p"), 16]],
                                                                sym("vt")
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), vec![sym("vmask"), vec![sym("vor"), sym("v0"), sym("v1")]], 0],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("ma"), sym("i64"), vec![sym("vmask"), sym("v0")]]],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("!="), sym("ma"), 0],
                                                                vec![
                                                                    sym("ret"),
                                                                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("p"), vec![sym("ctz"), sym("ma")]], 3]]
                                                                ],
                                                                vec![
                                                                    sym("ret"),
                                                                    vec![
                                                                        sym("fix-word"),
                                                                        vec![
                                                                            sym("shl"),
                                                                            vec![sym("+"), vec![sym("+"), sym("p"), 16], vec![sym("ctz"), vec![sym("vmask"), sym("v1")]]],
                                                                            3
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 32]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("<="), vec![sym("+"), sym("p"), 16], sym("cap")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("m1"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("vmask"),
                                                                vec![
                                                                    sym("veq"),
                                                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("p")],
                                                                    sym("vt")
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("m1"), 0],
                                                        vec![
                                                            sym("ret"),
                                                            vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("p"), vec![sym("ctz"), sym("m1")]], 3]]
                                                        ]
                                                    ],
                                                    vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 16]]
                                                ]
                                            ],
                                            vec![sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p"), sym("slen"), sym("target")]
                                        ]
                                    ]
                                ],
                                vec![sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("pos"), sym("slen"), sym("target")]
                            ],
                            vec![
                                sym("portable"),
                                vec![sym("tailcall"), "rt_w1d_find_byte_short", sym("sp"), sym("pos"), sym("slen"), sym("target")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_skip_ws",
            vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wstart"), sym("i64"), vec![sym("val->i64"), sym("start")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("or"), vec![sym("+"), sym("ws"), 6], sym("wstart")], 7],
                            0
                        ],
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1d_bytes_skip_ws_full",
                        vec![sym("i64->val"), sym("ws")],
                        vec![sym("i64->val"), sym("wstart")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("pos"), sym("i64"), vec![sym("sar"), sym("wstart"), 3]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>="), sym("pos"), sym("slen")],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("pos"), 0],
                            vec![
                                sym("tailcall"),
                                "rt_w1d_bytes_skip_ws_full",
                                vec![sym("i64->val"), sym("ws")],
                                vec![sym("i64->val"), sym("wstart")]
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("b0"),
                                sym("i64"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ws")], vec![sym("+"), sym("pos"), 14]]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u>"), sym("b0"), 32],
                            vec![sym("ret"), vec![sym("i64->val"), sym("wstart")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("b0"), 32],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("b0"), 10],
                                    vec![sym("and"), vec![sym("!="), sym("b0"), 9], vec![sym("!="), sym("b0"), 13]]
                                ],
                                vec![sym("ret"), vec![sym("i64->val"), sym("wstart")]]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("pos1"), sym("i64"), vec![sym("+"), sym("pos"), 1]]],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("pos1"), sym("slen")],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("b1"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ws")], vec![sym("+"), sym("pos"), 15]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("b1"), 32],
                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("wstart"), 8]]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("b1"), 32],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("b1"), 10],
                                        vec![sym("and"), vec![sym("!="), sym("b1"), 9], vec![sym("!="), sym("b1"), 13]]
                                    ],
                                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("wstart"), 8]]]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("pos2"), sym("i64"), vec![sym("+"), sym("pos"), 2]]],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("pos2"), sym("slen")],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                            ],
                            vec![
                                sym("impl"),
                                vec![
                                    sym("x86-64"),
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 14]]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("<="), vec![sym("+"), sym("pos2"), 16], sym("slen")],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![
                                                        sym("vsp"),
                                                        vec![sym("vec"), sym("i8"), 16],
                                                        vec![
                                                            sym("vload"),
                                                            vec![sym("vec"), sym("i8"), 16],
                                                            vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_simd_ws"]]],
                                                            96
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("m"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("xor"),
                                                            vec![
                                                                sym("vmask"),
                                                                vec![
                                                                    sym("veq"),
                                                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos2")],
                                                                    sym("vsp")
                                                                ]
                                                            ],
                                                            65535
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("m"), 0],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![sym("p0"), sym("i64"), vec![sym("+"), sym("pos2"), vec![sym("ctz"), sym("m")]]],
                                                            vec![
                                                                sym("b"),
                                                                sym("i64"),
                                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("p0")]]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("u>"), sym("b"), 32],
                                                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("p0"), 3]]]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("!="), sym("b"), 10],
                                                                vec![sym("and"), vec![sym("!="), sym("b"), 9], vec![sym("!="), sym("b"), 13]]
                                                            ],
                                                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("p0"), 3]]]
                                                        ],
                                                        vec![
                                                            sym("tailcall"),
                                                            "rt_w1d_skip_ws_rest",
                                                            vec![sym("+"), sym("ws"), 14],
                                                            vec![sym("+"), sym("p0"), 1],
                                                            sym("slen")
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("tailcall"),
                                                    "rt_w1d_skip_ws_rest",
                                                    vec![sym("+"), sym("ws"), 14],
                                                    vec![sym("+"), sym("pos2"), 16],
                                                    sym("slen")
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("tailcall"),
                                            "rt_w1d_skip_ws_rest",
                                            vec![sym("+"), sym("ws"), 14],
                                            sym("pos2"),
                                            sym("slen")
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("portable"),
                                    vec![
                                        sym("tailcall"),
                                        "rt_w1d_skip_ws_rest",
                                        vec![sym("+"), sym("ws"), 14],
                                        sym("pos2"),
                                        sym("slen")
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

/// Part 5 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
/// `rt_w1d_skip_ws_rest` .. `rt_b_bytes_scan_atom` (2 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_bytes_part_05() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_skip_ws_rest",
            vec![vec![sym("sp_i"), sym("i64")], vec![sym("pos"), sym("i64")], vec![sym("slen"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("sp_i")]]],
                vec![
                    sym("impl"),
                    vec![
                        sym("x86-64"),
                        vec![
                            sym("if"),
                            vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("slen")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("vsp"),
                                        vec![sym("vec"), sym("i8"), 16],
                                        vec![
                                            sym("vload"),
                                            vec![sym("vec"), sym("i8"), 16],
                                            vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_simd_ws"]]],
                                            96
                                        ]
                                    ],
                                    vec![
                                        sym("m0"),
                                        sym("i64"),
                                        vec![
                                            sym("xor"),
                                            vec![
                                                sym("vmask"),
                                                vec![
                                                    sym("veq"),
                                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")],
                                                    sym("vsp")
                                                ]
                                            ],
                                            65535
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("m0"), 0],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("p0"), sym("i64"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m0")]]],
                                            vec![
                                                sym("b0"),
                                                sym("i64"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("p0")]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("u>"), sym("b0"), 32],
                                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("p0"), 3]]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), sym("b0"), 10],
                                                vec![sym("and"), vec![sym("!="), sym("b0"), 9], vec![sym("!="), sym("b0"), 13]]
                                            ],
                                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("p0"), 3]]]
                                        ],
                                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("p0"), 1]]
                                    ],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("slen")],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("nonsp"), sym("i64"), 0]],
                                        vec![
                                            sym("while"),
                                            vec![sym("=="), 1, 1],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("m"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("xor"),
                                                            vec![
                                                                sym("vmask"),
                                                                vec![
                                                                    sym("veq"),
                                                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")],
                                                                    sym("vsp")
                                                                ]
                                                            ],
                                                            65535
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("m"), 0],
                                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m")]]],
                                                        vec![
                                                            sym("let"),
                                                            vec![
                                                                vec![
                                                                    sym("b"),
                                                                    sym("i64"),
                                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("u>"), sym("b"), 32],
                                                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![
                                                                    sym("and"),
                                                                    vec![sym("!="), sym("b"), 10],
                                                                    vec![sym("and"), vec![sym("!="), sym("b"), 9], vec![sym("!="), sym("b"), 13]]
                                                                ],
                                                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                                                            ],
                                                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]],
                                                            vec![sym("set!"), sym("nonsp"), vec![sym("+"), sym("nonsp"), 1]],
                                                            vec![
                                                                sym("if"),
                                                                vec![
                                                                    sym("and"),
                                                                    vec![sym(">="), sym("nonsp"), 2],
                                                                    vec![sym(">="), vec![sym("-"), sym("slen"), sym("pos")], 32],
                                                                    vec![
                                                                        sym("!="),
                                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                                                        0
                                                                    ]
                                                                ],
                                                                vec![sym("tailcall"), "rt_w1x_skip_ws_avx", sym("sp"), sym("pos"), sym("slen")]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("if"), vec![sym(">"), vec![sym("+"), sym("pos"), 16], sym("slen")], vec![sym("break")]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("pos"), sym("slen")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("b"),
                                        sym("i64"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("u>"), sym("b"), 32],
                                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("b"), 32],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("b"), 10],
                                            vec![sym("and"), vec![sym("!="), sym("b"), 9], vec![sym("!="), sym("b"), 13]]
                                        ],
                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                    ],
                    vec![
                        sym("aarch64"),
                        vec![
                            sym("if"),
                            vec![sym(">="), vec![sym("-"), sym("slen"), sym("pos")], 16],
                            vec![sym("tailcall"), "rt_w1x_skip_ws_avx", sym("sp"), sym("pos"), sym("slen")]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("lut"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lut_ws"]]]
                        ],
                        vec![sym("lim8"), sym("i64"), vec![sym("-"), sym("slen"), 7]],
                        vec![sym("lim4"), sym("i64"), vec![sym("-"), sym("slen"), 3]]
                    ],
                    vec![
                        sym("while"),
                        vec![
                            sym("and"),
                            vec![sym("<"), sym("pos"), sym("lim8")],
                            vec![sym("=="), vec![sym("load"), sym("i64"), sym("sp"), sym("pos")], 2314885530818453536]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 8]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("pos"), sym("lim4")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("c0"),
                                    sym("i64"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c0")]],
                                    0
                                ],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("c1"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 1]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c1")]],
                                    0
                                ],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), 1], 3]]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("c2"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 2]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c2")]],
                                    0
                                ],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), 2], 3]]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("c3"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 3]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c3")]],
                                    0
                                ],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), 3], 3]]]
                            ]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 4]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("pos"), sym("slen")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("c"),
                                    sym("i64"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c")]],
                                    0
                                ],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                            ]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_scan_atom",
            vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wstart"), sym("i64"), vec![sym("val->i64"), sym("start")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("or"), vec![sym("+"), sym("ws"), 6], sym("wstart")], 7],
                            0
                        ],
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1d_bytes_scan_atom_full",
                        vec![sym("i64->val"), sym("ws")],
                        vec![sym("i64->val"), sym("wstart")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("pos"), sym("i64"), vec![sym("sar"), sym("wstart"), 3]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>="), sym("pos"), sym("slen")],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("pos"), 0],
                            vec![
                                sym("tailcall"),
                                "rt_w1d_bytes_scan_atom_full",
                                vec![sym("i64->val"), sym("ws")],
                                vec![sym("i64->val"), sym("wstart")]
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("ws")]],
                            vec![
                                sym("lut"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lut_delim"]]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 14]]
                                        ]
                                    ]
                                ],
                                0
                            ],
                            vec![sym("ret"), vec![sym("i64->val"), sym("wstart")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), vec![sym("+"), sym("pos"), 8], sym("slen")],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("pos"), sym("slen")],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i8"),
                                                    sym("lut"),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 14]]
                                                    ]
                                                ]
                                            ],
                                            0
                                        ],
                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                                    ],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                                ],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 15]]
                                        ]
                                    ]
                                ],
                                0
                            ],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("wstart"), 8]]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 16]]
                                        ]
                                    ]
                                ],
                                0
                            ],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("wstart"), 16]]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 17]]
                                        ]
                                    ]
                                ],
                                0
                            ],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("wstart"), 24]]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 18]]
                                        ]
                                    ]
                                ],
                                0
                            ],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("wstart"), 32]]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 19]]
                                        ]
                                    ]
                                ],
                                0
                            ],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("wstart"), 40]]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 20]]
                                        ]
                                    ]
                                ],
                                0
                            ],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("wstart"), 48]]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 21]]
                                        ]
                                    ]
                                ],
                                0
                            ],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("wstart"), 56]]]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_scan_atom_rest",
                            vec![sym("ptr+"), sym("sp"), 14],
                            vec![sym("+"), sym("pos"), 8],
                            sym("slen")
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 6 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
/// `rt_w1d_scan_atom_rest` .. `rt_w1d_json_special` (2 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_bytes_part_06() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_scan_atom_rest",
            vec![vec![sym("sp"), sym("ptr")], vec![sym("pos"), sym("i64")], vec![sym("slen"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("x86-64"),
                    vec![
                        sym("if"),
                        vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("slen")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("ak"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_simd_atom_k"]]]
                                ],
                                vec![
                                    sym("k211"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("ak"), 0]
                                ],
                                vec![
                                    sym("k59"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("ak"), 32]
                                ],
                                vec![
                                    sym("k96"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("ak"), 64]
                                ],
                                vec![
                                    sym("v0"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                ],
                                vec![
                                    sym("m0"),
                                    sym("i64"),
                                    vec![
                                        sym("vmask"),
                                        vec![
                                            sym("vor"),
                                            vec![sym("vor"), vec![sym("vadd"), sym("v0"), sym("k211")], sym("v0")],
                                            vec![sym("vor"), vec![sym("veq"), sym("v0"), sym("k59")], vec![sym("veq"), sym("v0"), sym("k96")]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("m0"), 0],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("lut"),
                                            sym("ptr"),
                                            vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lut_delim"]]]
                                        ],
                                        vec![sym("idx0"), sym("i64"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m0")]]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i8"),
                                                    sym("lut"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("idx0")]]
                                                ]
                                            ],
                                            0
                                        ],
                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("idx0"), 3]]]
                                    ],
                                    vec![sym("set!"), sym("m0"), vec![sym("and"), sym("m0"), vec![sym("-"), sym("m0"), 1]]],
                                    vec![
                                        sym("while"),
                                        vec![sym("!="), sym("m0"), 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("idx"), sym("i64"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m0")]]]],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("!="),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("load"),
                                                            sym("i8"),
                                                            sym("lut"),
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("idx")]]
                                                        ]
                                                    ],
                                                    0
                                                ],
                                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("idx"), 3]]]
                                            ],
                                            vec![sym("set!"), sym("m0"), vec![sym("and"), sym("m0"), vec![sym("-"), sym("m0"), 1]]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]],
                            vec![
                                sym("if"),
                                vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("slen")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("v1"),
                                            vec![sym("vec"), sym("i8"), 16],
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                        ],
                                        vec![
                                            sym("m1"),
                                            sym("i64"),
                                            vec![
                                                sym("vmask"),
                                                vec![
                                                    sym("vor"),
                                                    vec![sym("vor"), vec![sym("vadd"), sym("v1"), sym("k211")], sym("v1")],
                                                    vec![sym("vor"), vec![sym("veq"), sym("v1"), sym("k59")], vec![sym("veq"), sym("v1"), sym("k96")]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("m1"), 0],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("lut"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lut_delim"]]]
                                                ],
                                                vec![sym("idx1"), sym("i64"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m1")]]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("!="),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("load"),
                                                            sym("i8"),
                                                            sym("lut"),
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("idx1")]]
                                                        ]
                                                    ],
                                                    0
                                                ],
                                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("idx1"), 3]]]
                                            ],
                                            vec![sym("set!"), sym("m1"), vec![sym("and"), sym("m1"), vec![sym("-"), sym("m1"), 1]]],
                                            vec![
                                                sym("while"),
                                                vec![sym("!="), sym("m1"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("idx"), sym("i64"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m1")]]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("!="),
                                                            vec![
                                                                sym("zext"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("load"),
                                                                    sym("i8"),
                                                                    sym("lut"),
                                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("idx")]]
                                                                ]
                                                            ],
                                                            0
                                                        ],
                                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("idx"), 3]]]
                                                    ],
                                                    vec![sym("set!"), sym("m1"), vec![sym("and"), sym("m1"), vec![sym("-"), sym("m1"), 1]]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym(">="), vec![sym("-"), sym("slen"), sym("pos")], 32],
                                    vec![
                                        sym("!="),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                        0
                                    ]
                                ],
                                vec![sym("tailcall"), "rt_w1x_scan_atom_avx", sym("sp"), sym("pos"), sym("slen")]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("slen")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("v"),
                                            vec![sym("vec"), sym("i8"), 16],
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                        ],
                                        vec![
                                            sym("m"),
                                            sym("i64"),
                                            vec![
                                                sym("vmask"),
                                                vec![
                                                    sym("vor"),
                                                    vec![sym("vor"), vec![sym("vadd"), sym("v"), sym("k211")], sym("v")],
                                                    vec![sym("vor"), vec![sym("veq"), sym("v"), sym("k59")], vec![sym("veq"), sym("v"), sym("k96")]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("m"), 0],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("lut"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lut_delim"]]]
                                                ]
                                            ],
                                            vec![
                                                sym("while"),
                                                vec![sym("!="), sym("m"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("idx"), sym("i64"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m")]]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("!="),
                                                            vec![
                                                                sym("zext"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("load"),
                                                                    sym("i8"),
                                                                    sym("lut"),
                                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("idx")]]
                                                                ]
                                                            ],
                                                            0
                                                        ],
                                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("idx"), 3]]]
                                                    ],
                                                    vec![sym("set!"), sym("m"), vec![sym("and"), sym("m"), vec![sym("-"), sym("m"), 1]]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("if"),
                        vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("slen")],
                        vec![sym("tailcall"), "rt_w1x_scan_atom_avx", sym("sp"), sym("pos"), sym("slen")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("c01"), sym("i64"), 72340172838076673],
                            vec![
                                sym("lut"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lut_delim"]]]
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<="), vec![sym("+"), sym("pos"), 8], sym("slen")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), sym("pos")]],
                                    vec![sym("m"), sym("i64"), vec![sym("or"), sym("w"), vec![sym("-"), sym("w"), 3255307777713450285]]],
                                    vec![sym("x"), sym("i64"), vec![sym("xor"), sym("w"), 4268070197446523707]]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("m"),
                                    vec![
                                        sym("or"),
                                        sym("m"),
                                        vec![sym("and"), vec![sym("-"), sym("x"), sym("c01")], vec![sym("xor"), sym("x"), -1]]
                                    ]
                                ],
                                vec![sym("set!"), sym("x"), vec![sym("xor"), sym("w"), 6944656592455360608]],
                                vec![
                                    sym("set!"),
                                    sym("m"),
                                    vec![
                                        sym("and"),
                                        vec![
                                            sym("or"),
                                            sym("m"),
                                            vec![sym("and"), vec![sym("-"), sym("x"), sym("c01")], vec![sym("xor"), sym("x"), -1]]
                                        ],
                                        -9187201950435737472
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("m"), 0],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 8]],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("idx"),
                                                sym("i64"),
                                                vec![sym("+"), sym("pos"), vec![sym("shr"), vec![sym("ctz"), sym("m")], 3]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("!="),
                                                vec![
                                                    sym("zext"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("load"),
                                                        sym("i8"),
                                                        sym("lut"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("idx")]]
                                                    ]
                                                ],
                                                0
                                            ],
                                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("idx"), 3]]]
                                        ],
                                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("idx"), 1]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("lut"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lut_delim"]]]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("pos"), sym("slen")],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![
                                    sym("load"),
                                    sym("i8"),
                                    sym("lut"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                ]
                            ],
                            0
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                    ],
                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                ],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_json_special",
            vec![vec![sym("sp_i"), sym("i64")], vec![sym("pos"), sym("i64")], vec![sym("lim"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("sp_i")]]],
                vec![
                    sym("impl"),
                    vec![
                        sym("x86-64"),
                        vec![
                            sym("if"),
                            vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("lim")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("v32"),
                                        vec![sym("vec"), sym("i8"), 16],
                                        vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], 32]
                                    ],
                                    vec![
                                        sym("quote_v"),
                                        vec![sym("vec"), sym("i8"), 16],
                                        vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], 34]
                                    ],
                                    vec![
                                        sym("slash_v"),
                                        vec![sym("vec"), sym("i8"), 16],
                                        vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], 92]
                                    ]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("lim")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("w"),
                                                vec![sym("vec"), sym("i8"), 16],
                                                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                            ],
                                            vec![
                                                sym("hit"),
                                                sym("i64"),
                                                vec![
                                                    sym("vmask"),
                                                    vec![
                                                        sym("vor"),
                                                        vec![sym("vgt"), sym("v32"), sym("w")],
                                                        vec![
                                                            sym("vor"),
                                                            vec![sym("veq"), sym("w"), sym("quote_v")],
                                                            vec![sym("veq"), sym("w"), sym("slash_v")]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("hit"), 0],
                                            vec![
                                                sym("ret"),
                                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("hit")]], 3]]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("while"),
                            vec![sym("<="), vec![sym("+"), sym("pos"), 8], sym("lim")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), sym("pos")]],
                                    vec![sym("q"), sym("i64"), vec![sym("xor"), sym("w"), 2459565876494606882]],
                                    vec![sym("b"), sym("i64"), vec![sym("xor"), sym("w"), 6655295901103053916]],
                                    vec![
                                        sym("low"),
                                        sym("i64"),
                                        vec![sym("or"), sym("w"), vec![sym("-"), sym("w"), 2314885530818453536]]
                                    ],
                                    vec![
                                        sym("m"),
                                        sym("i64"),
                                        vec![
                                            sym("or"),
                                            sym("low"),
                                            vec![
                                                sym("or"),
                                                vec![sym("and"), vec![sym("-"), sym("q"), 72340172838076673], vec![sym("xor"), sym("q"), -1]],
                                                vec![sym("and"), vec![sym("-"), sym("b"), 72340172838076673], vec![sym("xor"), sym("b"), -1]]
                                            ]
                                        ]
                                    ],
                                    vec![sym("hit"), sym("i64"), vec![sym("and"), sym("m"), -9187201950435737472]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("hit"), 0],
                                    vec![
                                        sym("ret"),
                                        vec![
                                            sym("fix-word"),
                                            vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("shr"), vec![sym("ctz"), sym("hit")], 3]], 3]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 8]]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("pos"), sym("lim")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("b"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("<"), sym("b"), 32],
                                vec![sym(">="), sym("b"), 128],
                                vec![sym("=="), sym("b"), 34],
                                vec![sym("=="), sym("b"), 92]
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                        ]
                    ],
                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                ],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("lim"), 3]]]
            ]
        ]
    ]
}

/// Part 7 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
/// `rt_w1d_bounded_scan` .. `rt_w1d_strbuf_err` (7 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_bytes_part_07() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_bounded_scan",
            vec![
                vec![sym("s"), sym("val")],
                vec![sym("start"), sym("val")],
                vec![sym("end"), sym("val")],
                vec![sym("mode"), sym("i64")],
                vec![sym("target"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("a"), sym("i64"), vec![sym("val->i64"), sym("start")]],
                    vec![sym("b"), sym("i64"), vec![sym("val->i64"), sym("end")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("a"), sym("b")], 7], 0],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]],
                        vec![sym("lo"), sym("i64"), vec![sym("sar"), sym("a"), 3]],
                        vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("b"), 3]]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("hi"), 0], vec![sym("set!"), sym("hi"), 0]],
                    vec![sym("if"), vec![sym(">"), sym("hi"), sym("n")], vec![sym("set!"), sym("hi"), sym("n")]],
                    vec![sym("if"), vec![sym("<"), sym("lo"), 0], vec![sym("set!"), sym("lo"), 0]],
                    vec![sym("if"), vec![sym(">"), sym("lo"), sym("hi")], vec![sym("set!"), sym("lo"), sym("hi")]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            vec![sym("+"), 1, vec![sym("shr"), vec![sym("-"), sym("hi"), sym("lo")], 6]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 14]]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("mode"), 0],
                            vec![sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("lo"), sym("hi"), sym("target")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("mode"), 1],
                            vec![sym("tailcall"), "rt_w1d_json_special", vec![sym("+"), sym("ws"), 14], sym("lo"), sym("hi")]
                        ],
                        vec![sym("tailcall"), "rt_w1d_skip_ws_rest", vec![sym("+"), sym("ws"), 14], sym("lo"), sym("hi")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_find_byte_in",
            vec![
                vec![sym("s"), sym("val")],
                vec![sym("start"), sym("val")],
                vec![sym("end"), sym("val")],
                vec![sym("ch"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("a"), sym("i64"), vec![sym("val->i64"), sym("start")]],
                    vec![sym("b"), sym("i64"), vec![sym("val->i64"), sym("end")]],
                    vec![sym("wch"), sym("i64"), vec![sym("val->i64"), sym("ch")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![
                            sym("and"),
                            vec![
                                sym("or"),
                                vec![sym("or"), vec![sym("xor"), sym("ws"), 2], sym("a")],
                                vec![sym("or"), sym("b"), sym("wch")]
                            ],
                            7
                        ],
                        0
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("wch"), 7], 0],
                            vec![sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                            vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]],
                        vec![sym("lo"), sym("i64"), vec![sym("sar"), sym("a"), 3]],
                        vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("b"), 3]],
                        vec![sym("target"), sym("i64"), vec![sym("and"), vec![sym("sar"), sym("wch"), 3], 255]]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("hi"), 0], vec![sym("set!"), sym("hi"), 0]],
                    vec![sym("if"), vec![sym(">"), sym("hi"), sym("n")], vec![sym("set!"), sym("hi"), sym("n")]],
                    vec![sym("if"), vec![sym("<"), sym("lo"), 0], vec![sym("set!"), sym("lo"), 0]],
                    vec![sym("if"), vec![sym(">"), sym("lo"), sym("hi")], vec![sym("set!"), sym("lo"), sym("hi")]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            vec![sym("+"), 1, vec![sym("shr"), vec![sym("-"), sym("hi"), sym("lo")], 6]]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("lo"), sym("hi")], vec![sym("ret"), vec![sym("i64->val"), -8]]],
                    vec![
                        sym("let"),
                        vec![vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 14]]]],
                        vec![
                            sym("if"),
                            vec![sym("<"), vec![sym("-"), sym("hi"), sym("lo")], 16],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("lo"), sym("hi")],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("=="),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("lo")]],
                                            sym("target")
                                        ],
                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("lo"), 3]]]
                                    ],
                                    vec![sym("set!"), sym("lo"), vec![sym("+"), sym("lo"), 1]]
                                ],
                                vec![sym("ret"), vec![sym("i64->val"), -8]]
                            ]
                        ],
                        vec![
                            sym("impl"),
                            vec![
                                sym("x86-64"),
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("vt"),
                                            vec![sym("vec"), sym("i8"), 16],
                                            vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], sym("target")]
                                        ],
                                        vec![
                                            sym("m0"),
                                            sym("i64"),
                                            vec![
                                                sym("vmask"),
                                                vec![
                                                    sym("veq"),
                                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("lo")],
                                                    sym("vt")
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("m0"), 0],
                                        vec![
                                            sym("ret"),
                                            vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("lo"), vec![sym("ctz"), sym("m0")]], 3]]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("lo"), vec![sym("+"), sym("lo"), 16]],
                                    vec![sym("if"), vec![sym("=="), sym("lo"), sym("hi")], vec![sym("ret"), vec![sym("i64->val"), -8]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), vec![sym("-"), sym("hi"), sym("lo")], 16],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("lo"), sym("hi")],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("=="),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("lo")]],
                                                        sym("target")
                                                    ],
                                                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("lo"), 3]]]
                                                ],
                                                vec![sym("set!"), sym("lo"), vec![sym("+"), sym("lo"), 1]]
                                            ],
                                            vec![sym("ret"), vec![sym("i64->val"), -8]]
                                        ]
                                    ],
                                    vec![sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("lo"), sym("hi"), sym("target")]
                                ]
                            ],
                            vec![
                                sym("portable"),
                                vec![sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("lo"), sym("hi"), sym("target")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_find_json_special",
            vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")], vec![sym("end"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("a"), sym("i64"), vec![sym("val->i64"), sym("start")]],
                    vec![sym("b"), sym("i64"), vec![sym("val->i64"), sym("end")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![
                            sym("and"),
                            vec![sym("or"), vec![sym("xor"), sym("ws"), 2], vec![sym("or"), sym("a"), sym("b")]],
                            7
                        ],
                        0
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                            vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]],
                        vec![sym("lo"), sym("i64"), vec![sym("sar"), sym("a"), 3]],
                        vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("b"), 3]]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("hi"), 0], vec![sym("set!"), sym("hi"), 0]],
                    vec![sym("if"), vec![sym(">"), sym("hi"), sym("n")], vec![sym("set!"), sym("hi"), sym("n")]],
                    vec![sym("if"), vec![sym("<"), sym("lo"), 0], vec![sym("set!"), sym("lo"), 0]],
                    vec![sym("if"), vec![sym(">"), sym("lo"), sym("hi")], vec![sym("set!"), sym("lo"), sym("hi")]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            vec![sym("+"), 1, vec![sym("shr"), vec![sym("-"), sym("hi"), sym("lo")], 6]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("lo"), sym("hi")],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("hi"), 3]]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 14]]]],
                        vec![
                            sym("if"),
                            vec![sym("<"), vec![sym("-"), sym("hi"), sym("lo")], 16],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("lo"), sym("hi")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("c"),
                                                sym("i64"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("lo")]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![sym("<"), sym("c"), 32],
                                                vec![sym(">="), sym("c"), 128],
                                                vec![sym("=="), sym("c"), 34],
                                                vec![sym("=="), sym("c"), 92]
                                            ],
                                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("lo"), 3]]]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("lo"), vec![sym("+"), sym("lo"), 1]]
                                ],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("hi"), 3]]]
                            ]
                        ],
                        vec![
                            sym("impl"),
                            vec![
                                sym("x86-64"),
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("w"),
                                            vec![sym("vec"), sym("i8"), 16],
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("lo")]
                                        ],
                                        vec![
                                            sym("v32"),
                                            vec![sym("vec"), sym("i8"), 16],
                                            vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], 32]
                                        ],
                                        vec![
                                            sym("qv"),
                                            vec![sym("vec"), sym("i8"), 16],
                                            vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], 34]
                                        ],
                                        vec![
                                            sym("sv"),
                                            vec![sym("vec"), sym("i8"), 16],
                                            vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], 92]
                                        ],
                                        vec![
                                            sym("hit"),
                                            sym("i64"),
                                            vec![
                                                sym("vmask"),
                                                vec![
                                                    sym("vor"),
                                                    vec![sym("vgt"), sym("v32"), sym("w")],
                                                    vec![sym("vor"), vec![sym("veq"), sym("w"), sym("qv")], vec![sym("veq"), sym("w"), sym("sv")]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("hit"), 0],
                                        vec![
                                            sym("ret"),
                                            vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("lo"), vec![sym("ctz"), sym("hit")]], 3]]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("lo"), vec![sym("+"), sym("lo"), 16]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("lo"), sym("hi")],
                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("hi"), 3]]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), vec![sym("-"), sym("hi"), sym("lo")], 16],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("lo"), sym("hi")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("c"),
                                                            sym("i64"),
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("lo")]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("or"),
                                                            vec![sym("<"), sym("c"), 32],
                                                            vec![sym(">="), sym("c"), 128],
                                                            vec![sym("=="), sym("c"), 34],
                                                            vec![sym("=="), sym("c"), 92]
                                                        ],
                                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("lo"), 3]]]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("lo"), vec![sym("+"), sym("lo"), 1]]
                                            ],
                                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("hi"), 3]]]
                                        ]
                                    ],
                                    vec![sym("tailcall"), "rt_w1d_json_special", vec![sym("+"), sym("ws"), 14], sym("lo"), sym("hi")]
                                ]
                            ],
                            vec![
                                sym("portable"),
                                vec![sym("tailcall"), "rt_w1d_json_special", vec![sym("+"), sym("ws"), 14], sym("lo"), sym("hi")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_skip_json_ws",
            vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")], vec![sym("end"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_bounded_scan", sym("s"), sym("start"), sym("end"), 2, 0]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_alloc",
            vec![vec![sym("cap"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("size"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("cap"), 31], -8]],
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("size")]],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("size"), 8], 208]],
                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                vec![sym("store"), sym("i64"), sym("pp"), 16, sym("cap")],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![
                        sym("memset"),
                        vec![sym("ptr+"), sym("pp"), 24],
                        vec![sym("trunc"), sym("i8"), 0],
                        vec![sym("-"), sym("size"), 24]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_strbufp",
            vec![vec![sym("sb"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("sb")]]],
                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 5], vec![sym("ret"), vec![None]]],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], -5], 248],
                            208
                        ],
                        vec![sym("true")],
                        vec![None]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_err",
            vec![vec![sym("sb"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![
                sym("tailcall"),
                "rt_w1d_err_expects_val",
                vec![sym("data"), "rt_d_ef_strbuf"],
                vec![sym("val->i64"), sym("sb")]
            ]
        ]
    ]
}

/// Part 8 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
/// `rt_b_strbuf_new` .. `rt_w1d_strbuf_copy_commit` (9 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_bytes_part_08() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_strbuf_new",
            vec![vec![sym("cap"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("cap")]],
                    vec![sym("n"), sym("i64"), vec![sym("sar"), sym("w"), 3]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("w"), 7], 0],
                        vec![sym("u>"), sym("n"), 268435456]
                    ],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("size"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("n"), 32], 32, sym("n")]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("size"), 6]]]
                    ],
                    vec![sym("tailcall"), "rt_w1d_strbuf_alloc", sym("size"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_len",
            vec![vec![sym("sb"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("sb")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], -5], 248],
                        208
                    ],
                    vec![sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("fix-word"),
                        vec![sym("shl"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 3], 3]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_writable",
            vec![vec![sym("sb"), sym("val")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("obj"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("sb")], 5]],
                    vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                    vec![sym("ab"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("u>="), sym("obj"), sym("ns")],
                        vec![sym("u>="), sym("obj"), sym("ab")],
                        vec![sym("u<"), sym("obj"), sym("ne")]
                    ],
                    vec![sym("ret"), 1]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("mode"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]],
                    vec![
                        sym("ret"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("ab"), 0],
                                vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("or"), vec![sym("=="), sym("mode"), 0], vec![sym("=="), sym("mode"), 3]],
                                vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("old-start")]],
                                vec![sym("u<"), sym("obj"), vec![sym("tc-load"), sym("old-bump")]]
                            ],
                            1,
                            0
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_room",
            vec![vec![sym("sb"), sym("val")], vec![sym("extra"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("sb")]],
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                    ],
                    vec![sym("ret"), -1]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                    vec![sym("ret"), -1]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 3]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>"), vec![sym("+"), sym("n"), sym("extra")], vec![sym("load"), sym("i64"), sym("p"), 11]],
                            vec![sym("=="), vec![sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                        ],
                        vec![sym("ret"), -1]
                    ],
                    vec![sym("ret"), sym("n")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_reserve",
            vec![vec![sym("sb"), sym("val")], vec![sym("extra"), sym("i64")], vec![sym("unique"), sym("i64")]],
            sym("->"),
            vec![sym("val"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![sym("val->i64"), vec![sym("call"), "rt_b_strbufp", sym("sb")]],
                    vec![sym("val->i64"), vec![None]]
                ],
                vec![
                    sym("progn"),
                    vec![sym("call"), "rt_w1d_strbuf_err", sym("sb")],
                    vec![sym("ret"), vec![None], 0]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("sb")]]],
                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 3]],
                    vec![sym("cap"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 11]],
                    vec![sym("need"), sym("i64"), vec![sym("+"), sym("n"), sym("extra")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("need"), 268435456],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None], 0]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("extra"), 6]]]
                ],
                vec![sym("if"), vec![sym("=="), sym("extra"), 0], vec![sym("ret"), sym("sb"), sym("n")]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("unique"), 0],
                        vec![sym("<="), sym("need"), sym("cap")],
                        vec![sym("!="), vec![sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                    ],
                    vec![sym("ret"), sym("sb"), sym("n")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("next"), sym("i64"), sym("cap")]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("next"), sym("need")],
                        vec![
                            sym("set!"),
                            sym("next"),
                            vec![sym("if"), vec![sym(">"), sym("next"), 134217728], 268435456, vec![sym("shl"), sym("next"), 1]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            vec![sym("+"), 1, vec![sym("shr"), vec![sym("+"), sym("next"), sym("n")], 6]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("out"), sym("val"), vec![sym("call"), "rt_w1d_strbuf_alloc", sym("next"), sym("n")]]],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 19]],
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("sb")], 19]],
                            sym("n")
                        ],
                        vec![sym("ret"), sym("out"), sym("n")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_push_byte",
            vec![vec![sym("sb"), sym("val")], vec![sym("b"), sym("val")], vec![sym("unique"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("b")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 0],
                    vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("out"), sym("val")], vec![sym("n"), sym("i64")]],
                    vec![sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), 1, sym("unique")],
                    vec![
                        sym("let"),
                        vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("out")]]]],
                        vec![
                            sym("store"),
                            sym("i8"),
                            sym("p"),
                            vec![sym("+"), sym("n"), 19],
                            vec![sym("trunc"), sym("i8"), vec![sym("sar"), sym("w"), 3]]
                        ],
                        vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), 1]],
                        vec![sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_push_byte",
            vec![vec![sym("sb"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 0]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_push_byte",
            vec![vec![sym("sb"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wb"), 7], 0],
                    vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("sb")]],
                        vec![sym("mode"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("!="), vec![sym("and"), sym("ws"), 7], 5], vec![sym("=="), sym("mode"), 2]],
                        vec![sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 1]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("ws")]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                            vec![sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 1]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 3]],
                                vec![sym("cap"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 11]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u>="), sym("n"), sym("cap")],
                                vec![sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 1]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("obj"), sym("i64"), vec![sym("-"), sym("ws"), 5]],
                                    vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                                    vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                                    vec![sym("ab"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![
                                            sym("and"),
                                            vec![sym("u>="), sym("obj"), sym("ns")],
                                            vec![sym("u>="), sym("obj"), sym("ab")],
                                            vec![sym("u<"), sym("obj"), sym("ne")]
                                        ],
                                        vec![
                                            sym("and"),
                                            vec![sym("=="), sym("ab"), 0],
                                            vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                            vec![sym("or"), vec![sym("=="), sym("mode"), 0], vec![sym("=="), sym("mode"), 3]],
                                            vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("old-start")]],
                                            vec![sym("u<"), sym("obj"), vec![sym("tc-load"), sym("old-bump")]]
                                        ]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("store"),
                                            sym("i8"),
                                            sym("p"),
                                            vec![sym("+"), sym("n"), 19],
                                            vec![sym("trunc"), sym("i8"), vec![sym("sar"), sym("wb"), 3]]
                                        ],
                                        vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), 1]],
                                        vec![sym("ret"), sym("sb")]
                                    ]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 1]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_copy_commit",
            vec![
                vec![sym("out"), sym("val")],
                vec![sym("s"), sym("val")],
                vec![sym("lo"), sym("i64")],
                vec![sym("count"), sym("i64")],
                vec![sym("n"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("count"), 0], vec![sym("ret"), sym("out")]],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("out")]]],
                    vec![
                        sym("src"),
                        sym("ptr"),
                        vec![
                            sym("i64->ptr"),
                            vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("s")], 14], sym("lo")]
                        ]
                    ],
                    vec![sym("dst"), sym("ptr"), vec![sym("ptr+"), sym("p"), vec![sym("+"), sym("n"), 19]]]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("count"), 16],
                    vec![sym("memcpy"), sym("dst"), sym("src"), sym("count")],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("count"), 8],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), sym("dst"), 0, vec![sym("load"), sym("i64"), sym("src"), 0]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("dst"),
                                vec![sym("-"), sym("count"), 8],
                                vec![sym("load"), sym("i64"), sym("src"), vec![sym("-"), sym("count"), 8]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("count"), 4],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i32"), sym("dst"), 0, vec![sym("load"), sym("i32"), sym("src"), 0]],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    sym("dst"),
                                    vec![sym("-"), sym("count"), 4],
                                    vec![sym("load"), sym("i32"), sym("src"), vec![sym("-"), sym("count"), 4]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("count"), 2],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i16"), sym("dst"), 0, vec![sym("load"), sym("i16"), sym("src"), 0]],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        sym("dst"),
                                        vec![sym("-"), sym("count"), 1],
                                        vec![sym("load"), sym("i8"), sym("src"), vec![sym("-"), sym("count"), 1]]
                                    ]
                                ],
                                vec![sym("store"), sym("i8"), sym("dst"), 0, vec![sym("load"), sym("i8"), sym("src"), 0]]
                            ]
                        ]
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("count")]],
                vec![sym("ret"), sym("out")]
            ]
        ]
    ]
}

/// Part 9 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
/// `rt_w1d_strbuf_copy_span` .. `rt_fbip_strbuf_push_slice` (7 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_bytes_part_09() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_strbuf_copy_span",
            vec![
                vec![sym("sb"), sym("val")],
                vec![sym("s"), sym("val")],
                vec![sym("lo"), sym("i64")],
                vec![sym("count"), sym("i64")],
                vec![sym("unique"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("!="), sym("unique"), 0],
                vec![
                    sym("let"),
                    vec![vec![sym("n"), sym("i64"), vec![sym("call"), "rt_w1d_strbuf_room", sym("sb"), sym("count")]]],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("n"), 0],
                        vec![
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
            vec![
                sym("let-mv"),
                vec![vec![sym("out"), sym("val")], vec![sym("n"), sym("i64")]],
                vec![sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                vec![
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
        vec![
            sym("routine"),
            "rt_w1d_strbuf_push_str",
            vec![vec![sym("sb"), sym("val")], vec![sym("s"), sym("val")], vec![sym("unique"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("s")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 2],
                    vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1d_strbuf_copy_span",
                    sym("sb"),
                    sym("s"),
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 6],
                    sym("unique")
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_push_str",
            vec![vec![sym("sb"), sym("val")], vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_strbuf_push_str", sym("sb"), sym("s"), 0]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_push_str",
            vec![vec![sym("sb"), sym("val")], vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("count"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]],
                        vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("sb")]],
                        vec![sym("mode"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("!="), vec![sym("and"), sym("wb"), 7], 5], vec![sym("=="), sym("mode"), 2]],
                        vec![sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), 0, sym("count"), 1]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("wb")]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                            vec![sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), 0, sym("count"), 1]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("count"), 0], vec![sym("ret"), sym("sb")]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 3]],
                                vec![sym("cap"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 11]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u>"), vec![sym("+"), sym("n"), sym("count")], sym("cap")],
                                vec![sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), 0, sym("count"), 1]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("obj"), sym("i64"), vec![sym("-"), sym("wb"), 5]],
                                    vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                                    vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                                    vec![sym("ab"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![
                                            sym("and"),
                                            vec![sym("u>="), sym("obj"), sym("ns")],
                                            vec![sym("u>="), sym("obj"), sym("ab")],
                                            vec![sym("u<"), sym("obj"), sym("ne")]
                                        ],
                                        vec![
                                            sym("and"),
                                            vec![sym("=="), sym("ab"), 0],
                                            vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                            vec![sym("or"), vec![sym("=="), sym("mode"), 0], vec![sym("=="), sym("mode"), 3]],
                                            vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("old-start")]],
                                            vec![sym("u<"), sym("obj"), vec![sym("tc-load"), sym("old-bump")]]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("src"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 14]]],
                                            vec![sym("dst"), sym("ptr"), vec![sym("ptr+"), sym("p"), vec![sym("+"), sym("n"), 19]]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym(">="), sym("count"), 16],
                                            vec![sym("memcpy"), sym("dst"), sym("src"), sym("count")],
                                            vec![
                                                sym("if"),
                                                vec![sym(">="), sym("count"), 8],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("store"), sym("i64"), sym("dst"), 0, vec![sym("load"), sym("i64"), sym("src"), 0]],
                                                    vec![
                                                        sym("store"),
                                                        sym("i64"),
                                                        sym("dst"),
                                                        vec![sym("-"), sym("count"), 8],
                                                        vec![sym("load"), sym("i64"), sym("src"), vec![sym("-"), sym("count"), 8]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">="), sym("count"), 4],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("store"), sym("i32"), sym("dst"), 0, vec![sym("load"), sym("i32"), sym("src"), 0]],
                                                        vec![
                                                            sym("store"),
                                                            sym("i32"),
                                                            sym("dst"),
                                                            vec![sym("-"), sym("count"), 4],
                                                            vec![sym("load"), sym("i32"), sym("src"), vec![sym("-"), sym("count"), 4]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">="), sym("count"), 2],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("store"), sym("i16"), sym("dst"), 0, vec![sym("load"), sym("i16"), sym("src"), 0]],
                                                            vec![
                                                                sym("store"),
                                                                sym("i8"),
                                                                sym("dst"),
                                                                vec![sym("-"), sym("count"), 1],
                                                                vec![sym("load"), sym("i8"), sym("src"), vec![sym("-"), sym("count"), 1]]
                                                            ]
                                                        ],
                                                        vec![sym("store"), sym("i8"), sym("dst"), 0, vec![sym("load"), sym("i8"), sym("src"), 0]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("count")]],
                                        vec![sym("ret"), sym("sb")]
                                    ]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), 0, sym("count"), 1]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_push_slice",
            vec![
                vec![sym("sb"), sym("val")],
                vec![sym("s"), sym("val")],
                vec![sym("start"), sym("val")],
                vec![sym("end"), sym("val")],
                vec![sym("unique"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("a"), sym("i64"), vec![sym("val->i64"), sym("start")]],
                    vec![sym("b"), sym("i64"), vec![sym("val->i64"), sym("end")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 2],
                    vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("a"), sym("b")], 7], 0],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("lo"), sym("i64"), vec![sym("sar"), sym("a"), 3]],
                        vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("b"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>"), sym("lo"), sym("hi")],
                            vec![sym("u>"), sym("hi"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 6]]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1d_strbuf_copy_span",
                        sym("sb"),
                        sym("s"),
                        sym("lo"),
                        vec![sym("-"), sym("hi"), sym("lo")],
                        sym("unique")
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_push_slice",
            vec![
                vec![sym("sb"), sym("val")],
                vec![sym("s"), sym("val")],
                vec![sym("start"), sym("val")],
                vec![sym("end"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_strbuf_push_slice", sym("sb"), sym("s"), sym("start"), sym("end"), 0]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_push_slice",
            vec![
                vec![sym("sb"), sym("val")],
                vec![sym("s"), sym("val")],
                vec![sym("start"), sym("val")],
                vec![sym("end"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("a"), sym("i64"), vec![sym("val->i64"), sym("start")]],
                    vec![sym("b"), sym("i64"), vec![sym("val->i64"), sym("end")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("a"), sym("b")], 7], 0],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("lo"), sym("i64"), vec![sym("sar"), sym("a"), 3]],
                        vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("b"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>"), sym("lo"), sym("hi")],
                            vec![sym("u>"), sym("hi"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("count"), sym("i64"), vec![sym("-"), sym("hi"), sym("lo")]],
                            vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("sb")]],
                            vec![sym("mode"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("!="), vec![sym("and"), sym("wb"), 7], 5], vec![sym("=="), sym("mode"), 2]],
                            vec![sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), sym("lo"), sym("count"), 1]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("wb")]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                                vec![sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), sym("lo"), sym("count"), 1]
                            ],
                            vec![sym("if"), vec![sym("=="), sym("count"), 0], vec![sym("ret"), sym("sb")]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 3]],
                                    vec![sym("cap"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 11]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("u>"), vec![sym("+"), sym("n"), sym("count")], sym("cap")],
                                    vec![sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), sym("lo"), sym("count"), 1]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("obj"), sym("i64"), vec![sym("-"), sym("wb"), 5]],
                                        vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                                        vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                                        vec![sym("ab"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![
                                                sym("and"),
                                                vec![sym("u>="), sym("obj"), sym("ns")],
                                                vec![sym("u>="), sym("obj"), sym("ab")],
                                                vec![sym("u<"), sym("obj"), sym("ne")]
                                            ],
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), sym("ab"), 0],
                                                vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                                vec![sym("or"), vec![sym("=="), sym("mode"), 0], vec![sym("=="), sym("mode"), 3]],
                                                vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("old-start")]],
                                                vec![sym("u<"), sym("obj"), vec![sym("tc-load"), sym("old-bump")]]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("src"),
                                                    sym("ptr"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("ws"), 14], sym("lo")]]
                                                ],
                                                vec![sym("dst"), sym("ptr"), vec![sym("ptr+"), sym("p"), vec![sym("+"), sym("n"), 19]]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym(">="), sym("count"), 16],
                                                vec![sym("memcpy"), sym("dst"), sym("src"), sym("count")],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">="), sym("count"), 8],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("store"), sym("i64"), sym("dst"), 0, vec![sym("load"), sym("i64"), sym("src"), 0]],
                                                        vec![
                                                            sym("store"),
                                                            sym("i64"),
                                                            sym("dst"),
                                                            vec![sym("-"), sym("count"), 8],
                                                            vec![sym("load"), sym("i64"), sym("src"), vec![sym("-"), sym("count"), 8]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">="), sym("count"), 4],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("store"), sym("i32"), sym("dst"), 0, vec![sym("load"), sym("i32"), sym("src"), 0]],
                                                            vec![
                                                                sym("store"),
                                                                sym("i32"),
                                                                sym("dst"),
                                                                vec![sym("-"), sym("count"), 4],
                                                                vec![sym("load"), sym("i32"), sym("src"), vec![sym("-"), sym("count"), 4]]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym(">="), sym("count"), 2],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("store"), sym("i16"), sym("dst"), 0, vec![sym("load"), sym("i16"), sym("src"), 0]],
                                                                vec![
                                                                    sym("store"),
                                                                    sym("i8"),
                                                                    sym("dst"),
                                                                    vec![sym("-"), sym("count"), 1],
                                                                    vec![sym("load"), sym("i8"), sym("src"), vec![sym("-"), sym("count"), 1]]
                                                                ]
                                                            ],
                                                            vec![sym("store"), sym("i8"), sym("dst"), 0, vec![sym("load"), sym("i8"), sym("src"), 0]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("count")]],
                                            vec![sym("ret"), sym("sb")]
                                        ]
                                    ]
                                ],
                                vec![sym("tailcall"), "rt_w1d_strbuf_copy_span", sym("sb"), sym("s"), sym("lo"), sym("count"), 1]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 10 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
/// `rt_w1d_strbuf_push_i64` .. `rt_b_strbuf_to_str` (4 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_bytes_part_10() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_strbuf_push_i64",
            vec![vec![sym("sb"), sym("val")], vec![sym("value"), sym("val")], vec![sym("unique"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("x"), sym("i64"), vec![sym("call"), "rt_w1d_val_to_i64", sym("value")]],
                    vec![sym("neg"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("x"), 0], 1, 0]],
                    vec![
                        sym("m"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("<"), sym("x"), 0], vec![sym("-"), 0, sym("x")], sym("x")]
                    ],
                    vec![
                        sym("digits"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("m"), 10],
                            1,
                            vec![
                                sym("if"),
                                vec![sym("u<"), sym("m"), 100],
                                2,
                                vec![
                                    sym("if"),
                                    vec![sym("u<"), sym("m"), 1000],
                                    3,
                                    vec![
                                        sym("if"),
                                        vec![sym("u<"), sym("m"), 10000],
                                        4,
                                        vec![
                                            sym("if"),
                                            vec![sym("u<"), sym("m"), 100000],
                                            5,
                                            vec![
                                                sym("if"),
                                                vec![sym("u<"), sym("m"), 1000000],
                                                6,
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u<"), sym("m"), 10000000],
                                                    7,
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("u<"), sym("m"), 100000000],
                                                        8,
                                                        vec![sym("if"), vec![sym("u<"), sym("m"), 1000000000], 9, 10]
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
                vec![
                    sym("if"),
                    vec![sym("=="), sym("digits"), 10],
                    vec![
                        sym("let"),
                        vec![vec![sym("u"), sym("i64"), vec![sym("udiv"), sym("m"), 1000000000]]],
                        vec![
                            sym("while"),
                            vec![sym("u>="), sym("u"), 10],
                            vec![sym("set!"), sym("u"), vec![sym("udiv"), sym("u"), 10]],
                            vec![sym("set!"), sym("digits"), vec![sym("+"), sym("digits"), 1]]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("count"), sym("i64"), vec![sym("+"), sym("digits"), sym("neg")]]],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("out"), sym("val")], vec![sym("n"), sym("i64")]],
                        vec![sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("out")]]],
                                vec![sym("i"), sym("i64"), vec![sym("+"), sym("n"), sym("count"), 18]]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("u>="), sym("m"), 10],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("q"), sym("i64"), vec![sym("udiv"), sym("m"), 10]]],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        sym("p"),
                                        sym("i"),
                                        vec![
                                            sym("trunc"),
                                            sym("i8"),
                                            vec![sym("+"), vec![sym("-"), sym("m"), vec![sym("*"), sym("q"), 10]], 48]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("m"), sym("q")],
                                    vec![sym("set!"), sym("i"), vec![sym("-"), sym("i"), 1]]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i8"),
                                sym("p"),
                                sym("i"),
                                vec![sym("trunc"), sym("i8"), vec![sym("+"), sym("m"), 48]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("neg"), 0],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    sym("p"),
                                    vec![sym("+"), sym("n"), 19],
                                    vec![sym("trunc"), sym("i8"), 45]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("count")]],
                            vec![sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_push_i64",
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 0]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_push_i64",
            vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("wx"), sym("i64"), vec![sym("val->i64"), sym("x")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("sb")]],
                    vec![sym("mode"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wx"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("wb"), 7], 5],
                        vec![sym("=="), sym("mode"), 2]
                    ],
                    vec![sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("wb")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        vec![sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("v"), sym("i64"), vec![sym("sar"), sym("wx"), 3]],
                            vec![sym("neg"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("v"), 0], 1, 0]],
                            vec![
                                sym("m"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("<"), sym("v"), 0], vec![sym("-"), 0, sym("v")], sym("v")]
                            ],
                            vec![
                                sym("digits"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("u<"), sym("m"), 10],
                                    1,
                                    vec![
                                        sym("if"),
                                        vec![sym("u<"), sym("m"), 100],
                                        2,
                                        vec![
                                            sym("if"),
                                            vec![sym("u<"), sym("m"), 1000],
                                            3,
                                            vec![
                                                sym("if"),
                                                vec![sym("u<"), sym("m"), 10000],
                                                4,
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u<"), sym("m"), 100000],
                                                    5,
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("u<"), sym("m"), 1000000],
                                                        6,
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("u<"), sym("m"), 10000000],
                                                            7,
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("u<"), sym("m"), 100000000],
                                                                8,
                                                                vec![sym("if"), vec![sym("u<"), sym("m"), 1000000000], 9, 10]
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
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("digits"), 10],
                            vec![
                                sym("let"),
                                vec![vec![sym("u"), sym("i64"), vec![sym("udiv"), sym("m"), 1000000000]]],
                                vec![
                                    sym("while"),
                                    vec![sym("u>="), sym("u"), 10],
                                    vec![sym("set!"), sym("u"), vec![sym("udiv"), sym("u"), 10]],
                                    vec![sym("set!"), sym("digits"), vec![sym("+"), sym("digits"), 1]]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("count"), sym("i64"), vec![sym("+"), sym("digits"), sym("neg")]],
                                vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 3]],
                                vec![sym("cap"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 11]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u>"), vec![sym("+"), sym("n"), sym("count")], sym("cap")],
                                vec![sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("obj"), sym("i64"), vec![sym("-"), sym("wb"), 5]],
                                    vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                                    vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                                    vec![sym("ab"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![
                                            sym("and"),
                                            vec![sym("u>="), sym("obj"), sym("ns")],
                                            vec![sym("u>="), sym("obj"), sym("ab")],
                                            vec![sym("u<"), sym("obj"), sym("ne")]
                                        ],
                                        vec![
                                            sym("and"),
                                            vec![sym("=="), sym("ab"), 0],
                                            vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                            vec![sym("or"), vec![sym("=="), sym("mode"), 0], vec![sym("=="), sym("mode"), 3]],
                                            vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("old-start")]],
                                            vec![sym("u<"), sym("obj"), vec![sym("tc-load"), sym("old-bump")]]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("i"), sym("i64"), vec![sym("+"), sym("n"), sym("count"), 18]]],
                                        vec![
                                            sym("while"),
                                            vec![sym("u>="), sym("m"), 10],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("q"), sym("i64"), vec![sym("udiv"), sym("m"), 10]]],
                                                vec![
                                                    sym("store"),
                                                    sym("i8"),
                                                    sym("p"),
                                                    sym("i"),
                                                    vec![
                                                        sym("trunc"),
                                                        sym("i8"),
                                                        vec![sym("+"), vec![sym("-"), sym("m"), vec![sym("*"), sym("q"), 10]], 48]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("m"), sym("q")],
                                                vec![sym("set!"), sym("i"), vec![sym("-"), sym("i"), 1]]
                                            ]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i8"),
                                            sym("p"),
                                            sym("i"),
                                            vec![sym("trunc"), sym("i8"), vec![sym("+"), sym("m"), 48]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("neg"), 0],
                                            vec![
                                                sym("store"),
                                                sym("i8"),
                                                sym("p"),
                                                vec![sym("+"), sym("n"), 19],
                                                vec![sym("trunc"), sym("i8"), 45]
                                            ]
                                        ],
                                        vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("count")]],
                                        vec![sym("ret"), sym("sb")]
                                    ]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_to_str",
            vec![vec![sym("sb"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("sb")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], -5], 248],
                        208
                    ],
                    vec![sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 3]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("n"), 6]]]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("n"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc_any", sym("n")]],
                            vec![
                                sym("dst"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 14]]
                            ],
                            vec![
                                sym("src"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("sb")], 19]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("n"), 64],
                            vec![sym("memcpy"), sym("dst"), sym("src"), sym("n")],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("n"), 16],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("i"), sym("i64"), 0], vec![sym("lim"), sym("i64"), vec![sym("-"), sym("n"), 8]]],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("i"), sym("lim")],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            sym("dst"),
                                            sym("i"),
                                            vec![sym("load"), sym("i64"), sym("src"), sym("i")]
                                        ],
                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        sym("dst"),
                                        sym("lim"),
                                        vec![sym("load"), sym("i64"), sym("src"), sym("lim")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("n"), 8],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), sym("dst"), 0, vec![sym("load"), sym("i64"), sym("src"), 0]],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            sym("dst"),
                                            vec![sym("-"), sym("n"), 8],
                                            vec![sym("load"), sym("i64"), sym("src"), vec![sym("-"), sym("n"), 8]]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">="), sym("n"), 4],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i32"), sym("dst"), 0, vec![sym("load"), sym("i32"), sym("src"), 0]],
                                            vec![
                                                sym("store"),
                                                sym("i32"),
                                                sym("dst"),
                                                vec![sym("-"), sym("n"), 4],
                                                vec![sym("load"), sym("i32"), sym("src"), vec![sym("-"), sym("n"), 4]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym(">="), sym("n"), 2],
                                            vec![
                                                sym("progn"),
                                                vec![sym("store"), sym("i16"), sym("dst"), 0, vec![sym("load"), sym("i16"), sym("src"), 0]],
                                                vec![
                                                    sym("store"),
                                                    sym("i8"),
                                                    sym("dst"),
                                                    vec![sym("-"), sym("n"), 1],
                                                    vec![sym("load"), sym("i8"), sym("src"), vec![sym("-"), sym("n"), 1]]
                                                ]
                                            ],
                                            vec![sym("store"), sym("i8"), sym("dst"), 0, vec![sym("load"), sym("i8"), sym("src"), 0]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("out")]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 11 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
/// `rt_b_strbuf_clear` .. `rt_w1d_bytes_find_byte_full` (3 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_bytes_part_11() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_strbuf_clear",
            vec![vec![sym("sb"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("sb")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], -5], 248],
                        208
                    ],
                    vec![sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("cap"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 11]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("cap"), 6]]]
                    ],
                    vec![sym("tailcall"), "rt_w1d_strbuf_alloc", sym("cap"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_clear",
            vec![vec![sym("sb"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("sb")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        vec![sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("obj"), sym("i64"), vec![sym("-"), sym("w"), 5]],
                            vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                            vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                            vec![sym("ab"), sym("i64"), vec![sym("tc-load"), sym("arena-base")]],
                            vec![sym("mode"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![
                                    sym("and"),
                                    vec![sym("u>="), sym("obj"), sym("ns")],
                                    vec![sym("u>="), sym("obj"), sym("ab")],
                                    vec![sym("u<"), sym("obj"), sym("ne")]
                                ],
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("ab"), 0],
                                    vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                    vec![sym("or"), vec![sym("=="), sym("mode"), 0], vec![sym("=="), sym("mode"), 3]],
                                    vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("old-start")]],
                                    vec![sym("u<"), sym("obj"), vec![sym("tc-load"), sym("old-bump")]]
                                ]
                            ],
                            vec![sym("progn"), vec![sym("store"), sym("i64"), sym("p"), 3, 0], vec![sym("ret"), sym("sb")]]
                        ],
                        vec![sym("tailcall"), "rt_b_strbuf_clear", sym("sb")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_bytes_find_byte_full",
            vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")], vec![sym("byte_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wstart"), sym("i64"), vec![sym("val->i64"), sym("start")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("byte_v")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wstart"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("wb"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("pos"), sym("i64"), vec![sym("sar"), sym("wstart"), 3]],
                        vec![
                            sym("slen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8]
                        ],
                        vec![sym("target"), sym("i64"), vec![sym("and"), vec![sym("sar"), sym("wb"), 3], 255]]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("pos"), 0], vec![sym("set!"), sym("pos"), 0]],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("pos"), sym("slen")],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_w1d_sb_charge", 1],
                            vec![sym("ret"), vec![sym("i64->val"), -8]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), sym("ws"), 2], 16]]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                                    vec![
                                        sym("f"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]], 0]
                                    ],
                                    vec![sym("start_pos"), sym("i64"), sym("pos")],
                                    vec![sym("lim"), sym("i64"), sym("slen")]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<="), sym("f"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_w1d_sb_charge", 1],
                                        vec![sym("ret"), vec![sym("i64->val"), -8]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("<="), sym("f"), 1048576],
                                        vec![sym("<"), vec![sym("+"), sym("start_pos"), vec![sym("shl"), sym("f"), 6]], sym("slen")]
                                    ],
                                    vec![sym("set!"), sym("lim"), vec![sym("+"), sym("start_pos"), vec![sym("shl"), sym("f"), 6]]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("pos"), sym("lim")],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("=="),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                            sym("target")
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("call-void"),
                                                "rt_w1d_sb_charge",
                                                vec![sym("+"), 1, vec![sym("shr"), vec![sym("-"), sym("pos"), sym("start_pos")], 6]]
                                            ],
                                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("lim"), sym("slen")],
                                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("f"), 1]],
                                    vec![
                                        sym("call-void"),
                                        "rt_w1d_sb_charge",
                                        vec![sym("+"), 1, vec![sym("shr"), vec![sym("-"), sym("slen"), sym("start_pos")], 6]]
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("i64->val"), -8]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                sym("target")
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("pos"), sym("slen")],
                            vec![sym("ret"), vec![sym("i64->val"), -8]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                sym("target")
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]],
                        vec![
                            sym("if"),
                            vec![sym("<="), sym("pos"), vec![sym("-"), sym("slen"), 16]],
                            vec![sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("pos"), sym("slen"), sym("target")]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("pos"), sym("slen")],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                    sym("target")
                                ],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), -8]]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 12 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
/// `rt_w1d_bytes_skip_ws_full` .. `rt_w1d_bytes_scan_atom_full` (2 routines), verbatim in template order.
// local
fn xa_air_rt_w1d_bytes_part_12() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_bytes_skip_ws_full",
            vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wstart"), sym("i64"), vec![sym("val->i64"), sym("start")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wstart"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("pos"), sym("i64"), vec![sym("sar"), sym("wstart"), 3]],
                        vec![
                            sym("slen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8]
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("pos"), 0], vec![sym("set!"), sym("pos"), 0]],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("pos"), sym("slen")],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("call-void"), "rt_w1d_sb_charge", 1]
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), sym("ws"), 2], 16]]],
                            vec![
                                sym("lut"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lut_ws"]]]
                            ],
                            vec![sym("lim8"), sym("i64"), vec![sym("-"), sym("slen"), 7]],
                            vec![sym("lim4"), sym("i64"), vec![sym("-"), sym("slen"), 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                                    vec![
                                        sym("f"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]], 0]
                                    ],
                                    vec![sym("start_pos"), sym("i64"), sym("pos")],
                                    vec![sym("lim"), sym("i64"), sym("slen")]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<="), sym("f"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_w1d_sb_charge", 1],
                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("<="), sym("f"), 1048576],
                                        vec![sym("<"), vec![sym("+"), sym("start_pos"), vec![sym("shl"), sym("f"), 6]], sym("slen")]
                                    ],
                                    vec![sym("set!"), sym("lim"), vec![sym("+"), sym("start_pos"), vec![sym("shl"), sym("f"), 6]]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("pos"), sym("lim")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("c"),
                                                sym("i64"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("=="),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c")]],
                                                0
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("call-void"),
                                                    "rt_w1d_sb_charge",
                                                    vec![sym("+"), 1, vec![sym("shr"), vec![sym("-"), sym("pos"), sym("start_pos")], 6]]
                                                ],
                                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("lim"), sym("slen")],
                                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("f"), 1]],
                                    vec![
                                        sym("call-void"),
                                        "rt_w1d_sb_charge",
                                        vec![sym("+"), 1, vec![sym("shr"), vec![sym("-"), sym("slen"), sym("start_pos")], 6]]
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![
                                        sym("load"),
                                        sym("i8"),
                                        sym("lut"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                    ]
                                ],
                                0
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]],
                        vec![
                            sym("while"),
                            vec![
                                sym("and"),
                                vec![sym("<"), sym("pos"), sym("lim8")],
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("load"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), sym("ws"), 2], vec![sym("+"), 16, sym("pos")]]],
                                        0
                                    ],
                                    2314885530818453536
                                ]
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 8]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("pos"), sym("lim4")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("c0"),
                                        sym("i64"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("=="),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c0")]],
                                        0
                                    ],
                                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("c1"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 1]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("=="),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c1")]],
                                        0
                                    ],
                                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), 1], 3]]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("c2"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 2]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("=="),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c2")]],
                                        0
                                    ],
                                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), 2], 3]]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("c3"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 3]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("=="),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c3")]],
                                        0
                                    ],
                                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), 3], 3]]]
                                ]
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 4]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("pos"), sym("slen")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("c"),
                                        sym("i64"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("=="),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c")]],
                                        0
                                    ],
                                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                                ]
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_bytes_scan_atom_full",
            vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]],
                    vec![sym("wstart"), sym("i64"), vec![sym("val->i64"), sym("start")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wstart"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("pos"), sym("i64"), vec![sym("sar"), sym("wstart"), 3]],
                        vec![
                            sym("slen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8]
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("pos"), 0], vec![sym("set!"), sym("pos"), 0]],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("pos"), sym("slen")],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_w1d_sb_charge", 1],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), sym("ws"), 2], 16]]],
                            vec![
                                sym("lut"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lut_delim"]]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                                    vec![
                                        sym("f"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]], 0]
                                    ],
                                    vec![sym("start_pos"), sym("i64"), sym("pos")],
                                    vec![sym("lim"), sym("i64"), sym("slen")]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<="), sym("f"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_w1d_sb_charge", 1],
                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("<="), sym("f"), 1048576],
                                        vec![sym("<"), vec![sym("+"), sym("start_pos"), vec![sym("shl"), sym("f"), 6]], sym("slen")]
                                    ],
                                    vec![sym("set!"), sym("lim"), vec![sym("+"), sym("start_pos"), vec![sym("shl"), sym("f"), 6]]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("pos"), sym("lim")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("c"),
                                                sym("i64"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("!="),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c")]],
                                                0
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("call-void"),
                                                    "rt_w1d_sb_charge",
                                                    vec![sym("+"), 1, vec![sym("shr"), vec![sym("-"), sym("pos"), sym("start_pos")], 6]]
                                                ],
                                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("lim"), sym("slen")],
                                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("f"), 1]],
                                    vec![
                                        sym("call-void"),
                                        "rt_w1d_sb_charge",
                                        vec![sym("+"), 1, vec![sym("shr"), vec![sym("-"), sym("slen"), sym("start_pos")], 6]]
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("lim4"), sym("i64"), vec![sym("-"), sym("slen"), 3]]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("pos"), sym("lim4")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("c0"),
                                            sym("i64"),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("!="),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c0")]],
                                            0
                                        ],
                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("c1"),
                                            sym("i64"),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 1]]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("!="),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c1")]],
                                            0
                                        ],
                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), 1], 3]]]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("c2"),
                                            sym("i64"),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 2]]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("!="),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c2")]],
                                            0
                                        ],
                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), 2], 3]]]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("c3"),
                                            sym("i64"),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), sym("sp"), vec![sym("+"), sym("pos"), 3]]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("!="),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c3")]],
                                            0
                                        ],
                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), 3], 3]]]
                                    ]
                                ],
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 4]]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("pos"), sym("slen")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("c"),
                                            sym("i64"),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("!="),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("lut"), sym("c")]],
                                            0
                                        ],
                                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                                    ]
                                ],
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Part 13 of the Group E bytes routine bundle assembled by xa-air-rt-w1d-bytes-routines:
/// `rt_b_bytes_write_file`, verbatim in template order.
// local
fn xa_air_rt_w1d_bytes_part_13() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_bytes_write_file",
            vec![vec![sym("data_v"), sym("val")], vec![sym("path"), sym("val")], vec![sym("mode"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_sb_chk_cap", 4],
            vec![
                sym("let"),
                vec![vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("path")]],
                        vec![sym("wd"), sym("i64"), vec![sym("val->i64"), sym("data_v")]],
                        vec![sym("wm"), sym("i64"), vec![sym("val->i64"), sym("mode")]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wp"), 7], 2],
                            vec![sym("!="), vec![sym("and"), sym("wd"), 7], 2]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("wm"), 7], 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("plen"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 2]], 8]
                            ],
                            vec![sym("pbuf"), sym("i64"), vec![sym("+"), vec![sym("-"), sym("wp"), 2], 16]],
                            vec![sym("i"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("plen")],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("pbuf")], sym("i")]
                                    ],
                                    0
                                ],
                                vec![sym("progn"), vec![sym("call-void"), "rt_err_nul"], vec![sym("ret"), vec![None]]]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("m"), sym("i64"), vec![sym("and"), vec![sym("sar"), sym("wm"), 3], 4095]],
                                vec![sym("oflags"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("sb"), 2], 526913, 524865]],
                                vec![
                                    sym("fd"),
                                    sym("i64"),
                                    vec![sym("sys"), sym("openat"), -100, sym("pbuf"), sym("oflags"), sym("m")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("fd"), 0],
                                vec![sym("progn"), vec![sym("call-void"), "rt_err_io"], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]],
                                    0,
                                    vec![sym("+"), sym("fd"), 1]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sb"), 2],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("st"), sym("ptr"), vec![sym("alloca"), 48]],
                                            vec![sym("src"), sym("i64"), vec![sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]],
                                            vec![
                                                sym("st_mode"),
                                                sym("i64"),
                                                vec![sym("if"), vec![sym("<"), sym("src"), 0], 0, vec![sym("load"), sym("i64"), sym("st"), 0]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![sym("<"), sym("src"), 0],
                                                vec![sym("!="), vec![sym("and"), sym("st_mode"), 61440], 32768]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                                vec![sym("sys-void"), sym("close"), sym("fd")],
                                                vec![sym("call-void"), "rt_err_io"],
                                                vec![sym("ret"), vec![None]]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("dlen"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wd"), 2]], 8]
                                        ],
                                        vec![sym("dbuf"), sym("i64"), vec![sym("+"), vec![sym("-"), sym("wd"), 2], 16]],
                                        vec![sym("off"), sym("i64"), 0]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("off"), sym("dlen")],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("rc"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("sys"),
                                                        sym("write"),
                                                        sym("fd"),
                                                        vec![sym("+"), sym("dbuf"), sym("off")],
                                                        vec![sym("-"), sym("dlen"), sym("off")]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                            vec![
                                                sym("if"),
                                                vec![sym("<="), sym("rc"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                                    vec![sym("call-void"), "rt_err_io"],
                                                    vec![sym("ret"), vec![None]]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                                        ]
                                    ],
                                    vec![sym("sys-void"), sym("fchmod"), sym("fd"), sym("m")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("ret"), vec![sym("true")]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Checked overlapping byte-buffer append. Geometric copies always use disjoint initialized ranges.
// local
fn xa_air_rt_w1d_bytes_backref() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_strbuf_backref_commit",
            vec![
                vec![sym("out"), sym("val")],
                vec![sym("dist"), sym("i64")],
                vec![sym("count"), sym("i64")],
                vec![sym("n"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("out")]]],
                    vec![sym("dst"), sym("ptr"), vec![sym("ptr+"), sym("p"), vec![sym("+"), sym("n"), 19]]],
                    vec![sym("src"), sym("ptr"), vec![sym("ptr+"), sym("dst"), vec![sym("-"), 0, sym("dist")]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("dist"), 1],
                    vec![sym("memset"), sym("dst"), vec![sym("load"), sym("i8"), sym("src"), 0], sym("count")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("made"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("<"), sym("count"), sym("dist")], sym("count"), sym("dist")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("made"), 16],
                            vec![sym("memcpy"), sym("dst"), sym("src"), sym("made")],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("made"), 8],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), sym("dst"), 0, vec![sym("load"), sym("i64"), sym("src"), 0]],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        sym("dst"),
                                        vec![sym("-"), sym("made"), 8],
                                        vec![sym("load"), sym("i64"), sym("src"), vec![sym("-"), sym("made"), 8]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("made"), 4],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i32"), sym("dst"), 0, vec![sym("load"), sym("i32"), sym("src"), 0]],
                                        vec![
                                            sym("store"),
                                            sym("i32"),
                                            sym("dst"),
                                            vec![sym("-"), sym("made"), 4],
                                            vec![sym("load"), sym("i32"), sym("src"), vec![sym("-"), sym("made"), 4]]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">="), sym("made"), 2],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i16"), sym("dst"), 0, vec![sym("load"), sym("i16"), sym("src"), 0]],
                                            vec![
                                                sym("store"),
                                                sym("i8"),
                                                sym("dst"),
                                                vec![sym("-"), sym("made"), 1],
                                                vec![sym("load"), sym("i8"), sym("src"), vec![sym("-"), sym("made"), 1]]
                                            ]
                                        ],
                                        vec![sym("store"), sym("i8"), sym("dst"), 0, vec![sym("load"), sym("i8"), sym("src"), 0]]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("made"), sym("count")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("left"), sym("i64"), vec![sym("-"), sym("count"), sym("made")]],
                                    vec![
                                        sym("take"),
                                        sym("i64"),
                                        vec![sym("if"), vec![sym("<"), sym("left"), sym("made")], sym("left"), sym("made")]
                                    ]
                                ],
                                vec![sym("memcpy"), vec![sym("ptr+"), sym("dst"), sym("made")], sym("dst"), sym("take")],
                                vec![sym("set!"), sym("made"), vec![sym("+"), sym("made"), sym("take")]]
                            ]
                        ]
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("count")]],
                vec![sym("ret"), sym("out")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_push_backref",
            vec![
                vec![sym("sb"), sym("val")],
                vec![sym("distance"), sym("val")],
                vec![sym("length"), sym("val")],
                vec![sym("unique"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("sb")]],
                    vec![sym("d"), sym("i64"), vec![sym("val->i64"), sym("distance")]],
                    vec![sym("k"), sym("i64"), vec![sym("val->i64"), sym("length")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        vec![sym("tailcall"), "rt_w1d_strbuf_err", sym("sb")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("dist"), sym("i64"), vec![sym("sar"), sym("d"), 3]],
                            vec![sym("count"), sym("i64"), vec![sym("sar"), sym("k"), 3]],
                            vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("d"), sym("k")], 7], 0],
                                vec![sym("<="), sym("dist"), 0],
                                vec![sym("u>"), sym("dist"), sym("n")],
                                vec![sym("<"), sym("count"), 0]
                            ],
                            vec![sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("count"), 0], vec![sym("ret"), sym("sb")]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("unique"), 0],
                                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![
                                    sym("u<="),
                                    vec![sym("+"), sym("n"), sym("count")],
                                    vec![sym("load"), sym("i64"), sym("p"), 11]
                                ],
                                vec![sym("!="), vec![sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                            ],
                            vec![
                                sym("tailcall"),
                                "rt_w1d_strbuf_backref_commit",
                                sym("sb"),
                                sym("dist"),
                                sym("count"),
                                sym("n")
                            ]
                        ],
                        vec![
                            sym("let-mv"),
                            vec![vec![sym("out"), sym("val")], vec![sym("used"), sym("i64")]],
                            vec![sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                            vec![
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
        vec![
            sym("routine"),
            "rt_b_strbuf_push_backref",
            vec![
                vec![sym("sb"), sym("val")],
                vec![sym("distance"), sym("val")],
                vec![sym("length"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1d_strbuf_push_backref", sym("sb"), sym("distance"), sym("length"), 0]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_backref_short",
            vec![
                vec![sym("p"), sym("ptr")],
                vec![sym("dist"), sym("i64")],
                vec![sym("count"), sym("i64")],
                vec![sym("n"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("dst"), sym("ptr"), vec![sym("ptr+"), sym("p"), vec![sym("+"), sym("n"), 19]]],
                    vec![sym("src"), sym("ptr"), vec![sym("ptr+"), sym("dst"), vec![sym("-"), 0, sym("dist")]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym(">="), sym("dist"), 8], vec![sym(">="), sym("count"), 8]],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), sym("dst"), 0, vec![sym("load"), sym("i64"), sym("src"), 0]],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("dst"),
                            vec![sym("-"), sym("count"), 8],
                            vec![sym("load"), sym("i64"), sym("src"), vec![sym("-"), sym("count"), 8]]
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i32"), sym("dst"), 0, vec![sym("load"), sym("i32"), sym("src"), 0]],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("dst"),
                            vec![sym("-"), sym("count"), 4],
                            vec![sym("load"), sym("i32"), sym("src"), vec![sym("-"), sym("count"), 4]]
                        ]
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("count")]],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_backref_wide",
            vec![
                vec![sym("p"), sym("ptr")],
                vec![sym("dist"), sym("i64")],
                vec![sym("count"), sym("i64")],
                vec![sym("n"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("dst"), sym("ptr"), vec![sym("ptr+"), sym("p"), vec![sym("+"), sym("n"), 19]]],
                    vec![sym("src"), sym("ptr"), vec![sym("ptr+"), sym("dst"), vec![sym("-"), 0, sym("dist")]]]
                ],
                vec![sym("store"), sym("i64"), sym("dst"), 0, vec![sym("load"), sym("i64"), sym("src"), 0]],
                vec![sym("store"), sym("i64"), sym("dst"), 8, vec![sym("load"), sym("i64"), sym("src"), 8]],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("count"), 16],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), sym("dst"), 16, vec![sym("load"), sym("i64"), sym("src"), 16]],
                        vec![sym("store"), sym("i64"), sym("dst"), 24, vec![sym("load"), sym("i64"), sym("src"), 24]]
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("count")]],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_push_backref",
            vec![
                vec![sym("sb"), sym("val")],
                vec![sym("distance"), sym("val")],
                vec![sym("length"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("sb")]],
                    vec![sym("d"), sym("i64"), vec![sym("val->i64"), sym("distance")]],
                    vec![sym("k"), sym("i64"), vec![sym("val->i64"), sym("length")]],
                    vec![sym("dist"), sym("i64"), vec![sym("sar"), sym("d"), 3]],
                    vec![sym("count"), sym("i64"), vec![sym("sar"), sym("k"), 3]],
                    vec![sym("obj"), sym("i64"), vec![sym("-"), sym("w"), 5]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("u<="), vec![sym("-"), sym("count"), 4], 28],
                        vec![sym(">="), sym("dist"), 4],
                        vec![sym("=="), vec![sym("and"), sym("w"), 7], 5],
                        vec![sym("=="), vec![sym("and"), vec![sym("or"), sym("d"), sym("k")], 7], 0],
                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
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
                                vec![sym("=="), vec![sym("tc-load"), sym("arena-base")], 0],
                                vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![
                                    sym("or"),
                                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 0],
                                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 3]
                                ],
                                vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("old-start")]],
                                vec![sym("u<"), sym("obj"), vec![sym("tc-load"), sym("old-bump")]]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 3]],
                                    vec![sym("cap"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 11]],
                                    vec![sym("wide"), sym("i64"), vec![sym("if"), vec![sym("<="), sym("count"), 16], 16, 32]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("u<="), sym("dist"), sym("n")],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym(">="), sym("dist"), 16],
                                                vec![sym("u<="), vec![sym("+"), sym("n"), sym("wide")], sym("cap")]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![sym("call-void"), "rt_w1d_strbuf_backref_wide", sym("p"), sym("dist"), sym("count"), sym("n")],
                                                vec![sym("ret"), sym("sb")]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("<="), sym("count"), 16],
                                                vec![sym("or"), vec![sym(">="), sym("dist"), 8], vec![sym("<="), sym("count"), 8]],
                                                vec![sym("u<="), vec![sym("+"), sym("n"), sym("count")], sym("cap")]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![sym("call-void"), "rt_w1d_strbuf_backref_short", sym("p"), sym("dist"), sym("count"), sym("n")],
                                                vec![sym("ret"), sym("sb")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("tailcall"), "rt_w1d_strbuf_push_backref", sym("sb"), sym("distance"), sym("length"), 1]
            ]
        ]
    ]
}

/// Returns Wave 1 Data raw byte-buffer routines for little-endian integer packing/patching,
/// word-at-a-time byte scanning, whitespace/atom skipping, and binary file output.
pub fn xa_air_rt_w1d_bytes_routines() -> Val {
    xa_air_rt_w1d_concat(
        vec![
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
}

