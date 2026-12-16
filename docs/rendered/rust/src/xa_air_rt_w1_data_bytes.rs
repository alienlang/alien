// [Alien pure view (rust) | 36 fns, 0 structs | 0 effectful]

/// Statement setting dst to the f64 total of one row's two 8-lane f32 accumulators (lanes 0..7 and 8..15) in the
/// canonical order (x86-64 form), emitting `vzeroupper` before 128-bit SSE `vadd`/`fadd` to avoid AVX-SSE stalls.
pub fn xa_air_rt_w1d_f32_red_x64(lo: Val, hi: Val, dst: Val) -> Val {
    vec![
        sym("let*"),
        vec![
            vec![sym("sv"), vec![sym("vec"), sym("f32"), 8], vec![sym("vadd"), lo, hi]],
            vec![
                sym("wv"),
                vec![sym("vec"), sym("f64"), 4],
                vec![
                    sym("vadd"),
                    vec![
                        sym("vwiden"),
                        vec![sym("vec"), sym("f64"), 4],
                        vec![sym("vget"), vec![sym("vec"), sym("f32"), 4], sym("sv"), 0]
                    ],
                    vec![
                        sym("vwiden"),
                        vec![sym("vec"), sym("f64"), 4],
                        vec![sym("vget"), vec![sym("vec"), sym("f32"), 4], sym("sv"), 1]
                    ]
                ]
            ],
            vec![
                sym("lo2"),
                vec![sym("vec"), sym("f64"), 2],
                vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("wv"), 0]
            ],
            vec![
                sym("hi2"),
                vec![sym("vec"), sym("f64"), 2],
                vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("wv"), 1]
            ]
        ],
        vec![sym("vzeroupper")],
        vec![
            sym("let"),
            vec![vec![sym("hv"), vec![sym("vec"), sym("f64"), 2], vec![sym("vadd"), sym("lo2"), sym("hi2")]]],
            vec![
                sym("set!"),
                dst,
                vec![
                    sym("fadd"),
                    vec![sym("vget"), sym("f64"), sym("hv"), 0],
                    vec![sym("vget"), sym("f64"), sym("hv"), 1]
                ]
            ]
        ]
    ]
}

/// Numeric AIR routine/sub-form templates for w1_data_bytes (part 1).
// local
fn xa_air_rt_w1d_bntmpl_1() -> Val {
    vec![
        vec![
            0,
            vec![sym("__nm__"), sym("__sz__"), sym("__body__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                vec![vec![sym("s"), sym("val")], vec![sym("off"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("$x9"),
                    vec![sym("ws"), vec![sym("val->i64"), sym("s")], sym("wo"), vec![sym("val->i64"), sym("off")]],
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
                        sym("$x9"),
                        vec![
                            sym("o"),
                            vec![sym("sar"), sym("wo"), 3],
                            sym("slen"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("<"), sym("o"), 0],
                                vec![sym(">"), sym("o"), vec![sym("-"), sym("slen"), sym("__sz__")]]
                            ],
                            vec![sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        sym("__body__")
                    ]
                ]
            ]
        ],
        vec![
            1,
            vec![sym("__nm__"), sym("__sz__"), sym("__a__"), sym("__b__"), sym("__body__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                vec![vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("$x2"),
                            sym("w"),
                            vec![sym("val->i64"), sym("x")],
                            sym("v"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("w"), 7], 0],
                                vec![sym("sar"), sym("w"), 3],
                                vec![sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
                            ],
                            sym("p"),
                            vec![sym("call"), "rt_alloc", sym("__sz__")]
                        ],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                    ],
                    vec![sym("$x3"), sym("pp"), 0, sym("__a__"), 8, sym("__b__")],
                    vec![-70, sym("__body__")],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 2]]]
                ]
            ]
        ],
        vec![
            2,
            vec![sym("__nm__"), sym("__sz__"), sym("__fn__"), sym("__a__"), sym("__b__"), sym("__body__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                vec![vec![sym("x"), sym("val")]],
                sym("val"),
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                    vec![sym("$x16"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 0], sym("__fn__"), sym("x")],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("cur"),
                            vec![sym("hp-get")],
                            sym("lim"),
                            vec![sym("hl-get")],
                            sym("nxt"),
                            vec![sym("+"), sym("cur"), sym("__sz__")]
                        ],
                        vec![
                            sym("$x16"),
                            vec![sym("or"), vec![sym("u<"), sym("nxt"), sym("cur")], vec![sym("u>"), sym("nxt"), sym("lim")]],
                            sym("__fn__"),
                            sym("x")
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                            vec![sym("$x3"), sym("pp"), 0, sym("__a__"), 8, sym("__b__")],
                            vec![-70, sym("__body__")],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            3,
            vec![sym("__nm__"), sym("__w__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
                sym("val"),
                vec![sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), sym("__w__"), 0]
            ]
        ],
        vec![
            4,
            vec![sym("__nm__"), sym("__w__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                vec![vec![sym("sb"), sym("val")], vec![sym("x"), sym("val")]],
                sym("val"),
                vec![sym("tailcall"), "rt_w1d_strbuf_push_word_fbip", sym("sb"), sym("x"), sym("__w__")]
            ]
        ],
        vec![
            5,
            vec![sym("__nm__"), sym("__p1__"), sym("__body__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                vec![vec![sym("sb"), sym("val")], vec![sym("__p1__"), sym("val")]],
                sym("val"),
                sym("__body__")
            ]
        ],
        vec![
            6,
            vec![sym("__nm__"), sym("__a__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                vec![vec![sym("s"), sym("val")]],
                sym("val"),
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("s")], 7], 2],
                    vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                vec![sym("tailcall"), "rt_w1d_ascii_case", sym("s"), sym("__a__")]
            ]
        ],
        vec![
            7,
            vec![sym("__nm__"), sym("__mode__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                vec![
                    vec![sym("s"), sym("val")],
                    vec![sym("start"), sym("val")],
                    vec![sym("end"), sym("val")],
                    vec![sym("seed"), sym("val")]
                ],
                sym("val"),
                vec![
                    sym("tailcall"),
                    "rt_w1d_xxh_entry",
                    sym("s"),
                    sym("start"),
                    sym("end"),
                    sym("seed"),
                    sym("__mode__")
                ]
            ]
        ],
        vec![
            8,
            vec![sym("__nm__"), sym("__sub__"), sym("__sh__"), sym("__max__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                vec![vec![sym("src"), sym("val")], vec![sym("boff_v"), sym("val")], vec![sym("cnt_v"), sym("val")]],
                sym("val"),
                vec![
                    sym("tailcall"),
                    "rt_w1d_bytes_to_pvec",
                    sym("src"),
                    sym("boff_v"),
                    sym("cnt_v"),
                    sym("__sub__"),
                    sym("__sh__"),
                    sym("__max__")
                ]
            ]
        ],
        vec![
            9,
            vec![sym("__nm__"), sym("__mode__"), sym("__body__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")], vec![sym("end"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("$x9"),
                    vec![
                        sym("ws"),
                        vec![sym("val->i64"), sym("s")],
                        sym("a"),
                        vec![sym("val->i64"), sym("start")],
                        sym("b"),
                        vec![sym("val->i64"), sym("end")]
                    ],
                    vec![
                        sym("$x16"),
                        vec![
                            sym("or"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("and"),
                                    vec![sym("or"), vec![sym("xor"), sym("ws"), 2], vec![sym("or"), sym("a"), sym("b")]],
                                    7
                                ],
                                0
                            ],
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                        ],
                        "rt_w1d_bounded_scan",
                        sym("s"),
                        sym("start"),
                        sym("end"),
                        sym("__mode__"),
                        0
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("n"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6],
                            sym("lo"),
                            vec![sym("sar"), sym("a"), 3],
                            sym("hi"),
                            vec![sym("sar"), sym("b"), 3]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("u>"), sym("hi"), sym("n")], vec![sym("u>"), sym("lo"), sym("hi")]],
                            vec![
                                sym("progn"),
                                vec![sym("if"), vec![sym("<"), sym("hi"), 0], vec![sym("set!"), sym("hi"), 0]],
                                vec![sym("if"), vec![sym(">"), sym("hi"), sym("n")], vec![sym("set!"), sym("hi"), sym("n")]],
                                vec![sym("if"), vec![sym("<"), sym("lo"), 0], vec![sym("set!"), sym("lo"), 0]],
                                vec![sym("if"), vec![sym(">"), sym("lo"), sym("hi")], vec![sym("set!"), sym("lo"), sym("hi")]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("lo"), sym("hi")],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("hi"), 3]]]
                        ],
                        vec![-70, sym("__body__")]
                    ]
                ]
            ]
        ],
        vec![
            10,
            vec![sym("__nm__"), sym("__params__"), sym("__avx__"), sym("__a__"), sym("__b__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                sym("__params__"),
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
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                0
                            ],
                            sym("__avx__")
                        ]
                    ],
                    vec![sym("aarch64"), sym("__avx__")]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("bi"), 0, sym("nb8"), vec![sym("and"), sym("nb"), -8]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("bi"), sym("nb8")],
                        vec![
                            sym("$x9"),
                            vec![sym("mw"), vec![sym("$x6"), vec![sym("+"), vec![sym("ptr->i64"), sym("mp")], sym("bi")], 0]],
                            vec![
                                sym("$x13"),
                                sym("mw"),
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("ptr->i64"), sym("dp")], sym("bi")]],
                                    0,
                                    0
                                ],
                                vec![
                                    sym("$x9"),
                                    vec![sym("base"), vec![sym("+"), sym("lo"), vec![sym("shl"), sym("bi"), 3]], sym("ow"), 0],
                                    vec![
                                        sym("while"),
                                        vec![sym("!="), sym("mw"), 0],
                                        vec![
                                            sym("$x8"),
                                            vec![sym("tz"), vec![sym("ctz"), sym("mw")], sym("idx"), vec![sym("+"), sym("base"), sym("tz")]],
                                            vec![sym("if"), vec![sym("u>="), sym("idx"), sym("vn")], vec![sym("tailcall"), "rt_prim_oob"]],
                                            sym("__a__"),
                                            vec![sym("set!"), sym("mw"), vec![sym("and"), sym("mw"), vec![sym("-"), sym("mw"), 1]]]
                                        ]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("ptr->i64"), sym("dp")], sym("bi")]],
                                        0,
                                        sym("ow")
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("$x23"), sym("bi"), 8]
                    ],
                    vec![38, sym("__b__")]
                ]
            ]
        ]
    ]
}

/// Numeric AIR routine/sub-form templates for w1_data_bytes (part 2).
// local
fn xa_air_rt_w1d_bntmpl_2() -> Val {
    vec![
        vec![
            11,
            vec![sym("__nm__"), sym("__c0__"), sym("__c1__"), sym("__c2__"), sym("__a__"), sym("__sc__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                vec![
                    vec![sym("vp"), sym("ptr")],
                    vec![sym("mp"), sym("ptr")],
                    vec![sym("dp"), sym("ptr")],
                    vec![sym("lo"), sym("i64")],
                    vec![sym("vn"), sym("i64")],
                    vec![sym("nb"), sym("i64")],
                    vec![sym("th"), sym("f64")]
                ],
                sym("->"),
                None,
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("impl"),
                    vec![
                        sym("x86-64"),
                        vec![
                            37,
                            vec![
                                vec![
                                    sym("vth"),
                                    vec![sym("vec"), sym("f64"), 4],
                                    vec![sym("vbcast"), vec![sym("vec"), sym("f64"), 4], sym("th")]
                                ]
                            ],
                            vec![
                                vec![sym("m0"), sym("i64"), vec![sym("vmask"), sym("__c0__")]],
                                vec![sym("m1"), sym("i64"), vec![sym("vmask"), sym("__c1__")]]
                            ],
                            vec![
                                sym("set!"),
                                sym("ob"),
                                vec![
                                    sym("$x20"),
                                    sym("ob"),
                                    vec![
                                        sym("select"),
                                        vec![sym("__sc__"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0], sym("th")],
                                        1,
                                        0
                                    ],
                                    sym("tz")
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("aarch64"),
                        vec![
                            36,
                            vec![
                                vec![
                                    sym("vth"),
                                    vec![sym("vec"), sym("f64"), 2],
                                    vec![sym("vbcast"), vec![sym("vec"), sym("f64"), 2], sym("th")]
                                ]
                            ],
                            vec![
                                vec![sym("m0"), sym("i64"), vec![sym("vmask"), sym("__c0__")]],
                                vec![sym("m1"), sym("i64"), vec![sym("vmask"), sym("__c1__")]],
                                vec![sym("m2"), sym("i64"), vec![sym("vmask"), sym("__c2__")]],
                                vec![sym("m3"), sym("i64"), vec![sym("vmask"), sym("__a__")]]
                            ],
                            vec![
                                sym("set!"),
                                sym("ob"),
                                vec![
                                    sym("$x20"),
                                    sym("ob"),
                                    vec![
                                        sym("select"),
                                        vec![sym("__sc__"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0], sym("th")],
                                        1,
                                        0
                                    ],
                                    sym("tz")
                                ]
                            ]
                        ]
                    ],
                    vec![sym("portable"), vec![sym("ret")]]
                ]
            ]
        ],
        vec![
            12,
            vec![sym("__nm__"), sym("__params__"), sym("__a__"), sym("__b__"), sym("__st__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                sym("__params__"),
                sym("->"),
                vec![sym("val")],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![
                            sym("call"),
                            "rt_w1d_f32_dots_chk",
                            sym("q"),
                            sym("fl"),
                            sym("dim_v"),
                            sym("rs_v"),
                            sym("cnt_v"),
                            sym("out")
                        ],
                        0
                    ],
                    vec![sym("ret"), vec![None]]
                ],
                vec![sym("$x13"), sym("__a__"), vec![sym("ret"), vec![None]]],
                vec![
                    sym("$x8"),
                    vec![
                        sym("n"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("out")]], 3],
                        sym("cnt"),
                        vec![sym("sar"), vec![sym("val->i64"), sym("cnt_v")], 3],
                        sym("totb"),
                        vec![sym("+"), 16, vec![sym("shl"), sym("n"), 3]],
                        sym("p"),
                        vec![sym("call"), "rt_alloc", sym("totb")]
                    ],
                    vec![
                        sym("$x3"),
                        vec![sym("i64->ptr"), sym("p")],
                        0,
                        vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56],
                        8,
                        sym("n")
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("cnt"), sym("n")],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("p"), 16], vec![sym("shl"), sym("cnt"), 3]]],
                            vec![
                                sym("i64->ptr"),
                                vec![
                                    sym("+"),
                                    vec![sym("+"), vec![sym("val->i64"), sym("out")], 11],
                                    vec![sym("shl"), sym("cnt"), 3]
                                ]
                            ],
                            vec![sym("shl"), vec![sym("-"), sym("n"), sym("cnt")], 3]
                        ]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_w1d_f32_dots",
                        vec![sym("+"), vec![sym("val->i64"), sym("q")], 11],
                        vec![sym("+"), vec![sym("val->i64"), sym("fl")], 11],
                        vec![sym("sar"), vec![sym("val->i64"), sym("dim_v")], 3],
                        vec![sym("sar"), vec![sym("val->i64"), sym("rs_v")], 3],
                        sym("__b__"),
                        sym("__st__"),
                        sym("cnt"),
                        vec![sym("+"), sym("p"), 16]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                ]
            ]
        ],
        vec![
            13,
            vec![sym("__nm__"), sym("__params__"), sym("__a__"), sym("__b__"), sym("__st__"), sym("__fn__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                sym("__params__"),
                sym("->"),
                vec![sym("val")],
                vec![
                    sym("let"),
                    vec![vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("out")]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("call"), "rt_w1d_f64v_inplace", sym("out")], 0],
                        sym("__fn__")
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![
                                sym("call"),
                                "rt_w1d_f32_dots_chk",
                                sym("q"),
                                sym("fl"),
                                sym("dim_v"),
                                sym("rs_v"),
                                sym("cnt_v"),
                                sym("out")
                            ],
                            0
                        ],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![sym("$x13"), sym("__a__"), vec![sym("ret"), vec![None]]],
                    vec![
                        sym("call-void"),
                        "rt_w1d_f32_dots",
                        vec![sym("+"), vec![sym("val->i64"), sym("q")], 11],
                        vec![sym("+"), vec![sym("val->i64"), sym("fl")], 11],
                        vec![sym("sar"), vec![sym("val->i64"), sym("dim_v")], 3],
                        vec![sym("sar"), vec![sym("val->i64"), sym("rs_v")], 3],
                        sym("__b__"),
                        sym("__st__"),
                        vec![sym("sar"), vec![sym("val->i64"), sym("cnt_v")], 3],
                        vec![sym("+"), sym("wo"), 11]
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ],
        vec![
            14,
            vec![sym("__nm__"), sym("__a__"), sym("__b__"), sym("__c0__"), sym("__body__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("$x9"),
                    vec![sym("ws"), vec![sym("val->i64"), sym("s")], sym("wstart"), vec![sym("val->i64"), sym("start")]],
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
                        sym("$x9"),
                        vec![
                            sym("pos"),
                            vec![sym("sar"), sym("wstart"), 3],
                            sym("slen"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("pos"), 0], vec![sym("set!"), sym("pos"), 0]],
                        vec![
                            sym("$x11"),
                            vec![sym(">="), sym("pos"), sym("slen")],
                            sym("__a__"),
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                        ],
                        vec![
                            sym("let"),
                            sym("__b__"),
                            vec![25, sym("__c0__"), vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]],
                            vec![-70, sym("__body__")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            17,
            vec![sym("__nm__"), sym("__body__")],
            vec![
                sym("routine"),
                sym("__nm__"),
                vec![vec![sym("sb"), sym("val")]],
                sym("val"),
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("sb")]]],
                    vec![sym("$x16"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 5], "rt_w1d_strbuf_err", sym("sb")],
                    vec![-70, sym("__body__")]
                ]
            ]
        ],
        vec![
            20,
            vec![sym("__n__")],
            vec![
                sym("if"),
                vec![sym(">="), sym("__n__"), 16],
                vec![
                    sym("progn"),
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i8"), 16],
                        sym("dst"),
                        0,
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("src"), 0]
                    ],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i8"), 16],
                        sym("dst"),
                        vec![sym("-"), sym("__n__"), 16],
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("src"), vec![sym("-"), sym("__n__"), 16]]
                    ]
                ],
                vec![21, sym("__n__")]
            ]
        ],
        vec![
            21,
            vec![sym("__n__")],
            vec![
                sym("if"),
                vec![sym(">="), sym("__n__"), 8],
                vec![
                    sym("progn"),
                    vec![
                        sym("$x3"),
                        sym("dst"),
                        0,
                        vec![sym("load"), sym("i64"), sym("src"), 0],
                        vec![sym("-"), sym("__n__"), 8],
                        vec![sym("load"), sym("i64"), sym("src"), vec![sym("-"), sym("__n__"), 8]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("__n__"), 4],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i32"), sym("dst"), 0, vec![sym("load"), sym("i32"), sym("src"), 0]],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("dst"),
                            vec![sym("-"), sym("__n__"), 4],
                            vec![sym("load"), sym("i32"), sym("src"), vec![sym("-"), sym("__n__"), 4]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("__n__"), 2],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i16"), sym("dst"), 0, vec![sym("load"), sym("i16"), sym("src"), 0]],
                            vec![
                                sym("store"),
                                sym("i8"),
                                sym("dst"),
                                vec![sym("-"), sym("__n__"), 1],
                                vec![sym("load"), sym("i8"), sym("src"), vec![sym("-"), sym("__n__"), 1]]
                            ]
                        ],
                        vec![sym("store"), sym("i8"), sym("dst"), 0, vec![sym("load"), sym("i8"), sym("src"), 0]]
                    ]
                ]
            ]
        ],
        vec![
            22,
            vec![sym("__lo__"), sym("__src__")],
            vec![
                sym("let"),
                vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("wb")]]],
                vec![
                    sym("$x16"),
                    vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                    "rt_w1d_strbuf_copy_span",
                    sym("sb"),
                    sym("s"),
                    sym("__lo__"),
                    sym("count"),
                    1
                ],
                vec![sym("$x13"), sym("count"), vec![sym("ret"), sym("sb")]],
                vec![
                    sym("$x9"),
                    vec![
                        sym("obj"),
                        vec![sym("-"), sym("wb"), 5],
                        sym("ns"),
                        vec![sym("tc-load"), sym("nursery-start")]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u<"), sym("obj"), vec![sym("tc-load"), sym("arena-base")]],
                            vec![
                                sym("u>="),
                                vec![sym("-"), sym("obj"), sym("ns")],
                                vec![sym("-"), vec![sym("tc-load"), sym("nursery-end")], sym("ns")]
                            ]
                        ],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("not"),
                                vec![27, vec![sym("tc-load"), sym("arena-base")], vec![sym("tc-load"), sym("sandbox")]]
                            ],
                            "rt_w1d_strbuf_copy_span",
                            sym("sb"),
                            sym("s"),
                            sym("__lo__"),
                            sym("count"),
                            1
                        ]
                    ]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("n"),
                        vec![sym("load"), sym("i64"), sym("p"), 3],
                        sym("cap"),
                        vec![sym("load"), sym("i64"), sym("p"), 11]
                    ],
                    vec![
                        sym("$x16"),
                        vec![sym("u>"), vec![sym("+"), sym("n"), sym("count")], sym("cap")],
                        "rt_w1d_strbuf_copy_span",
                        sym("sb"),
                        sym("s"),
                        sym("__lo__"),
                        sym("count"),
                        1
                    ],
                    vec![
                        sym("$x16"),
                        vec![sym(">"), sym("count"), 32],
                        "rt_w1d_strbuf_copy_long",
                        sym("sb"),
                        sym("__src__"),
                        vec![sym("+"), sym("wb"), vec![sym("+"), sym("n"), 19]],
                        sym("count"),
                        vec![sym("+"), sym("n"), sym("count")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("src"), sym("ptr"), vec![sym("i64->ptr"), sym("__src__")]],
                            vec![sym("dst"), sym("ptr"), vec![sym("ptr+"), sym("p"), vec![sym("+"), sym("n"), 19]]]
                        ],
                        vec![20, sym("count")],
                        vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("count")]],
                        vec![sym("ret"), sym("sb")]
                    ]
                ]
            ]
        ]
    ]
}

/// Numeric AIR routine/sub-form templates for w1_data_bytes (part 3).
// local
fn xa_air_rt_w1d_bntmpl_3() -> Val {
    vec![
        vec![
            24,
            vec![sym("__op__")],
            vec![
                sym("while"),
                vec![sym("<"), sym("pos"), sym("lim4")],
                vec![
                    -65,
                    sym("c0"),
                    sym("pos"),
                    sym("__op__"),
                    sym("c1"),
                    vec![sym("+"), sym("pos"), 1],
                    sym("__op__"),
                    sym("c2"),
                    vec![sym("+"), sym("pos"), 2],
                    sym("__op__"),
                    sym("c3"),
                    vec![sym("+"), sym("pos"), 3],
                    sym("__op__")
                ],
                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 4]]
            ]
        ],
        vec![
            25,
            vec![sym("__cond__"), sym("__ret__")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("$x8"),
                    vec![
                        sym("tc"),
                        vec![sym("tc-load"), sym("base")],
                        sym("f"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 328]], 0],
                        sym("start_pos"),
                        sym("pos"),
                        sym("lim"),
                        sym("slen")
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("<="), sym("f"), 0],
                        vec![sym("call-void"), "rt_w1d_sb_charge", 1],
                        sym("__ret__")
                    ],
                    vec![
                        sym("$x15"),
                        vec![
                            sym("and"),
                            vec![sym("<="), sym("f"), 1048576],
                            vec![sym("<"), vec![sym("+"), sym("start_pos"), vec![sym("shl"), sym("f"), 6]], sym("slen")]
                        ],
                        sym("lim"),
                        vec![sym("+"), sym("start_pos"), vec![sym("shl"), sym("f"), 6]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("pos"), sym("lim")],
                        sym("__cond__"),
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
                    sym("__ret__")
                ]
            ]
        ],
        vec![
            27,
            vec![sym("__a__"), sym("__b__")],
            vec![
                sym("and"),
                vec![sym("=="), sym("__a__"), 0],
                vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                vec![sym("or"), vec![sym("=="), sym("__b__"), 0], vec![sym("=="), sym("__b__"), 3]],
                vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("old-start")]],
                vec![sym("u<"), sym("obj"), vec![sym("tc-load"), sym("old-bump")]]
            ]
        ],
        vec![
            31,
            vec![sym("__v__")],
            vec![
                sym("vor"),
                vec![sym("vgt"), sym("v32"), sym("__v__")],
                vec![
                    sym("vor"),
                    vec![sym("veq"), sym("__v__"), sym("qv")],
                    vec![sym("veq"), sym("__v__"), sym("sv")]
                ]
            ]
        ],
        vec![
            32,
            vec![sym("__a__"), sym("__b__")],
            vec![
                sym("$x12"),
                sym("__a__"),
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("lut"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lut_delim"]]]
                        ],
                        vec![sym("__b__"), sym("i64"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("__a__")]]]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("$x5"), sym("lut"), vec![sym("$x5"), sym("sp"), sym("__b__")]],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("__b__"), 3]]]
                    ],
                    vec![sym("set!"), sym("__a__"), vec![sym("and"), sym("__a__"), vec![sym("-"), sym("__a__"), 1]]],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("__a__"), 0],
                        vec![
                            sym("$x9"),
                            vec![sym("idx"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("__a__")]]],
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
                            vec![sym("set!"), sym("__a__"), vec![sym("and"), sym("__a__"), vec![sym("-"), sym("__a__"), 1]]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            36,
            vec![sym("__a__"), sym("__b__"), sym("__body__")],
            vec![
                sym("let*"),
                vec![
                    vec![-70, sym("__a__")],
                    vec![
                        sym("$x2"),
                        sym("safe_b"),
                        vec![sym("shr"), vec![sym("-"), sym("vn"), sym("lo")], 3],
                        sym("lim_b"),
                        vec![sym("select"), vec![sym("<"), sym("nb"), sym("safe_b")], sym("nb"), sym("safe_b")],
                        sym("bi"),
                        0
                    ],
                    vec![sym("cur"), sym("ptr"), vec![sym("ptr+"), sym("vp"), vec![sym("shl"), sym("lo"), 3]]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("bi"), sym("lim_b")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("mb"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i8"), sym("mp"), sym("bi"), 1, 0]]
                            ],
                            vec![
                                sym("x0"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cur"), 0]
                            ],
                            vec![
                                sym("x1"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cur"), 16]
                            ],
                            vec![
                                sym("x2"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cur"), 32]
                            ],
                            vec![
                                sym("x3"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 2], sym("cur"), 48]
                            ],
                            vec![-70, sym("__b__")]
                        ],
                        vec![
                            sym("storex"),
                            sym("i8"),
                            sym("dp"),
                            sym("bi"),
                            1,
                            0,
                            vec![
                                sym("trunc"),
                                sym("i8"),
                                vec![
                                    sym("and"),
                                    sym("mb"),
                                    vec![
                                        sym("or"),
                                        vec![sym("$x20"), sym("m0"), sym("m1"), 2],
                                        vec![sym("$x20"), vec![sym("shl"), sym("m2"), 4], sym("m3"), 6]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 64]],
                        vec![sym("set!"), sym("bi"), vec![sym("+"), sym("bi"), 1]]
                    ]
                ],
                vec![38, sym("__body__")]
            ]
        ],
        vec![
            37,
            vec![sym("__a__"), sym("__b__"), sym("__body__")],
            vec![
                sym("let*"),
                vec![
                    vec![-70, sym("__a__")],
                    vec![
                        sym("$x2"),
                        sym("safe_b"),
                        vec![sym("shr"), vec![sym("-"), sym("vn"), sym("lo")], 3],
                        sym("lim_b"),
                        vec![sym("select"), vec![sym("<"), sym("nb"), sym("safe_b")], sym("nb"), sym("safe_b")],
                        sym("bi"),
                        0
                    ],
                    vec![sym("cur"), sym("ptr"), vec![sym("ptr+"), sym("vp"), vec![sym("shl"), sym("lo"), 3]]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("bi"), sym("lim_b")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("mb"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i8"), sym("mp"), sym("bi"), 1, 0]]
                            ],
                            vec![
                                sym("x0"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cur"), 0]
                            ],
                            vec![
                                sym("x1"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vload"), vec![sym("vec"), sym("f64"), 4], sym("cur"), 32]
                            ],
                            vec![-70, sym("__b__")]
                        ],
                        vec![
                            sym("storex"),
                            sym("i8"),
                            sym("dp"),
                            sym("bi"),
                            1,
                            0,
                            vec![
                                sym("trunc"),
                                sym("i8"),
                                vec![sym("and"), sym("mb"), vec![sym("or"), sym("m0"), vec![sym("shl"), sym("m1"), 4]]]
                            ]
                        ],
                        vec![sym("set!"), sym("cur"), vec![sym("ptr+"), sym("cur"), 64]],
                        vec![sym("set!"), sym("bi"), vec![sym("+"), sym("bi"), 1]]
                    ]
                ],
                vec![sym("vzeroupper")],
                vec![38, sym("__body__")]
            ]
        ],
        vec![
            38,
            vec![sym("__body__")],
            vec![
                sym("while"),
                vec![sym("<"), sym("bi"), sym("nb")],
                vec![
                    sym("$x9"),
                    vec![
                        sym("mb"),
                        vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i8"), sym("mp"), sym("bi"), 1, 0]],
                        sym("base"),
                        vec![sym("+"), sym("lo"), vec![sym("shl"), sym("bi"), 3]],
                        sym("ob"),
                        0
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("mb"), 0],
                        vec![
                            sym("$x8"),
                            vec![sym("tz"), vec![sym("ctz"), sym("mb")], sym("idx"), vec![sym("+"), sym("base"), sym("tz")]],
                            vec![sym("if"), vec![sym("u>="), sym("idx"), sym("vn")], vec![sym("tailcall"), "rt_prim_oob"]],
                            sym("__body__"),
                            vec![sym("set!"), sym("mb"), vec![sym("and"), sym("mb"), vec![sym("-"), sym("mb"), 1]]]
                        ]
                    ],
                    vec![sym("storex"), sym("i8"), sym("dp"), sym("bi"), 1, 0, vec![sym("trunc"), sym("i8"), sym("ob")]]
                ],
                vec![sym("set!"), sym("bi"), vec![sym("+"), sym("bi"), 1]]
            ]
        ],
        vec![
            39,
            vec![sym("__v__")],
            vec![
                sym("and"),
                vec![
                    sym("vmask"),
                    vec![
                        sym("vor"),
                        vec![sym("vgt"), sym("__v__"), sym("vmn")],
                        vec![sym("veq"), sym("__v__"), sym("vmn")]
                    ]
                ],
                vec![
                    sym("vmask"),
                    vec![
                        sym("vor"),
                        vec![sym("vgt"), sym("vmx"), sym("__v__")],
                        vec![sym("veq"), sym("__v__"), sym("vmx")]
                    ]
                ]
            ]
        ],
        vec![
            49,
            vec![sym("__v__"), sym("__n__")],
            vec![
                vec![
                    sym("$x23"),
                    sym("__v__"),
                    vec![sym("*"), vec![sym("load"), sym("i64"), sym("q"), sym("__n__")], sym("p2")]
                ],
                vec![
                    sym("$x9"),
                    vec![true, vec![sym("shr"), sym("__v__"), 33]],
                    vec![
                        sym("set!"),
                        sym("__v__"),
                        vec![sym("*"), vec![sym("$x28"), sym("__v__"), 31, true], sym("p1")]
                    ]
                ]
            ]
        ],
        vec![
            50,
            vec![sym("__v__")],
            vec![
                vec![
                    sym("$x10"),
                    sym("__v__"),
                    vec![sym("*"), sym("__v__"), sym("p2")],
                    sym("h"),
                    vec![
                        sym("$x22"),
                        vec![
                            sym("xor"),
                            sym("h"),
                            vec![sym("*"), vec![sym("$x28"), sym("__v__"), 31, vec![sym("shr"), sym("__v__"), 33]], sym("p1")]
                        ],
                        sym("p1"),
                        -8796714831421723037
                    ]
                ]
            ]
        ],
        vec![
            51,
            vec![sym("__v__"), sym("__n__")],
            vec![
                vec![
                    sym("set!"),
                    sym("__v__"),
                    vec![
                        sym("*"),
                        vec![
                            sym("rotr32"),
                            vec![sym("+"), sym("__v__"), vec![sym("*"), vec![sym("$x29"), sym("q"), sym("__n__")], -2048144777]],
                            19
                        ],
                        -1640531535
                    ]
                ]
            ]
        ],
        vec![
            52,
            vec![sym("__s__"), sym("__a__"), sym("__b__"), sym("__w__"), sym("__l__"), sym("__r__")],
            vec![
                vec![sym("__s__"), vec![sym("vec"), sym("f32"), 8], vec![sym("vadd"), sym("__a__"), sym("__b__")]],
                vec![
                    sym("__w__"),
                    vec![sym("vec"), sym("f64"), 4],
                    vec![
                        sym("vadd"),
                        vec![
                            sym("vwiden"),
                            vec![sym("vec"), sym("f64"), 4],
                            vec![sym("vget"), vec![sym("vec"), sym("f32"), 4], sym("__s__"), 0]
                        ],
                        vec![
                            sym("vwiden"),
                            vec![sym("vec"), sym("f64"), 4],
                            vec![sym("vget"), vec![sym("vec"), sym("f32"), 4], sym("__s__"), 1]
                        ]
                    ]
                ],
                vec![
                    sym("__l__"),
                    vec![sym("vec"), sym("f64"), 2],
                    vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("__w__"), 0]
                ],
                vec![
                    sym("__r__"),
                    vec![sym("vec"), sym("f64"), 2],
                    vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("__w__"), 1]
                ]
            ]
        ],
        vec![
            53,
            vec![sym("__a__"), sym("__b__"), sym("__p__")],
            vec![
                vec![
                    sym("$x10"),
                    sym("__a__"),
                    vec![
                        sym("vfma"),
                        vec![sym("vload"), vec![sym("vec"), sym("f32"), 8], sym("__p__"), 0],
                        sym("q0"),
                        sym("__a__")
                    ],
                    sym("__b__"),
                    vec![
                        sym("vfma"),
                        vec![sym("vload"), vec![sym("vec"), sym("f32"), 8], sym("__p__"), 32],
                        sym("q1"),
                        sym("__b__")
                    ]
                ]
            ]
        ],
        vec![
            55,
            vec![sym("__a__"), sym("__b__"), sym("__d__")],
            vec![
                sym("let*"),
                vec![-52, sym("sv"), sym("__a__"), sym("__b__"), sym("wv"), sym("lo2"), sym("hi2")],
                vec![sym("vzeroupper")],
                vec![
                    sym("let"),
                    vec![vec![sym("hv"), vec![sym("vec"), sym("f64"), 2], vec![sym("vadd"), sym("lo2"), sym("hi2")]]],
                    vec![
                        sym("set!"),
                        sym("__d__"),
                        vec![
                            sym("fadd"),
                            vec![sym("vget"), sym("f64"), sym("hv"), 0],
                            vec![sym("vget"), sym("f64"), sym("hv"), 1]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Numeric AIR routine/sub-form templates for w1_data_bytes (part 4).
// local
fn xa_air_rt_w1d_bntmpl_4() -> Val {
    vec![
        vec![
            56,
            vec![
                sym("__w__"),
                sym("__a1__"),
                sym("__a2__"),
                sym("__b1__"),
                sym("__b2__"),
                sym("__hit__"),
                sym("__tail__"),
                sym("__ret__"),
                sym("__slow__"),
                sym("__r1__")
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("z"),
                        vec![sym("and"), sym("first"), 0],
                        sym("ca"),
                        sym("__a1__"),
                        sym("cb"),
                        sym("__a2__")
                    ],
                    vec![
                        sym("va"),
                        vec![sym("vec"), sym("i8"), sym("__w__")],
                        vec![sym("vbcast"), vec![sym("vec"), sym("i8"), sym("__w__")], sym("ca")]
                    ],
                    vec![
                        sym("vb"),
                        vec![sym("vec"), sym("i8"), sym("__w__")],
                        vec![sym("vbcast"), vec![sym("vec"), sym("i8"), sym("__w__")], sym("cb")]
                    ],
                    vec![sym("$x2"), sym("i"), 0, sym("hit"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<="), vec![sym("+"), sym("i"), sym("__w__")], sym("slen")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("v"),
                                vec![sym("vec"), sym("i8"), sym("__w__")],
                                vec![sym("vload"), vec![sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("i")]
                            ],
                            vec![sym("m"), vec![sym("vec"), sym("i8"), sym("__w__")], sym("__b1__")]
                        ],
                        sym("__hit__")
                    ],
                    vec![sym("$x23"), sym("i"), sym("__w__")]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("=="), sym("hit"), 0], vec![sym("<"), sym("i"), sym("slen")]],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("last"), sym("i64"), vec![sym("-"), sym("slen"), sym("__w__")]],
                            vec![
                                sym("v"),
                                vec![sym("vec"), sym("i8"), sym("__w__")],
                                vec![sym("vload"), vec![sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("last")]
                            ],
                            vec![sym("m"), vec![sym("vec"), sym("i8"), sym("__w__")], sym("__b1__")]
                        ],
                        sym("__tail__")
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("hit"), 0], sym("__ret__")],
                vec![
                    sym("$x8"),
                    vec![
                        sym("totb"),
                        vec![sym("and"), vec![sym("+"), sym("slen"), 24], -8],
                        sym("cur"),
                        vec![sym("hp-get")],
                        sym("nxt"),
                        vec![sym("+"), sym("cur"), sym("totb")]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>="), sym("slen"), 262144],
                            vec![sym("u<"), sym("nxt"), sym("cur")],
                            vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                        ],
                        sym("__slow__")
                    ],
                    vec![sym("hp-set"), sym("nxt")],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]],
                            vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]]],
                            vec![sym("c"), sym("i64"), 0]
                        ],
                        vec![
                            sym("$x3"),
                            sym("pp"),
                            0,
                            vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16],
                            8,
                            sym("slen")
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), sym("totb")]],
                            -8,
                            0
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<="), vec![sym("+"), sym("c"), sym("__w__")], sym("i")],
                            vec![
                                sym("vstore"),
                                vec![sym("vec"), sym("i8"), sym("__w__")],
                                sym("op"),
                                sym("c"),
                                vec![sym("vload"), vec![sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("c")]
                            ],
                            vec![sym("$x23"), sym("c"), sym("__w__")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("c"), sym("i")],
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("k"),
                                    vec![sym("if"), vec![sym(">="), sym("i"), sym("__w__")], vec![sym("-"), sym("i"), sym("__w__")], 0]
                                ],
                                vec![
                                    sym("vstore"),
                                    vec![sym("vec"), sym("i8"), sym("__w__")],
                                    sym("op"),
                                    sym("k"),
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("k")]
                                ]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("cnot32"), sym("i64"), vec![sym("or"), 223, sym("z")]],
                                vec![
                                    sym("vnot32"),
                                    vec![sym("vec"), sym("i8"), sym("__w__")],
                                    vec![sym("vbcast"), vec![sym("vec"), sym("i8"), sym("__w__")], sym("cnot32")]
                                ],
                                vec![sym("j"), sym("i64"), sym("i")]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<="), vec![sym("+"), sym("j"), sym("__w__")], sym("slen")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("v"),
                                            vec![sym("vec"), sym("i8"), sym("__w__")],
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("j")]
                                        ],
                                        vec![sym("m"), vec![sym("vec"), sym("i8"), sym("__w__")], sym("__b1__")]
                                    ],
                                    vec![sym("vstore"), vec![sym("vec"), sym("i8"), sym("__w__")], sym("op"), sym("j"), sym("__b2__")]
                                ],
                                vec![sym("$x23"), sym("j"), sym("__w__")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("j"), sym("slen")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("k"), sym("i64"), vec![sym("-"), sym("slen"), sym("__w__")]],
                                        vec![
                                            sym("v"),
                                            vec![sym("vec"), sym("i8"), sym("__w__")],
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("k")]
                                        ],
                                        vec![sym("m"), vec![sym("vec"), sym("i8"), sym("__w__")], sym("__b1__")]
                                    ],
                                    vec![sym("vstore"), vec![sym("vec"), sym("i8"), sym("__w__")], sym("op"), sym("k"), sym("__b2__")]
                                ]
                            ]
                        ],
                        sym("__r1__")
                    ]
                ]
            ]
        ],
        vec![
            58,
            vec![sym("__v__"), sym("__a__"), sym("__b__")],
            vec![
                sym("if"),
                vec![sym("=="), sym("tg"), 2],
                sym("__a__"),
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("tg"), 5],
                        vec![
                            sym("=="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("__v__")], -5], 248],
                            248
                        ]
                    ],
                    sym("__b__"),
                    vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                ]
            ]
        ],
        vec![
            62,
            vec![sym("__v__"), sym("__n__")],
            vec![
                vec![
                    sym("set!"),
                    sym("__v__"),
                    vec![
                        sym("vfma"),
                        vec![sym("vload"), vec![sym("vec"), sym("f32"), 4], sym("pa"), sym("__n__")],
                        vec![sym("vload"), vec![sym("vec"), sym("f32"), 4], sym("pq"), sym("__n__")],
                        sym("__v__")
                    ]
                ]
            ]
        ],
        vec![
            65,
            vec![sym("__v__"), sym("__a__"), sym("__op__")],
            vec![
                vec![
                    sym("$x9"),
                    vec![sym("__v__"), vec![sym("$x5"), sym("sp"), sym("__a__")]],
                    vec![
                        sym("$x14"),
                        vec![sym("__op__"), vec![sym("$x5"), sym("lut"), sym("__v__")], 0],
                        vec![sym("fix-word"), vec![sym("shl"), sym("__a__"), 3]]
                    ]
                ]
            ]
        ],
        vec![
            67,
            vec![sym("__v__"), sym("__a__")],
            vec![
                vec![
                    sym("set!"),
                    sym("__v__"),
                    vec![
                        sym("fadd"),
                        sym("__v__"),
                        vec![sym("fmul"), sym("qv"), vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("__a__"), 0]]]
                    ]
                ]
            ]
        ],
        vec![
            68,
            vec![sym("__v__"), sym("__ret__")],
            vec![
                vec![sym("if"), vec![sym("u>"), sym("__v__"), 32], sym("__ret__")],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("__v__"), 32],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("__v__"), 10],
                            vec![sym("and"), vec![sym("!="), sym("__v__"), 9], vec![sym("!="), sym("__v__"), 13]]
                        ],
                        sym("__ret__")
                    ]
                ]
            ]
        ],
        vec![
            69,
            vec![sym("__v__"), sym("__a__")],
            vec![
                vec![
                    sym("$x14"),
                    vec![sym("u>"), sym("__v__"), 32],
                    vec![sym("fix-word"), vec![sym("shl"), sym("__a__"), 3]]
                ],
                vec![
                    sym("$x14"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("__v__"), 10],
                        vec![sym("and"), vec![sym("!="), sym("__v__"), 9], vec![sym("!="), sym("__v__"), 13]]
                    ],
                    vec![sym("fix-word"), vec![sym("shl"), sym("__a__"), 3]]
                ]
            ]
        ],
        vec![70, vec![sym("__a__")], sym("__a__")],
        vec![
            72,
            vec![sym("__v__"), sym("__a__")],
            vec![
                vec![
                    sym("__v__"),
                    sym("i64"),
                    vec![
                        sym("sext"),
                        sym("i64"),
                        vec![sym("loadx"), sym("i32"), vec![sym("i64->ptr"), sym("idp")], sym("__a__"), 4, 0]
                    ]
                ]
            ]
        ],
        vec![
            73,
            vec![sym("__v__"), sym("__a__")],
            vec![
                vec![
                    sym("__v__"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("fp"), vec![sym("*"), sym("__a__"), sym("rb4")]]]
                ]
            ]
        ],
        vec![
            74,
            vec![sym("__v__"), sym("__a__")],
            vec![
                vec![
                    sym("set!"),
                    sym("__v__"),
                    vec![
                        sym("fadd"),
                        vec![sym("vget"), sym("f64"), sym("__a__"), 0],
                        vec![sym("vget"), sym("f64"), sym("__a__"), 1]
                    ]
                ]
            ]
        ],
        vec![
            76,
            vec![sym("__a__"), sym("__p__")],
            vec![
                vec![
                    sym("set!"),
                    sym("__a__"),
                    vec![
                        sym("vfma"),
                        vec![sym("vload"), vec![sym("vec"), sym("f32"), 8], sym("__p__"), 0],
                        sym("q0"),
                        sym("__a__")
                    ]
                ]
            ]
        ],
        vec![
            79,
            vec![sym("__v__"), sym("__a__"), sym("__b__")],
            vec![
                sym("or"),
                vec![sym("shl"), sym("__v__"), sym("__a__")],
                vec![sym("shr"), sym("__v__"), sym("__b__")]
            ]
        ],
        vec![
            83,
            vec![sym("__a__"), sym("__b__")],
            vec![
                sym("fadd"),
                sym("__a__"),
                vec![
                    sym("fmul"),
                    vec![sym("loadx"), sym("f64"), sym("ap"), sym("__b__"), 8, 0],
                    vec![sym("loadx"), sym("f64"), sym("bp"), sym("__b__"), 8, 0]
                ]
            ]
        ],
        vec![
            84,
            vec![sym("__p__")],
            vec![
                vec![
                    sym("$x3"),
                    vec![sym("i64->ptr"), sym("__p__")],
                    0,
                    vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56],
                    8,
                    sym("nb")
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("nb"), 0],
                    vec![
                        sym("memset"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("__p__"), 16]],
                        vec![sym("trunc"), sym("i8"), 0],
                        vec![sym("shl"), sym("nb"), 3]
                    ]
                ]
            ]
        ],
        vec![
            85,
            vec![sym("__a__"), sym("__b__")],
            vec![
                vec![
                    sym("storex"),
                    sym("f64"),
                    sym("__a__"),
                    sym("g"),
                    8,
                    0,
                    vec![
                        sym("fadd"),
                        vec![sym("loadx"), sym("f64"), sym("__a__"), sym("g"), 8, 0],
                        vec![sym("loadx"), sym("f64"), sym("__b__"), sym("i"), 8, 0]
                    ]
                ]
            ]
        ],
        vec![
            91,
            vec![sym("__v__"), sym("__a__"), sym("__b__")],
            vec![
                sym("$x9"),
                vec![
                    sym("__v__"),
                    vec![sym("$x5"), vec![sym("i64->ptr"), sym("ws")], vec![sym("+"), sym("lo"), sym("__a__")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("u>"), sym("__v__"), 32],
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("__v__"), 32],
                            vec![sym("!="), sym("__v__"), 10],
                            vec![sym("!="), sym("__v__"), 9],
                            vec![sym("!="), sym("__v__"), 13]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("__b__"), 3]]]
                ]
            ]
        ]
    ]
}

/// Numeric AIR routine/sub-form templates for w1_data_bytes (part 5).
// local
fn xa_air_rt_w1d_bntmpl_5() -> Val {
    vec![vec![104, None, vec![sym("windows"), vec![
        sym("$x9"),
        vec![
            sym("has"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
            sym("rb4"),
            vec![sym("shl"), sym("rs"), 2],
            sym("lim16"),
            vec![sym("and"), sym("dim"), -16],
            sym("i"),
            0
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("has"), 0],
            vec![
                sym("progn"),
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("cnt")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("r"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("idp"), 0],
                                    vec![sym("+"), sym("start"), sym("i")],
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("loadx"), sym("i32"), vec![sym("i64->ptr"), sym("idp")], sym("i"), 4, 0]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("storex"),
                            sym("f64"),
                            vec![sym("i64->ptr"), sym("op")],
                            sym("i"),
                            8,
                            0,
                            vec![
                                sym("call"),
                                "rt_w1d_f32_dot32_sc",
                                sym("qp"),
                                vec![sym("+"), sym("fp"), vec![sym("*"), sym("r"), sym("rb4")]],
                                sym("dim")
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("i"), sym("cnt")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("r0"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("idp"), 0],
                            vec![sym("+"), sym("start"), sym("i")],
                            vec![
                                sym("sext"),
                                sym("i64"),
                                vec![sym("loadx"), sym("i32"), vec![sym("i64->ptr"), sym("idp")], sym("i"), 4, 0]
                            ]
                        ]
                    ],
                    vec![
                        sym("pa"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("fp"), vec![sym("*"), sym("r0"), sym("rb4")]]]
                    ],
                    vec![sym("pq"), sym("ptr"), vec![sym("i64->ptr"), sym("qp")]],
                    vec![
                        sym("a0"),
                        vec![sym("vec"), sym("f32"), 8],
                        vec![sym("vzero"), vec![sym("vec"), sym("f32"), 8]]
                    ],
                    vec![
                        sym("a1"),
                        vec![sym("vec"), sym("f32"), 8],
                        vec![sym("vzero"), vec![sym("vec"), sym("f32"), 8]]
                    ],
                    vec![sym("k"), sym("i64"), 0],
                    vec![sym("da"), sym("f64"), vec![sym("f"), 0.0]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("lim16")],
                    vec![
                        sym("set!"),
                        sym("a0"),
                        vec![
                            sym("vfma"),
                            vec![sym("vload"), vec![sym("vec"), sym("f32"), 8], sym("pa"), 0],
                            vec![sym("vload"), vec![sym("vec"), sym("f32"), 8], sym("pq"), 0],
                            sym("a0")
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("a1"),
                        vec![
                            sym("vfma"),
                            vec![sym("vload"), vec![sym("vec"), sym("f32"), 8], sym("pa"), 32],
                            vec![sym("vload"), vec![sym("vec"), sym("f32"), 8], sym("pq"), 32],
                            sym("a1")
                        ]
                    ],
                    vec![sym("set!"), sym("pq"), vec![sym("ptr+"), sym("pq"), 64]],
                    vec![sym("set!"), sym("pa"), vec![sym("ptr+"), sym("pa"), 64]],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 16]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<="), vec![sym("+"), sym("k"), 8], sym("dim")],
                    vec![
                        sym("progn"),
                        vec![
                            sym("set!"),
                            sym("a0"),
                            vec![
                                sym("vfma"),
                                vec![sym("vload"), vec![sym("vec"), sym("f32"), 8], sym("pa"), 0],
                                vec![sym("vload"), vec![sym("vec"), sym("f32"), 8], sym("pq"), 0],
                                sym("a0")
                            ]
                        ],
                        vec![sym("set!"), sym("pq"), vec![sym("ptr+"), sym("pq"), 32]],
                        vec![sym("set!"), sym("pa"), vec![sym("ptr+"), sym("pa"), 32]],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("sv"), vec![sym("vec"), sym("f32"), 8], vec![sym("vadd"), sym("a0"), sym("a1")]],
                        vec![
                            sym("wv"),
                            vec![sym("vec"), sym("f64"), 4],
                            vec![
                                sym("vadd"),
                                vec![
                                    sym("vwiden"),
                                    vec![sym("vec"), sym("f64"), 4],
                                    vec![sym("vget"), vec![sym("vec"), sym("f32"), 4], sym("sv"), 0]
                                ],
                                vec![
                                    sym("vwiden"),
                                    vec![sym("vec"), sym("f64"), 4],
                                    vec![sym("vget"), vec![sym("vec"), sym("f32"), 4], sym("sv"), 1]
                                ]
                            ]
                        ],
                        vec![
                            sym("lo2"),
                            vec![sym("vec"), sym("f64"), 2],
                            vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("wv"), 0]
                        ],
                        vec![
                            sym("hi2"),
                            vec![sym("vec"), sym("f64"), 2],
                            vec![sym("vget"), vec![sym("vec"), sym("f64"), 2], sym("wv"), 1]
                        ]
                    ],
                    vec![sym("vzeroupper")],
                    vec![
                        sym("let"),
                        vec![vec![sym("hv"), vec![sym("vec"), sym("f64"), 2], vec![sym("vadd"), sym("lo2"), sym("hi2")]]],
                        vec![
                            sym("set!"),
                            sym("da"),
                            vec![
                                sym("fadd"),
                                vec![sym("vget"), sym("f64"), sym("hv"), 0],
                                vec![sym("vget"), sym("f64"), sym("hv"), 1]
                            ]
                        ]
                    ]
                ],
                vec![sym("vzeroupper")],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("dim")],
                    vec![
                        sym("set!"),
                        sym("da"),
                        vec![
                            sym("fadd"),
                            sym("da"),
                            vec![
                                sym("fmul"),
                                vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pq"), 0]],
                                vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 0]]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("pq"), vec![sym("ptr+"), sym("pq"), 4]],
                    vec![sym("set!"), sym("pa"), vec![sym("ptr+"), sym("pa"), 4]],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ],
                vec![sym("storex"), sym("f64"), vec![sym("i64->ptr"), sym("op")], sym("i"), 8, 0, sym("da")],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ]
        ],
        vec![sym("ret")]
    ]]]]
}

/// Compact Group E bytes, vector, and SIMD routines (part 1).
// local
fn xa_air_rt_w1d_bgrp_1() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w1d_bytes_byte_slow",
        vec![vec![sym("x"), sym("val")]],
        sym("val"),
        vec![
            sym("$x8"),
            vec![
                sym("w"),
                vec![sym("val->i64"), sym("x")],
                sym("n"),
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), sym("w"), 7], 0],
                    vec![sym("sar"), sym("w"), 3],
                    vec![sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
                ],
                sym("b"),
                vec![sym("and"), sym("n"), 255]
            ],
            vec![
                sym("impl"),
                vec![
                    sym("wasm32"),
                    vec![
                        sym("ret"),
                        vec![
                            sym("i64->val"),
                            vec![
                                sym("or"),
                                vec![
                                    sym("+"),
                                    vec![sym("val->i64"), vec![sym("data"), "rt_d_byte_strs"]],
                                    vec![sym("*"), sym("b"), 24]
                                ],
                                2
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("tbl"),
                                sym("i64"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_bss_str_cache"]],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("tbl"), 0],
                            vec![sym("tailcall"), "rt_w1d_byte_str_init_ng", sym("b")]
                        ],
                        vec![
                            sym("ret"),
                            vec![
                                sym("i64->val"),
                                vec![sym("or"), vec![sym("+"), vec![sym("+"), sym("tbl"), 2400], vec![sym("*"), sym("b"), 24]], 2]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_b_bytes_byte",
        vec![vec![sym("x"), sym("val")]],
        sym("val"),
        vec![
            sym("let"),
            vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
            vec![
                sym("$x16"),
                vec![sym("!="), vec![sym("and"), sym("w"), 7], 0],
                "rt_w1d_bytes_byte_slow",
                sym("x")
            ],
            vec![
                sym("$x9"),
                vec![sym("b"), vec![sym("and"), vec![sym("sar"), sym("w"), 3], 255]],
                vec![
                    sym("impl"),
                    vec![
                        sym("wasm32"),
                        vec![
                            sym("ret"),
                            vec![
                                sym("i64->val"),
                                vec![
                                    sym("or"),
                                    vec![
                                        sym("+"),
                                        vec![sym("val->i64"), vec![sym("data"), "rt_d_byte_strs"]],
                                        vec![sym("*"), sym("b"), 24]
                                    ],
                                    2
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("tbl"),
                                    sym("i64"),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_bss_str_cache"]],
                                        0
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("tbl"), 0],
                                vec![sym("tailcall"), "rt_w1d_byte_str_init_ng", sym("b")]
                            ],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("i64->val"),
                                    vec![sym("or"), vec![sym("+"), vec![sym("+"), sym("tbl"), 2400], vec![sym("*"), sym("b"), 24]], 2]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_bytes_u32_slow",
        1,
        24,
        6160,
        4,
        vec![vec![sym("store"), sym("i64"), sym("pp"), 16, vec![sym("and"), sym("v"), 4294967295]]]
    ], vec![
        sym("routine"),
        "rt_b_bytes_u32",
        2,
        24,
        "rt_w1d_bytes_u32_slow",
        6160,
        4,
        vec![
            vec![
                sym("store"),
                sym("i64"),
                sym("pp"),
                16,
                vec![sym("and"), vec![sym("sar"), sym("w"), 3], 4294967295]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_bytes_u64_slow",
        1,
        32,
        8208,
        8,
        vec![vec![sym("$x3"), sym("pp"), 16, sym("v"), 24, 0]]
    ], vec![
        sym("routine"),
        "rt_b_bytes_u64",
        2,
        32,
        "rt_w1d_bytes_u64_slow",
        8208,
        8,
        vec![vec![sym("$x3"), sym("pp"), 16, vec![sym("sar"), sym("w"), 3], 24, 0]]
    ], vec![
        sym("routine"),
        "rt_b_bytes_concat",
        vec![vec![sym("lst"), sym("val")]],
        sym("val"),
        vec![
            sym("$x16"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            "rt_w1d_string_join_sb",
            sym("lst"),
            vec![sym("data"), "rt_d_empty"]
        ],
        vec![sym("tailcall"), "rt_w1d_join_nosep", sym("lst")]
    ], vec![
        sym("routine"),
        "rt_b_bytes_u32_at",
        0,
        4,
        vec![
            sym("ret"),
            vec![
                sym("fix-word"),
                vec![
                    sym("shl"),
                    vec![sym("$x29"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("o")]], 14],
                    3
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_b_bytes_u64_at",
        0,
        8,
        vec![
            sym("$x9"),
            vec![
                sym("u"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("o")]], 14]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("shr"), sym("u"), 60], 0],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("u"), 3]]]
            ],
            vec![sym("tailcall"), "rt_w1d_alloc_big2", 1, sym("u")]
        ]
    ], vec![
        sym("routine"),
        "rt_b_bytes_i64_at",
        0,
        8,
        vec![
            sym("$x8"),
            vec![
                sym("v"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("o")]], 14],
                sym("sv"),
                vec![sym("shl"), sym("v"), 3]
            ],
            vec![
                sym("$x14"),
                vec![sym("=="), vec![sym("sar"), sym("sv"), 3], sym("v")],
                vec![sym("fix-word"), sym("sv")]
            ],
            vec![sym("tailcall"), "rt_w1d_i64_to_val", sym("v")]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_find_non_ascii_sb",
        vec![vec![sym("s"), sym("val")], vec![sym("pos"), sym("i64")], vec![sym("n"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("$x9"),
            vec![sym("mask"), -9187201950435737472],
            vec![
                sym("while"),
                vec![sym("<"), sym("pos"), sym("n")],
                vec![sym("call-void"), "rt_w1d_sb_charge", 1],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("end"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("u>"), vec![sym("-"), sym("n"), sym("pos")], 64],
                                vec![sym("+"), sym("pos"), 64],
                                sym("n")
                            ]
                        ],
                        vec![
                            sym("p"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("s")], 14]]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("u>="), vec![sym("-"), sym("end"), sym("pos")], 8],
                        vec![
                            sym("$x12"),
                            vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), sym("pos")], sym("mask")],
                            vec![sym("break")]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 8]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("pos"), sym("end")],
                        vec![
                            sym("$x14"),
                            vec![sym("u>="), vec![sym("$x5"), sym("p"), sym("pos")], 128],
                            vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                    ]
                ]
            ],
            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("n"), 3]]]
        ]
    ], vec![sym("routine"), "rt_b_bytes_find_non_ascii", vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")]], sym("val"), vec![sym("$x9"), vec![sym("ws"), vec![sym("val->i64"), sym("s")], sym("wi"), vec![sym("val->i64"), sym("start")]], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
        vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
    ], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), sym("wi"), 7], 0],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("$x8"), vec![
        sym("n"),
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6],
        sym("pos"),
        vec![sym("sar"), sym("wi"), 3]
    ], vec![
        sym("if"),
        vec![sym("or"), vec![sym("<"), sym("pos"), 0], vec![sym(">"), sym("pos"), sym("n")]],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![
        sym("$x16"),
        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
        "rt_w1d_find_non_ascii_sb",
        sym("s"),
        sym("pos"),
        sym("n")
    ], vec![
        sym("if"),
        vec![sym("=="), sym("pos"), sym("n")],
        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("n"), 3]]]
    ], vec![sym("let"), vec![vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 14]]]], vec![
        sym("impl"),
        vec![
            sym("x86-64"),
            vec![
                sym("$x16"),
                vec![
                    sym("and"),
                    vec![sym(">="), vec![sym("-"), sym("n"), sym("pos")], 64],
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                        0
                    ]
                ],
                "rt_w1x_find_non_ascii_avx",
                sym("sp"),
                sym("pos"),
                sym("n")
            ],
            vec![
                sym("progn"),
                vec![
                    sym("while"),
                    vec![sym("<="), vec![sym("+"), sym("pos"), 32], sym("n")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("v0"),
                                vec![sym("vec"), sym("i8"), 16],
                                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                            ],
                            vec![
                                sym("v1"),
                                vec![sym("vec"), sym("i8"), 16],
                                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), vec![sym("+"), sym("pos"), 16]]
                            ]
                        ],
                        vec![
                            sym("$x12"),
                            vec![sym("vmask"), vec![sym("vor"), sym("v0"), sym("v1")]],
                            vec![
                                sym("$x9"),
                                vec![sym("m0"), vec![sym("vmask"), sym("v0")]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("m0"), 0],
                                    vec![
                                        sym("ret"),
                                        vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m0")]], 3]]
                                    ]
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
                    ],
                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 32]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("n")],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("m"),
                            vec![sym("vmask"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("m"), 0],
                            vec![
                                sym("ret"),
                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m")]], 3]]
                            ]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("<"), sym("pos"), sym("n")], vec![sym(">="), sym("n"), 16]],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("last"),
                            vec![sym("-"), sym("n"), 16],
                            sym("m"),
                            vec![
                                sym("shr"),
                                vec![sym("vmask"), vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("last")]],
                                vec![sym("-"), sym("pos"), sym("last")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("m"), 0],
                            vec![
                                sym("ret"),
                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m")]], 3]]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("n"), 3]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("aarch64"),
            vec![
                sym("while"),
                vec![sym("<="), vec![sym("+"), sym("pos"), 32], sym("n")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("v0"),
                            vec![sym("vec"), sym("i8"), 16],
                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                        ],
                        vec![
                            sym("v1"),
                            vec![sym("vec"), sym("i8"), 16],
                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), vec![sym("+"), sym("pos"), 16]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), vec![sym("vred"), sym("min"), vec![sym("vor"), sym("v0"), sym("v1")]], 0],
                        vec![
                            sym("$x9"),
                            vec![sym("m0"), vec![sym("vmask"), sym("v0")]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("m0"), 0],
                                vec![
                                    sym("ret"),
                                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m0")]], 3]]
                                ]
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
                ],
                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 32]]
            ],
            vec![
                sym("if"),
                vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("n")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("v"),
                            vec![sym("vec"), sym("i8"), 16],
                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                        ]
                    ],
                    vec![
                        sym("$x14"),
                        vec![sym("<"), vec![sym("vred"), sym("min"), sym("v")], 0],
                        vec![
                            sym("fix-word"),
                            vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), vec![sym("vmask"), sym("v")]]], 3]
                        ]
                    ],
                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym("<"), sym("pos"), sym("n")], vec![sym(">="), sym("n"), 16]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("last"), sym("i64"), vec![sym("-"), sym("n"), 16]],
                        vec![
                            sym("v"),
                            vec![sym("vec"), sym("i8"), 16],
                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("last")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), vec![sym("vred"), sym("min"), sym("v")], 0],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("m"),
                                vec![sym("shr"), vec![sym("vmask"), sym("v")], vec![sym("-"), sym("pos"), sym("last")]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("m"), 0],
                                vec![
                                    sym("ret"),
                                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m")]], 3]]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("n"), 3]]]
                ]
            ]
        ]
    ], vec![
        sym("$x9"),
        vec![sym("mask"), -9187201950435737472],
        vec![
            sym("while"),
            vec![sym("<="), vec![sym("+"), sym("pos"), 8], sym("n")],
            vec![
                sym("$x12"),
                vec![sym("and"), vec![sym("load"), sym("i64"), sym("sp"), sym("pos")], sym("mask")],
                vec![sym("break")]
            ],
            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 8]]
        ]
    ], vec![
        sym("while"),
        vec![sym("<"), sym("pos"), sym("n")],
        vec![
            sym("if"),
            vec![
                sym("u>="),
                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                128
            ],
            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
        ],
        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
    ], vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("n"), 3]]]]]]]]
}

/// Compact Group E bytes, vector, and SIMD routines (part 2).
// local
fn xa_air_rt_w1d_bgrp_2() -> Val {
    vec![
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
                        vec![
                            sym("$x2"),
                            sym("wv"),
                            vec![sym("val->i64"), sym("val_v")],
                            sym("uv"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("wv"), 7], 0],
                                vec![sym("sar"), sym("wv"), 3],
                                vec![sym("call"), "rt_w1d_val_to_low_u64", sym("val_v")]
                            ]
                        ],
                        vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc_any", sym("slen")]],
                        vec![
                            sym("$x2"),
                            sym("oo"),
                            vec![sym("-"), vec![sym("val->i64"), sym("out")], 2],
                            sym("os"),
                            vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]
                        ]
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
            vec![vec![sym("$x7"), sym("cur"), sym("ws"), sym("slen"), sym("o"), sym("uv")]],
            sym("val"),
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
            vec![vec![sym("$x7"), sym("cur"), sym("ws"), sym("slen"), sym("o"), sym("uv")]],
            sym("val"),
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
                            vec![
                                sym("$x10"),
                                sym("dp"),
                                vec![sym("ptr+"), sym("dp"), 8],
                                sym("sp"),
                                vec![sym("ptr+"), sym("sp"), 8]
                            ],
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
            sym("val"),
            vec![
                sym("$x9"),
                vec![
                    sym("ws"),
                    vec![sym("val->i64"), sym("s")],
                    sym("wo"),
                    vec![sym("val->i64"), sym("off")],
                    sym("wv"),
                    vec![sym("val->i64"), sym("val_v")]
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
                    sym("$x9"),
                    vec![
                        sym("o"),
                        vec![sym("sar"), sym("wo"), 3],
                        sym("slen"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]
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
                        sym("$x16"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wv"), 7], 0],
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                        ],
                        "rt_w1d_bytes_patch_u32_slow",
                        vec![sym("i64->val"), sym("ws")],
                        sym("o"),
                        vec![sym("i64->val"), sym("wv")]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("totb"),
                            vec![sym("and"), vec![sym("+"), sym("slen"), 24], -8],
                            sym("cur"),
                            vec![sym("hp-get")],
                            sym("nxt"),
                            vec![sym("+"), sym("cur"), sym("totb")]
                        ],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("or"),
                                vec![sym("u<"), sym("nxt"), sym("cur")],
                                vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                            ],
                            "rt_w1d_bytes_patch_u32_slow",
                            vec![sym("i64->val"), sym("ws")],
                            sym("o"),
                            vec![sym("i64->val"), sym("wv")]
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                            vec![
                                sym("$x3"),
                                sym("pp"),
                                0,
                                vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16],
                                8,
                                sym("slen")
                            ],
                            vec![sym("$x4"), sym("pp"), vec![sym("+"), 16, sym("slen")], 0]
                        ],
                        vec![
                            sym("$x16"),
                            vec![sym("u>"), sym("slen"), 64],
                            "rt_w1d_bytes_patch_copy_long",
                            sym("cur"),
                            sym("ws"),
                            sym("slen"),
                            sym("o"),
                            vec![sym("sar"), sym("wv"), 3]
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
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_u16_at",
            0,
            2,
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
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_u56_at",
            0,
            7,
            vec![
                sym("ret"),
                vec![
                    sym("fix-word"),
                    vec![sym("shl"), vec![sym("shr"), vec![sym("$x6"), vec![sym("+"), sym("ws"), sym("o")], 13], 8], 3]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_u16be_at",
            0,
            2,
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
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_u32be_at",
            0,
            4,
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
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_word_commit",
            vec![vec![sym("out"), sym("val")], vec![sym("$x7"), sym("v"), sym("k"), sym("n")]],
            sym("val"),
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
                vec![sym("$x7"), sym("k"), sym("unique")]
            ],
            sym("val"),
            vec![
                sym("$x9"),
                vec![sym("v"), vec![sym("call"), "rt_w1d_val_to_low_u64", sym("x")]],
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
            sym("val"),
            vec![
                sym("$x9"),
                vec![sym("wx"), vec![sym("val->i64"), sym("x")], sym("ws"), vec![sym("val->i64"), sym("sb")]],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wx"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 5],
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                    ],
                    "rt_w1d_strbuf_push_word",
                    sym("sb"),
                    sym("x"),
                    sym("k"),
                    1
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("ws")]]],
                    vec![
                        sym("$x16"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        "rt_w1d_strbuf_push_word",
                        sym("sb"),
                        sym("x"),
                        sym("k"),
                        1
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 3]]],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("or"),
                                vec![sym("u>"), vec![sym("+"), sym("n"), sym("k")], vec![sym("load"), sym("i64"), sym("p"), 11]],
                                vec![sym("=="), vec![sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                            ],
                            "rt_w1d_strbuf_push_word",
                            sym("sb"),
                            sym("x"),
                            sym("k"),
                            1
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
        vec![sym("routine"), "rt_b_strbuf_push_u16", 3, 2],
        vec![sym("routine"), "rt_fbip_strbuf_push_u16", 4, 2],
        vec![sym("routine"), "rt_b_strbuf_push_u32", 3, 4],
        vec![sym("routine"), "rt_fbip_strbuf_push_u32", 4, 4],
        vec![sym("routine"), "rt_b_strbuf_push_u56", 3, 7],
        vec![sym("routine"), "rt_fbip_strbuf_push_u56", 4, 7],
        vec![sym("routine"), "rt_b_strbuf_push_u64", 3, 8],
        vec![sym("routine"), "rt_fbip_strbuf_push_u64", 4, 8],
        vec![
            sym("routine"),
            "rt_b_bytes_f64_at",
            0,
            8,
            vec![
                sym("$x27"),
                vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("o")]], 14]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_f32_at",
            0,
            4,
            vec![
                sym("$x27"),
                vec![
                    sym("f32->f64"),
                    vec![sym("load"), sym("f32"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("o")]], 14]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_f64be_at",
            0,
            8,
            vec![
                sym("$x27"),
                vec![
                    sym("bits->f64"),
                    vec![
                        sym("bswap64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), sym("o")]], 14]
                    ]
                ]
            ]
        ]
    ]
}

/// Compact Group E bytes, vector, and SIMD routines (part 3).
// local
fn xa_air_rt_w1d_bgrp_3() -> Val {
    vec![vec![sym("routine"), "rt_w1d_ascii_case_slow", vec![vec![sym("s"), sym("val")], vec![sym("first"), sym("i64")], vec![sym("hit_i"), sym("i64")]], sym("->"), vec![sym("val")], vec![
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
            vec![sym("call-void"), "rt_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("slen"), 6]]]
        ],
        vec![
            sym("if"),
            vec![sym("<"), sym("hit_i"), 0],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("sp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("s")], 14]]
                    ],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("slen")],
                    vec![
                        sym("$x11"),
                        vec![
                            sym("u<"),
                            vec![
                                sym("-"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]],
                                sym("first")
                            ],
                            26
                        ],
                        vec![sym("set!"), sym("hit_i"), sym("i")],
                        vec![sym("break")]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("if"), vec![sym("<"), sym("hit_i"), 0], vec![sym("ret"), sym("s")]]
            ]
        ],
        vec![
            sym("let"),
            vec![vec![sym("out"), sym("val"), vec![None]]],
            vec![
                sym("if"),
                vec![sym("u>="), sym("slen"), 262144],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("$x2"),
                            sym("tb"),
                            vec![sym("and"), vec![sym("+"), sym("slen"), 24], -8],
                            sym("p"),
                            vec![sym("call"), "rt_w1s_pfree_large_alloc", sym("tb")]
                        ],
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                    ],
                    vec![sym("$x3"), sym("pp"), 0, vec![sym("$x28"), sym("tb"), 8, 16], 8, sym("slen")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), sym("tb")]], -8, 0],
                    vec![sym("set!"), sym("out"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 2]]]
                ],
                vec![sym("set!"), sym("out"), vec![sym("call"), "rt_str_alloc_any", sym("slen")]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("op"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 14]]
                    ],
                    vec![
                        sym("sp2"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("s")], 14]]
                    ],
                    vec![sym("j"), sym("i64"), sym("hit_i")]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("hit_i"), 0],
                    vec![sym("memcpy"), sym("op"), sym("sp2"), sym("hit_i")]
                ],
                vec![
                    sym("impl"),
                    vec![
                        sym("x86-64"),
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("voff"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], vec![sym("-"), 128, sym("first")]]
                                ],
                                vec![
                                    sym("vlim"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], -102]
                                ],
                                vec![
                                    sym("vnot32"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], -33]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<="), vec![sym("+"), sym("j"), 16], sym("slen")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("v"),
                                            vec![sym("vec"), sym("i8"), 16],
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp2"), sym("j")]
                                        ],
                                        vec![
                                            sym("m"),
                                            vec![sym("vec"), sym("i8"), 16],
                                            vec![sym("vgt"), sym("vlim"), vec![sym("vadd"), sym("v"), sym("voff")]]
                                        ]
                                    ],
                                    vec![
                                        sym("vstore"),
                                        vec![sym("vec"), sym("i8"), 16],
                                        sym("op"),
                                        sym("j"),
                                        vec![
                                            sym("vxor"),
                                            sym("v"),
                                            vec![sym("vxor"), vec![sym("vor"), sym("m"), sym("vnot32")], sym("vnot32")]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 16]]
                            ]
                        ]
                    ],
                    vec![
                        sym("aarch64"),
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("voff"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], vec![sym("-"), 128, sym("first")]]
                                ],
                                vec![
                                    sym("vlim"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], -102]
                                ],
                                vec![
                                    sym("vnot32"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], -33]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<="), vec![sym("+"), sym("j"), 16], sym("slen")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("v"),
                                            vec![sym("vec"), sym("i8"), 16],
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp2"), sym("j")]
                                        ],
                                        vec![
                                            sym("m"),
                                            vec![sym("vec"), sym("i8"), 16],
                                            vec![sym("vgt"), sym("vlim"), vec![sym("vadd"), sym("v"), sym("voff")]]
                                        ]
                                    ],
                                    vec![
                                        sym("vstore"),
                                        vec![sym("vec"), sym("i8"), 16],
                                        sym("op"),
                                        sym("j"),
                                        vec![
                                            sym("vxor"),
                                            sym("v"),
                                            vec![sym("vxor"), vec![sym("vor"), sym("m"), sym("vnot32")], sym("vnot32")]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 16]]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("j"), sym("slen")],
                    vec![
                        sym("$x9"),
                        vec![sym("c"), vec![sym("$x5"), sym("sp2"), sym("j")]],
                        vec![
                            sym("$x4"),
                            sym("op"),
                            sym("j"),
                            vec![
                                sym("if"),
                                vec![sym("u<"), vec![sym("-"), sym("c"), sym("first")], 26],
                                vec![sym("xor"), sym("c"), 32],
                                sym("c")
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                ],
                vec![sym("ret"), sym("out")]
            ]
        ]
    ]], vec![
        sym("routine"),
        "rt_w1x_ascii_case_avx",
        vec![vec![sym("s"), sym("val")], vec![sym("first"), sym("i64")], vec![sym("slen"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("impl"),
            vec![
                sym("x86-64"),
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("sp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("s")], 14]]
                        ]
                    ],
                    vec![
                        56,
                        32,
                        sym("first"),
                        vec![sym("+"), sym("first"), 25],
                        vec![sym("vor"), vec![sym("vgt"), sym("va"), sym("v")], vec![sym("vgt"), sym("v"), sym("vb")]],
                        vec![
                            sym("vxor"),
                            sym("v"),
                            vec![sym("vxor"), vec![sym("vor"), sym("m"), sym("vnot32")], vec![sym("veq"), sym("va"), sym("va")]]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("!="), vec![sym("vmask"), sym("m")], 4294967295],
                            vec![sym("set!"), sym("hit"), 1],
                            vec![sym("break")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("vmask"), sym("m")], 4294967295],
                            vec![sym("progn"), vec![sym("$x10"), sym("i"), sym("last"), sym("hit"), 1]]
                        ],
                        vec![sym("progn"), vec![sym("vzeroupper")], vec![sym("ret"), sym("s")]],
                        vec![
                            sym("progn"),
                            vec![sym("vzeroupper")],
                            vec![sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), sym("i")]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("vzeroupper")],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                        ]
                    ]
                ]
            ],
            vec![sym("portable"), vec![sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), -1]]
        ]
    ]]
}

/// Compact Group E bytes, vector, and SIMD routines (part 4).
// local
fn xa_air_rt_w1d_bgrp_4() -> Val {
    vec![vec![sym("routine"), "rt_w1d_ascii_case", vec![vec![sym("s"), sym("val")], vec![sym("first"), sym("i64")]], sym("val"), vec![
        sym("if"),
        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
        vec![sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), -1]
    ], vec![
        sym("let*"),
        vec![
            vec![
                sym("$x2"),
                sym("ws"),
                vec![sym("val->i64"), sym("s")],
                sym("slen"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]
            ],
            vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 14]]]
        ],
        vec![sym("if"), vec![sym("=="), sym("slen"), 0], vec![sym("ret"), sym("s")]],
        vec![
            sym("impl"),
            vec![
                sym("x86-64"),
                vec![
                    sym("$x16"),
                    vec![
                        sym("and"),
                        vec![sym(">="), sym("slen"), 64],
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ]
                    ],
                    "rt_w1x_ascii_case_avx",
                    sym("s"),
                    sym("first"),
                    sym("slen")
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("slen"), 16],
                    vec![
                        56,
                        16,
                        vec![sym("-"), 128, sym("first")],
                        vec![sym("or"), 154, sym("z")],
                        vec![sym("vgt"), sym("vb"), vec![sym("vadd"), sym("v"), sym("va")]],
                        vec![
                            sym("vxor"),
                            sym("v"),
                            vec![sym("vxor"), vec![sym("vor"), sym("m"), sym("vnot32")], sym("vnot32")]
                        ],
                        vec![
                            sym("impl"),
                            vec![
                                sym("aarch64"),
                                vec![
                                    sym("$x11"),
                                    vec![sym("<"), vec![sym("vred"), sym("min"), sym("m")], 0],
                                    vec![sym("set!"), sym("hit"), 1],
                                    vec![sym("break")]
                                ]
                            ],
                            vec![
                                sym("portable"),
                                vec![
                                    sym("$x12"),
                                    vec![sym("vmask"), sym("m")],
                                    vec![sym("progn"), vec![sym("set!"), sym("hit"), 1], vec![sym("break")]]
                                ]
                            ]
                        ],
                        vec![
                            sym("impl"),
                            vec![
                                sym("aarch64"),
                                vec![
                                    sym("$x11"),
                                    vec![sym("<"), vec![sym("vred"), sym("min"), sym("m")], 0],
                                    vec![sym("$x10"), sym("i"), sym("last"), sym("hit"), 1]
                                ]
                            ],
                            vec![
                                sym("portable"),
                                vec![
                                    sym("$x12"),
                                    vec![sym("vmask"), sym("m")],
                                    vec![sym("progn"), vec![sym("$x10"), sym("i"), sym("last"), sym("hit"), 1]]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("s")],
                        vec![sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), sym("i")],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                    ]
                ]
            ],
            vec![
                sym("aarch64"),
                vec![
                    sym("if"),
                    vec![sym(">="), sym("slen"), 16],
                    vec![
                        56,
                        16,
                        vec![sym("-"), 128, sym("first")],
                        vec![sym("or"), 154, sym("z")],
                        vec![sym("vgt"), sym("vb"), vec![sym("vadd"), sym("v"), sym("va")]],
                        vec![
                            sym("vxor"),
                            sym("v"),
                            vec![sym("vxor"), vec![sym("vor"), sym("m"), sym("vnot32")], sym("vnot32")]
                        ],
                        vec![
                            sym("impl"),
                            vec![
                                sym("aarch64"),
                                vec![
                                    sym("$x11"),
                                    vec![sym("<"), vec![sym("vred"), sym("min"), sym("m")], 0],
                                    vec![sym("set!"), sym("hit"), 1],
                                    vec![sym("break")]
                                ]
                            ],
                            vec![
                                sym("portable"),
                                vec![
                                    sym("$x12"),
                                    vec![sym("vmask"), sym("m")],
                                    vec![sym("progn"), vec![sym("set!"), sym("hit"), 1], vec![sym("break")]]
                                ]
                            ]
                        ],
                        vec![
                            sym("impl"),
                            vec![
                                sym("aarch64"),
                                vec![
                                    sym("$x11"),
                                    vec![sym("<"), vec![sym("vred"), sym("min"), sym("m")], 0],
                                    vec![sym("$x10"), sym("i"), sym("last"), sym("hit"), 1]
                                ]
                            ],
                            vec![
                                sym("portable"),
                                vec![
                                    sym("$x12"),
                                    vec![sym("vmask"), sym("m")],
                                    vec![sym("progn"), vec![sym("$x10"), sym("i"), sym("last"), sym("hit"), 1]]
                                ]
                            ]
                        ],
                        vec![sym("ret"), sym("s")],
                        vec![sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), sym("i")],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![vec![sym("$x2"), sym("i"), 0, sym("hit"), 0]],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("slen")],
                vec![
                    sym("$x11"),
                    vec![
                        sym("u<"),
                        vec![
                            sym("-"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("i")]],
                            sym("first")
                        ],
                        26
                    ],
                    vec![sym("set!"), sym("hit"), 1],
                    vec![sym("break")]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ],
            vec![sym("if"), vec![sym("=="), sym("hit"), 0], vec![sym("ret"), sym("s")]],
            vec![
                sym("$x8"),
                vec![
                    sym("totb"),
                    vec![sym("and"), vec![sym("+"), sym("slen"), 24], -8],
                    sym("cur"),
                    vec![sym("hp-get")],
                    sym("nxt"),
                    vec![sym("+"), sym("cur"), sym("totb")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("u>="), sym("slen"), 262144],
                        vec![sym("u<"), sym("nxt"), sym("cur")],
                        vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                    ],
                    vec![sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), sym("i")]
                ],
                vec![sym("hp-set"), sym("nxt")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]],
                        vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]]],
                        vec![sym("j"), sym("i64"), 0]
                    ],
                    vec![
                        sym("$x3"),
                        sym("pp"),
                        0,
                        vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16],
                        8,
                        sym("slen")
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), sym("totb")]],
                        -8,
                        0
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("j"), sym("i")],
                        vec![
                            sym("store"),
                            sym("i8"),
                            sym("op"),
                            sym("j"),
                            vec![sym("load"), sym("i8"), sym("sp"), sym("j")]
                        ],
                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("j"), sym("slen")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("c"),
                                    sym("i64"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("j")]]
                                ]
                            ],
                            vec![
                                sym("$x4"),
                                sym("op"),
                                sym("j"),
                                vec![
                                    sym("if"),
                                    vec![sym("u<"), vec![sym("-"), sym("c"), sym("first")], 26],
                                    vec![sym("xor"), sym("c"), 32],
                                    sym("c")
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                ]
            ]
        ]
    ]], vec![sym("routine"), "rt_b_bytes_ascii_upcase", 6, 97], vec![sym("routine"), "rt_b_bytes_ascii_downcase", 6, 65], vec![
        sym("routine"),
        "rt_w1d_xxh_entry",
        vec![
            vec![sym("s"), sym("val")],
            vec![sym("start"), sym("val")],
            vec![sym("end"), sym("val")],
            vec![sym("seed"), sym("val")],
            vec![sym("mode"), sym("i64")]
        ],
        sym("val"),
        vec![
            sym("$x9"),
            vec![
                sym("ws"),
                vec![sym("val->i64"), sym("s")],
                sym("ta"),
                vec![sym("and"), vec![sym("val->i64"), sym("start")], 7],
                sym("tb"),
                vec![sym("and"), vec![sym("val->i64"), sym("end")], 7],
                sym("tk"),
                vec![sym("and"), vec![sym("val->i64"), sym("seed")], 7]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![
                        sym("or"),
                        vec![sym("and"), vec![sym("!="), sym("ta"), 0], vec![sym("!="), sym("ta"), 6]],
                        vec![sym("and"), vec![sym("!="), sym("tb"), 0], vec![sym("!="), sym("tb"), 6]]
                    ],
                    vec![sym("and"), vec![sym("!="), sym("tk"), 0], vec![sym("!="), sym("tk"), 6]]
                ],
                vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
            ],
            vec![sym("$x12"), vec![sym("or"), sym("ta"), sym("tb")], vec![sym("tailcall"), "rt_prim_oob_val"]],
            vec![
                sym("$x9"),
                vec![
                    sym("lo"),
                    vec![sym("sar"), vec![sym("val->i64"), sym("start")], 3],
                    sym("hi"),
                    vec![sym("sar"), vec![sym("val->i64"), sym("end")], 3]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("or"), vec![sym("<"), sym("lo"), 0], vec![sym("<"), sym("hi"), sym("lo")]],
                        vec![sym(">"), sym("hi"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("k"),
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("tk"), 0],
                            vec![sym("sar"), vec![sym("val->i64"), sym("seed")], 3],
                            vec![sym("call"), "rt_w1d_val_to_low_u64", sym("seed")]
                        ]
                    ],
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
                        vec![
                            vec![
                                sym("p"),
                                sym("ptr"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("+"), vec![sym("val->i64"), sym("s")], vec![sym("+"), sym("lo"), 14]]
                                ]
                            ]
                        ],
                        vec![
                            sym("$x14"),
                            vec![sym("=="), sym("mode"), 0],
                            vec![
                                sym("fix-word"),
                                vec![
                                    sym("shl"),
                                    vec![
                                        sym("call"),
                                        "rt_w1d_xxh32_core",
                                        sym("p"),
                                        vec![sym("-"), sym("hi"), sym("lo")],
                                        vec![sym("and"), sym("k"), 4294967295]
                                    ],
                                    3
                                ]
                            ]
                        ],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("h"),
                                vec![
                                    sym("call"),
                                    "rt_w1d_xxh64_core",
                                    sym("p"),
                                    vec![sym("-"), sym("hi"), sym("lo")],
                                    sym("k"),
                                    -7046029288634856825,
                                    -4417276706812531889
                                ]
                            ],
                            vec![
                                sym("$x14"),
                                vec![sym("=="), sym("mode"), 2],
                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("and"), sym("h"), 4294967295], 3]]
                            ],
                            vec![sym("tailcall"), "rt_w1d_u64_to_val", sym("h")]
                        ]
                    ]
                ]
            ]
        ]
    ], vec![sym("routine"), "rt_b_bytes_xxh32", 7, 0], vec![sym("routine"), "rt_b_bytes_xxh64", 7, 1], vec![sym("routine"), "rt_b_bytes_xxh64_low", 7, 2], vec![
        sym("routine"),
        "rt_w1d_xxh32_core",
        vec![vec![sym("p"), sym("ptr")], vec![sym("$x7"), sym("n"), sym("k")]],
        sym("i64"),
        vec![
            sym("let"),
            vec![
                vec![sym("h"), sym("i64"), vec![sym("+"), sym("k"), 374761393]],
                vec![sym("q"), sym("ptr"), sym("p")],
                vec![sym("m"), sym("i64"), sym("n")]
            ],
            vec![
                sym("if"),
                vec![sym(">="), sym("n"), 16],
                vec![
                    sym("$x9"),
                    vec![
                        sym("v1"),
                        vec![sym("+"), sym("k"), 606290984],
                        sym("v2"),
                        vec![sym("+"), sym("k"), 2246822519],
                        sym("v3"),
                        sym("k"),
                        sym("v4"),
                        vec![sym("+"), sym("k"), 1640531535],
                        sym("c"),
                        vec![sym("shr"), sym("n"), 4]
                    ],
                    vec![
                        sym("while"),
                        vec![sym(">"), sym("c"), 0],
                        vec![-51, sym("v1"), 0, sym("v2"), 4, sym("v3"), 8, sym("v4"), 12],
                        vec![sym("set!"), sym("q"), vec![sym("ptr+"), sym("q"), 16]],
                        vec![sym("$x24"), sym("c"), 1]
                    ],
                    vec![
                        sym("$x10"),
                        sym("h"),
                        vec![
                            sym("$x40"),
                            vec![sym("rotr32"), sym("v1"), 31],
                            vec![sym("rotr32"), sym("v2"), 25],
                            vec![sym("+"), vec![sym("rotr32"), sym("v3"), 20], vec![sym("rotr32"), sym("v4"), 14]]
                        ],
                        sym("m"),
                        vec![sym("and"), sym("n"), 15]
                    ]
                ]
            ],
            vec![sym("$x23"), sym("h"), sym("n")],
            vec![
                sym("while"),
                vec![sym(">="), sym("m"), 4],
                vec![
                    sym("$x10"),
                    sym("h"),
                    vec![
                        sym("*"),
                        vec![
                            sym("rotr32"),
                            vec![sym("+"), sym("h"), vec![sym("*"), vec![sym("$x29"), sym("q"), 0], -1028477379]],
                            15
                        ],
                        668265263
                    ],
                    sym("q"),
                    vec![sym("ptr+"), sym("q"), 4]
                ],
                vec![sym("$x24"), sym("m"), 4]
            ],
            vec![
                sym("while"),
                vec![sym(">"), sym("m"), 0],
                vec![
                    sym("$x10"),
                    sym("h"),
                    vec![
                        sym("*"),
                        vec![
                            sym("rotr32"),
                            vec![sym("+"), sym("h"), vec![sym("*"), vec![sym("$x5"), sym("q"), 0], 374761393]],
                            21
                        ],
                        -1640531535
                    ],
                    sym("q"),
                    vec![sym("ptr+"), sym("q"), 1]
                ],
                vec![sym("set!"), sym("m"), vec![sym("-"), sym("m"), 1]]
            ],
            vec![
                sym("$x10"),
                sym("h"),
                vec![sym("and"), sym("h"), 4294967295],
                sym("h"),
                vec![
                    sym("and"),
                    vec![sym("*"), vec![sym("xor"), sym("h"), vec![sym("shr"), sym("h"), 15]], -2048144777],
                    4294967295
                ],
                sym("h"),
                vec![
                    sym("and"),
                    vec![sym("*"), vec![sym("xor"), sym("h"), vec![sym("shr"), sym("h"), 13]], -1028477379],
                    4294967295
                ]
            ],
            vec![sym("ret"), vec![sym("xor"), sym("h"), vec![sym("shr"), sym("h"), 16]]]
        ]
    ]]
}

/// Compact Group E bytes, vector, and SIMD routines (part 5).
// local
fn xa_air_rt_w1d_bgrp_5() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_xxh64_core",
            vec![vec![sym("p"), sym("ptr")], vec![sym("$x7"), sym("n"), sym("k"), sym("p1"), sym("p2")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![
                    vec![sym("h"), sym("i64"), vec![sym("+"), sym("k"), 2870177450012600261]],
                    vec![sym("q"), sym("ptr"), sym("p")],
                    vec![sym("m"), sym("i64"), sym("n")]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("n"), 32],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("v1"),
                            vec![sym("$x40"), sym("k"), sym("p1"), sym("p2")],
                            sym("v2"),
                            vec![sym("+"), sym("k"), sym("p2")],
                            sym("v3"),
                            sym("k"),
                            sym("v4"),
                            vec![sym("-"), sym("k"), sym("p1")],
                            sym("c"),
                            vec![sym("shr"), sym("n"), 6]
                        ],
                        vec![
                            sym("while"),
                            vec![sym(">"), sym("c"), 0],
                            vec![
                                -49,
                                sym("v1"),
                                0,
                                sym("v2"),
                                8,
                                sym("v3"),
                                16,
                                sym("v4"),
                                24,
                                sym("v1"),
                                32,
                                sym("v2"),
                                40,
                                sym("v3"),
                                48,
                                sym("v4"),
                                56
                            ],
                            vec![sym("set!"), sym("q"), vec![sym("ptr+"), sym("q"), 64]],
                            vec![sym("$x24"), sym("c"), 1]
                        ],
                        vec![
                            sym("$x12"),
                            vec![sym("and"), sym("n"), 32],
                            vec![
                                sym("progn"),
                                vec![-49, sym("v1"), 0, sym("v2"), 8, sym("v3"), 16, sym("v4"), 24],
                                vec![sym("set!"), sym("q"), vec![sym("ptr+"), sym("q"), 32]]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("h"),
                            vec![
                                sym("$x40"),
                                vec![79, sym("v1"), 1, 63],
                                vec![79, sym("v2"), 7, 57],
                                vec![sym("+"), vec![79, sym("v3"), 12, 52], vec![79, sym("v4"), 18, 46]]
                            ]
                        ],
                        vec![-50, sym("v1"), sym("v2"), sym("v3"), sym("v4")],
                        vec![sym("set!"), sym("m"), vec![sym("and"), sym("n"), 31]]
                    ]
                ],
                vec![sym("$x23"), sym("h"), sym("n")],
                vec![
                    sym("while"),
                    vec![sym(">="), sym("m"), 8],
                    vec![
                        sym("$x9"),
                        vec![sym("w"), vec![sym("*"), vec![sym("load"), sym("i64"), sym("q"), 0], sym("p2")]],
                        vec![
                            sym("$x10"),
                            sym("h"),
                            vec![sym("xor"), sym("h"), vec![sym("*"), vec![79, sym("w"), 31, 33], sym("p1")]],
                            sym("h"),
                            vec![sym("$x22"), vec![79, sym("h"), 27, 37], sym("p1"), -8796714831421723037]
                        ]
                    ],
                    vec![sym("set!"), sym("q"), vec![sym("ptr+"), sym("q"), 8]],
                    vec![sym("$x24"), sym("m"), 8]
                ],
                vec![
                    sym("$x11"),
                    vec![sym(">="), sym("m"), 4],
                    vec![
                        sym("$x10"),
                        sym("h"),
                        vec![sym("xor"), sym("h"), vec![sym("*"), vec![sym("$x29"), sym("q"), 0], sym("p1")]],
                        sym("h"),
                        vec![sym("$x22"), vec![79, sym("h"), 23, 41], sym("p2"), 1609587929392839161],
                        sym("q"),
                        vec![sym("ptr+"), sym("q"), 4]
                    ],
                    vec![sym("$x24"), sym("m"), 4]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("m"), 0],
                    vec![
                        sym("$x10"),
                        sym("h"),
                        vec![sym("xor"), sym("h"), vec![sym("*"), vec![sym("$x5"), sym("q"), 0], 2870177450012600261]],
                        sym("h"),
                        vec![sym("*"), vec![79, sym("h"), 11, 53], sym("p1")],
                        sym("q"),
                        vec![sym("ptr+"), sym("q"), 1]
                    ],
                    vec![sym("set!"), sym("m"), vec![sym("-"), sym("m"), 1]]
                ],
                vec![
                    sym("$x10"),
                    sym("h"),
                    vec![sym("*"), vec![sym("xor"), sym("h"), vec![sym("shr"), sym("h"), 33]], sym("p2")],
                    sym("h"),
                    vec![sym("*"), vec![sym("xor"), sym("h"), vec![sym("shr"), sym("h"), 29]], 1609587929392839161]
                ],
                vec![sym("ret"), vec![sym("xor"), sym("h"), vec![sym("shr"), sym("h"), 32]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_push_raw",
            vec![vec![sym("sb"), sym("val")], vec![sym("$x7"), sym("v"), sym("k"), sym("unique")]],
            sym("val"),
            vec![
                sym("let-mv"),
                vec![vec![sym("out"), sym("val")], vec![sym("n"), sym("i64")]],
                vec![sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("k"), sym("unique")],
                vec![sym("tailcall"), "rt_w1d_strbuf_word_commit", sym("out"), sym("v"), sym("k"), sym("n")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_push_raw_fbip",
            vec![vec![sym("sb"), sym("val")], vec![sym("$x7"), sym("v"), sym("k")]],
            sym("val"),
            vec![
                sym("$x9"),
                vec![sym("ws"), vec![sym("val->i64"), sym("sb")]],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 5],
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                    ],
                    "rt_w1d_strbuf_push_raw",
                    sym("sb"),
                    sym("v"),
                    sym("k"),
                    1
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("ws")]]],
                    vec![
                        sym("$x16"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        "rt_w1d_strbuf_push_raw",
                        sym("sb"),
                        sym("v"),
                        sym("k"),
                        1
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 3]]],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("or"),
                                vec![sym("u>"), vec![sym("+"), sym("n"), sym("k")], vec![sym("load"), sym("i64"), sym("p"), 11]],
                                vec![sym("=="), vec![sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                            ],
                            "rt_w1d_strbuf_push_raw",
                            sym("sb"),
                            sym("v"),
                            sym("k"),
                            1
                        ],
                        vec![sym("tailcall"), "rt_w1d_strbuf_word_commit", sym("sb"), sym("v"), sym("k"), sym("n")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_push_f64",
            5,
            sym("x"),
            vec![
                sym("tailcall"),
                "rt_w1d_strbuf_push_raw",
                sym("sb"),
                vec![sym("f64->bits"), vec![sym("call"), "rt_w1d_val_to_f64", sym("x")]],
                8,
                0
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_push_f64",
            5,
            sym("x"),
            vec![
                sym("tailcall"),
                "rt_w1d_strbuf_push_raw_fbip",
                sym("sb"),
                vec![sym("f64->bits"), vec![sym("call"), "rt_w1d_val_to_f64", sym("x")]],
                8
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f32_push_bits",
            vec![vec![sym("x"), sym("val")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![vec![sym("tg"), sym("i64"), vec![sym("and"), vec![sym("val->i64"), sym("x")], 7]]],
                vec![
                    sym("$x14"),
                    vec![sym("or"), vec![sym("=="), sym("tg"), 0], vec![sym("=="), sym("tg"), 6]],
                    vec![sym("zext"), sym("i64"), vec![sym("call"), "rt_w1d_val_to_f32_bits", sym("x")]]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![sym("f32->bits"), vec![sym("f64->f32"), vec![sym("call"), "rt_w1d_val_to_f64", sym("x")]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_push_f32",
            5,
            sym("x"),
            vec![
                sym("tailcall"),
                "rt_w1d_strbuf_push_raw",
                sym("sb"),
                vec![sym("call"), "rt_w1d_f32_push_bits", sym("x")],
                4,
                0
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_push_f32",
            5,
            sym("x"),
            vec![
                sym("tailcall"),
                "rt_w1d_strbuf_push_raw_fbip",
                sym("sb"),
                vec![sym("call"), "rt_w1d_f32_push_bits", sym("x")],
                4
            ]
        ],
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
                        sym("$x16"),
                        vec![
                            sym("and"),
                            vec![sym(">="), vec![sym("-"), sym("slen"), sym("start")], 64],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                0
                            ]
                        ],
                        "rt_w1x_find_byte_avx",
                        sym("sp"),
                        sym("start"),
                        sym("slen"),
                        sym("target")
                    ],
                    vec![sym("tailcall"), "rt_w1x_find_byte_sse", sym("sp"), sym("start"), sym("slen"), sym("target")]
                ],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("$x16"),
                        vec![sym(">="), vec![sym("-"), sym("slen"), sym("start")], 16],
                        "rt_w1x_find_byte_sse",
                        sym("sp"),
                        sym("start"),
                        sym("slen"),
                        sym("target")
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("pos"),
                            sym("start"),
                            sym("lim"),
                            vec![sym("-"), sym("slen"), 8],
                            sym("ones"),
                            72340172838076673,
                            sym("highs"),
                            -9187201950435737472,
                            sym("pat"),
                            vec![sym("*"), sym("target"), sym("ones")]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<="), sym("pos"), sym("lim")],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("x"),
                                    vec![sym("xor"), vec![sym("load"), sym("i64"), sym("sp"), sym("pos")], sym("pat")],
                                    sym("hz"),
                                    vec![
                                        sym("and"),
                                        vec![sym("and"), vec![sym("-"), sym("x"), sym("ones")], vec![sym("xor"), sym("x"), -1]],
                                        sym("highs")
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
                        sym("$x8"),
                        vec![
                            sym("pos"),
                            sym("start"),
                            sym("lim"),
                            vec![sym("-"), sym("slen"), 8],
                            sym("ones"),
                            72340172838076673,
                            sym("highs"),
                            -9187201950435737472,
                            sym("pat"),
                            vec![sym("*"), sym("target"), sym("ones")]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<="), sym("pos"), sym("lim")],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("x"),
                                    vec![sym("xor"), vec![sym("load"), sym("i64"), sym("sp"), sym("pos")], sym("pat")],
                                    sym("hz"),
                                    vec![
                                        sym("and"),
                                        vec![sym("and"), vec![sym("-"), sym("x"), sym("ones")], vec![sym("xor"), sym("x"), -1]],
                                        sym("highs")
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
        ]
    ]
}

/// Compact Group E bytes, vector, and SIMD routines (part 6).
// local
fn xa_air_rt_w1d_bgrp_6() -> Val {
    vec![vec![sym("routine"), "rt_w1d_find_byte_short", vec![vec![sym("sp"), sym("ptr")], vec![sym("$x7"), sym("p1"), sym("slen"), sym("target")]], sym("val"), vec![sym("impl"), vec![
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
                    sym("$x14"),
                    vec![sym("!="), sym("m0"), 0],
                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("p1"), vec![sym("ctz"), sym("m0")]], 3]]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("pos"), vec![sym("+"), sym("p1"), 16], sym("cap"), vec![sym("+"), sym("p1"), 144]],
                    vec![sym("$x15"), vec![sym(">"), sym("cap"), sym("slen")], sym("cap"), sym("slen")],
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
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("pos"), sym("slen")],
                        vec![sym("ret"), vec![sym("i64->val"), -8]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), vec![sym("-"), sym("slen"), sym("pos")], 16],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("last"),
                                vec![sym("-"), sym("slen"), 16],
                                sym("mt"),
                                vec![
                                    sym("shr"),
                                    vec![
                                        sym("vmask"),
                                        vec![
                                            sym("veq"),
                                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("last")],
                                            sym("vt")
                                        ]
                                    ],
                                    vec![sym("-"), sym("pos"), sym("last")]
                                ]
                            ],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("mt"), 0],
                                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("mt")]], 3]],
                                    vec![sym("i64->val"), -8]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("pos"), sym("slen"), sym("target")]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("<"), vec![sym("-"), sym("slen"), sym("p1")], 8],
            vec![
                sym("$x9"),
                vec![sym("pos"), sym("p1")],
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
        vec![sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p1"), sym("slen"), sym("target")]
    ], vec![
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
                    sym("$x14"),
                    vec![sym("!="), vec![sym("vred"), sym("min"), sym("e0")], 0],
                    vec![
                        sym("fix-word"),
                        vec![sym("shl"), vec![sym("+"), sym("p1"), vec![sym("ctz"), vec![sym("vmask"), sym("e0")]]], 3]
                    ]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("p2"), vec![sym("+"), sym("p1"), 16]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("p2"), sym("slen")],
                        vec![sym("ret"), vec![sym("i64->val"), -8]]
                    ],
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
                                sym("$x12"),
                                vec![sym("vred"), sym("min"), sym("e1")],
                                vec![
                                    sym("ret"),
                                    vec![
                                        sym("fix-word"),
                                        vec![sym("shl"), vec![sym("+"), sym("p2"), vec![sym("ctz"), vec![sym("vmask"), sym("e1")]]], 3]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("+"), sym("p2"), 16], sym("slen")],
                                vec![sym("ret"), vec![sym("i64->val"), -8]]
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
    ], vec![
        sym("portable"),
        vec![
            sym("$x16"),
            vec![sym(">"), vec![sym("+"), sym("p1"), 8], sym("slen")],
            "rt_w1d_find_byte_words",
            sym("sp"),
            sym("p1"),
            sym("slen"),
            sym("target")
        ],
        vec![
            sym("$x8"),
            vec![
                sym("ones"),
                72340172838076673,
                sym("pat"),
                vec![sym("*"), sym("target"), sym("ones")],
                sym("x0"),
                vec![sym("xor"), vec![sym("load"), sym("i64"), sym("sp"), sym("p1")], sym("pat")],
                sym("hz0"),
                vec![
                    sym("and"),
                    vec![sym("and"), vec![sym("-"), sym("x0"), sym("ones")], vec![sym("xor"), sym("x0"), -1]],
                    -9187201950435737472
                ]
            ],
            vec![
                sym("$x14"),
                vec![sym("!="), sym("hz0"), 0],
                vec![
                    sym("fix-word"),
                    vec![sym("shl"), vec![sym("+"), sym("p1"), vec![sym("shr"), vec![sym("ctz"), sym("hz0")], 3]], 3]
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
    ]]], vec![
        sym("routine"),
        "rt_b_bytes_find_byte",
        vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")], vec![sym("byte_v"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("$x9"),
            vec![
                sym("ws"),
                vec![sym("val->i64"), sym("s")],
                sym("wstart"),
                vec![sym("val->i64"), sym("start")],
                sym("wb"),
                vec![sym("val->i64"), sym("byte_v")]
            ],
            vec![
                sym("$x16"),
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
                "rt_w1d_bytes_find_byte_full",
                vec![sym("i64->val"), sym("ws")],
                vec![sym("i64->val"), sym("wstart")],
                vec![sym("i64->val"), sym("wb")]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("pos"),
                    vec![sym("sar"), sym("wstart"), 3],
                    sym("slen"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]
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
                    sym("tailcall"),
                    "rt_w1d_find_byte_short",
                    vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 14]],
                    sym("pos"),
                    sym("slen"),
                    vec![sym("and"), vec![sym("sar"), sym("wb"), 3], 255]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_b_bytes_skip_ws",
        vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")]],
        sym("val"),
        vec![
            sym("$x9"),
            vec![sym("ws"), vec![sym("val->i64"), sym("s")], sym("wstart"), vec![sym("val->i64"), sym("start")]],
            vec![
                sym("$x16"),
                vec![
                    sym("or"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("or"), vec![sym("+"), sym("ws"), 6], sym("wstart")], 7],
                        0
                    ],
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                ],
                "rt_w1d_bytes_skip_ws_full",
                vec![sym("i64->val"), sym("ws")],
                vec![sym("i64->val"), sym("wstart")]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("pos"),
                    vec![sym("sar"), sym("wstart"), 3],
                    sym("slen"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]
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
                    sym("$x9"),
                    vec![sym("b0"), vec![sym("$x5"), vec![sym("i64->ptr"), sym("ws")], vec![sym("+"), sym("pos"), 14]]],
                    vec![-68, sym("b0"), vec![sym("ret"), vec![sym("i64->val"), sym("wstart")]]]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("pos1"), vec![sym("+"), sym("pos"), 1]],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("pos1"), sym("slen")],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("b1"), vec![sym("$x5"), vec![sym("i64->ptr"), sym("ws")], vec![sym("+"), sym("pos"), 15]]],
                        vec![-68, sym("b1"), vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("wstart"), 8]]]]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("pos2"), vec![sym("+"), sym("pos"), 2]],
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
                                                sym("$x12"),
                                                sym("m"),
                                                vec![
                                                    sym("$x8"),
                                                    vec![
                                                        sym("p0"),
                                                        vec![sym("+"), sym("pos2"), vec![sym("ctz"), sym("m")]],
                                                        sym("b"),
                                                        vec![sym("$x5"), sym("sp"), sym("p0")]
                                                    ],
                                                    vec![-69, sym("b"), sym("p0")],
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
    ]]
}

/// Compact Group E bytes, vector, and SIMD routines (part 7).
// local
fn xa_air_rt_w1d_bgrp_7() -> Val {
    vec![vec![sym("routine"), "rt_w1d_skip_ws_rest", vec![vec![sym("$x7"), sym("sp_i"), sym("pos"), sym("slen")]], sym("val"), vec![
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
                            sym("$x12"),
                            sym("m0"),
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("p0"),
                                    vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m0")]],
                                    sym("b0"),
                                    vec![sym("$x5"), sym("sp"), sym("p0")]
                                ],
                                vec![-69, sym("b0"), sym("p0")],
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("p0"), 1]]
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("slen")],
                            vec![
                                sym("$x9"),
                                vec![sym("nonsp"), 0],
                                vec![
                                    sym("while"),
                                    vec![sym("=="), 1, 1],
                                    vec![
                                        sym("$x9"),
                                        vec![
                                            sym("m"),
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
                                        ],
                                        vec![
                                            sym("$x13"),
                                            sym("m"),
                                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]],
                                            vec![
                                                sym("progn"),
                                                vec![sym("$x23"), sym("pos"), vec![sym("ctz"), sym("m")]],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("b"),
                                                            sym("i64"),
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                                        ]
                                                    ],
                                                    vec![-69, sym("b"), sym("pos")],
                                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]],
                                                    vec![sym("$x23"), sym("nonsp"), 1],
                                                    vec![
                                                        sym("$x16"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym(">="), sym("nonsp"), 2],
                                                            vec![sym(">="), vec![sym("-"), sym("slen"), sym("pos")], 32],
                                                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0], 0]
                                                        ],
                                                        "rt_w1x_skip_ws_avx",
                                                        sym("sp"),
                                                        sym("pos"),
                                                        sym("slen")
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
                        vec![-68, sym("b"), vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]]
                    ],
                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                ],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
            ],
            vec![
                sym("aarch64"),
                vec![
                    sym("$x16"),
                    vec![sym(">="), vec![sym("-"), sym("slen"), sym("pos")], 16],
                    "rt_w1x_skip_ws_avx",
                    sym("sp"),
                    sym("pos"),
                    sym("slen")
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
                vec![
                    sym("$x2"),
                    sym("lim8"),
                    vec![sym("-"), sym("slen"), 7],
                    sym("lim4"),
                    vec![sym("-"), sym("slen"), 3]
                ]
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
            vec![24, sym("==")],
            vec![
                sym("while"),
                vec![sym("<"), sym("pos"), sym("slen")],
                vec![-65, sym("c"), sym("pos"), sym("==")],
                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
            ],
            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
        ]
    ]], vec![
        sym("routine"),
        "rt_b_bytes_scan_atom",
        vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")]],
        sym("val"),
        vec![
            sym("$x9"),
            vec![sym("ws"), vec![sym("val->i64"), sym("s")], sym("wstart"), vec![sym("val->i64"), sym("start")]],
            vec![
                sym("$x16"),
                vec![
                    sym("or"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("or"), vec![sym("+"), sym("ws"), 6], sym("wstart")], 7],
                        0
                    ],
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                ],
                "rt_w1d_bytes_scan_atom_full",
                vec![sym("i64->val"), sym("ws")],
                vec![sym("i64->val"), sym("wstart")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6]],
                    vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 14]]],
                    vec![sym("w"), sym("i64"), 0]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("pos"), sym("i64"), vec![sym("sar"), sym("wstart"), 3]]],
                    vec![
                        sym("if"),
                        vec![sym("u>="), sym("pos"), sym("slen")],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("wstart"), 0],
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
                        sym("if"),
                        vec![sym(">"), vec![sym("+"), sym("pos"), 8], sym("slen")],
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
                                    sym("$x12"),
                                    vec![
                                        sym("$x5"),
                                        sym("lut"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                                    ],
                                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                                ],
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                        ]
                    ],
                    vec![sym("set!"), sym("w"), vec![sym("load"), sym("i64"), sym("sp"), sym("pos")]]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("m"), vec![sym("or"), sym("w"), vec![sym("-"), sym("w"), 3255307777713450285]]],
                    vec![
                        sym("$x9"),
                        vec![sym("x1"), vec![sym("xor"), sym("w"), 4268070197446523707]],
                        vec![
                            sym("set!"),
                            sym("m"),
                            vec![
                                sym("or"),
                                sym("m"),
                                vec![sym("and"), vec![sym("-"), sym("x1"), 72340172838076673], vec![sym("xor"), sym("x1"), -1]]
                            ]
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("x2"), vec![sym("xor"), sym("w"), 6944656592455360608]],
                        vec![
                            sym("set!"),
                            sym("m"),
                            vec![
                                sym("and"),
                                vec![
                                    sym("or"),
                                    sym("m"),
                                    vec![sym("and"), vec![sym("-"), sym("x2"), 72340172838076673], vec![sym("xor"), sym("x2"), -1]]
                                ],
                                -9187201950435737472
                            ]
                        ]
                    ],
                    vec![
                        sym("$x16"),
                        vec![sym("=="), sym("m"), 0],
                        "rt_w1d_scan_atom_rest",
                        sym("sp"),
                        vec![sym("+"), vec![sym("sar"), sym("wstart"), 3], 8],
                        sym("slen")
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("k8"),
                            vec![sym("and"), vec![sym("ctz"), sym("m")], 56],
                            sym("b"),
                            vec![sym("$x21"), sym("w"), sym("k8"), 255]
                        ],
                        vec![
                            sym("$x11"),
                            vec![
                                sym("or"),
                                vec![sym("u>="), sym("b"), 64],
                                vec![sym("=="), vec![sym("$x21"), 576482214255011328, sym("b"), 1], 0]
                            ],
                            vec![
                                sym("$x14"),
                                vec![sym("=="), sym("b"), 96],
                                vec![sym("i64->val"), vec![sym("+"), sym("wstart"), sym("k8")]]
                            ],
                            vec![sym("set!"), sym("m"), vec![sym("and"), sym("m"), vec![sym("-"), sym("m"), 1]]],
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
                                        sym("$x9"),
                                        vec![sym("k2"), vec![sym("and"), vec![sym("ctz"), sym("m")], 56]],
                                        vec![
                                            sym("$x12"),
                                            vec![sym("$x5"), sym("lut"), vec![sym("$x21"), sym("w"), sym("k2"), 255]],
                                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("wstart"), sym("k2")]]]
                                        ],
                                        vec![sym("set!"), sym("m"), vec![sym("and"), sym("m"), vec![sym("-"), sym("m"), 1]]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("tailcall"),
                                "rt_w1d_scan_atom_rest",
                                sym("sp"),
                                vec![sym("+"), vec![sym("sar"), sym("wstart"), 3], 8],
                                sym("slen")
                            ]
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("+"), sym("wstart"), sym("k8")]]]
                    ]
                ]
            ]
        ]
    ]]
}

/// Compact Group E bytes, vector, and SIMD routines (part 8).
// local
fn xa_air_rt_w1d_bgrp_8() -> Val {
    vec![vec![sym("routine"), "rt_w1d_scan_atom_rest", vec![vec![sym("sp"), sym("ptr")], vec![sym("$x7"), sym("pos"), sym("slen")]], sym("val"), vec![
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
                    vec![32, sym("m0"), sym("idx0")],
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
                            vec![32, sym("m1"), sym("idx1")],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                        ]
                    ],
                    vec![
                        sym("$x16"),
                        vec![
                            sym("and"),
                            vec![sym(">="), vec![sym("-"), sym("slen"), sym("pos")], 32],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                0
                            ]
                        ],
                        "rt_w1x_scan_atom_avx",
                        sym("sp"),
                        sym("pos"),
                        sym("slen")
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
                                sym("$x12"),
                                sym("m"),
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
                                            sym("$x9"),
                                            vec![sym("idx"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m")]]],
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
                sym("$x16"),
                vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("slen")],
                "rt_w1x_scan_atom_avx",
                sym("sp"),
                sym("pos"),
                sym("slen")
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
                        sym("$x8"),
                        vec![
                            sym("w"),
                            vec![sym("load"), sym("i64"), sym("sp"), sym("pos")],
                            sym("m"),
                            vec![sym("or"), sym("w"), vec![sym("-"), sym("w"), 3255307777713450285]],
                            sym("x"),
                            vec![sym("xor"), sym("w"), 4268070197446523707]
                        ],
                        vec![
                            sym("$x10"),
                            sym("m"),
                            vec![
                                sym("or"),
                                sym("m"),
                                vec![sym("and"), vec![sym("-"), sym("x"), sym("c01")], vec![sym("xor"), sym("x"), -1]]
                            ],
                            sym("x"),
                            vec![sym("xor"), sym("w"), 6944656592455360608],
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
                            sym("$x13"),
                            sym("m"),
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 8]],
                            vec![
                                sym("$x9"),
                                vec![sym("idx"), vec![sym("+"), sym("pos"), vec![sym("shr"), vec![sym("ctz"), sym("m")], 3]]],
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
    ], vec![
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
                sym("$x12"),
                vec![
                    sym("$x5"),
                    sym("lut"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                ],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
            ],
            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
        ],
        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
    ]]]
}

/// Compact Group E bytes, vector, and SIMD routines (part 9).
// local
fn xa_air_rt_w1d_bgrp_9() -> Val {
    vec![vec![sym("routine"), "rt_w1d_json_special", vec![vec![sym("$x7"), sym("sp_i"), sym("pos"), sym("lim")]], sym("val"), vec![sym("let"), vec![vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("sp_i")]]], vec![
        sym("impl"),
        vec![
            sym("x86-64"),
            vec![
                sym("$x16"),
                vec![
                    sym("and"),
                    vec![sym(">="), vec![sym("-"), sym("lim"), sym("pos")], 64],
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                        0
                    ]
                ],
                "rt_w1x_json_special_avx",
                sym("sp"),
                sym("pos"),
                sym("lim")
            ],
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
                            sym("qv"),
                            vec![sym("vec"), sym("i8"), 16],
                            vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], 34]
                        ],
                        vec![
                            sym("sv"),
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
                                vec![sym("hit"), sym("i64"), vec![sym("vmask"), vec![31, sym("w")]]]
                            ],
                            vec![
                                sym("$x14"),
                                vec![sym("!="), sym("hit"), 0],
                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("hit")]], 3]]
                            ]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                    ]
                ]
            ]
        ],
        vec![
            sym("aarch64"),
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
                            sym("qv"),
                            vec![sym("vec"), sym("i8"), 16],
                            vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], 34]
                        ],
                        vec![
                            sym("sv"),
                            vec![sym("vec"), sym("i8"), 16],
                            vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 16], 92]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<="), vec![sym("+"), sym("pos"), 32], sym("lim")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("w0"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                ],
                                vec![
                                    sym("w1"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), vec![sym("+"), sym("pos"), 16]]
                                ],
                                vec![sym("e0"), vec![sym("vec"), sym("i8"), 16], vec![31, sym("w0")]],
                                vec![sym("e1"), vec![sym("vec"), sym("i8"), 16], vec![31, sym("w1")]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("vred"), sym("min"), vec![sym("vor"), sym("e0"), sym("e1")]], 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("m0"), sym("i64"), vec![sym("vmask"), sym("e0")]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("m0"), 0],
                                        vec![
                                            sym("ret"),
                                            vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), sym("m0")]], 3]]
                                        ]
                                    ],
                                    vec![
                                        sym("ret"),
                                        vec![
                                            sym("fix-word"),
                                            vec![
                                                sym("shl"),
                                                vec![sym("+"), vec![sym("+"), sym("pos"), 16], vec![sym("ctz"), vec![sym("vmask"), sym("e1")]]],
                                                3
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
                        vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("lim")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("w"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                ],
                                vec![sym("acc"), vec![sym("vec"), sym("i8"), 16], vec![31, sym("w")]]
                            ],
                            vec![
                                sym("$x14"),
                                vec![sym("<"), vec![sym("vred"), sym("min"), sym("acc")], 0],
                                vec![
                                    sym("fix-word"),
                                    vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("ctz"), vec![sym("vmask"), sym("acc")]]], 3]
                                ]
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                        ]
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
                    sym("$x8"),
                    vec![
                        sym("w"),
                        vec![sym("load"), sym("i64"), sym("sp"), sym("pos")],
                        sym("q"),
                        vec![sym("xor"), sym("w"), 2459565876494606882],
                        sym("b"),
                        vec![sym("xor"), sym("w"), 6655295901103053916],
                        sym("low"),
                        vec![sym("or"), sym("w"), vec![sym("-"), sym("w"), 2314885530818453536]],
                        sym("m"),
                        vec![
                            sym("or"),
                            sym("low"),
                            vec![
                                sym("or"),
                                vec![sym("and"), vec![sym("-"), sym("q"), 72340172838076673], vec![sym("xor"), sym("q"), -1]],
                                vec![sym("and"), vec![sym("-"), sym("b"), 72340172838076673], vec![sym("xor"), sym("b"), -1]]
                            ]
                        ],
                        sym("hit"),
                        vec![sym("and"), sym("m"), -9187201950435737472]
                    ],
                    vec![
                        sym("$x14"),
                        vec![sym("!="), sym("hit"), 0],
                        vec![
                            sym("fix-word"),
                            vec![sym("shl"), vec![sym("+"), sym("pos"), vec![sym("shr"), vec![sym("ctz"), sym("hit")], 3]], 3]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 8]]
            ]
        ]
    ], vec![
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
    ], vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("lim"), 3]]]]], vec![
        sym("routine"),
        "rt_w1x_json_special_avx",
        vec![vec![sym("sp"), sym("ptr")], vec![sym("$x7"), sym("lo"), sym("hi")]],
        sym("val"),
        vec![
            sym("impl"),
            vec![
                sym("x86-64"),
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("$x2"),
                            sym("z"),
                            vec![sym("and"), sym("lo"), 0],
                            sym("c32"),
                            vec![sym("or"), 32, sym("z")],
                            sym("c34"),
                            vec![sym("or"), 34, sym("z")],
                            sym("c92"),
                            vec![sym("or"), 92, sym("z")]
                        ],
                        vec![
                            sym("v32"),
                            vec![sym("vec"), sym("i8"), 32],
                            vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 32], sym("c32")]
                        ],
                        vec![
                            sym("qv"),
                            vec![sym("vec"), sym("i8"), 32],
                            vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 32], sym("c34")]
                        ],
                        vec![
                            sym("sv"),
                            vec![sym("vec"), sym("i8"), 32],
                            vec![sym("vbcast"), vec![sym("vec"), sym("i8"), 32], sym("c92")]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<="), vec![sym("+"), sym("lo"), 64], sym("hi")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("w0"),
                                    vec![sym("vec"), sym("i8"), 32],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), sym("lo")]
                                ],
                                vec![sym("m0"), sym("i64"), vec![sym("vmask"), vec![31, sym("w0")]]],
                                vec![
                                    sym("w1"),
                                    vec![sym("vec"), sym("i8"), 32],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), vec![sym("+"), sym("lo"), 32]]
                                ],
                                vec![
                                    sym("$x2"),
                                    sym("m1"),
                                    vec![sym("vmask"), vec![31, sym("w1")]],
                                    sym("m"),
                                    vec![sym("$x20"), sym("m0"), sym("m1"), 32]
                                ]
                            ],
                            vec![
                                sym("$x11"),
                                vec![sym("!="), sym("m"), 0],
                                vec![sym("vzeroupper")],
                                vec![
                                    sym("ret"),
                                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("lo"), vec![sym("ctz"), sym("m")]], 3]]
                                ]
                            ]
                        ],
                        vec![sym("$x23"), sym("lo"), 64]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<="), vec![sym("+"), sym("lo"), 32], sym("hi")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("w"),
                                    vec![sym("vec"), sym("i8"), 32],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), sym("lo")]
                                ],
                                vec![sym("m"), sym("i64"), vec![sym("vmask"), vec![31, sym("w")]]]
                            ],
                            vec![
                                sym("$x11"),
                                vec![sym("!="), sym("m"), 0],
                                vec![sym("vzeroupper")],
                                vec![
                                    sym("ret"),
                                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("lo"), vec![sym("ctz"), sym("m")]], 3]]
                                ]
                            ],
                            vec![sym("$x23"), sym("lo"), 32]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("lo"), sym("hi")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("last"), sym("i64"), vec![sym("-"), sym("hi"), 32]],
                                vec![
                                    sym("w"),
                                    vec![sym("vec"), sym("i8"), 32],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 32], sym("sp"), sym("last")]
                                ],
                                vec![
                                    sym("m"),
                                    sym("i64"),
                                    vec![sym("shr"), vec![sym("vmask"), vec![31, sym("w")]], vec![sym("-"), sym("lo"), sym("last")]]
                                ]
                            ],
                            vec![
                                sym("$x11"),
                                vec![sym("!="), sym("m"), 0],
                                vec![sym("vzeroupper")],
                                vec![
                                    sym("ret"),
                                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("lo"), vec![sym("ctz"), sym("m")]], 3]]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("vzeroupper")],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("hi"), 3]]]
                ]
            ],
            vec![
                sym("portable"),
                vec![sym("tailcall"), "rt_w1d_json_special", vec![sym("ptr->i64"), sym("sp")], sym("lo"), sym("hi")]
            ]
        ]
    ]]
}

/// Compact Group E bytes, vector, and SIMD routines (part 10).
// local
fn xa_air_rt_w1d_bgrp_10() -> Val {
    vec![vec![sym("routine"), "rt_b_bytes_find_json_special", 9, 1, vec![vec![
        sym("let"),
        vec![vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 14]]]],
        vec![
            sym("impl"),
            vec![
                sym("x86-64"),
                vec![
                    sym("$x16"),
                    vec![
                        sym("and"),
                        vec![sym(">="), vec![sym("-"), sym("hi"), sym("lo")], 64],
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ]
                    ],
                    "rt_w1x_json_special_avx",
                    sym("sp"),
                    sym("lo"),
                    sym("hi")
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("n"), 16],
                    vec![
                        sym("let"),
                        vec![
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
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<="), vec![sym("+"), sym("lo"), 32], sym("hi")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("w0"),
                                        vec![sym("vec"), sym("i8"), 16],
                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("lo")]
                                    ],
                                    vec![sym("m0"), sym("i64"), vec![sym("vmask"), vec![31, sym("w0")]]],
                                    vec![
                                        sym("w1"),
                                        vec![sym("vec"), sym("i8"), 16],
                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), vec![sym("+"), sym("lo"), 16]]
                                    ],
                                    vec![
                                        sym("$x2"),
                                        sym("m1"),
                                        vec![sym("vmask"), vec![31, sym("w1")]],
                                        sym("hit"),
                                        vec![sym("or"), sym("m0"), vec![sym("shl"), sym("m1"), 16]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("hit"), 0],
                                    vec![
                                        sym("ret"),
                                        vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("lo"), vec![sym("ctz"), sym("hit")]], 3]]
                                    ]
                                ]
                            ],
                            vec![sym("$x23"), sym("lo"), 32]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<="), vec![sym("+"), sym("lo"), 16], sym("hi")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("w"),
                                        vec![sym("vec"), sym("i8"), 16],
                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("lo")]
                                    ],
                                    vec![sym("hit"), sym("i64"), vec![sym("vmask"), vec![31, sym("w")]]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("hit"), 0],
                                    vec![
                                        sym("ret"),
                                        vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("lo"), vec![sym("ctz"), sym("hit")]], 3]]
                                    ]
                                ],
                                vec![sym("set!"), sym("lo"), vec![sym("+"), sym("lo"), 16]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("lo"), sym("hi")],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("hi"), 3]]]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("base"),
                                    sym("i64"),
                                    vec![
                                        sym("select"),
                                        vec![sym("<="), vec![sym("+"), sym("lo"), 16], sym("n")],
                                        sym("lo"),
                                        vec![sym("-"), sym("n"), 16]
                                    ]
                                ],
                                vec![
                                    sym("w"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), sym("base")]
                                ],
                                vec![
                                    sym("hit"),
                                    sym("i64"),
                                    vec![sym("shr"), vec![sym("vmask"), vec![31, sym("w")]], vec![sym("-"), sym("lo"), sym("base")]]
                                ]
                            ],
                            vec![
                                sym("$x12"),
                                sym("hit"),
                                vec![
                                    sym("$x9"),
                                    vec![sym("idx"), vec![sym("+"), sym("lo"), vec![sym("ctz"), sym("hit")]]],
                                    vec![
                                        sym("ret"),
                                        vec![
                                            sym("fix-word"),
                                            vec![
                                                sym("shl"),
                                                vec![sym("select"), vec![sym("<"), sym("idx"), sym("hi")], sym("idx"), sym("hi")],
                                                3
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("hi"), 3]]]
                        ]
                    ]
                ]
            ],
            vec![
                sym("portable"),
                vec![
                    sym("if"),
                    vec![sym(">="), vec![sym("-"), sym("hi"), sym("lo")], 16],
                    vec![sym("tailcall"), "rt_w1d_json_special", vec![sym("+"), sym("ws"), 14], sym("lo"), sym("hi")]
                ]
            ]
        ],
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
    ]]], vec![
        sym("routine"),
        "rt_b_bytes_skip_json_ws",
        9,
        2,
        vec![
            vec![91, sym("b0"), 14, sym("lo")],
            vec![
                sym("$x9"),
                vec![sym("p1"), vec![sym("+"), sym("lo"), 1]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("p1"), sym("hi")],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("hi"), 3]]]
                ],
                vec![91, sym("b1"), 15, sym("p1")],
                vec![
                    sym("$x9"),
                    vec![sym("p2"), vec![sym("+"), sym("lo"), 2]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("p2"), sym("hi")],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("hi"), 3]]]
                    ],
                    vec![sym("tailcall"), "rt_w1d_skip_ws_rest", vec![sym("+"), sym("ws"), 14], sym("p2"), sym("hi")]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_strbuf_alloc",
        vec![vec![sym("cap"), sym("i64")], vec![sym("n"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("$x16"),
            vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
            "rt_w1d_strbuf_alloc_arena",
            sym("cap"),
            sym("n")
        ],
        vec![
            sym("$x8"),
            vec![
                sym("size"),
                vec![sym("and"), vec![sym("+"), sym("cap"), 32], -8],
                sym("cur"),
                vec![sym("hp-get")],
                sym("nxt"),
                vec![sym("+"), sym("cur"), sym("size")]
            ],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("u<"), sym("size"), 262144],
                    vec![sym("u>="), sym("nxt"), sym("cur")],
                    vec![sym("u<="), sym("nxt"), vec![sym("hl-get")]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                    vec![sym("hp-set"), sym("nxt")],
                    vec![
                        sym("$x3"),
                        sym("pp"),
                        0,
                        vec![sym("or"), vec![sym("shl"), sym("size"), 8], 208],
                        8,
                        sym("n"),
                        16,
                        sym("cap")
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                ]
            ],
            vec![sym("tailcall"), "rt_w1d_strbuf_alloc_slow", sym("cap"), sym("n"), sym("size")]
        ]
    ], vec![
        sym("routine"),
        "rt_b_strbufp",
        vec![vec![sym("sb"), sym("val")]],
        sym("val"),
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
    ], vec![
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
    ], vec![
        sym("routine"),
        "rt_b_strbuf_new",
        vec![vec![sym("cap"), sym("val")]],
        sym("val"),
        vec![
            sym("$x8"),
            vec![sym("w"), vec![sym("val->i64"), sym("cap")], sym("n"), vec![sym("sar"), sym("w"), 3]],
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
                sym("$x9"),
                vec![sym("size"), vec![sym("if"), vec![sym("<"), sym("n"), 32], 32, sym("n")]],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("size"), 6]]]
                ],
                vec![sym("tailcall"), "rt_w1d_strbuf_alloc", sym("size"), 0]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_b_strbuf_len",
        17,
        vec![
            vec![
                sym("$x16"),
                vec![
                    sym("!="),
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], -5], 248],
                    208
                ],
                "rt_w1d_strbuf_err",
                sym("sb")
            ],
            vec![
                sym("ret"),
                vec![
                    sym("fix-word"),
                    vec![sym("shl"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 3], 3]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_strbuf_writable",
        vec![vec![sym("sb"), sym("val")]],
        sym("i64"),
        vec![
            sym("$x8"),
            vec![
                sym("obj"),
                vec![sym("-"), vec![sym("val->i64"), sym("sb")], 5],
                sym("ns"),
                vec![sym("tc-load"), sym("nursery-start")],
                sym("ne"),
                vec![sym("tc-load"), sym("nursery-end")],
                sym("ab"),
                vec![sym("tc-load"), sym("arena-base")]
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
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("and"), vec![sym("!="), sym("mode"), 0], vec![sym("!="), sym("mode"), 3]],
                        vec![sym("u<"), sym("obj"), vec![sym("tc-load"), sym("old-start")]],
                        vec![sym("u>="), sym("obj"), vec![sym("tc-load"), sym("old-bump")]]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("ab"), 0],
                        vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0]
                    ],
                    vec![sym("ret"), 1]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("obj")]],
                        vec![
                            sym("$x2"),
                            sym("totb"),
                            vec![sym("shr"), vec![sym("load"), sym("i64"), sym("p"), 0], 8],
                            sym("cap"),
                            vec![sym("load"), sym("i64"), sym("p"), 16],
                            sym("ep"),
                            vec![sym("tc-load"), sym("arena-epoch")]
                        ]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("ep"), 0],
                                vec![sym("u>="), sym("totb"), vec![sym("+"), sym("cap"), 33]],
                                vec![
                                    sym("=="),
                                    vec![sym("$x6"), vec![sym("+"), sym("obj"), vec![sym("-"), sym("totb"), 8]], 0],
                                    sym("ep")
                                ]
                            ],
                            1,
                            0
                        ]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_strbuf_room",
        vec![vec![sym("sb"), sym("val")], vec![sym("extra"), sym("i64")]],
        sym("i64"),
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
    ]]
}

/// Compact Group E bytes, vector, and SIMD routines (part 11).
// local
fn xa_air_rt_w1d_bgrp_11() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_strbuf_reserve",
            vec![vec![sym("sb"), sym("val")], vec![sym("extra"), sym("i64")], vec![sym("unique"), sym("i64")]],
            sym("->"),
            vec![sym("val"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("sb")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], -5], 248],
                            208
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call"), "rt_w1d_strbuf_err", sym("sb")],
                        vec![sym("ret"), vec![None], 0]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("sb")]]],
                    vec![
                        sym("$x2"),
                        sym("n"),
                        vec![sym("load"), sym("i64"), sym("p"), 3],
                        sym("cap"),
                        vec![sym("load"), sym("i64"), sym("p"), 11],
                        sym("need"),
                        vec![sym("+"), sym("n"), sym("extra")]
                    ]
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
                            sym("if"),
                            vec![sym(">"), sym("n"), 0],
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("d"),
                                    vec![sym("+"), vec![sym("val->i64"), sym("out")], 19],
                                    sym("s"),
                                    vec![sym("+"), vec![sym("val->i64"), sym("sb")], 19]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("u<="), sym("n"), 64],
                                    vec![
                                        sym("set!"),
                                        sym("out"),
                                        vec![sym("call"), "rt_w1f_u8_copy_short", sym("out"), sym("d"), sym("s"), sym("n")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("u<="), sym("n"), 2048],
                                        vec![
                                            sym("set!"),
                                            sym("out"),
                                            vec![sym("call"), "rt_w1f_u8_copy_avx_ret", sym("out"), sym("d"), sym("s"), sym("n")]
                                        ],
                                        vec![sym("memcpy"), vec![sym("i64->ptr"), sym("d")], vec![sym("i64->ptr"), sym("s")], sym("n")]
                                    ]
                                ]
                            ]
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
            sym("val"),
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
                        vec![sym("$x4"), sym("p"), vec![sym("+"), sym("n"), 19], vec![sym("sar"), sym("w"), 3]],
                        vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), 1]],
                        vec![sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_push_byte",
            5,
            sym("b"),
            vec![sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 0]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_push_byte",
            5,
            sym("b"),
            vec![
                sym("let"),
                vec![vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("b")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wb"), 7], 0],
                    vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                vec![
                    sym("$x8"),
                    vec![sym("ws"), vec![sym("val->i64"), sym("sb")], sym("mode"), vec![sym("tc-load"), sym("sandbox")]],
                    vec![
                        sym("$x16"),
                        vec![sym("or"), vec![sym("!="), vec![sym("and"), sym("ws"), 7], 5], vec![sym("=="), sym("mode"), 2]],
                        "rt_w1d_strbuf_push_byte",
                        sym("sb"),
                        sym("b"),
                        1
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("ws")]]],
                        vec![
                            sym("$x16"),
                            vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                            "rt_w1d_strbuf_push_byte",
                            sym("sb"),
                            sym("b"),
                            1
                        ],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("n"),
                                vec![sym("load"), sym("i64"), sym("p"), 3],
                                sym("cap"),
                                vec![sym("load"), sym("i64"), sym("p"), 11]
                            ],
                            vec![
                                sym("$x16"),
                                vec![sym("u>="), sym("n"), sym("cap")],
                                "rt_w1d_strbuf_push_byte",
                                sym("sb"),
                                sym("b"),
                                1
                            ],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("obj"),
                                    vec![sym("-"), sym("ws"), 5],
                                    sym("ns"),
                                    vec![sym("tc-load"), sym("nursery-start")],
                                    sym("ne"),
                                    vec![sym("tc-load"), sym("nursery-end")],
                                    sym("ab"),
                                    vec![sym("tc-load"), sym("arena-base")]
                                ],
                                vec![
                                    sym("$x11"),
                                    vec![
                                        sym("or"),
                                        vec![
                                            sym("and"),
                                            vec![sym("u>="), sym("obj"), sym("ns")],
                                            vec![sym("u>="), sym("obj"), sym("ab")],
                                            vec![sym("u<"), sym("obj"), sym("ne")]
                                        ],
                                        vec![27, sym("ab"), sym("mode")]
                                    ],
                                    vec![sym("$x4"), sym("p"), vec![sym("+"), sym("n"), 19], vec![sym("sar"), sym("wb"), 3]],
                                    vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), 1]],
                                    vec![sym("ret"), sym("sb")]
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
                vec![sym("$x7"), sym("lo"), sym("count"), sym("n")]
            ],
            sym("val"),
            vec![sym("$x13"), sym("count"), vec![sym("ret"), sym("out")]],
            vec![
                sym("$x16"),
                vec![sym(">"), sym("count"), 32],
                "rt_w1d_strbuf_copy_long",
                sym("out"),
                vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("s")], 14], sym("lo")],
                vec![sym("+"), vec![sym("val->i64"), sym("out")], vec![sym("+"), sym("n"), 19]],
                sym("count"),
                vec![sym("+"), sym("n"), sym("count")]
            ],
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
                vec![20, sym("count")],
                vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("count")]],
                vec![sym("ret"), sym("out")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_strbuf_copy_span",
            vec![
                vec![sym("sb"), sym("val")],
                vec![sym("s"), sym("val")],
                vec![sym("$x7"), sym("lo"), sym("count"), sym("unique")]
            ],
            sym("val"),
            vec![
                sym("$x12"),
                sym("unique"),
                vec![
                    sym("$x9"),
                    vec![sym("n"), vec![sym("call"), "rt_w1d_strbuf_room", sym("sb"), sym("count")]],
                    vec![
                        sym("$x16"),
                        vec![sym(">="), sym("n"), 0],
                        "rt_w1d_strbuf_copy_commit",
                        sym("sb"),
                        sym("s"),
                        sym("lo"),
                        sym("count"),
                        sym("n")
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
            sym("val"),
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
            5,
            sym("s"),
            vec![sym("tailcall"), "rt_w1d_strbuf_push_str", sym("sb"), sym("s"), 0]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_push_str",
            5,
            sym("s"),
            vec![
                sym("let"),
                vec![vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("s")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                    vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("count"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6],
                        sym("wb"),
                        vec![sym("val->i64"), sym("sb")]
                    ],
                    vec![
                        sym("$x16"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wb"), 7], 5],
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                        ],
                        "rt_w1d_strbuf_copy_span",
                        sym("sb"),
                        sym("s"),
                        0,
                        sym("count"),
                        1
                    ],
                    vec![22, 0, vec![sym("+"), sym("ws"), 14]]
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
            sym("val"),
            vec![
                sym("$x9"),
                vec![
                    sym("w"),
                    vec![sym("val->i64"), sym("s")],
                    sym("a"),
                    vec![sym("val->i64"), sym("start")],
                    sym("b"),
                    vec![sym("val->i64"), sym("end")]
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
                    sym("$x9"),
                    vec![sym("lo"), vec![sym("sar"), sym("a"), 3], sym("hi"), vec![sym("sar"), sym("b"), 3]],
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
            sym("val"),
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
            sym("val"),
            vec![
                sym("$x9"),
                vec![
                    sym("ws"),
                    vec![sym("val->i64"), sym("s")],
                    sym("a"),
                    vec![sym("val->i64"), sym("start")],
                    sym("b"),
                    vec![sym("val->i64"), sym("end")]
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
                    sym("$x9"),
                    vec![sym("lo"), vec![sym("sar"), sym("a"), 3], sym("hi"), vec![sym("sar"), sym("b"), 3]],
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
                        sym("$x8"),
                        vec![
                            sym("count"),
                            vec![sym("-"), sym("hi"), sym("lo")],
                            sym("wb"),
                            vec![sym("val->i64"), sym("sb")]
                        ],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("or"),
                                vec![sym("!="), vec![sym("and"), sym("wb"), 7], 5],
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                            ],
                            "rt_w1d_strbuf_copy_span",
                            sym("sb"),
                            sym("s"),
                            sym("lo"),
                            sym("count"),
                            1
                        ],
                        vec![22, sym("lo"), vec![sym("+"), vec![sym("+"), sym("ws"), 14], sym("lo")]]
                    ]
                ]
            ]
        ]
    ]
}

/// Compact Group E bytes, vector, and SIMD routines (part 12).
// local
fn xa_air_rt_w1d_bgrp_12() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_strbuf_push_i64",
            vec![vec![sym("sb"), sym("val")], vec![sym("value"), sym("val")], vec![sym("unique"), sym("i64")]],
            sym("val"),
            vec![
                sym("$x8"),
                vec![
                    sym("x"),
                    vec![sym("call"), "rt_w1d_val_to_i64", sym("value")],
                    sym("neg"),
                    vec![sym("if"), vec![sym("<"), sym("x"), 0], 1, 0],
                    sym("m"),
                    vec![sym("if"), vec![sym("<"), sym("x"), 0], vec![sym("-"), 0, sym("x")], sym("x")]
                ],
                vec![
                    sym("if"),
                    vec![sym("u<"), sym("m"), 100000000],
                    vec![
                        sym("$x8"),
                        vec![sym("d"), vec![-101, sym("m")], sym("count"), vec![sym("+"), sym("d"), sym("neg")]],
                        vec![
                            sym("let-mv"),
                            vec![vec![sym("out"), sym("val")], vec![sym("n"), sym("i64")]],
                            vec![sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                            vec![
                                sym("let"),
                                vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("out")]]]],
                                vec![sym("$x12"), sym("neg"), vec![sym("$x4"), sym("p"), vec![sym("+"), sym("n"), 19], 45]],
                                vec![
                                    -102,
                                    vec![sym("ptr+"), sym("p"), vec![sym("+"), vec![sym("+"), sym("n"), 19], sym("neg")]],
                                    sym("m"),
                                    sym("d")
                                ],
                                vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("count")]],
                                vec![sym("ret"), sym("out")]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("m"), 10000000000000000],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("hi"),
                                vec![sym("shr"), vec![sym("umulh"), sym("m"), -6067343680855748867], 26],
                                sym("lo"),
                                vec![sym("-"), sym("m"), vec![sym("*"), sym("hi"), 100000000]],
                                sym("hd"),
                                vec![-101, sym("hi")],
                                sym("count"),
                                vec![sym("+"), vec![sym("+"), sym("hd"), 8], sym("neg")]
                            ],
                            vec![
                                sym("let-mv"),
                                vec![vec![sym("out"), sym("val")], vec![sym("n"), sym("i64")]],
                                vec![sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("out")]]],
                                        vec![
                                            sym("dp"),
                                            sym("ptr"),
                                            vec![
                                                sym("ptr+"),
                                                vec![sym("i64->ptr"), vec![sym("val->i64"), sym("out")]],
                                                vec![sym("+"), vec![sym("+"), sym("n"), 19], sym("neg")]
                                            ]
                                        ]
                                    ],
                                    vec![sym("$x12"), sym("neg"), vec![sym("$x4"), sym("p"), vec![sym("+"), sym("n"), 19], 45]],
                                    vec![-102, sym("dp"), sym("hi"), sym("hd")],
                                    vec![
                                        sym("let*"),
                                        vec![-103, sym("lo"), sym("dw_lo")],
                                        vec![sym("store"), sym("i64"), sym("dp"), sym("hd"), sym("dw_lo")]
                                    ],
                                    vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("count")]],
                                    vec![sym("ret"), sym("out")]
                                ]
                            ]
                        ],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("q1"),
                                vec![sym("shr"), vec![sym("umulh"), sym("m"), -6067343680855748867], 26],
                                sym("lo"),
                                vec![sym("-"), sym("m"), vec![sym("*"), sym("q1"), 100000000]],
                                sym("top"),
                                vec![sym("shr"), vec![sym("umulh"), sym("q1"), -6067343680855748867], 26],
                                sym("mid"),
                                vec![sym("-"), sym("q1"), vec![sym("*"), sym("top"), 100000000]],
                                sym("td"),
                                vec![
                                    sym("if"),
                                    vec![sym("u<"), sym("top"), 100],
                                    vec![sym("if"), vec![sym("u<"), sym("top"), 10], 1, 2],
                                    vec![sym("if"), vec![sym("u<"), sym("top"), 1000], 3, 4]
                                ],
                                sym("count"),
                                vec![sym("+"), vec![sym("+"), sym("td"), 16], sym("neg")]
                            ],
                            vec![
                                sym("let-mv"),
                                vec![vec![sym("out"), sym("val")], vec![sym("n"), sym("i64")]],
                                vec![sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("out")]]],
                                        vec![
                                            sym("dp"),
                                            sym("ptr"),
                                            vec![
                                                sym("ptr+"),
                                                vec![sym("i64->ptr"), vec![sym("val->i64"), sym("out")]],
                                                vec![sym("+"), vec![sym("+"), sym("n"), 19], sym("neg")]
                                            ]
                                        ]
                                    ],
                                    vec![sym("$x12"), sym("neg"), vec![sym("$x4"), sym("p"), vec![sym("+"), sym("n"), 19], 45]],
                                    vec![-102, sym("dp"), sym("top"), sym("td")],
                                    vec![
                                        sym("let*"),
                                        vec![-103, sym("mid"), sym("dw_mid")],
                                        vec![sym("store"), sym("i64"), sym("dp"), sym("td"), sym("dw_mid")]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![-103, sym("lo"), sym("dw_lo")],
                                        vec![sym("store"), sym("i64"), sym("dp"), vec![sym("+"), sym("td"), 8], sym("dw_lo")]
                                    ],
                                    vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("count")]],
                                    vec![sym("ret"), sym("out")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_push_i64",
            5,
            sym("x"),
            vec![sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 0]
        ],
        vec![
            sym("routine"),
            "rt_fbip_strbuf_push_i64",
            5,
            sym("x"),
            vec![
                sym("$x8"),
                vec![
                    sym("wx"),
                    vec![sym("val->i64"), sym("x")],
                    sym("wb"),
                    vec![sym("val->i64"), sym("sb")],
                    sym("mode"),
                    vec![sym("tc-load"), sym("sandbox")]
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
                        sym("$x8"),
                        vec![
                            sym("obj"),
                            vec![sym("-"), sym("wb"), 5],
                            sym("ns"),
                            vec![sym("tc-load"), sym("nursery-start")],
                            sym("ne"),
                            vec![sym("tc-load"), sym("nursery-end")],
                            sym("ab"),
                            vec![sym("tc-load"), sym("arena-base")]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("not"),
                                vec![
                                    sym("or"),
                                    vec![
                                        sym("and"),
                                        vec![sym("u>="), sym("obj"), sym("ns")],
                                        vec![sym("u>="), sym("obj"), sym("ab")],
                                        vec![sym("u<"), sym("obj"), sym("ne")]
                                    ],
                                    vec![27, sym("ab"), sym("mode")]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                        ]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("v"),
                            vec![sym("sar"), sym("wx"), 3],
                            sym("neg"),
                            vec![sym("if"), vec![sym("<"), sym("v"), 0], 1, 0],
                            sym("m"),
                            vec![sym("if"), vec![sym("<"), sym("v"), 0], vec![sym("-"), 0, sym("v")], sym("v")],
                            sym("n"),
                            vec![sym("load"), sym("i64"), sym("p"), 3],
                            sym("cap"),
                            vec![sym("load"), sym("i64"), sym("p"), 11]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("m"), 100000000],
                            vec![
                                sym("$x8"),
                                vec![sym("d"), vec![-101, sym("m")], sym("count"), vec![sym("+"), sym("d"), sym("neg")]],
                                vec![
                                    sym("if"),
                                    vec![sym("u>"), vec![sym("+"), sym("n"), sym("count")], sym("cap")],
                                    vec![sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                                ],
                                vec![sym("$x12"), sym("neg"), vec![sym("$x4"), sym("p"), vec![sym("+"), sym("n"), 19], 45]],
                                vec![
                                    -102,
                                    vec![sym("ptr+"), sym("p"), vec![sym("+"), vec![sym("+"), sym("n"), 19], sym("neg")]],
                                    sym("m"),
                                    sym("d")
                                ],
                                vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("count")]],
                                vec![sym("ret"), sym("sb")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u<"), sym("m"), 10000000000000000],
                                vec![
                                    sym("$x8"),
                                    vec![
                                        sym("hi"),
                                        vec![sym("shr"), vec![sym("umulh"), sym("m"), -6067343680855748867], 26],
                                        sym("lo"),
                                        vec![sym("-"), sym("m"), vec![sym("*"), sym("hi"), 100000000]],
                                        sym("hd"),
                                        vec![-101, sym("hi")],
                                        sym("count"),
                                        vec![sym("+"), vec![sym("+"), sym("hd"), 8], sym("neg")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("u>"), vec![sym("+"), sym("n"), sym("count")], sym("cap")],
                                        vec![sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("dp"),
                                                sym("ptr"),
                                                vec![sym("ptr+"), sym("p"), vec![sym("+"), vec![sym("+"), sym("n"), 19], sym("neg")]]
                                            ]
                                        ],
                                        vec![sym("$x12"), sym("neg"), vec![sym("$x4"), sym("p"), vec![sym("+"), sym("n"), 19], 45]],
                                        vec![-102, sym("dp"), sym("hi"), sym("hd")],
                                        vec![
                                            sym("let*"),
                                            vec![-103, sym("lo"), sym("dw_lo")],
                                            vec![sym("store"), sym("i64"), sym("dp"), sym("hd"), sym("dw_lo")]
                                        ],
                                        vec![sym("store"), sym("i64"), sym("p"), 3, vec![sym("+"), sym("n"), sym("count")]],
                                        vec![sym("ret"), sym("sb")]
                                    ]
                                ],
                                vec![sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_to_str",
            17,
            vec![
                vec![
                    sym("$x16"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], -5], 248],
                        208
                    ],
                    "rt_w1d_strbuf_err",
                    sym("sb")
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 3]]],
                    vec![
                        sym("$x16"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        "rt_w1d_strbuf_to_str_slow",
                        sym("sb"),
                        sym("n")
                    ],
                    vec![sym("if"), vec![sym("=="), sym("n"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("cur"),
                            vec![sym("hp-get")],
                            sym("totb"),
                            vec![sym("and"), vec![sym("+"), sym("n"), 24], -8],
                            sym("nxt"),
                            vec![sym("+"), sym("cur"), sym("totb")]
                        ],
                        vec![
                            sym("$x16"),
                            vec![sym("or"), vec![sym("u>"), sym("n"), 65536], vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]],
                            "rt_w1d_strbuf_to_str_slow",
                            sym("sb"),
                            sym("n")
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("nxt")], -8, 0],
                        vec![
                            sym("$x3"),
                            vec![sym("i64->ptr"), sym("cur")],
                            0,
                            vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16],
                            8,
                            sym("n")
                        ],
                        vec![
                            sym("$x16"),
                            vec![sym("u>"), sym("n"), 32],
                            "rt_w1d_str_fill_long",
                            sym("cur"),
                            vec![sym("+"), sym("w"), 19],
                            sym("n")
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("dst"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]]],
                                vec![sym("src"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), 19]]]
                            ],
                            vec![20, sym("n")]
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_strbuf_clear",
            17,
            vec![
                vec![
                    sym("$x16"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], -5], 248],
                        208
                    ],
                    "rt_w1d_strbuf_err",
                    sym("sb")
                ],
                vec![
                    sym("$x9"),
                    vec![sym("cap"), vec![sym("$x6"), sym("w"), 11]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("cap"), 6]]]
                    ],
                    vec![sym("tailcall"), "rt_w1d_strbuf_alloc", sym("cap"), 0]
                ]
            ]
        ]
    ]
}

/// Compact Group E bytes, vector, and SIMD routines (part 13).
// local
fn xa_air_rt_w1d_bgrp_13() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_fbip_strbuf_clear",
            17,
            vec![
                vec![
                    sym("let"),
                    vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]]],
                    vec![
                        sym("$x16"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        "rt_w1d_strbuf_err",
                        sym("sb")
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("obj"),
                            vec![sym("-"), sym("w"), 5],
                            sym("ns"),
                            vec![sym("tc-load"), sym("nursery-start")],
                            sym("ne"),
                            vec![sym("tc-load"), sym("nursery-end")],
                            sym("ab"),
                            vec![sym("tc-load"), sym("arena-base")],
                            sym("mode"),
                            vec![sym("tc-load"), sym("sandbox")]
                        ],
                        vec![
                            sym("$x11"),
                            vec![
                                sym("or"),
                                vec![
                                    sym("and"),
                                    vec![sym("u>="), sym("obj"), sym("ab")],
                                    vec![sym("u<"), vec![sym("-"), sym("obj"), sym("ns")], vec![sym("-"), sym("ne"), sym("ns")]]
                                ],
                                vec![27, sym("ab"), sym("mode")]
                            ],
                            vec![sym("store"), sym("i64"), sym("p"), 3, 0],
                            vec![sym("ret"), sym("sb")]
                        ],
                        vec![sym("tailcall"), "rt_w1d_strbuf_clear_slow", sym("sb")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_bytes_find_byte_full",
            vec![vec![sym("s"), sym("val")], vec![sym("start"), sym("val")], vec![sym("byte_v"), sym("val")]],
            sym("val"),
            vec![
                sym("$x9"),
                vec![
                    sym("ws"),
                    vec![sym("val->i64"), sym("s")],
                    sym("wstart"),
                    vec![sym("val->i64"), sym("start")],
                    sym("wb"),
                    vec![sym("val->i64"), sym("byte_v")]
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
                    sym("$x9"),
                    vec![
                        sym("pos"),
                        vec![sym("sar"), sym("wstart"), 3],
                        sym("slen"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8],
                        sym("target"),
                        vec![sym("and"), vec![sym("sar"), sym("wb"), 3], 255]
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
                            25,
                            vec![
                                sym("$x11"),
                                vec![
                                    sym("=="),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                    sym("target")
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_sb_charge",
                                    vec![sym("+"), 1, vec![sym("shr"), vec![sym("-"), sym("pos"), sym("start_pos")], 6]]
                                ],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("pos"), 3]]]
                            ],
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
        ],
        vec![
            sym("routine"),
            "rt_w1d_bytes_skip_ws_full",
            14,
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("call-void"), "rt_w1d_sb_charge", 1]
            ],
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
                sym("let"),
                vec![
                    vec![
                        sym("c"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
                    ]
                ],
                vec![
                    sym("$x13"),
                    vec![sym("$x5"), sym("lut"), sym("c")],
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
            vec![
                vec![
                    sym("$x13"),
                    vec![
                        sym("$x5"),
                        sym("lut"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sp"), sym("pos")]]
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
                            vec![sym("$x6"), vec![sym("+"), vec![sym("-"), sym("ws"), 2], vec![sym("+"), 16, sym("pos")]], 0],
                            2314885530818453536
                        ]
                    ],
                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 8]]
                ],
                vec![24, sym("==")],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("pos"), sym("slen")],
                    vec![-65, sym("c"), sym("pos"), sym("==")],
                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                ],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_bytes_scan_atom_full",
            14,
            vec![sym("call-void"), "rt_w1d_sb_charge", 1],
            vec![
                vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), sym("ws"), 2], 16]]],
                vec![
                    sym("lut"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lut_delim"]]]
                ]
            ],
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
                    sym("$x12"),
                    vec![sym("$x5"), sym("lut"), sym("c")],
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
            vec![
                vec![
                    sym("let"),
                    vec![vec![sym("lim4"), sym("i64"), vec![sym("-"), sym("slen"), 3]]],
                    vec![24, sym("!=")],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("pos"), sym("slen")],
                        vec![-65, sym("c"), sym("pos"), sym("!=")],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("slen"), 3]]]
                ]
            ]
        ],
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
                    sym("$x9"),
                    vec![
                        sym("wp"),
                        vec![sym("val->i64"), sym("path")],
                        sym("wd"),
                        vec![sym("val->i64"), sym("data_v")],
                        sym("wm"),
                        vec![sym("val->i64"), sym("mode")]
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
                        sym("$x8"),
                        vec![
                            sym("plen"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 2]], 8],
                            sym("pbuf"),
                            vec![sym("+"), vec![sym("-"), sym("wp"), 2], 16],
                            sym("i"),
                            0
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("plen")],
                            vec![
                                sym("$x13"),
                                vec![sym("$x5"), vec![sym("i64->ptr"), sym("pbuf")], sym("i")],
                                vec![sym("progn"), vec![sym("call-void"), "rt_err_nul"], vec![sym("ret"), vec![None]]]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("m"),
                                vec![sym("and"), vec![sym("sar"), sym("wm"), 3], 4095],
                                sym("oflags"),
                                vec![sym("if"), vec![sym("=="), sym("sb"), 2], 526913, 524865],
                                sym("fd"),
                                vec![sym("sys"), sym("openat"), -100, sym("pbuf"), sym("oflags"), sym("m")]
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
                                            vec![
                                                sym("$x2"),
                                                sym("src"),
                                                vec![sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")],
                                                sym("st_mode"),
                                                vec![sym("if"), vec![sym("<"), sym("src"), 0], 0, vec![sym("load"), sym("i64"), sym("st"), 0]]
                                            ]
                                        ],
                                        vec![
                                            sym("$x11"),
                                            vec![
                                                sym("or"),
                                                vec![sym("<"), sym("src"), 0],
                                                vec![sym("!="), vec![sym("and"), sym("st_mode"), 61440], 32768]
                                            ],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                            vec![sym("call-void"), "rt_err_io"],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("$x8"),
                                    vec![
                                        sym("dlen"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wd"), 2]], 8],
                                        sym("dbuf"),
                                        vec![sym("+"), vec![sym("-"), sym("wd"), 2], 16],
                                        sym("off"),
                                        0
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("off"), sym("dlen")],
                                        vec![
                                            sym("$x9"),
                                            vec![
                                                sym("rc"),
                                                vec![
                                                    sym("sys"),
                                                    sym("write"),
                                                    sym("fd"),
                                                    vec![sym("+"), sym("dbuf"), sym("off")],
                                                    vec![sym("-"), sym("dlen"), sym("off")]
                                                ]
                                            ],
                                            vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                            vec![
                                                sym("$x11"),
                                                vec![sym("<="), sym("rc"), 0],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                                vec![sym("sys-void"), sym("close"), sym("fd")],
                                                vec![sym("call-void"), "rt_err_io"],
                                                vec![sym("ret"), vec![None]]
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

/// Compact Group E bytes, vector, and SIMD routines (part 14).
// local
fn xa_air_rt_w1d_bgrp_14() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_strbuf_backref_commit",
            vec![vec![sym("out"), sym("val")], vec![sym("$x7"), sym("dist"), sym("count"), sym("n")]],
            sym("val"),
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
                        sym("$x9"),
                        vec![
                            sym("made"),
                            vec![sym("if"), vec![sym("<"), sym("count"), sym("dist")], sym("count"), sym("dist")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("made"), 16],
                            vec![sym("memcpy"), sym("dst"), sym("src"), sym("made")],
                            vec![21, sym("made")]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("made"), sym("count")],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("left"),
                                    vec![sym("-"), sym("count"), sym("made")],
                                    sym("take"),
                                    vec![sym("if"), vec![sym("<"), sym("left"), sym("made")], sym("left"), sym("made")]
                                ],
                                vec![sym("memcpy"), vec![sym("ptr+"), sym("dst"), sym("made")], sym("dst"), sym("take")],
                                vec![sym("$x23"), sym("made"), sym("take")]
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
            sym("val"),
            vec![
                sym("$x8"),
                vec![
                    sym("w"),
                    vec![sym("val->i64"), sym("sb")],
                    sym("d"),
                    vec![sym("val->i64"), sym("distance")],
                    sym("k"),
                    vec![sym("val->i64"), sym("length")]
                ],
                vec![sym("$x16"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 5], "rt_w1d_strbuf_err", sym("sb")],
                vec![
                    sym("let"),
                    vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]]],
                    vec![
                        sym("$x16"),
                        vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        "rt_w1d_strbuf_err",
                        sym("sb")
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("dist"),
                            vec![sym("sar"), sym("d"), 3],
                            sym("count"),
                            vec![sym("sar"), sym("k"), 3],
                            sym("n"),
                            vec![sym("load"), sym("i64"), sym("p"), 3]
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
                        vec![sym("$x13"), sym("count"), vec![sym("ret"), sym("sb")]],
                        vec![
                            sym("$x16"),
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
                            "rt_w1d_strbuf_backref_commit",
                            sym("sb"),
                            sym("dist"),
                            sym("count"),
                            sym("n")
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
            sym("val"),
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
                        vec![
                            sym("$x3"),
                            sym("dst"),
                            0,
                            vec![sym("load"), sym("i64"), sym("src"), 0],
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
                vec![
                    sym("$x3"),
                    sym("dst"),
                    0,
                    vec![sym("load"), sym("i64"), sym("src"), 0],
                    8,
                    vec![sym("load"), sym("i64"), sym("src"), 8]
                ],
                vec![
                    sym("$x11"),
                    vec![sym(">"), sym("count"), 16],
                    vec![
                        sym("$x3"),
                        sym("dst"),
                        16,
                        vec![sym("load"), sym("i64"), sym("src"), 16],
                        24,
                        vec![sym("load"), sym("i64"), sym("src"), 24]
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
            sym("val"),
            vec![
                sym("$x8"),
                vec![
                    sym("w"),
                    vec![sym("val->i64"), sym("sb")],
                    sym("d"),
                    vec![sym("val->i64"), sym("distance")],
                    sym("k"),
                    vec![sym("val->i64"), sym("length")],
                    sym("dist"),
                    vec![sym("sar"), sym("d"), 3],
                    sym("count"),
                    vec![sym("sar"), sym("k"), 3],
                    sym("obj"),
                    vec![sym("-"), sym("w"), 5]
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
                            vec![27, vec![sym("tc-load"), sym("arena-base")], vec![sym("tc-load"), sym("sandbox")]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("w")]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("n"),
                                    vec![sym("load"), sym("i64"), sym("p"), 3],
                                    sym("cap"),
                                    vec![sym("load"), sym("i64"), sym("p"), 11],
                                    sym("wide"),
                                    vec![sym("if"), vec![sym("<="), sym("count"), 16], 16, 32]
                                ],
                                vec![
                                    sym("$x11"),
                                    vec![sym("u<="), sym("dist"), sym("n")],
                                    vec![
                                        sym("$x11"),
                                        vec![
                                            sym("and"),
                                            vec![sym(">="), sym("dist"), 16],
                                            vec![sym("u<="), vec![sym("+"), sym("n"), sym("wide")], sym("cap")]
                                        ],
                                        vec![sym("call-void"), "rt_w1d_strbuf_backref_wide", sym("p"), sym("dist"), sym("count"), sym("n")],
                                        vec![sym("ret"), sym("sb")]
                                    ],
                                    vec![
                                        sym("$x11"),
                                        vec![
                                            sym("and"),
                                            vec![sym("<="), sym("count"), 16],
                                            vec![sym("or"), vec![sym(">="), sym("dist"), 8], vec![sym("<="), sym("count"), 8]],
                                            vec![sym("u<="), vec![sym("+"), sym("n"), sym("count")], sym("cap")]
                                        ],
                                        vec![sym("call-void"), "rt_w1d_strbuf_backref_short", sym("p"), sym("dist"), sym("count"), sym("n")],
                                        vec![sym("ret"), sym("sb")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("tailcall"), "rt_w1d_strbuf_push_backref", sym("sb"), sym("distance"), sym("length"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_crc32c",
            vec![vec![sym("src"), sym("val")], vec![sym("start_v"), sym("val")], vec![sym("len_v"), sym("val")]],
            sym("val"),
            vec![
                sym("$x8"),
                vec![
                    sym("ws"),
                    vec![sym("val->i64"), sym("src")],
                    sym("w0"),
                    vec![sym("val->i64"), sym("start_v")],
                    sym("w1"),
                    vec![sym("val->i64"), sym("len_v")],
                    sym("tg"),
                    vec![sym("and"), sym("ws"), 7],
                    sym("slen"),
                    0,
                    sym("base"),
                    0
                ],
                vec![
                    58,
                    sym("ws"),
                    vec![
                        sym("progn"),
                        vec![
                            sym("$x10"),
                            sym("slen"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 6],
                            sym("base"),
                            vec![sym("+"), sym("ws"), 14]
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("$x10"),
                            sym("slen"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 3],
                            sym("base"),
                            vec![sym("+"), sym("ws"), 11]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("w0"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("w1"), 7], 0]
                    ],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("st"), vec![sym("sar"), sym("w0"), 3], sym("n"), vec![sym("sar"), sym("w1"), 3]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("st"), 0],
                            vec![sym("<"), sym("n"), 0],
                            vec![sym(">"), sym("st"), sym("slen")],
                            vec![sym(">"), sym("n"), vec![sym("-"), sym("slen"), sym("st")]]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("n"), 6]]]
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("c"),
                            vec![sym("call"), "rt_crc32c_raw", 0, vec![sym("+"), sym("base"), sym("st")], sym("n")]
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), vec![sym("and"), sym("c"), 4294967295], 3]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_bytes_to_pvec_slow",
            vec![
                vec![sym("src"), sym("val")],
                vec![sym("boff"), sym("i64")],
                vec![sym("cnt"), sym("i64")],
                vec![sym("poff"), sym("i64")],
                vec![sym("subtag"), sym("i64")],
                vec![sym("nbytes"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("nbytes"), 6]]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("totb"),
                        vec![sym("and"), vec![sym("+"), sym("nbytes"), 23], -8],
                        sym("p"),
                        vec![sym("call"), "rt_alloc", sym("totb")]
                    ],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![
                    sym("$x3"),
                    sym("pp"),
                    0,
                    vec![sym("or"), vec![sym("shl"), sym("totb"), 8], sym("subtag")],
                    8,
                    sym("cnt")
                ],
                vec![
                    sym("$x11"),
                    vec![sym(">"), sym("nbytes"), 0],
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
                        vec![
                            sym("i64->ptr"),
                            vec![sym("$x40"), vec![sym("val->i64"), sym("src")], sym("poff"), sym("boff")]
                        ],
                        sym("nbytes")
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
            ]
        ]
    ]
}

/// Compact Group E bytes, vector, and SIMD routines (part 15).
// local
fn xa_air_rt_w1d_bgrp_15() -> Val {
    vec![vec![sym("routine"), "rt_w1d_bytes_to_pvec", vec![
        vec![sym("src"), sym("val")],
        vec![sym("boff_v"), sym("val")],
        vec![sym("cnt_v"), sym("val")],
        vec![sym("$x7"), sym("subtag"), sym("shift"), sym("maxc")]
    ], sym("val"), vec![
        sym("$x8"),
        vec![
            sym("ws0"),
            vec![sym("val->i64"), sym("src")],
            sym("w0"),
            vec![sym("val->i64"), sym("boff_v")],
            sym("w1"),
            vec![sym("val->i64"), sym("cnt_v")],
            sym("tg"),
            vec![sym("and"), sym("ws0"), 7],
            sym("slen"),
            0,
            sym("poff"),
            14
        ],
        vec![
            58,
            sym("ws0"),
            vec![sym("set!"), sym("slen"), vec![sym("$x6"), sym("ws0"), 6]],
            vec![sym("progn"), vec![sym("$x10"), sym("slen"), vec![sym("$x6"), sym("ws0"), 3], sym("poff"), 11]]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), sym("w0"), 7], 0],
                vec![sym("!="), vec![sym("and"), sym("w1"), 7], 0]
            ],
            vec![sym("tailcall"), "rt_prim_oob_val"]
        ],
        vec![
            sym("$x9"),
            vec![sym("boff"), vec![sym("sar"), sym("w0"), 3], sym("cnt"), vec![sym("sar"), sym("w1"), 3]],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("<"), sym("boff"), 0],
                    vec![sym("<"), sym("cnt"), 0],
                    vec![sym("u>"), sym("cnt"), sym("maxc")]
                ],
                vec![sym("tailcall"), "rt_prim_oob_val"]
            ],
            vec![
                sym("$x9"),
                vec![sym("nbytes"), vec![sym("shl"), sym("cnt"), sym("shift")]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym(">"), sym("boff"), sym("slen")],
                        vec![sym(">"), sym("nbytes"), vec![sym("-"), sym("slen"), sym("boff")]]
                    ],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("u<"), sym("nbytes"), 262144]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("totb"),
                            vec![sym("and"), vec![sym("+"), sym("nbytes"), 23], -8],
                            sym("cur"),
                            vec![sym("hp-get")],
                            sym("nxt"),
                            vec![sym("+"), sym("cur"), sym("totb")]
                        ],
                        vec![
                            sym("$x11"),
                            vec![
                                sym("and"),
                                vec![sym("u>="), sym("nxt"), sym("cur")],
                                vec![sym("u<="), sym("nxt"), vec![sym("hl-get")]]
                            ],
                            vec![sym("hp-set"), sym("nxt")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]],
                                    vec![sym("res"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                                ],
                                vec![
                                    sym("$x3"),
                                    sym("pp"),
                                    0,
                                    vec![sym("or"), vec![sym("shl"), sym("totb"), 8], sym("subtag")],
                                    8,
                                    sym("cnt")
                                ],
                                vec![sym("if"), vec![sym("=="), sym("nbytes"), 0], vec![sym("ret"), sym("res")]],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("nxt")], -8, 0],
                                vec![
                                    sym("$x9"),
                                    vec![sym("sp"), vec![sym("$x40"), sym("ws0"), sym("poff"), sym("boff")]],
                                    vec![
                                        sym("impl"),
                                        vec![
                                            sym("x86-64"),
                                            vec![
                                                sym("if"),
                                                vec![sym("u<="), sym("nbytes"), 64],
                                                vec![
                                                    sym("tailcall"),
                                                    "rt_w1f_u8_copy_short",
                                                    sym("res"),
                                                    vec![sym("+"), sym("cur"), 16],
                                                    sym("sp"),
                                                    sym("nbytes")
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u<="), sym("nbytes"), 2048],
                                                    vec![
                                                        sym("tailcall"),
                                                        "rt_w1f_u8_copy_avx_ret",
                                                        sym("res"),
                                                        vec![sym("+"), sym("cur"), 16],
                                                        sym("sp"),
                                                        sym("nbytes")
                                                    ],
                                                    vec![
                                                        sym("memcpy"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]],
                                                        vec![sym("i64->ptr"), sym("sp")],
                                                        sym("nbytes")
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("aarch64"),
                                            vec![
                                                sym("if"),
                                                vec![sym("u<="), sym("nbytes"), 64],
                                                vec![
                                                    sym("tailcall"),
                                                    "rt_w1f_u8_copy_short",
                                                    sym("res"),
                                                    vec![sym("+"), sym("cur"), 16],
                                                    sym("sp"),
                                                    sym("nbytes")
                                                ],
                                                vec![
                                                    sym("tailcall"),
                                                    "rt_w1f_u8_copy_avx_ret",
                                                    sym("res"),
                                                    vec![sym("+"), sym("cur"), 16],
                                                    sym("sp"),
                                                    sym("nbytes")
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("portable"),
                                            vec![
                                                sym("memcpy"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]],
                                                vec![sym("i64->ptr"), sym("sp")],
                                                sym("nbytes")
                                            ]
                                        ]
                                    ],
                                    vec![sym("ret"), sym("res")]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1d_bytes_to_pvec_slow",
                    sym("src"),
                    sym("boff"),
                    sym("cnt"),
                    sym("poff"),
                    sym("subtag"),
                    sym("nbytes")
                ]
            ]
        ]
    ]], vec![sym("routine"), "rt_b_bytes_to_i64_vec", 8, 136, 3, 8388608], vec![sym("routine"), "rt_b_bytes_to_f64_vec", 8, 56, 3, 8388608], vec![sym("routine"), "rt_b_bytes_to_i32_vec", 8, 184, 2, 16777216], vec![sym("routine"), "rt_b_bytes_to_f32_vec", 8, 88, 2, 16777216], vec![
        sym("routine"),
        "rt_w1d_bytes_from_tvec_slow",
        vec![
            vec![sym("v"), sym("val")],
            vec![sym("st"), sym("i64")],
            vec![sym("cnt"), sym("i64")],
            vec![sym("sh"), sym("i64")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("$x9"),
            vec![sym("nbytes"), vec![sym("shl"), sym("cnt"), sym("sh")]],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("nbytes"), 6]]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc_any", sym("nbytes")]]],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("nbytes"), 0],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 14]],
                        vec![
                            sym("i64->ptr"),
                            vec![
                                sym("+"),
                                vec![sym("+"), vec![sym("val->i64"), sym("v")], 11],
                                vec![sym("shl"), sym("st"), sym("sh")]
                            ]
                        ],
                        sym("nbytes")
                    ]
                ],
                vec![sym("ret"), sym("out")]
            ]
        ]
    ], vec![sym("routine"), "rt_b_bytes_from_tvec", vec![vec![sym("v"), sym("val")], vec![sym("start_v"), sym("val")], vec![sym("cnt_v"), sym("val")]], sym("val"), vec![sym("$x8"), vec![
        sym("wv0"),
        vec![sym("val->i64"), sym("v")],
        sym("w0"),
        vec![sym("val->i64"), sym("start_v")],
        sym("w1"),
        vec![sym("val->i64"), sym("cnt_v")]
    ], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), sym("wv0"), 7], 5],
        vec![sym("tailcall"), "rt_w1d_err_len_type_val", sym("v")]
    ], vec![sym("$x8"), vec![sym("sub"), vec![sym("and"), vec![sym("$x6"), sym("wv0"), -5], 248], sym("sh"), -1], vec![
        sym("if"),
        vec![sym("or"), vec![sym("=="), sym("sub"), 56], vec![sym("=="), sym("sub"), 136]],
        vec![sym("set!"), sym("sh"), 3]
    ], vec![
        sym("if"),
        vec![sym("or"), vec![sym("=="), sym("sub"), 88], vec![sym("=="), sym("sub"), 184]],
        vec![sym("set!"), sym("sh"), 2]
    ], vec![sym("if"), vec![sym("=="), sym("sub"), 248], vec![sym("set!"), sym("sh"), 0]], vec![
        sym("if"),
        vec![sym("<"), sym("sh"), 0],
        vec![sym("tailcall"), "rt_w1d_err_len_type_val", sym("v")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("w0"), 7], 0],
            vec![sym("!="), vec![sym("and"), sym("w1"), 7], 0]
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("$x9"), vec![
        sym("st"),
        vec![sym("sar"), sym("w0"), 3],
        sym("cnt"),
        vec![sym("sar"), sym("w1"), 3],
        sym("vlen"),
        vec![sym("$x6"), sym("wv0"), 3]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("<"), sym("st"), 0],
            vec![sym("<"), sym("cnt"), 0],
            vec![sym(">"), sym("st"), sym("vlen")],
            vec![sym(">"), sym("cnt"), vec![sym("-"), sym("vlen"), sym("st")]]
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![
        sym("$x9"),
        vec![sym("nbytes"), vec![sym("shl"), sym("cnt"), sym("sh")]],
        vec![sym("if"), vec![sym("u>"), sym("nbytes"), 67108864], vec![sym("tailcall"), "rt_prim_oob_val"]],
        vec![
            sym("$x16"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            "rt_w1d_bytes_from_tvec_slow",
            sym("v"),
            sym("st"),
            sym("cnt"),
            sym("sh")
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("nbytes"), 0],
            vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]
        ],
        vec![
            sym("$x9"),
            vec![sym("sp"), vec![sym("$x40"), sym("wv0"), 11, vec![sym("shl"), sym("st"), sym("sh")]]],
            vec![
                sym("if"),
                vec![sym("=="), sym("nbytes"), 1],
                vec![
                    sym("$x9"),
                    vec![sym("b"), vec![sym("$x5"), vec![sym("i64->ptr"), sym("sp")], 0]],
                    vec![
                        sym("impl"),
                        vec![
                            sym("wasm32"),
                            vec![
                                sym("ret"),
                                vec![
                                    sym("i64->val"),
                                    vec![
                                        sym("or"),
                                        vec![
                                            sym("+"),
                                            vec![sym("val->i64"), vec![sym("data"), "rt_d_byte_strs"]],
                                            vec![sym("*"), sym("b"), 24]
                                        ],
                                        2
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("portable"),
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("tbl"),
                                        sym("i64"),
                                        vec![
                                            sym("load-acq"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_bss_str_cache"]],
                                            0
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("tbl"), 0],
                                    vec![sym("tailcall"), "rt_w1d_byte_str_init_get", sym("b")]
                                ],
                                vec![
                                    sym("ret"),
                                    vec![
                                        sym("i64->val"),
                                        vec![sym("or"), vec![sym("+"), vec![sym("+"), sym("tbl"), 2400], vec![sym("*"), sym("b"), 24]], 2]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("u<"), sym("nbytes"), 262144],
                vec![
                    sym("$x8"),
                    vec![
                        sym("totb"),
                        vec![sym("and"), vec![sym("+"), sym("nbytes"), 24], -8],
                        sym("cur"),
                        vec![sym("hp-get")],
                        sym("nxt"),
                        vec![sym("+"), sym("cur"), sym("totb")]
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
                                sym("let"),
                                vec![
                                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]],
                                    vec![sym("res"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 2]]]
                                ],
                                vec![
                                    sym("$x3"),
                                    sym("pp"),
                                    0,
                                    vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16],
                                    8,
                                    sym("nbytes")
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("nxt")], -8, 0],
                                vec![
                                    sym("impl"),
                                    vec![
                                        sym("x86-64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("u<="), sym("nbytes"), 64],
                                            vec![
                                                sym("tailcall"),
                                                "rt_w1f_u8_copy_short",
                                                sym("res"),
                                                vec![sym("+"), sym("cur"), 16],
                                                sym("sp"),
                                                sym("nbytes")
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("u<="), sym("nbytes"), 2048],
                                                vec![sym("tailcall"), "rt_w1f_u8_copy_avx_ret", sym("res"), vec![sym("+"), sym("cur"), 16], sym("sp"), sym("nbytes")],
                                                vec![sym("memcpy"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]], vec![sym("i64->ptr"), sym("sp")], sym("nbytes")]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("aarch64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("u<="), sym("nbytes"), 64],
                                            vec![
                                                sym("tailcall"),
                                                "rt_w1f_u8_copy_short",
                                                sym("res"),
                                                vec![sym("+"), sym("cur"), 16],
                                                sym("sp"),
                                                sym("nbytes")
                                            ],
                                            vec![
                                                sym("tailcall"),
                                                "rt_w1f_u8_copy_avx_ret",
                                                sym("res"),
                                                vec![sym("+"), sym("cur"), 16],
                                                sym("sp"),
                                                sym("nbytes")
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("portable"),
                                        vec![
                                            sym("memcpy"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]],
                                            vec![sym("i64->ptr"), sym("sp")],
                                            sym("nbytes")
                                        ]
                                    ]
                                ],
                                vec![sym("ret"), sym("res")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_bytes_from_tvec_slow", sym("v"), sym("st"), sym("cnt"), sym("sh")]
    ]]]]]]
}

/// Compact Group E bytes, vector, and SIMD routines (part 16).
// local
fn xa_air_rt_w1d_bgrp_16() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_f64_mul_add1_slow",
            vec![
                vec![sym("a"), sym("val")],
                vec![sym("b"), sym("val")],
                vec![sym("na"), sym("i64")],
                vec![sym("alpha"), sym("f64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("na"), 5]]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("totb"),
                        vec![sym("+"), 16, vec![sym("shl"), sym("na"), 3]],
                        sym("p"),
                        vec![sym("call"), "rt_alloc", sym("totb")]
                    ],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![
                        sym("pa"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("a")], 11]]
                    ],
                    vec![
                        sym("pb"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("b")], 11]]
                    ],
                    vec![sym("pd"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]]]
                ],
                vec![sym("$x3"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56], 8, sym("na")],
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
                                sym("call-void"),
                                "rt_w1x_f64_mul_add1_avx",
                                sym("pa"),
                                sym("pb"),
                                sym("pd"),
                                sym("na"),
                                sym("alpha"),
                                1.0
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1x_f64_mul_add1_sse",
                                sym("pa"),
                                sym("pb"),
                                sym("pd"),
                                sym("na"),
                                sym("alpha"),
                                1.0
                            ]
                        ]
                    ],
                    vec![
                        sym("aarch64"),
                        vec![
                            sym("call-void"),
                            "rt_w1x_f64_mul_add1_sse",
                            sym("pa"),
                            sym("pb"),
                            sym("pd"),
                            sym("na"),
                            sym("alpha"),
                            1.0
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("let"),
                            vec![vec![sym("i"), sym("i64"), 0]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("na")],
                                vec![
                                    sym("storex"),
                                    sym("f64"),
                                    sym("pd"),
                                    sym("i"),
                                    8,
                                    0,
                                    vec![
                                        sym("fmul"),
                                        vec![sym("loadx"), sym("f64"), sym("pa"), sym("i"), 8, 0],
                                        vec![
                                            sym("fadd"),
                                            1.0,
                                            vec![sym("fmul"), sym("alpha"), vec![sym("loadx"), sym("f64"), sym("pb"), sym("i"), 8, 0]]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_mul_add1",
            vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")], vec![sym("alpha_v"), sym("val")]],
            sym("val"),
            vec![
                sym("$x9"),
                vec![
                    sym("wa"),
                    vec![sym("val->i64"), sym("a")],
                    sym("wb"),
                    vec![sym("val->i64"), sym("b")],
                    sym("wal"),
                    vec![sym("val->i64"), sym("alpha_v")]
                ],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wa"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], -5], 248],
                            56
                        ]
                    ],
                    "rt_w1d_err_not_f64v_val",
                    sym("wa")
                ],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wb"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], -5], 248],
                            56
                        ]
                    ],
                    "rt_w1d_err_not_f64v_val",
                    sym("wb")
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("alpha"),
                            sym("f64"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), vec![sym("and"), sym("wal"), 7], 5],
                                    vec![sym("=="), vec![sym("and"), vec![sym("$x6"), sym("wal"), -5], 248], 216]
                                ],
                                vec![sym("load"), sym("f64"), vec![sym("i64->ptr"), sym("wal")], 3],
                                vec![sym("call"), "rt_w1d_val_to_f64", sym("alpha_v")]
                            ]
                        ],
                        vec![
                            sym("$x2"),
                            sym("na"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], 3],
                            sym("nb"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], 3]
                        ]
                    ],
                    vec![sym("if"), vec![sym("!="), sym("na"), sym("nb")], vec![sym("tailcall"), "rt_prim_oob_val"]],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("totb"),
                            vec![sym("+"), 16, vec![sym("shl"), sym("na"), 3]],
                            sym("cur"),
                            vec![sym("hp-get")],
                            sym("nxt"),
                            vec![sym("+"), sym("cur"), sym("totb")]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("u<"), sym("totb"), 262144],
                                vec![sym("u>="), sym("nxt"), sym("cur")],
                                vec![sym("u<="), sym("nxt"), vec![sym("hl-get")]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]],
                                    vec![sym("pa"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("wa"), 11]]],
                                    vec![sym("pb"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("wb"), 11]]],
                                    vec![sym("pd"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]]]
                                ],
                                vec![sym("hp-set"), sym("nxt")],
                                vec![sym("$x3"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 56], 8, sym("na")],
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
                                                sym("call-void"),
                                                "rt_w1x_f64_mul_add1_avx",
                                                sym("pa"),
                                                sym("pb"),
                                                sym("pd"),
                                                sym("na"),
                                                sym("alpha"),
                                                1.0
                                            ],
                                            vec![
                                                sym("call-void"),
                                                "rt_w1x_f64_mul_add1_sse",
                                                sym("pa"),
                                                sym("pb"),
                                                sym("pd"),
                                                sym("na"),
                                                sym("alpha"),
                                                1.0
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("aarch64"),
                                        vec![
                                            sym("call-void"),
                                            "rt_w1x_f64_mul_add1_sse",
                                            sym("pa"),
                                            sym("pb"),
                                            sym("pd"),
                                            sym("na"),
                                            sym("alpha"),
                                            1.0
                                        ]
                                    ],
                                    vec![
                                        sym("portable"),
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("i"), sym("i64"), 0]],
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("i"), sym("na")],
                                                vec![
                                                    sym("storex"),
                                                    sym("f64"),
                                                    sym("pd"),
                                                    sym("i"),
                                                    8,
                                                    0,
                                                    vec![
                                                        sym("fmul"),
                                                        vec![sym("loadx"), sym("f64"), sym("pa"), sym("i"), 8, 0],
                                                        vec![
                                                            sym("fadd"),
                                                            1.0,
                                                            vec![sym("fmul"), sym("alpha"), vec![sym("loadx"), sym("f64"), sym("pb"), sym("i"), 8, 0]]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_w1d_f64_mul_add1_slow", sym("a"), sym("b"), sym("na"), sym("alpha")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f64_vec_scatter_add2",
            vec![
                vec![sym("idx"), sym("val")],
                vec![sym("va"), sym("val")],
                vec![sym("vb"), sym("val")],
                vec![sym("lo_v"), sym("val")],
                vec![sym("hi_v"), sym("val")],
                vec![sym("nb_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("$x9"),
                vec![
                    sym("wi"),
                    vec![sym("val->i64"), sym("idx")],
                    sym("wa"),
                    vec![sym("val->i64"), sym("va")],
                    sym("wb"),
                    vec![sym("val->i64"), sym("vb")],
                    sym("wlo"),
                    vec![sym("val->i64"), sym("lo_v")],
                    sym("whi"),
                    vec![sym("val->i64"), sym("hi_v")],
                    sym("wnb"),
                    vec![sym("val->i64"), sym("nb_v")]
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
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wa"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], -5], 248],
                            56
                        ]
                    ],
                    "rt_w1d_err_not_f64v_val",
                    sym("wa")
                ],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wb"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], -5], 248],
                            56
                        ]
                    ],
                    "rt_w1d_err_not_f64v_val",
                    sym("wb")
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
                    sym("$x9"),
                    vec![
                        sym("ni"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wi")], 3],
                        sym("na"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], 3],
                        sym("nbv"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], 3],
                        sym("lo"),
                        vec![sym("sar"), sym("wlo"), 3],
                        sym("hi"),
                        vec![sym("sar"), sym("whi"), 3],
                        sym("nb"),
                        vec![sym("sar"), sym("wnb"), 3]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("lo"), 0],
                            vec![sym("<"), sym("hi"), sym("lo")],
                            vec![sym(">"), sym("hi"), sym("ni")],
                            vec![sym(">"), sym("hi"), sym("na")],
                            vec![sym(">"), sym("hi"), sym("nbv")],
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
                                vec![sym("shr"), sym("nb"), 2]
                            ]
                        ]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("totb"),
                            vec![sym("+"), 16, vec![sym("shl"), sym("nb"), 3]],
                            sym("pa"),
                            vec![sym("call"), "rt_alloc", sym("totb")]
                        ],
                        vec![-84, sym("pa")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("da_v"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("pa"), 5]]],
                                vec![sym("pb"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]]
                            ],
                            vec![-84, sym("pb")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("db_v"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("pb"), 5]]],
                                    vec![
                                        sym("ip"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("idx")], 11]]
                                    ],
                                    vec![
                                        sym("vap"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("va")], 11]]
                                    ],
                                    vec![
                                        sym("vbp"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("vb")], 11]]
                                    ],
                                    vec![
                                        sym("dap"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("da_v")], 11]]
                                    ],
                                    vec![
                                        sym("dbp"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("db_v")], 11]]
                                    ],
                                    vec![sym("i"), sym("i64"), sym("lo")]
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
                                            sym("$x11"),
                                            vec![sym("u<"), sym("g"), sym("nb")],
                                            vec![-85, sym("dap"), sym("vap"), sym("dbp"), sym("vbp")]
                                        ],
                                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("call"), "rt_b_cons", sym("da_v"), sym("db_v")]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Compact Group E bytes, vector, and SIMD routines (part 17).
// local
fn xa_air_rt_w1d_bgrp_17() -> Val {
    vec![vec![sym("routine"), "rt_b_i32_vec_filter_sel", vec![
        vec![sym("v"), sym("val")],
        vec![sym("sel"), sym("val")],
        vec![sym("mn_v"), sym("val")],
        vec![sym("mx_v"), sym("val")]
    ], sym("->"), vec![sym("val")], vec![sym("$x9"), vec![
        sym("wv"),
        vec![sym("val->i64"), sym("v")],
        sym("ws"),
        vec![sym("val->i64"), sym("sel")],
        sym("wmn"),
        vec![sym("val->i64"), sym("mn_v")],
        sym("wmx"),
        vec![sym("val->i64"), sym("mx_v")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wv"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], -5], 248],
                184
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("wv")]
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
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wmn"), 7], 0],
            vec![sym("!="), vec![sym("and"), sym("wmx"), 7], 0]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
    ], vec![sym("$x9"), vec![
        sym("vn"),
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], 3],
        sym("sn"),
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 3],
        sym("mn"),
        vec![sym("sar"), sym("wmn"), 3],
        sym("mx"),
        vec![sym("sar"), sym("wmx"), 3]
    ], vec![
        sym("if"),
        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("sn"), 5]]]
    ], vec![
        sym("if"),
        vec![sym("or"), vec![sym("=="), sym("sn"), 0], vec![sym(">"), sym("mn"), sym("mx")]],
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
    ], vec![sym("let"), vec![vec![sym("span"), sym("i64"), vec![sym("-"), sym("mx"), sym("mn")]]], vec![
        sym("if"),
        vec![sym("<="), sym("sn"), 4096],
        vec![
            sym("let*"),
            vec![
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
                vec![sym("$x2"), sym("j"), 0, sym("k"), 0]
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
                        sym("$x9"),
                        vec![
                            sym("x"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("r"), 4, 0]]
                        ],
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
                            sym("$x23"),
                            sym("k"),
                            vec![sym("select"), vec![sym("u<="), vec![sym("-"), sym("x"), sym("mn")], sym("span")], 1, 0]
                        ],
                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                    ]
                ]
            ],
            vec![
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
            ]
        ],
        vec![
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
                vec![sym("$x2"), sym("j"), 0, sym("k_tot"), 0]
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
                        sym("$x23"),
                        sym("k_tot"),
                        vec![
                            sym("select"),
                            vec![
                                sym("u<="),
                                vec![
                                    sym("-"),
                                    vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp0"), sym("r"), 4, 0]],
                                    sym("mn")
                                ],
                                sym("span")
                            ],
                            1,
                            0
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
                        sym("$x2"),
                        sym("totb"),
                        vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, vec![sym("shl"), sym("k_tot"), 2]], 7], -8],
                        sym("p"),
                        vec![sym("call"), "rt_alloc", sym("totb")]
                    ],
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
                vec![
                    sym("$x3"),
                    sym("pp"),
                    0,
                    vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 184],
                    8,
                    sym("k_tot")
                ],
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
                        sym("$x8"),
                        vec![
                            sym("r"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 0]],
                            sym("x"),
                            vec![sym("sext"), sym("i64"), vec![sym("loadx"), sym("i32"), sym("vp"), sym("r"), 4, 0]]
                        ],
                        vec![sym("storex"), sym("i32"), sym("dp"), sym("k"), 4, 0, vec![sym("trunc"), sym("i32"), sym("r")]],
                        vec![
                            sym("$x23"),
                            sym("k"),
                            vec![sym("select"), vec![sym("u<="), vec![sym("-"), sym("x"), sym("mn")], sym("span")], 1, 0]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("k"), sym("k_tot")], vec![sym("break")]]
                    ],
                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
            ]
        ]
    ]]]]], vec![
        sym("routine"),
        "rt_b_f64_vec_dot_sel",
        vec![vec![sym("a"), sym("val")], vec![sym("b"), sym("val")], vec![sym("sel"), sym("val")]],
        sym("val"),
        vec![
            sym("$x9"),
            vec![
                sym("wa"),
                vec![sym("val->i64"), sym("a")],
                sym("wb"),
                vec![sym("val->i64"), sym("b")],
                sym("ws"),
                vec![sym("val->i64"), sym("sel")]
            ],
            vec![
                sym("$x16"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), sym("wa"), 7], 5],
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], -5], 248],
                        56
                    ]
                ],
                "rt_w1d_err_not_f64v_val",
                sym("wa")
            ],
            vec![
                sym("$x16"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), sym("wb"), 7], 5],
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], -5], 248],
                        56
                    ]
                ],
                "rt_w1d_err_not_f64v_val",
                sym("wb")
            ],
            vec![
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
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("na"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], 3],
                    sym("nb"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], 3],
                    sym("sn"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], 3]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("sn"), 5]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("wa"), 11]]],
                        vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("wb"), 11]]],
                        vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("ws"), 11]]],
                        vec![
                            sym("$x2"),
                            sym("lim"),
                            vec![sym("select"), vec![sym("<"), sym("na"), sym("nb")], sym("na"), sym("nb")],
                            sym("j"),
                            0
                        ],
                        vec![sym("acc"), sym("f64"), 0.0]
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
                            vec![sym("if"), vec![sym("u>="), sym("r"), sym("lim")], vec![sym("tailcall"), "rt_prim_oob_val"]],
                            vec![sym("set!"), sym("acc"), vec![83, sym("acc"), sym("r")]],
                            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_f64_box", sym("acc")]
                ]
            ]
        ]
    ]]
}

/// Compact Group E bytes, vector, and SIMD routines (part 18).
// local
fn xa_air_rt_w1d_bgrp_18() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_i32_mask_range_run",
            vec![
                vec![sym("vp"), sym("ptr")],
                vec![sym("dp"), sym("ptr")],
                vec![sym("$x7"), sym("lo"), sym("hi"), sym("mn"), sym("mx")],
                vec![sym("res"), sym("val")]
            ],
            sym("val"),
            vec![
                sym("$x8"),
                vec![
                    sym("cnt"),
                    vec![sym("-"), sym("hi"), sym("lo")],
                    sym("nb"),
                    vec![sym("shr"), vec![sym("+"), sym("cnt"), 7], 3]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("or"), vec![sym("=="), sym("cnt"), 0], vec![sym(">"), sym("mn"), sym("mx")]],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("nb"), 0],
                        vec![sym("memset"), sym("dp"), vec![sym("trunc"), sym("i8"), 0], sym("nb")]
                    ],
                    vec![sym("ret"), sym("res")]
                ],
                vec![
                    sym("impl"),
                    vec![
                        sym("x86-64"),
                        vec![
                            sym("$x11"),
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                0
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1x_i32_mask_range_avx",
                                sym("vp"),
                                sym("dp"),
                                sym("lo"),
                                sym("hi"),
                                sym("mn"),
                                sym("mx")
                            ],
                            vec![sym("ret"), sym("res")]
                        ]
                    ],
                    vec![
                        sym("aarch64"),
                        vec![
                            sym("call-void"),
                            "rt_w1x_i32_mask_range_avx",
                            sym("vp"),
                            sym("dp"),
                            sym("lo"),
                            sym("hi"),
                            sym("mn"),
                            sym("mx")
                        ],
                        vec![sym("ret"), sym("res")]
                    ]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("span"), vec![sym("-"), sym("mx"), sym("mn")], sym("bi"), 0, sym("off"), 0],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("off"), sym("cnt")],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("b"),
                                0,
                                sym("bit"),
                                0,
                                sym("lim"),
                                vec![
                                    sym("select"),
                                    vec![sym("<"), vec![sym("+"), sym("off"), 8], sym("cnt")],
                                    vec![sym("+"), sym("off"), 8],
                                    sym("cnt")
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), vec![sym("+"), sym("off"), sym("bit")], sym("lim")],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("u<="),
                                        vec![
                                            sym("-"),
                                            vec![
                                                sym("sext"),
                                                sym("i64"),
                                                vec![
                                                    sym("loadx"),
                                                    sym("i32"),
                                                    sym("vp"),
                                                    vec![sym("+"), sym("lo"), vec![sym("+"), sym("off"), sym("bit")]],
                                                    4,
                                                    0
                                                ]
                                            ],
                                            sym("mn")
                                        ],
                                        sym("span")
                                    ],
                                    vec![sym("set!"), sym("b"), vec![sym("or"), sym("b"), vec![sym("shl"), 1, sym("bit")]]]
                                ],
                                vec![sym("set!"), sym("bit"), vec![sym("+"), sym("bit"), 1]]
                            ],
                            vec![sym("storex"), sym("i8"), sym("dp"), sym("bi"), 1, 0, vec![sym("trunc"), sym("i8"), sym("b")]],
                            vec![sym("set!"), sym("bi"), vec![sym("+"), sym("bi"), 1]],
                            vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), 8]]
                        ]
                    ],
                    vec![sym("ret"), sym("res")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_i32_mask_range_slow",
            vec![
                vec![sym("v"), sym("val")],
                vec![sym("lo"), sym("i64")],
                vec![sym("hi"), sym("i64")],
                vec![sym("mn"), sym("i64")],
                vec![sym("mx"), sym("i64")],
                vec![sym("nb"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    vec![sym("+"), 1, vec![sym("shr"), vec![sym("-"), sym("hi"), sym("lo")], 5]]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("totb"),
                        vec![sym("and"), vec![sym("+"), sym("nb"), 23], -8],
                        sym("p"),
                        vec![sym("call"), "rt_alloc", sym("totb")]
                    ],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                ],
                vec![sym("$x3"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 248], 8, sym("nb")],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("nb"), 0],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("p"), vec![sym("-"), sym("totb"), 8]]],
                        0,
                        0
                    ]
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1d_i32_mask_range_run",
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("v")], 11]],
                    vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]],
                    sym("lo"),
                    sym("hi"),
                    sym("mn"),
                    sym("mx"),
                    vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_i32_vec_mask_range",
            vec![
                vec![sym("v"), sym("val")],
                vec![sym("lo_v"), sym("val")],
                vec![sym("hi_v"), sym("val")],
                vec![sym("mn_v"), sym("val")],
                vec![sym("mx_v"), sym("val")]
            ],
            sym("val"),
            vec![
                sym("$x9"),
                vec![
                    sym("wv"),
                    vec![sym("val->i64"), sym("v")],
                    sym("wlo"),
                    vec![sym("val->i64"), sym("lo_v")],
                    sym("whi"),
                    vec![sym("val->i64"), sym("hi_v")],
                    sym("wmn"),
                    vec![sym("val->i64"), sym("mn_v")],
                    sym("wmx"),
                    vec![sym("val->i64"), sym("mx_v")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wv"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], -5], 248],
                            184
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("wv")]
                ],
                vec![
                    sym("$x12"),
                    vec![
                        sym("and"),
                        vec![sym("or"), vec![sym("or"), sym("wlo"), sym("whi")], vec![sym("or"), sym("wmn"), sym("wmx")]],
                        7
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("n"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], 3],
                        sym("lo"),
                        vec![sym("sar"), sym("wlo"), 3],
                        sym("hi"),
                        vec![sym("sar"), sym("whi"), 3],
                        sym("mn"),
                        vec![sym("sar"), sym("wmn"), 3],
                        sym("mx"),
                        vec![sym("sar"), sym("wmx"), 3]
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
                        sym("$x8"),
                        vec![
                            sym("nb"),
                            vec![sym("shr"), vec![sym("+"), vec![sym("-"), sym("hi"), sym("lo")], 7], 3],
                            sym("totb"),
                            vec![sym("and"), vec![sym("+"), sym("nb"), 23], -8],
                            sym("cur"),
                            vec![sym("hp-get")],
                            sym("nxt"),
                            vec![sym("+"), sym("cur"), sym("totb")]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("u<"), sym("totb"), 262144],
                                vec![sym("u>="), sym("nxt"), sym("cur")],
                                vec![sym("u<="), sym("nxt"), vec![sym("hl-get")]]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                                vec![sym("hp-set"), sym("nxt")],
                                vec![sym("$x3"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 248], 8, sym("nb")],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("nb"), 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("nxt")], -8, 0]
                                ],
                                vec![
                                    sym("tailcall"),
                                    "rt_w1d_i32_mask_range_run",
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("wv"), 11]],
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]],
                                    sym("lo"),
                                    sym("hi"),
                                    sym("mn"),
                                    sym("mx"),
                                    vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]
                                ]
                            ]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_i32_mask_range_slow",
                            sym("v"),
                            sym("lo"),
                            sym("hi"),
                            sym("mn"),
                            sym("mx"),
                            sym("nb")
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f64_mask_range",
            10,
            vec![
                vec![sym("vp"), sym("ptr")],
                vec![sym("mp"), sym("ptr")],
                vec![sym("dp"), sym("ptr")],
                vec![sym("lo"), sym("i64")],
                vec![sym("vn"), sym("i64")],
                vec![sym("nb"), sym("i64")],
                vec![sym("mn"), sym("f64")],
                vec![sym("mx"), sym("f64")]
            ],
            vec![
                sym("tailcall"),
                "rt_w1x_f64_mask_range_avx",
                sym("vp"),
                sym("mp"),
                sym("dp"),
                sym("lo"),
                sym("vn"),
                sym("nb"),
                sym("mn"),
                sym("mx")
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("x"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0]],
                    vec![
                        sym("ok"),
                        sym("i64"),
                        vec![
                            sym("and"),
                            vec![sym("select"), vec![sym("f>="), sym("x"), sym("mn")], 1, 0],
                            vec![sym("select"), vec![sym("f<="), sym("x"), sym("mx")], 1, 0]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("ow"), vec![sym("$x20"), sym("ow"), sym("ok"), sym("tz")]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("x"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0]]],
                vec![
                    sym("set!"),
                    sym("ob"),
                    vec![
                        sym("$x20"),
                        sym("ob"),
                        vec![
                            sym("and"),
                            vec![sym("select"), vec![sym("f>="), sym("x"), sym("mn")], 1, 0],
                            vec![sym("select"), vec![sym("f<="), sym("x"), sym("mx")], 1, 0]
                        ],
                        sym("tz")
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f64_mask_lt",
            10,
            vec![
                vec![sym("vp"), sym("ptr")],
                vec![sym("mp"), sym("ptr")],
                vec![sym("dp"), sym("ptr")],
                vec![sym("lo"), sym("i64")],
                vec![sym("vn"), sym("i64")],
                vec![sym("nb"), sym("i64")],
                vec![sym("mx"), sym("f64")]
            ],
            vec![
                sym("tailcall"),
                "rt_w1x_f64_mask_lt_avx",
                sym("vp"),
                sym("mp"),
                sym("dp"),
                sym("lo"),
                sym("vn"),
                sym("nb"),
                sym("mx")
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("ok"),
                    vec![
                        sym("select"),
                        vec![sym("f<"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0], sym("mx")],
                        1,
                        0
                    ]
                ],
                vec![sym("set!"), sym("ow"), vec![sym("$x20"), sym("ow"), sym("ok"), sym("tz")]]
            ],
            vec![
                sym("set!"),
                sym("ob"),
                vec![
                    sym("$x20"),
                    sym("ob"),
                    vec![
                        sym("select"),
                        vec![sym("f<"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0], sym("mx")],
                        1,
                        0
                    ],
                    sym("tz")
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f64_mask_gt",
            10,
            vec![
                vec![sym("vp"), sym("ptr")],
                vec![sym("mp"), sym("ptr")],
                vec![sym("dp"), sym("ptr")],
                vec![sym("lo"), sym("i64")],
                vec![sym("vn"), sym("i64")],
                vec![sym("nb"), sym("i64")],
                vec![sym("mn"), sym("f64")]
            ],
            vec![
                sym("tailcall"),
                "rt_w1x_f64_mask_gt_avx",
                sym("vp"),
                sym("mp"),
                sym("dp"),
                sym("lo"),
                sym("vn"),
                sym("nb"),
                sym("mn")
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("ok"),
                    vec![
                        sym("select"),
                        vec![sym("f>"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0], sym("mn")],
                        1,
                        0
                    ]
                ],
                vec![sym("set!"), sym("ow"), vec![sym("$x20"), sym("ow"), sym("ok"), sym("tz")]]
            ],
            vec![
                sym("set!"),
                sym("ob"),
                vec![
                    sym("$x20"),
                    sym("ob"),
                    vec![
                        sym("select"),
                        vec![sym("f>"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0], sym("mn")],
                        1,
                        0
                    ],
                    sym("tz")
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f64_mask_filter_slow",
            vec![
                vec![sym("v"), sym("val")],
                vec![sym("mask"), sym("val")],
                vec![sym("lo"), sym("i64")],
                vec![sym("vn"), sym("i64")],
                vec![sym("nb"), sym("i64")],
                vec![sym("op"), sym("i64")],
                vec![sym("mn"), sym("f64")],
                vec![sym("mx"), sym("f64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, sym("nb")]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("totb"),
                        vec![sym("and"), vec![sym("+"), sym("nb"), 23], -8],
                        sym("p"),
                        vec![sym("call"), "rt_alloc", sym("totb")]
                    ],
                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                    vec![
                        sym("vp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("v")], 11]]
                    ],
                    vec![
                        sym("mp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("mask")], 11]]
                    ],
                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]]]
                ],
                vec![sym("$x3"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 248], 8, sym("nb")],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("nb"), 0],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("p"), vec![sym("-"), sym("totb"), 8]]],
                        0,
                        0
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 0],
                    vec![
                        sym("call-void"),
                        "rt_w1d_f64_mask_range",
                        sym("vp"),
                        sym("mp"),
                        sym("dp"),
                        sym("lo"),
                        sym("vn"),
                        sym("nb"),
                        sym("mn"),
                        sym("mx")
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("op"), 1],
                        vec![
                            sym("call-void"),
                            "rt_w1d_f64_mask_lt",
                            sym("vp"),
                            sym("mp"),
                            sym("dp"),
                            sym("lo"),
                            sym("vn"),
                            sym("nb"),
                            sym("mx")
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1d_f64_mask_gt",
                            sym("vp"),
                            sym("mp"),
                            sym("dp"),
                            sym("lo"),
                            sym("vn"),
                            sym("nb"),
                            sym("mn")
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
            ]
        ]
    ]
}

/// Compact Group E bytes, vector, and SIMD routines (part 19).
// local
fn xa_air_rt_w1d_bgrp_19() -> Val {
    vec![vec![
        sym("routine"),
        "rt_b_f64_vec_mask_filter",
        vec![
            vec![sym("v"), sym("val")],
            vec![sym("mask"), sym("val")],
            vec![sym("lo_v"), sym("val")],
            vec![sym("op_v"), sym("val")],
            vec![sym("mn_v"), sym("val")],
            vec![sym("mx_v"), sym("val")]
        ],
        sym("val"),
        vec![
            sym("$x9"),
            vec![
                sym("wv"),
                vec![sym("val->i64"), sym("v")],
                sym("wm"),
                vec![sym("val->i64"), sym("mask")],
                sym("wlo"),
                vec![sym("val->i64"), sym("lo_v")],
                sym("wop"),
                vec![sym("val->i64"), sym("op_v")]
            ],
            vec![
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
            ],
            vec![
                sym("$x16"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), sym("wm"), 7], 5],
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wm")], -5], 248],
                        248
                    ]
                ],
                "rt_w1d_err_not_u8v_val",
                sym("wm")
            ],
            vec![
                sym("$x12"),
                vec![sym("and"), vec![sym("or"), sym("wlo"), sym("wop")], 7],
                vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("mn"), sym("f64"), vec![sym("call"), "rt_w1d_val_to_f64", sym("mn_v")]],
                    vec![sym("mx"), sym("f64"), vec![sym("call"), "rt_w1d_val_to_f64", sym("mx_v")]],
                    vec![
                        sym("$x2"),
                        sym("vn"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wv")], 3],
                        sym("nb"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wm")], 3],
                        sym("lo"),
                        vec![sym("sar"), sym("wlo"), 3],
                        sym("op"),
                        vec![sym("sar"), sym("wop"), 3]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("<"), sym("lo"), 0],
                        vec![sym(">"), sym("lo"), sym("vn")],
                        vec![sym("<"), sym("op"), 0],
                        vec![sym(">"), sym("op"), 2]
                    ],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("totb"),
                        vec![sym("and"), vec![sym("+"), sym("nb"), 23], -8],
                        sym("cur"),
                        vec![sym("hp-get")],
                        sym("nxt"),
                        vec![sym("+"), sym("cur"), sym("totb")]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![sym("u<"), sym("totb"), 262144],
                            vec![sym("u>="), sym("nxt"), sym("cur")],
                            vec![sym("u<="), sym("nxt"), vec![sym("hl-get")]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]],
                                vec![sym("vp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("wv"), 11]]],
                                vec![sym("mp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("wm"), 11]]],
                                vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), 16]]]
                            ],
                            vec![sym("hp-set"), sym("nxt")],
                            vec![sym("$x3"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 248], 8, sym("nb")],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("nb"), 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("nxt")], -8, 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("op"), 0],
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_f64_mask_range",
                                    sym("vp"),
                                    sym("mp"),
                                    sym("dp"),
                                    sym("lo"),
                                    sym("vn"),
                                    sym("nb"),
                                    sym("mn"),
                                    sym("mx")
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("op"), 1],
                                    vec![
                                        sym("call-void"),
                                        "rt_w1d_f64_mask_lt",
                                        sym("vp"),
                                        sym("mp"),
                                        sym("dp"),
                                        sym("lo"),
                                        sym("vn"),
                                        sym("nb"),
                                        sym("mx")
                                    ],
                                    vec![
                                        sym("call-void"),
                                        "rt_w1d_f64_mask_gt",
                                        sym("vp"),
                                        sym("mp"),
                                        sym("dp"),
                                        sym("lo"),
                                        sym("vn"),
                                        sym("nb"),
                                        sym("mn")
                                    ]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("cur"), 5]]]
                        ]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1d_f64_mask_filter_slow",
                        sym("v"),
                        sym("mask"),
                        sym("lo"),
                        sym("vn"),
                        sym("nb"),
                        sym("op"),
                        sym("mn"),
                        sym("mx")
                    ]
                ]
            ]
        ]
    ], vec![sym("routine"), "rt_b_f64_vec_mask_dot", vec![
        vec![sym("a"), sym("val")],
        vec![sym("b"), sym("val")],
        vec![sym("mask"), sym("val")],
        vec![sym("lo_v"), sym("val")]
    ], sym("val"), vec![
        sym("$x9"),
        vec![
            sym("wa"),
            vec![sym("val->i64"), sym("a")],
            sym("wb"),
            vec![sym("val->i64"), sym("b")],
            sym("wm"),
            vec![sym("val->i64"), sym("mask")],
            sym("wlo"),
            vec![sym("val->i64"), sym("lo_v")]
        ],
        vec![
            sym("$x16"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), sym("wa"), 7], 5],
                vec![
                    sym("!="),
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], -5], 248],
                    56
                ],
                vec![sym("!="), vec![sym("and"), sym("wb"), 7], 5],
                vec![
                    sym("!="),
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], -5], 248],
                    56
                ]
            ],
            "rt_w1d_err_not_f64v_val",
            sym("wa")
        ],
        vec![
            sym("$x16"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), sym("wm"), 7], 5],
                vec![
                    sym("!="),
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wm")], -5], 248],
                    248
                ]
            ],
            "rt_w1d_err_not_u8v_val",
            sym("wm")
        ],
        vec![
            sym("if"),
            vec![sym("!="), vec![sym("and"), sym("wlo"), 7], 0],
            vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        vec![
            sym("$x9"),
            vec![
                sym("na"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], 3],
                sym("nb_v"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], 3],
                sym("nb"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wm")], 3],
                sym("lo"),
                vec![sym("sar"), sym("wlo"), 3]
            ],
            vec![sym("if"), vec![sym("<"), sym("lo"), 0], vec![sym("tailcall"), "rt_prim_oob_val"]],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, sym("nb")]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("wa"), 11]]],
                    vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("wb"), 11]]],
                    vec![sym("mp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("wm"), 11]]],
                    vec![
                        sym("$x2"),
                        sym("lim"),
                        vec![sym("select"), vec![sym("<"), sym("na"), sym("nb_v")], sym("na"), sym("nb_v")],
                        sym("nb8"),
                        vec![sym("and"), sym("nb"), -8],
                        sym("bi"),
                        0
                    ],
                    vec![sym("acc"), sym("f64"), 0.0]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("<="), sym("lo"), sym("lim")],
                        vec![sym("<="), vec![sym("shl"), sym("nb8"), 3], vec![sym("-"), sym("lim"), sym("lo")]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("acc0"), sym("f64"), 0.0], vec![sym("acc1"), sym("f64"), 0.0]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("bi"), sym("nb8")],
                            vec![
                                sym("$x9"),
                                vec![sym("mw"), vec![sym("$x6"), vec![sym("+"), vec![sym("ptr->i64"), sym("mp")], sym("bi")], 0]],
                                vec![
                                    sym("$x12"),
                                    sym("mw"),
                                    vec![
                                        sym("$x9"),
                                        vec![sym("base"), vec![sym("+"), sym("lo"), vec![sym("shl"), sym("bi"), 3]]],
                                        vec![
                                            sym("while"),
                                            vec![sym("!="), sym("mw"), 0],
                                            vec![
                                                sym("$x8"),
                                                vec![
                                                    sym("tz0"),
                                                    vec![sym("ctz"), sym("mw")],
                                                    sym("m1"),
                                                    vec![sym("and"), sym("mw"), vec![sym("-"), sym("mw"), 1]],
                                                    sym("i0"),
                                                    vec![sym("+"), sym("base"), sym("tz0")]
                                                ],
                                                vec![sym("set!"), sym("acc0"), vec![83, sym("acc0"), sym("i0")]],
                                                vec![sym("$x13"), sym("m1"), vec![sym("break")]],
                                                vec![
                                                    sym("$x8"),
                                                    vec![sym("tz1"), vec![sym("ctz"), sym("m1")], sym("i1"), vec![sym("+"), sym("base"), sym("tz1")]],
                                                    vec![
                                                        sym("$x10"),
                                                        sym("acc1"),
                                                        vec![83, sym("acc1"), sym("i1")],
                                                        sym("mw"),
                                                        vec![sym("and"), sym("m1"), vec![sym("-"), sym("m1"), 1]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("$x23"), sym("bi"), 8]
                        ],
                        vec![sym("set!"), sym("acc"), vec![sym("fadd"), sym("acc0"), sym("acc1")]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("bi"), sym("nb8")],
                        vec![
                            sym("$x9"),
                            vec![sym("mw"), vec![sym("$x6"), vec![sym("+"), vec![sym("ptr->i64"), sym("mp")], sym("bi")], 0]],
                            vec![
                                sym("$x12"),
                                sym("mw"),
                                vec![
                                    sym("$x9"),
                                    vec![sym("base"), vec![sym("+"), sym("lo"), vec![sym("shl"), sym("bi"), 3]]],
                                    vec![
                                        sym("while"),
                                        vec![sym("!="), sym("mw"), 0],
                                        vec![
                                            sym("$x8"),
                                            vec![sym("tz"), vec![sym("ctz"), sym("mw")], sym("idx"), vec![sym("+"), sym("base"), sym("tz")]],
                                            vec![sym("if"), vec![sym("u>="), sym("idx"), sym("lim")], vec![sym("tailcall"), "rt_prim_oob_val"]],
                                            vec![
                                                sym("$x10"),
                                                sym("acc"),
                                                vec![83, sym("acc"), sym("idx")],
                                                sym("mw"),
                                                vec![sym("and"), sym("mw"), vec![sym("-"), sym("mw"), 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("$x23"), sym("bi"), 8]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("bi"), sym("nb")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("mb"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("loadx"), sym("i8"), sym("mp"), sym("bi"), 1, 0]]
                            ]
                        ],
                        vec![
                            sym("$x12"),
                            sym("mb"),
                            vec![
                                sym("$x9"),
                                vec![sym("base"), vec![sym("+"), sym("lo"), vec![sym("shl"), sym("bi"), 3]]],
                                vec![
                                    sym("while"),
                                    vec![sym("!="), sym("mb"), 0],
                                    vec![
                                        sym("$x8"),
                                        vec![sym("tz"), vec![sym("ctz"), sym("mb")], sym("idx"), vec![sym("+"), sym("base"), sym("tz")]],
                                        vec![sym("if"), vec![sym("u>="), sym("idx"), sym("lim")], vec![sym("tailcall"), "rt_prim_oob_val"]],
                                        vec![
                                            sym("$x10"),
                                            sym("acc"),
                                            vec![83, sym("acc"), sym("idx")],
                                            sym("mb"),
                                            vec![sym("and"), sym("mb"), vec![sym("-"), sym("mb"), 1]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("bi"), vec![sym("+"), sym("bi"), 1]]
                ],
                vec![sym("tailcall"), "rt_f64_box", sym("acc")]
            ]
        ]
    ]]]
}

/// Compact Group E bytes, vector, and SIMD routines (part 20).
// local
fn xa_air_rt_w1d_bgrp_20() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_f32_dot32_sc",
            vec![vec![sym("qp"), sym("i64")], vec![sym("rp"), sym("i64")], vec![sym("dim"), sym("i64")]],
            sym("->"),
            vec![sym("f64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("acc"), sym("ptr"), vec![sym("alloca"), 128]],
                    vec![sym("pq"), sym("ptr"), vec![sym("i64->ptr"), sym("qp")]],
                    vec![sym("pr"), sym("ptr"), vec![sym("i64->ptr"), sym("rp")]],
                    vec![sym("$x2"), sym("lim16"), vec![sym("and"), sym("dim"), -16], sym("j"), 0, sym("k"), 0],
                    vec![sym("d"), sym("f64"), vec![sym("f"), 0.0]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("j"), 16],
                    vec![sym("storex"), sym("f64"), sym("acc"), sym("j"), 8, 0, vec![sym("f"), 0.0]],
                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("lim16")],
                    vec![sym("set!"), sym("j"), 0],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("j"), 16],
                        vec![
                            sym("storex"),
                            sym("f64"),
                            sym("acc"),
                            sym("j"),
                            8,
                            0,
                            vec![
                                sym("f32->f64"),
                                vec![
                                    sym("f64->f32"),
                                    vec![
                                        sym("fma"),
                                        vec![sym("f32->f64"), vec![sym("loadx"), sym("f32"), sym("pq"), sym("j"), 4, 0]],
                                        vec![sym("f32->f64"), vec![sym("loadx"), sym("f32"), sym("pr"), sym("j"), 4, 0]],
                                        vec![sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8, 0]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                    ],
                    vec![
                        sym("$x10"),
                        sym("pq"),
                        vec![sym("ptr+"), sym("pq"), 64],
                        sym("pr"),
                        vec![sym("ptr+"), sym("pr"), 64]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 16]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<="), vec![sym("+"), sym("k"), 8], sym("dim")],
                    vec![
                        sym("progn"),
                        vec![sym("set!"), sym("j"), 0],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("j"), 8],
                            vec![
                                sym("storex"),
                                sym("f64"),
                                sym("acc"),
                                sym("j"),
                                8,
                                0,
                                vec![
                                    sym("f32->f64"),
                                    vec![
                                        sym("f64->f32"),
                                        vec![
                                            sym("fma"),
                                            vec![sym("f32->f64"), vec![sym("loadx"), sym("f32"), sym("pq"), sym("j"), 4, 0]],
                                            vec![sym("f32->f64"), vec![sym("loadx"), sym("f32"), sym("pr"), sym("j"), 4, 0]],
                                            vec![sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8, 0]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                        ],
                        vec![
                            sym("$x10"),
                            sym("pq"),
                            vec![sym("ptr+"), sym("pq"), 32],
                            sym("pr"),
                            vec![sym("ptr+"), sym("pr"), 32]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                    ]
                ],
                vec![sym("set!"), sym("j"), 0],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("j"), 8],
                    vec![
                        sym("storex"),
                        sym("f64"),
                        sym("acc"),
                        sym("j"),
                        8,
                        0,
                        vec![
                            sym("f32->f64"),
                            vec![
                                sym("f64->f32"),
                                vec![
                                    sym("fadd"),
                                    vec![sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8, 0],
                                    vec![sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8, 64]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                ],
                vec![
                    sym("set!"),
                    sym("d"),
                    vec![
                        sym("fadd"),
                        vec![
                            sym("fadd"),
                            vec![
                                sym("fadd"),
                                vec![sym("load"), sym("f64"), sym("acc"), 0],
                                vec![sym("load"), sym("f64"), sym("acc"), 32]
                            ],
                            vec![
                                sym("fadd"),
                                vec![sym("load"), sym("f64"), sym("acc"), 16],
                                vec![sym("load"), sym("f64"), sym("acc"), 48]
                            ]
                        ],
                        vec![
                            sym("fadd"),
                            vec![
                                sym("fadd"),
                                vec![sym("load"), sym("f64"), sym("acc"), 8],
                                vec![sym("load"), sym("f64"), sym("acc"), 40]
                            ],
                            vec![
                                sym("fadd"),
                                vec![sym("load"), sym("f64"), sym("acc"), 24],
                                vec![sym("load"), sym("f64"), sym("acc"), 56]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("dim")],
                    vec![
                        sym("set!"),
                        sym("d"),
                        vec![
                            sym("fadd"),
                            sym("d"),
                            vec![
                                sym("fmul"),
                                vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pq"), 0]],
                                vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pr"), 0]]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("pq"), vec![sym("ptr+"), sym("pq"), 4]],
                    vec![sym("set!"), sym("pr"), vec![sym("ptr+"), sym("pr"), 4]],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ],
                vec![sym("ret"), sym("d")]
            ]
        ]
    ]
}

/// Compact Group E bytes, vector, and SIMD routines (part 21).
// local
fn xa_air_rt_w1d_bgrp_21() -> Val {
    vec![vec![sym("routine"), "rt_w1d_f32_dots", vec![
        vec![sym("qp"), sym("i64")],
        vec![sym("fp"), sym("i64")],
        vec![sym("dim"), sym("i64")],
        vec![sym("rs"), sym("i64")],
        vec![sym("idp"), sym("i64")],
        vec![sym("start"), sym("i64")],
        vec![sym("cnt"), sym("i64")],
        vec![sym("op"), sym("i64")]
    ], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![sym("impl"), vec![sym("x86-64"), vec![sym("$x9"), vec![
        sym("has"),
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
        sym("rb4"),
        vec![sym("shl"), sym("rs"), 2],
        sym("lim16"),
        vec![sym("and"), sym("dim"), -16],
        sym("i"),
        0
    ], vec![
        sym("if"),
        vec![sym("=="), sym("has"), 0],
        vec![
            sym("progn"),
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("cnt")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("r"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("idp"), 0],
                                vec![sym("+"), sym("start"), sym("i")],
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("loadx"), sym("i32"), vec![sym("i64->ptr"), sym("idp")], sym("i"), 4, 0]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("storex"),
                        sym("f64"),
                        vec![sym("i64->ptr"), sym("op")],
                        sym("i"),
                        8,
                        0,
                        vec![
                            sym("call"),
                            "rt_w1d_f32_dot32_sc",
                            sym("qp"),
                            vec![sym("+"), sym("fp"), vec![sym("*"), sym("r"), sym("rb4")]],
                            sym("dim")
                        ]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ],
            vec![sym("ret")]
        ]
    ], vec![
        sym("$x16"),
        vec![sym("=="), sym("idp"), 0],
        "rt_w1d_f32_dots_seq_x64",
        sym("qp"),
        vec![sym("+"), sym("fp"), vec![sym("*"), sym("start"), sym("rb4")]],
        sym("dim"),
        sym("rb4"),
        sym("cnt"),
        sym("op")
    ], vec![
        sym("while"),
        vec![sym("<"), sym("i"), sym("cnt")],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("$x2"),
                    sym("i1"),
                    vec![
                        sym("select"),
                        vec![sym("<"), vec![sym("+"), sym("i"), 1], sym("cnt")],
                        vec![sym("+"), sym("i"), 1],
                        sym("i")
                    ],
                    sym("i2"),
                    vec![
                        sym("select"),
                        vec![sym("<"), vec![sym("+"), sym("i"), 2], sym("cnt")],
                        vec![sym("+"), sym("i"), 2],
                        sym("i1")
                    ],
                    sym("i3"),
                    vec![
                        sym("select"),
                        vec![sym("<"), vec![sym("+"), sym("i"), 3], sym("cnt")],
                        vec![sym("+"), sym("i"), 3],
                        sym("i2")
                    ]
                ],
                vec![-72, sym("r0"), sym("i"), sym("r1"), sym("i1"), sym("r2"), sym("i2"), sym("r3"), sym("i3")],
                vec![-73, sym("pa"), sym("r0"), sym("pb"), sym("r1"), sym("pc"), sym("r2"), sym("pd"), sym("r3")],
                vec![sym("pq"), sym("ptr"), vec![sym("i64->ptr"), sym("qp")]],
                vec![
                    sym("a0"),
                    vec![sym("vec"), sym("f32"), 8],
                    vec![sym("vzero"), vec![sym("vec"), sym("f32"), 8]]
                ],
                vec![
                    sym("a1"),
                    vec![sym("vec"), sym("f32"), 8],
                    vec![sym("vzero"), vec![sym("vec"), sym("f32"), 8]]
                ],
                vec![
                    sym("b0"),
                    vec![sym("vec"), sym("f32"), 8],
                    vec![sym("vzero"), vec![sym("vec"), sym("f32"), 8]]
                ],
                vec![
                    sym("b1"),
                    vec![sym("vec"), sym("f32"), 8],
                    vec![sym("vzero"), vec![sym("vec"), sym("f32"), 8]]
                ],
                vec![
                    sym("c0"),
                    vec![sym("vec"), sym("f32"), 8],
                    vec![sym("vzero"), vec![sym("vec"), sym("f32"), 8]]
                ],
                vec![
                    sym("c1"),
                    vec![sym("vec"), sym("f32"), 8],
                    vec![sym("vzero"), vec![sym("vec"), sym("f32"), 8]]
                ],
                vec![
                    sym("d0"),
                    vec![sym("vec"), sym("f32"), 8],
                    vec![sym("vzero"), vec![sym("vec"), sym("f32"), 8]]
                ],
                vec![
                    sym("d1"),
                    vec![sym("vec"), sym("f32"), 8],
                    vec![sym("vzero"), vec![sym("vec"), sym("f32"), 8]]
                ],
                vec![sym("k"), sym("i64"), 0],
                vec![sym("da"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("db"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("dc"), sym("f64"), vec![sym("f"), 0.0]],
                vec![sym("dd"), sym("f64"), vec![sym("f"), 0.0]]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("k"), sym("lim16")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("q0"),
                            vec![sym("vec"), sym("f32"), 8],
                            vec![sym("vload"), vec![sym("vec"), sym("f32"), 8], sym("pq"), 0]
                        ],
                        vec![
                            sym("q1"),
                            vec![sym("vec"), sym("f32"), 8],
                            vec![sym("vload"), vec![sym("vec"), sym("f32"), 8], sym("pq"), 32]
                        ]
                    ],
                    vec![
                        -53,
                        sym("a0"),
                        sym("a1"),
                        sym("pa"),
                        sym("b0"),
                        sym("b1"),
                        sym("pb"),
                        sym("c0"),
                        sym("c1"),
                        sym("pc"),
                        sym("d0"),
                        sym("d1"),
                        sym("pd")
                    ]
                ],
                vec![
                    sym("$x10"),
                    sym("pq"),
                    vec![sym("ptr+"), sym("pq"), 64],
                    sym("pa"),
                    vec![sym("ptr+"), sym("pa"), 64],
                    sym("pb"),
                    vec![sym("ptr+"), sym("pb"), 64],
                    sym("pc"),
                    vec![sym("ptr+"), sym("pc"), 64],
                    sym("pd"),
                    vec![sym("ptr+"), sym("pd"), 64]
                ],
                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 16]]
            ],
            vec![
                sym("if"),
                vec![sym("<="), vec![sym("+"), sym("k"), 8], sym("dim")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("q0"),
                            vec![sym("vec"), sym("f32"), 8],
                            vec![sym("vload"), vec![sym("vec"), sym("f32"), 8], sym("pq"), 0]
                        ]
                    ],
                    vec![-76, sym("a0"), sym("pa"), sym("b0"), sym("pb"), sym("c0"), sym("pc"), sym("d0"), sym("pd")],
                    vec![
                        sym("$x10"),
                        sym("pq"),
                        vec![sym("ptr+"), sym("pq"), 32],
                        sym("pa"),
                        vec![sym("ptr+"), sym("pa"), 32],
                        sym("pb"),
                        vec![sym("ptr+"), sym("pb"), 32],
                        sym("pc"),
                        vec![sym("ptr+"), sym("pc"), 32],
                        sym("pd"),
                        vec![sym("ptr+"), sym("pd"), 32]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        -52,
                        sym("sa"),
                        sym("a0"),
                        sym("a1"),
                        sym("wa"),
                        sym("la"),
                        sym("ha"),
                        sym("sb"),
                        sym("b0"),
                        sym("b1"),
                        sym("wb"),
                        sym("lb"),
                        sym("hb"),
                        sym("sc"),
                        sym("c0"),
                        sym("c1"),
                        sym("wc"),
                        sym("lc"),
                        sym("hc"),
                        sym("sd"),
                        sym("d0"),
                        sym("d1"),
                        sym("wd"),
                        sym("ld"),
                        sym("hd")
                    ]
                ],
                vec![sym("vzeroupper")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("hva"), vec![sym("vec"), sym("f64"), 2], vec![sym("vadd"), sym("la"), sym("ha")]],
                        vec![sym("hvb"), vec![sym("vec"), sym("f64"), 2], vec![sym("vadd"), sym("lb"), sym("hb")]],
                        vec![sym("hvc"), vec![sym("vec"), sym("f64"), 2], vec![sym("vadd"), sym("lc"), sym("hc")]],
                        vec![sym("hvd"), vec![sym("vec"), sym("f64"), 2], vec![sym("vadd"), sym("ld"), sym("hd")]]
                    ],
                    vec![
                        -74,
                        sym("da"),
                        sym("hva"),
                        sym("db"),
                        sym("hvb"),
                        sym("dc"),
                        sym("hvc"),
                        sym("dd"),
                        sym("hvd")
                    ]
                ]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("k"), sym("dim")],
                vec![
                    sym("let"),
                    vec![vec![sym("qv"), sym("f64"), vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pq"), 0]]]],
                    vec![-67, sym("da"), sym("pa"), sym("db"), sym("pb"), sym("dc"), sym("pc"), sym("dd"), sym("pd")]
                ],
                vec![
                    sym("$x10"),
                    sym("pq"),
                    vec![sym("ptr+"), sym("pq"), 4],
                    sym("pa"),
                    vec![sym("ptr+"), sym("pa"), 4],
                    sym("pb"),
                    vec![sym("ptr+"), sym("pb"), 4],
                    sym("pc"),
                    vec![sym("ptr+"), sym("pc"), 4],
                    sym("pd"),
                    vec![sym("ptr+"), sym("pd"), 4]
                ],
                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
            ],
            vec![sym("storex"), sym("f64"), vec![sym("i64->ptr"), sym("op")], sym("i3"), 8, 0, sym("dd")],
            vec![sym("storex"), sym("f64"), vec![sym("i64->ptr"), sym("op")], sym("i2"), 8, 0, sym("dc")],
            vec![sym("storex"), sym("f64"), vec![sym("i64->ptr"), sym("op")], sym("i1"), 8, 0, sym("db")],
            vec![sym("storex"), sym("f64"), vec![sym("i64->ptr"), sym("op")], sym("i"), 8, 0, sym("da")],
            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 4]]
        ]
    ], vec![sym("ret")]]], vec![104], vec![
        sym("aarch64"),
        vec![
            sym("$x9"),
            vec![
                sym("rb4"),
                vec![sym("shl"), sym("rs"), 2],
                sym("lim16"),
                vec![sym("and"), sym("dim"), -16],
                sym("i"),
                0
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("cnt")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("r"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("idp"), 0],
                                vec![sym("+"), sym("start"), sym("i")],
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("loadx"), sym("i32"), vec![sym("i64->ptr"), sym("idp")], sym("i"), 4, 0]
                                ]
                            ]
                        ],
                        vec![
                            sym("pa"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("fp"), vec![sym("*"), sym("r"), sym("rb4")]]]
                        ],
                        vec![sym("pq"), sym("ptr"), vec![sym("i64->ptr"), sym("qp")]],
                        vec![
                            sym("n0"),
                            vec![sym("vec"), sym("f32"), 4],
                            vec![sym("vzero"), vec![sym("vec"), sym("f32"), 4]]
                        ],
                        vec![
                            sym("n1"),
                            vec![sym("vec"), sym("f32"), 4],
                            vec![sym("vzero"), vec![sym("vec"), sym("f32"), 4]]
                        ],
                        vec![
                            sym("n2"),
                            vec![sym("vec"), sym("f32"), 4],
                            vec![sym("vzero"), vec![sym("vec"), sym("f32"), 4]]
                        ],
                        vec![
                            sym("n3"),
                            vec![sym("vec"), sym("f32"), 4],
                            vec![sym("vzero"), vec![sym("vec"), sym("f32"), 4]]
                        ],
                        vec![sym("k"), sym("i64"), 0],
                        vec![sym("d"), sym("f64"), vec![sym("f"), 0.0]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("lim16")],
                        vec![-62, sym("n0"), 0, sym("n1"), 16, sym("n2"), 32, sym("n3"), 48],
                        vec![
                            sym("$x10"),
                            sym("pq"),
                            vec![sym("ptr+"), sym("pq"), 64],
                            sym("pa"),
                            vec![sym("ptr+"), sym("pa"), 64]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 16]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<="), vec![sym("+"), sym("k"), 8], sym("dim")],
                        vec![
                            sym("progn"),
                            vec![-62, sym("n0"), 0, sym("n1"), 16],
                            vec![
                                sym("$x10"),
                                sym("pq"),
                                vec![sym("ptr+"), sym("pq"), 32],
                                sym("pa"),
                                vec![sym("ptr+"), sym("pa"), 32]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("lo"), vec![sym("vec"), sym("f32"), 4], vec![sym("vadd"), sym("n0"), sym("n2")]],
                            vec![sym("hi"), vec![sym("vec"), sym("f32"), 4], vec![sym("vadd"), sym("n1"), sym("n3")]],
                            vec![
                                sym("w01"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![
                                    sym("vadd"),
                                    vec![
                                        sym("vwiden"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vget"), vec![sym("vec"), sym("f32"), 2], sym("lo"), 0]
                                    ],
                                    vec![
                                        sym("vwiden"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vget"), vec![sym("vec"), sym("f32"), 2], sym("hi"), 0]
                                    ]
                                ]
                            ],
                            vec![
                                sym("w23"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![
                                    sym("vadd"),
                                    vec![
                                        sym("vwiden"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vget"), vec![sym("vec"), sym("f32"), 2], sym("lo"), 1]
                                    ],
                                    vec![
                                        sym("vwiden"),
                                        vec![sym("vec"), sym("f64"), 2],
                                        vec![sym("vget"), vec![sym("vec"), sym("f32"), 2], sym("hi"), 1]
                                    ]
                                ]
                            ],
                            vec![sym("h"), vec![sym("vec"), sym("f64"), 2], vec![sym("vadd"), sym("w01"), sym("w23")]]
                        ],
                        vec![-74, sym("d"), sym("h")]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("dim")],
                        vec![
                            sym("$x10"),
                            sym("d"),
                            vec![
                                sym("fadd"),
                                sym("d"),
                                vec![
                                    sym("fmul"),
                                    vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pq"), 0]],
                                    vec![sym("f32->f64"), vec![sym("load"), sym("f32"), sym("pa"), 0]]
                                ]
                            ],
                            sym("pq"),
                            vec![sym("ptr+"), sym("pq"), 4],
                            sym("pa"),
                            vec![sym("ptr+"), sym("pa"), 4]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ],
                    vec![sym("storex"), sym("f64"), vec![sym("i64->ptr"), sym("op")], sym("i"), 8, 0, sym("d")],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ]
            ],
            vec![sym("ret")]
        ]
    ], vec![
        sym("portable"),
        vec![
            sym("$x9"),
            vec![sym("rb4"), vec![sym("shl"), sym("rs"), 2], sym("i"), 0],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("cnt")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("r"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("idp"), 0],
                                vec![sym("+"), sym("start"), sym("i")],
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("loadx"), sym("i32"), vec![sym("i64->ptr"), sym("idp")], sym("i"), 4, 0]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("storex"),
                        sym("f64"),
                        vec![sym("i64->ptr"), sym("op")],
                        sym("i"),
                        8,
                        0,
                        vec![
                            sym("call"),
                            "rt_w1d_f32_dot32_sc",
                            sym("qp"),
                            vec![sym("+"), sym("fp"), vec![sym("*"), sym("r"), sym("rb4")]],
                            sym("dim")
                        ]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ],
            vec![sym("ret")]
        ]
    ]]]]
}

/// Compact Group E bytes, vector, and SIMD routines (part 22).
// local
fn xa_air_rt_w1d_bgrp_22() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_f32_dots_chk",
            vec![
                vec![sym("q"), sym("val")],
                vec![sym("fl"), sym("val")],
                vec![sym("dim_v"), sym("val")],
                vec![sym("rs_v"), sym("val")],
                vec![sym("cnt_v"), sym("val")],
                vec![sym("out"), sym("val")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("$x9"),
                vec![
                    sym("wq"),
                    vec![sym("val->i64"), sym("q")],
                    sym("wf"),
                    vec![sym("val->i64"), sym("fl")],
                    sym("wd"),
                    vec![sym("val->i64"), sym("dim_v")],
                    sym("wr"),
                    vec![sym("val->i64"), sym("rs_v")],
                    sym("wc"),
                    vec![sym("val->i64"), sym("cnt_v")],
                    sym("wo"),
                    vec![sym("val->i64"), sym("out")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wq"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wq")], -5], 248],
                            88
                        ]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_f32v", sym("wq")], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wf"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wf")], -5], 248],
                            88
                        ]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_f32v", sym("wf")], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wo"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wo")], -5], 248],
                            56
                        ]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_f64v", sym("wo")], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("$x12"),
                    vec![sym("and"), vec![sym("or"), sym("wd"), vec![sym("or"), sym("wr"), sym("wc")]], 7],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("dim"),
                        vec![sym("sar"), sym("wd"), 3],
                        sym("rs"),
                        vec![sym("sar"), sym("wr"), 3],
                        sym("cnt"),
                        vec![sym("sar"), sym("wc"), 3]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("dim"), 0],
                            vec![sym(">"), sym("dim"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wq")], 3]],
                            vec![sym("<"), sym("rs"), 0],
                            vec![sym(">"), sym("rs"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wf")], 3]],
                            vec![sym("<"), sym("cnt"), 0],
                            vec![sym(">"), sym("cnt"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wo")], 3]]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            vec![sym("+"), 1, vec![sym("*"), sym("cnt"), vec![sym("+"), sym("dim"), 1]]]
                        ]
                    ],
                    vec![sym("ret"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f32_dot_ids_chk",
            vec![
                vec![sym("fl"), sym("val")],
                vec![sym("dim_v"), sym("val")],
                vec![sym("rs_v"), sym("val")],
                vec![sym("ids"), sym("val")],
                vec![sym("off_v"), sym("val")],
                vec![sym("cnt_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("$x9"),
                vec![sym("wi"), vec![sym("val->i64"), sym("ids")], sym("wo"), vec![sym("val->i64"), sym("off_v")]],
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
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_i32v", sym("wi")], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wo"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("$x2"),
                            sym("dim"),
                            vec![sym("sar"), vec![sym("val->i64"), sym("dim_v")], 3],
                            sym("rs"),
                            vec![sym("sar"), vec![sym("val->i64"), sym("rs_v")], 3],
                            sym("cnt"),
                            vec![sym("sar"), vec![sym("val->i64"), sym("cnt_v")], 3],
                            sym("off"),
                            vec![sym("sar"), sym("wo"), 3],
                            sym("flen"),
                            vec![sym("$x6"), vec![sym("val->i64"), sym("fl")], 3]
                        ],
                        vec![sym("ip"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("wi"), 11]]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("off"), 0],
                            vec![sym(">"), sym("off"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wi")], 3]],
                            vec![
                                sym(">"),
                                vec![sym("+"), sym("off"), sym("cnt")],
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wi")], 3]
                            ]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("cnt")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("id"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("loadx"), sym("i32"), sym("ip"), vec![sym("+"), sym("off"), sym("i")], 4, 0]
                                    ]
                                ]
                            ],
                            vec![
                                sym("$x11"),
                                vec![
                                    sym("or"),
                                    vec![sym("<"), sym("id"), 0],
                                    vec![sym(">"), vec![sym("$x22"), sym("id"), sym("rs"), sym("dim")], sym("flen")]
                                ],
                                vec![sym("call-void"), "rt_prim_oob"],
                                vec![sym("ret"), 0]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("ret"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_f32_dot_rows_chk",
            vec![
                vec![sym("fl"), sym("val")],
                vec![sym("dim_v"), sym("val")],
                vec![sym("rs_v"), sym("val")],
                vec![sym("start_v"), sym("val")],
                vec![sym("cnt_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("$x9"),
                vec![sym("ws"), vec![sym("val->i64"), sym("start_v")]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("ws"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("dim"),
                        vec![sym("sar"), vec![sym("val->i64"), sym("dim_v")], 3],
                        sym("rs"),
                        vec![sym("sar"), vec![sym("val->i64"), sym("rs_v")], 3],
                        sym("cnt"),
                        vec![sym("sar"), vec![sym("val->i64"), sym("cnt_v")], 3],
                        sym("start"),
                        vec![sym("sar"), sym("ws"), 3],
                        sym("flen"),
                        vec![sym("$x6"), vec![sym("val->i64"), sym("fl")], 3]
                    ],
                    vec![
                        sym("$x11"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("start"), 0],
                            vec![sym(">"), sym("start"), sym("flen")],
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("cnt"), 0],
                                vec![
                                    sym(">"),
                                    vec![
                                        sym("$x22"),
                                        vec![sym("-"), vec![sym("+"), sym("start"), sym("cnt")], 1],
                                        sym("rs"),
                                        sym("dim")
                                    ],
                                    sym("flen")
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_prim_oob"],
                        vec![sym("ret"), 0]
                    ],
                    vec![sym("ret"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f32_vec_dot_batch",
            12,
            vec![
                vec![sym("q"), sym("val")],
                vec![sym("fl"), sym("val")],
                vec![sym("dim_v"), sym("val")],
                vec![sym("rs_v"), sym("val")],
                vec![sym("ids"), sym("val")],
                vec![sym("off_v"), sym("val")],
                vec![sym("cnt_v"), sym("val")],
                vec![sym("out"), sym("val")]
            ],
            vec![
                sym("call"),
                "rt_w1d_f32_dot_ids_chk",
                sym("fl"),
                sym("dim_v"),
                sym("rs_v"),
                sym("ids"),
                sym("off_v"),
                sym("cnt_v")
            ],
            vec![
                sym("+"),
                vec![sym("+"), vec![sym("val->i64"), sym("ids")], 11],
                vec![sym("shl"), vec![sym("sar"), vec![sym("val->i64"), sym("off_v")], 3], 2]
            ],
            0
        ],
        vec![
            sym("routine"),
            "rt_fbip_f32_vec_dot_batch",
            13,
            vec![
                vec![sym("q"), sym("val")],
                vec![sym("fl"), sym("val")],
                vec![sym("dim_v"), sym("val")],
                vec![sym("rs_v"), sym("val")],
                vec![sym("ids"), sym("val")],
                vec![sym("off_v"), sym("val")],
                vec![sym("cnt_v"), sym("val")],
                vec![sym("out"), sym("val")]
            ],
            vec![
                sym("call"),
                "rt_w1d_f32_dot_ids_chk",
                sym("fl"),
                sym("dim_v"),
                sym("rs_v"),
                sym("ids"),
                sym("off_v"),
                sym("cnt_v")
            ],
            vec![
                sym("+"),
                vec![sym("+"), vec![sym("val->i64"), sym("ids")], 11],
                vec![sym("shl"), vec![sym("sar"), vec![sym("val->i64"), sym("off_v")], 3], 2]
            ],
            0,
            vec![
                sym("tailcall"),
                "rt_b_f32_vec_dot_batch",
                sym("q"),
                sym("fl"),
                sym("dim_v"),
                sym("rs_v"),
                sym("ids"),
                sym("off_v"),
                sym("cnt_v"),
                sym("out")
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_f32_vec_dot_rows",
            12,
            vec![
                vec![sym("q"), sym("val")],
                vec![sym("fl"), sym("val")],
                vec![sym("dim_v"), sym("val")],
                vec![sym("rs_v"), sym("val")],
                vec![sym("start_v"), sym("val")],
                vec![sym("cnt_v"), sym("val")],
                vec![sym("out"), sym("val")]
            ],
            vec![
                sym("call"),
                "rt_w1d_f32_dot_rows_chk",
                sym("fl"),
                sym("dim_v"),
                sym("rs_v"),
                sym("start_v"),
                sym("cnt_v")
            ],
            0,
            vec![sym("sar"), vec![sym("val->i64"), sym("start_v")], 3]
        ],
        vec![
            sym("routine"),
            "rt_fbip_f32_vec_dot_rows",
            13,
            vec![
                vec![sym("q"), sym("val")],
                vec![sym("fl"), sym("val")],
                vec![sym("dim_v"), sym("val")],
                vec![sym("rs_v"), sym("val")],
                vec![sym("start_v"), sym("val")],
                vec![sym("cnt_v"), sym("val")],
                vec![sym("out"), sym("val")]
            ],
            vec![
                sym("call"),
                "rt_w1d_f32_dot_rows_chk",
                sym("fl"),
                sym("dim_v"),
                sym("rs_v"),
                sym("start_v"),
                sym("cnt_v")
            ],
            0,
            vec![sym("sar"), vec![sym("val->i64"), sym("start_v")], 3],
            vec![
                sym("tailcall"),
                "rt_b_f32_vec_dot_rows",
                sym("q"),
                sym("fl"),
                sym("dim_v"),
                sym("rs_v"),
                sym("start_v"),
                sym("cnt_v"),
                sym("out")
            ]
        ]
    ]
}

/// Compact Group E bytes, vector, and SIMD routines (part 23).
// local
fn xa_air_rt_w1d_bgrp_23() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_f32_vec_dot_at",
            vec![
                vec![sym("a"), sym("val")],
                vec![sym("ao_v"), sym("val")],
                vec![sym("b"), sym("val")],
                vec![sym("bo_v"), sym("val")],
                vec![sym("dim_v"), sym("val")]
            ],
            sym("val"),
            vec![
                sym("$x9"),
                vec![
                    sym("wa"),
                    vec![sym("val->i64"), sym("a")],
                    sym("wb"),
                    vec![sym("val->i64"), sym("b")],
                    sym("wao"),
                    vec![sym("val->i64"), sym("ao_v")],
                    sym("wbo"),
                    vec![sym("val->i64"), sym("bo_v")],
                    sym("wd"),
                    vec![sym("val->i64"), sym("dim_v")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wa"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], -5], 248],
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
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], -5], 248],
                            88
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_f32v_val", sym("wb")]
                ],
                vec![
                    sym("$x12"),
                    vec![sym("and"), vec![sym("or"), sym("wao"), vec![sym("or"), sym("wbo"), sym("wd")]], 7],
                    vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("ao"),
                        vec![sym("sar"), sym("wao"), 3],
                        sym("bo"),
                        vec![sym("sar"), sym("wbo"), 3],
                        sym("dim"),
                        vec![sym("sar"), sym("wd"), 3],
                        sym("na"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wa")], 3],
                        sym("nb"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wb")], 3]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>"), sym("ao"), sym("na")],
                            vec![sym("u>"), sym("bo"), sym("nb")],
                            vec![sym("u>"), sym("dim"), vec![sym("-"), sym("na"), sym("ao")]],
                            vec![sym("u>"), sym("dim"), vec![sym("-"), sym("nb"), sym("bo")]]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), sym("dim"), 1]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("ys"), sym("ptr"), vec![sym("alloca"), 8]]],
                        vec![
                            sym("call-void"),
                            "rt_w1d_f32_dots",
                            vec![sym("+"), vec![sym("+"), sym("wa"), 11], vec![sym("shl"), sym("ao"), 2]],
                            vec![sym("+"), vec![sym("+"), sym("wb"), 11], vec![sym("shl"), sym("bo"), 2]],
                            sym("dim"),
                            sym("dim"),
                            0,
                            0,
                            1,
                            vec![sym("ptr->i64"), sym("ys")]
                        ],
                        vec![sym("$x27"), vec![sym("load"), sym("f64"), sym("ys"), 0]]
                    ]
                ]
            ]
        ]
    ]
}

/// Compact SIMD mask-f64 routines (part 1).
// local
fn xa_air_rt_w1d_mgrp_1() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1x_f64_mask_range_avx",
            vec![
                vec![sym("vp"), sym("ptr")],
                vec![sym("mp"), sym("ptr")],
                vec![sym("dp"), sym("ptr")],
                vec![sym("lo"), sym("i64")],
                vec![sym("vn"), sym("i64")],
                vec![sym("nb"), sym("i64")],
                vec![sym("mn"), sym("f64")],
                vec![sym("mx"), sym("f64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("x86-64"),
                    vec![
                        37,
                        vec![
                            vec![
                                sym("vmn"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vbcast"), vec![sym("vec"), sym("f64"), 4], sym("mn")]
                            ],
                            vec![
                                sym("vmx"),
                                vec![sym("vec"), sym("f64"), 4],
                                vec![sym("vbcast"), vec![sym("vec"), sym("f64"), 4], sym("mx")]
                            ]
                        ],
                        vec![
                            vec![sym("m0"), sym("i64"), vec![39, sym("x0")]],
                            vec![sym("m1"), sym("i64"), vec![39, sym("x1")]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("x"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0]]],
                            vec![
                                sym("set!"),
                                sym("ob"),
                                vec![
                                    sym("$x20"),
                                    sym("ob"),
                                    vec![
                                        sym("and"),
                                        vec![sym("select"), vec![sym("f>="), sym("x"), sym("mn")], 1, 0],
                                        vec![sym("select"), vec![sym("f<="), sym("x"), sym("mx")], 1, 0]
                                    ],
                                    sym("tz")
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("aarch64"),
                    vec![
                        36,
                        vec![
                            vec![
                                sym("vmn"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vbcast"), vec![sym("vec"), sym("f64"), 2], sym("mn")]
                            ],
                            vec![
                                sym("vmx"),
                                vec![sym("vec"), sym("f64"), 2],
                                vec![sym("vbcast"), vec![sym("vec"), sym("f64"), 2], sym("mx")]
                            ]
                        ],
                        vec![
                            vec![sym("m0"), sym("i64"), vec![39, sym("x0")]],
                            vec![sym("m1"), sym("i64"), vec![39, sym("x1")]],
                            vec![sym("m2"), sym("i64"), vec![39, sym("x2")]],
                            vec![sym("m3"), sym("i64"), vec![39, sym("x3")]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("x"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0]]],
                            vec![
                                sym("set!"),
                                sym("ob"),
                                vec![
                                    sym("$x20"),
                                    sym("ob"),
                                    vec![
                                        sym("and"),
                                        vec![sym("select"), vec![sym("f>="), sym("x"), sym("mn")], 1, 0],
                                        vec![sym("select"), vec![sym("f<="), sym("x"), sym("mx")], 1, 0]
                                    ],
                                    sym("tz")
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("windows"),
                    vec![
                        sym("let"),
                        vec![vec![sym("bi"), sym("i64"), 0]],
                        vec![
                            38,
                            vec![
                                sym("let"),
                                vec![vec![sym("x"), sym("f64"), vec![sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0]]],
                                vec![
                                    sym("set!"),
                                    sym("ob"),
                                    vec![
                                        sym("$x20"),
                                        sym("ob"),
                                        vec![
                                            sym("and"),
                                            vec![sym("select"), vec![sym("f>="), sym("x"), sym("mn")], 1, 0],
                                            vec![sym("select"), vec![sym("f<="), sym("x"), sym("mx")], 1, 0]
                                        ],
                                        sym("tz")
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1x_f64_mask_lt_avx",
            11,
            vec![sym("vgt"), sym("vth"), sym("x0")],
            vec![sym("vgt"), sym("vth"), sym("x1")],
            vec![sym("vgt"), sym("vth"), sym("x2")],
            vec![sym("vgt"), sym("vth"), sym("x3")],
            sym("f<")
        ],
        vec![
            sym("routine"),
            "rt_w1x_f64_mask_gt_avx",
            11,
            vec![sym("vgt"), sym("x0"), sym("vth")],
            vec![sym("vgt"), sym("x1"), sym("vth")],
            vec![sym("vgt"), sym("x2"), sym("vth")],
            vec![sym("vgt"), sym("x3"), sym("vth")],
            sym("f>")
        ]
    ]
}

/// Combined numeric template table for w1_data_bytes routines (exported for lazy on-demand expansion).
pub fn xa_air_rt_w1d_bytes_ntbl() -> Val {
    append(
        xa_air_rt_w1d_bntmpl_1(),
        append(
            xa_air_rt_w1d_bntmpl_2(),
            append(xa_air_rt_w1d_bntmpl_3(), append(xa_air_rt_w1d_bntmpl_4(), xa_air_rt_w1d_bntmpl_5()))
        )
    )
}

/// Raw compact Group E bytes, typed-vector, and SIMD routine list.
// local
fn xa_air_rt_w1d_bgrp_all() -> Val {
    append(
        xa_air_rt_w1d_bgrp_1(),
        append(
            xa_air_rt_w1d_bgrp_2(),
            append(
                xa_air_rt_w1d_bgrp_3(),
                append(
                    xa_air_rt_w1d_bgrp_4(),
                    append(
                        xa_air_rt_w1d_bgrp_5(),
                        append(
                            xa_air_rt_w1d_bgrp_6(),
                            append(
                                xa_air_rt_w1d_bgrp_7(),
                                append(
                                    xa_air_rt_w1d_bgrp_8(),
                                    append(
                                        xa_air_rt_w1d_bgrp_9(),
                                        append(
                                            xa_air_rt_w1d_bgrp_10(),
                                            append(
                                                xa_air_rt_w1d_bgrp_11(),
                                                append(
                                                    xa_air_rt_w1d_bgrp_12(),
                                                    append(
                                                        xa_air_rt_w1d_bgrp_13(),
                                                        append(
                                                            xa_air_rt_w1d_bgrp_14(),
                                                            append(
                                                                xa_air_rt_w1d_bgrp_15(),
                                                                append(
                                                                    xa_air_rt_w1d_bgrp_16(),
                                                                    append(
                                                                        xa_air_rt_w1d_bgrp_17(),
                                                                        append(
                                                                            xa_air_rt_w1d_bgrp_18(),
                                                                            append(
                                                                                xa_air_rt_w1d_bgrp_19(),
                                                                                append(
                                                                                    xa_air_rt_w1d_bgrp_20(),
                                                                                    append(xa_air_rt_w1d_bgrp_21(), append(xa_air_rt_w1d_bgrp_22(), xa_air_rt_w1d_bgrp_23()))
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
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Raw compacted SIMD f64 mask routines exported to xa-air-rt-w1d-x64-simd-routines-lazy.
pub fn xa_air_rt_w1d_simd_mask_f64_raw() -> Val {
    xa_air_rt_w1d_mgrp_1()
}

/// SIMD f64 mask routines exported to xa-air-rt-w1d-routines.
pub fn xa_air_rt_w1d_simd_mask_f64() -> Val {
    xa_air_rt_w1n_expand_list(
        xa_air_rt_w1d_mgrp_1(),
        xa_air_rt_w1d_bytes_ntbl(),
        xa_air_rt_w1n_stmpl(),
        None
    )
}

/// Public export returning the Group E bytes, typed-vector, and SIMD routine bundle (eagerly expanded).
pub fn xa_air_rt_w1d_bytes_routines() -> Val {
    xa_air_rt_w1n_expand_list(
        xa_air_rt_w1d_bgrp_all(),
        xa_air_rt_w1d_bytes_ntbl(),
        xa_air_rt_w1n_stmpl(),
        None
    )
}

/// Lazy Group E bytes, typed-vector, and SIMD routines expanded on demand only when reachable.
pub fn xa_air_rt_w1d_bytes_routines_lazy() -> Val {
    xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_bgrp_all(), sym("w1d"), xa_air_rt_w1d_bytes_ntbl(), None)
}

