// [Alien pure view (rust) | 8 fns, 0 structs | 0 effectful]

/// Static modexp data: lazy CPUID flag word (8 B) and parameter validation error message.
pub fn xa_air_rt_w1d_modexp_data() -> Val {
    vec![
        vec![sym("data"), "rt_d_modexp_hw_flags", "raw", vec![0, 0, 0, 0, 0, 0, 0, 0]],
        vec![
            sym("data"),
            "rt_d_modexp_bad",
            "string",
            "bytes-modexp-ct: invalid modulus (odd >= 3, 1..512 bytes) or input length (> 512 bytes)\n"
        ]
    ]
}

/// Portable fallback stubs for targets without the x86-64 BMI2+ADX+AVX2 Montgomery leaves.
pub fn xa_air_rt_w1d_modexp_nonx64_stubs() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_modexp_hw_probe",
            vec![vec![sym("dummy"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), 1]
        ],
        vec![
            sym("routine"),
            "rt_mont_mul_hw",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("ap"), sym("i64")],
                vec![sym("bp"), sym("i64")],
                vec![sym("mp"), sym("i64")],
                vec![sym("tp"), sym("i64")],
                vec![sym("nl"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_mont_sqr_hw",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("ap"), sym("i64")],
                vec![sym("mp"), sym("i64")],
                vec![sym("tp"), sym("i64")],
                vec![sym("nl"), sym("i64")],
                vec![sym("cnt"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_mont_gather_hw",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("tblp"), sym("i64")],
                vec![sym("idx"), sym("i64")],
                vec![sym("nl"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_mont_rmodn_hw",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("mp"), sym("i64")],
                vec![sym("tp"), sym("i64")],
                vec![sym("nl"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), 0]
        ]
    ]
}

/// Lazy HW dispatch probe, portable 64-bit CIOS Montgomery multiply, and mul/sqr dispatch wrappers.
// local
fn xa_air_rt_w1d_modexp_mul_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_modexp_hw_flags",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("fp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_modexp_hw_flags"]]]
                    ],
                    vec![sym("f"), sym("i64"), vec![sym("load"), sym("i64"), sym("fp"), 0]]
                ],
                vec![sym("if"), vec![sym("!="), sym("f"), 0], vec![sym("ret"), sym("f")]],
                vec![
                    sym("let"),
                    vec![vec![sym("v"), sym("i64"), vec![sym("call"), "rt_modexp_hw_probe", 0]]],
                    vec![sym("store"), sym("i64"), sym("fp"), 0, sym("v")],
                    vec![sym("ret"), sym("v")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_modexp_mont_mul_sw",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("ap"), sym("i64")],
                vec![sym("bp"), sym("i64")],
                vec![sym("mp"), sym("i64")],
                vec![sym("tp"), sym("i64")],
                vec![sym("nl"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("d"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
                    vec![sym("a"), sym("ptr"), vec![sym("i64->ptr"), sym("ap")]],
                    vec![sym("b"), sym("ptr"), vec![sym("i64->ptr"), sym("bp")]],
                    vec![sym("n"), sym("ptr"), vec![sym("i64->ptr"), sym("mp")]],
                    vec![true, sym("ptr"), vec![sym("i64->ptr"), sym("tp")]],
                    vec![sym("n0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tp")], 1040]],
                    vec![sym("nb"), sym("i64"), vec![sym("shl"), sym("nl"), 3]],
                    vec![sym("z"), sym("i64"), 0],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<="), sym("z"), sym("nb")],
                    vec![sym("store"), sym("i64"), true, sym("z"), 0],
                    vec![sym("set!"), sym("z"), vec![sym("+"), sym("z"), 8]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("nb")],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("bi"), sym("i64"), vec![sym("load"), sym("i64"), sym("b"), sym("i")]],
                            vec![sym("c"), sym("i64"), 0],
                            vec![sym("j"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("j"), sym("nb")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("aj"), sym("i64"), vec![sym("load"), sym("i64"), sym("a"), sym("j")]],
                                    vec![sym("lo"), sym("i64"), vec![sym("*"), sym("aj"), sym("bi")]],
                                    vec![sym("hi"), sym("i64"), vec![sym("umulh"), sym("aj"), sym("bi")]],
                                    vec![sym("tj"), sym("i64"), vec![sym("load"), sym("i64"), true, sym("j")]],
                                    vec![sym("s1"), sym("i64"), vec![sym("+"), sym("tj"), sym("lo")]],
                                    vec![sym("c1"), sym("i64"), vec![sym("select"), vec![sym("u<"), sym("s1"), sym("tj")], 1, 0]],
                                    vec![sym("s2"), sym("i64"), vec![sym("+"), sym("s1"), sym("c")]],
                                    vec![sym("c2"), sym("i64"), vec![sym("select"), vec![sym("u<"), sym("s2"), sym("s1")], 1, 0]]
                                ],
                                vec![sym("store"), sym("i64"), true, sym("j"), sym("s2")],
                                vec![sym("set!"), sym("c"), vec![sym("+"), sym("hi"), vec![sym("+"), sym("c1"), sym("c2")]]]
                            ],
                            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 8]]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("tn"), sym("i64"), vec![sym("load"), sym("i64"), true, sym("nb")]],
                                vec![sym("s3"), sym("i64"), vec![sym("+"), sym("tn"), sym("c")]]
                            ],
                            vec![sym("store"), sym("i64"), true, sym("nb"), sym("s3")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                true,
                                vec![sym("+"), sym("nb"), 8],
                                vec![sym("select"), vec![sym("u<"), sym("s3"), sym("tn")], 1, 0]
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("m"), sym("i64"), vec![sym("*"), vec![sym("load"), sym("i64"), true, 0], sym("n0")]],
                            vec![sym("n0w"), sym("i64"), vec![sym("load"), sym("i64"), sym("n"), 0]],
                            vec![sym("lo0"), sym("i64"), vec![sym("*"), sym("m"), sym("n0w")]],
                            vec![sym("hi0"), sym("i64"), vec![sym("umulh"), sym("m"), sym("n0w")]],
                            vec![sym("s0"), sym("i64"), vec![sym("+"), vec![sym("load"), sym("i64"), true, 0], sym("lo0")]],
                            vec![
                                sym("c"),
                                sym("i64"),
                                vec![sym("+"), sym("hi0"), vec![sym("select"), vec![sym("u<"), sym("s0"), sym("lo0")], 1, 0]]
                            ],
                            vec![sym("j"), sym("i64"), 8]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("j"), sym("nb")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("nj"), sym("i64"), vec![sym("load"), sym("i64"), sym("n"), sym("j")]],
                                    vec![sym("lo"), sym("i64"), vec![sym("*"), sym("m"), sym("nj")]],
                                    vec![sym("hi"), sym("i64"), vec![sym("umulh"), sym("m"), sym("nj")]],
                                    vec![sym("tj"), sym("i64"), vec![sym("load"), sym("i64"), true, sym("j")]],
                                    vec![sym("s1"), sym("i64"), vec![sym("+"), sym("tj"), sym("lo")]],
                                    vec![sym("c1"), sym("i64"), vec![sym("select"), vec![sym("u<"), sym("s1"), sym("tj")], 1, 0]],
                                    vec![sym("s2"), sym("i64"), vec![sym("+"), sym("s1"), sym("c")]],
                                    vec![sym("c2"), sym("i64"), vec![sym("select"), vec![sym("u<"), sym("s2"), sym("s1")], 1, 0]]
                                ],
                                vec![sym("store"), sym("i64"), true, vec![sym("-"), sym("j"), 8], sym("s2")],
                                vec![sym("set!"), sym("c"), vec![sym("+"), sym("hi"), vec![sym("+"), sym("c1"), sym("c2")]]]
                            ],
                            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 8]]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("tn"), sym("i64"), vec![sym("load"), sym("i64"), true, sym("nb")]],
                                vec![sym("s3"), sym("i64"), vec![sym("+"), sym("tn"), sym("c")]],
                                vec![sym("c3"), sym("i64"), vec![sym("select"), vec![sym("u<"), sym("s3"), sym("tn")], 1, 0]]
                            ],
                            vec![sym("store"), sym("i64"), true, vec![sym("-"), sym("nb"), 8], sym("s3")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                true,
                                sym("nb"),
                                vec![sym("+"), vec![sym("load"), sym("i64"), true, vec![sym("+"), sym("nb"), 8]], sym("c3")]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("bor"), sym("i64"), 0], vec![sym("j"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("j"), sym("nb")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("tj"), sym("i64"), vec![sym("load"), sym("i64"), true, sym("j")]],
                                vec![sym("nj"), sym("i64"), vec![sym("load"), sym("i64"), sym("n"), sym("j")]],
                                vec![sym("d1"), sym("i64"), vec![sym("-"), sym("tj"), sym("nj")]],
                                vec![sym("b1"), sym("i64"), vec![sym("select"), vec![sym("u<"), sym("tj"), sym("nj")], 1, 0]],
                                vec![sym("d2"), sym("i64"), vec![sym("-"), sym("d1"), sym("bor")]],
                                vec![sym("b2"), sym("i64"), vec![sym("select"), vec![sym("u<"), sym("d1"), sym("bor")], 1, 0]]
                            ],
                            vec![sym("store"), sym("i64"), sym("d"), sym("j"), sym("d2")],
                            vec![sym("set!"), sym("bor"), vec![sym("or"), sym("b1"), sym("b2")]]
                        ],
                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 8]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("keep"),
                                sym("i64"),
                                vec![
                                    sym("-"),
                                    0,
                                    vec![
                                        sym("select"),
                                        vec![sym("u<"), vec![sym("load"), sym("i64"), true, sym("nb")], sym("bor")],
                                        1,
                                        0
                                    ]
                                ]
                            ],
                            vec![sym("k"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("nb")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("tv"), sym("i64"), vec![sym("load"), sym("i64"), true, sym("k")]],
                                    vec![sym("dv"), sym("i64"), vec![sym("load"), sym("i64"), sym("d"), sym("k")]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("d"),
                                    sym("k"),
                                    vec![sym("xor"), sym("dv"), vec![sym("and"), sym("keep"), vec![sym("xor"), sym("tv"), sym("dv")]]]
                                ]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_modexp_mont_mul",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("ap"), sym("i64")],
                vec![sym("bp"), sym("i64")],
                vec![sym("sb"), sym("i64")],
                vec![sym("nl"), sym("i64")],
                vec![sym("hw"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("hw"), 2], 0],
                vec![
                    sym("call-void"),
                    "rt_mont_mul_hw",
                    sym("dp"),
                    sym("ap"),
                    sym("bp"),
                    sym("sb"),
                    vec![sym("+"), sym("sb"), 3072],
                    sym("nl")
                ],
                vec![
                    sym("call-void"),
                    "rt_w1d_modexp_mont_mul_sw",
                    sym("dp"),
                    sym("ap"),
                    sym("bp"),
                    sym("sb"),
                    vec![sym("+"), sym("sb"), 3072],
                    sym("nl")
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_modexp_mont_sqr_n",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("sb"), sym("i64")],
                vec![sym("nl"), sym("i64")],
                vec![sym("cnt"), sym("i64")],
                vec![sym("hw"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("hw"), 2], 0],
                vec![
                    sym("call-void"),
                    "rt_mont_sqr_hw",
                    sym("dp"),
                    sym("dp"),
                    sym("sb"),
                    vec![sym("+"), sym("sb"), 3072],
                    sym("nl"),
                    sym("cnt")
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("i"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("cnt")],
                        vec![
                            sym("call-void"),
                            "rt_w1d_modexp_mont_mul_sw",
                            sym("dp"),
                            sym("dp"),
                            sym("dp"),
                            sym("sb"),
                            vec![sym("+"), sym("sb"), 3072],
                            sym("nl")
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ]
    ]
}

/// Constant-time limb arithmetic helpers: fused 2-pass modular doubling and modular addition.
// local
fn xa_air_rt_w1d_modexp_arith_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_modexp_dbl_mod",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("mp"), sym("i64")],
                vec![sym("tmp_p"), sym("i64")],
                vec![sym("nl"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("d"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
                    vec![sym("n"), sym("ptr"), vec![sym("i64->ptr"), sym("mp")]],
                    vec![sym("u"), sym("ptr"), vec![sym("i64->ptr"), sym("tmp_p")]],
                    vec![sym("nb"), sym("i64"), vec![sym("shl"), sym("nl"), 3]],
                    vec![sym("carry"), sym("i64"), 0],
                    vec![sym("bor"), sym("i64"), 0],
                    vec![sym("j"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("j"), sym("nb")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("x"), sym("i64"), vec![sym("load"), sym("i64"), sym("d"), sym("j")]],
                            vec![sym("y"), sym("i64"), vec![sym("or"), vec![sym("shl"), sym("x"), 1], sym("carry")]],
                            vec![sym("nj"), sym("i64"), vec![sym("load"), sym("i64"), sym("n"), sym("j")]],
                            vec![sym("d1"), sym("i64"), vec![sym("-"), sym("y"), sym("nj")]],
                            vec![sym("b1"), sym("i64"), vec![sym("select"), vec![sym("u<"), sym("y"), sym("nj")], 1, 0]],
                            vec![sym("d2"), sym("i64"), vec![sym("-"), sym("d1"), sym("bor")]],
                            vec![sym("b2"), sym("i64"), vec![sym("select"), vec![sym("u<"), sym("d1"), sym("bor")], 1, 0]]
                        ],
                        vec![sym("set!"), sym("carry"), vec![sym("shr"), sym("x"), 63]],
                        vec![sym("store"), sym("i64"), sym("d"), sym("j"), sym("y")],
                        vec![sym("store"), sym("i64"), sym("u"), sym("j"), sym("d2")],
                        vec![sym("set!"), sym("bor"), vec![sym("or"), sym("b1"), sym("b2")]]
                    ],
                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 8]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("keep"),
                            sym("i64"),
                            vec![sym("-"), 0, vec![sym("select"), vec![sym("u<"), sym("carry"), sym("bor")], 1, 0]]
                        ],
                        vec![sym("k"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("nb")],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("xv"), sym("i64"), vec![sym("load"), sym("i64"), sym("d"), sym("k")]],
                                vec![sym("uv"), sym("i64"), vec![sym("load"), sym("i64"), sym("u"), sym("k")]]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("d"),
                                sym("k"),
                                vec![sym("xor"), sym("uv"), vec![sym("and"), sym("keep"), vec![sym("xor"), sym("xv"), sym("uv")]]]
                            ]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_modexp_add_mod",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("ap"), sym("i64")],
                vec![sym("bp"), sym("i64")],
                vec![sym("mp"), sym("i64")],
                vec![sym("tmp_p"), sym("i64")],
                vec![sym("nl"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("d"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
                    vec![sym("a"), sym("ptr"), vec![sym("i64->ptr"), sym("ap")]],
                    vec![sym("b"), sym("ptr"), vec![sym("i64->ptr"), sym("bp")]],
                    vec![sym("n"), sym("ptr"), vec![sym("i64->ptr"), sym("mp")]],
                    vec![sym("u"), sym("ptr"), vec![sym("i64->ptr"), sym("tmp_p")]],
                    vec![sym("nb"), sym("i64"), vec![sym("shl"), sym("nl"), 3]],
                    vec![sym("carry"), sym("i64"), 0],
                    vec![sym("bor"), sym("i64"), 0],
                    vec![sym("j"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("j"), sym("nb")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("aj"), sym("i64"), vec![sym("load"), sym("i64"), sym("a"), sym("j")]],
                            vec![sym("bj"), sym("i64"), vec![sym("load"), sym("i64"), sym("b"), sym("j")]],
                            vec![sym("s1"), sym("i64"), vec![sym("+"), sym("aj"), sym("bj")]],
                            vec![sym("c1"), sym("i64"), vec![sym("select"), vec![sym("u<"), sym("s1"), sym("aj")], 1, 0]],
                            vec![sym("s2"), sym("i64"), vec![sym("+"), sym("s1"), sym("carry")]],
                            vec![sym("c2"), sym("i64"), vec![sym("select"), vec![sym("u<"), sym("s2"), sym("s1")], 1, 0]],
                            vec![sym("nj"), sym("i64"), vec![sym("load"), sym("i64"), sym("n"), sym("j")]],
                            vec![sym("d1"), sym("i64"), vec![sym("-"), sym("s2"), sym("nj")]],
                            vec![sym("b1"), sym("i64"), vec![sym("select"), vec![sym("u<"), sym("s2"), sym("nj")], 1, 0]],
                            vec![sym("d2"), sym("i64"), vec![sym("-"), sym("d1"), sym("bor")]],
                            vec![sym("b2"), sym("i64"), vec![sym("select"), vec![sym("u<"), sym("d1"), sym("bor")], 1, 0]]
                        ],
                        vec![sym("store"), sym("i64"), sym("d"), sym("j"), sym("s2")],
                        vec![sym("store"), sym("i64"), sym("u"), sym("j"), sym("d2")],
                        vec![sym("set!"), sym("carry"), vec![sym("or"), sym("c1"), sym("c2")]],
                        vec![sym("set!"), sym("bor"), vec![sym("or"), sym("b1"), sym("b2")]]
                    ],
                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 8]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("keep"),
                            sym("i64"),
                            vec![sym("-"), 0, vec![sym("select"), vec![sym("u<"), sym("carry"), sym("bor")], 1, 0]]
                        ],
                        vec![sym("k"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("nb")],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("sv"), sym("i64"), vec![sym("load"), sym("i64"), sym("d"), sym("k")]],
                                vec![sym("uv"), sym("i64"), vec![sym("load"), sym("i64"), sym("u"), sym("k")]]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("d"),
                                sym("k"),
                                vec![sym("xor"), sym("uv"), vec![sym("and"), sym("keep"), vec![sym("xor"), sym("sv"), sym("uv")]]]
                            ]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 8]]
                    ]
                ]
            ]
        ]
    ]
}

/// Big-endian byte pack/unpack and constant-time masked 16-entry table gather (AVX2 + portable).
// local
fn xa_air_rt_w1d_modexp_io_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_modexp_unpack_be",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("sp"), sym("i64")],
                vec![sym("blen"), sym("i64")],
                vec![sym("nl"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("d"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
                    vec![sym("s"), sym("ptr"), vec![sym("i64->ptr"), sym("sp")]],
                    vec![sym("nb"), sym("i64"), vec![sym("shl"), sym("nl"), 3]],
                    vec![sym("j"), sym("i64"), 0],
                    vec![sym("k"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("j"), sym("nb")],
                    vec![sym("store"), sym("i64"), sym("d"), sym("j"), 0],
                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 8]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("blen")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("bv"),
                                sym("i64"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), sym("s"), vec![sym("-"), vec![sym("-"), sym("blen"), 1], sym("k")]]
                                ]
                            ],
                            vec![sym("off"), sym("i64"), vec![sym("shl"), vec![sym("shr"), sym("k"), 3], 3]],
                            vec![sym("sh"), sym("i64"), vec![sym("shl"), vec![sym("and"), sym("k"), 7], 3]]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("d"),
                            sym("off"),
                            vec![
                                sym("or"),
                                vec![sym("load"), sym("i64"), sym("d"), sym("off")],
                                vec![sym("shl"), sym("bv"), sym("sh")]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_modexp_pack_be",
            vec![vec![sym("op"), sym("i64")], vec![sym("sp"), sym("i64")], vec![sym("mlen"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("o"), sym("ptr"), vec![sym("i64->ptr"), sym("op")]],
                    vec![sym("s"), sym("ptr"), vec![sym("i64->ptr"), sym("sp")]],
                    vec![sym("k"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("mlen")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("w"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), sym("s"), vec![sym("shl"), vec![sym("shr"), sym("k"), 3], 3]]
                            ],
                            vec![
                                sym("bv"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![sym("shr"), sym("w"), vec![sym("shl"), vec![sym("and"), sym("k"), 7], 3]],
                                    255
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i8"),
                            sym("o"),
                            vec![sym("-"), vec![sym("-"), sym("mlen"), 1], sym("k")],
                            vec![sym("trunc"), sym("i8"), sym("bv")]
                        ]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_modexp_ct_gather",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("tblp"), sym("i64")],
                vec![sym("idx"), sym("i64")],
                vec![sym("nl"), sym("i64")],
                vec![sym("hw"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("hw"), 2], 0],
                vec![sym("call-void"), "rt_mont_gather_hw", sym("dp"), sym("tblp"), sym("idx"), sym("nl")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("d"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
                        vec![sym("nb"), sym("i64"), vec![sym("shl"), sym("nl"), 3]],
                        vec![sym("j"), sym("i64"), 0],
                        vec![sym("k"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("j"), sym("nb")],
                        vec![sym("store"), sym("i64"), sym("d"), sym("j"), 0],
                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 8]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), 16],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("diff"), sym("i64"), vec![sym("xor"), sym("k"), sym("idx")]],
                                vec![
                                    sym("nz"),
                                    sym("i64"),
                                    vec![sym("shr"), vec![sym("or"), sym("diff"), vec![sym("-"), 0, sym("diff")]], 63]
                                ],
                                vec![sym("mask"), sym("i64"), vec![sym("-"), sym("nz"), 1]],
                                vec![
                                    sym("ep"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tblp"), vec![sym("*"), sym("k"), sym("nb")]]]
                                ],
                                vec![sym("o"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("o"), sym("nb")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("d"),
                                    sym("o"),
                                    vec![
                                        sym("or"),
                                        vec![sym("load"), sym("i64"), sym("d"), sym("o")],
                                        vec![sym("and"), vec![sym("load"), sym("i64"), sym("ep"), sym("o")], sym("mask")]
                                    ]
                                ],
                                vec![sym("set!"), sym("o"), vec![sym("+"), sym("o"), 8]]
                            ]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ]
                ]
            ]
        ]
    ]
}

/// Montgomery setup (`R mod N`, `R^2 mod N`), Horner base reduction, and 4-bit window step.
// local
fn xa_air_rt_w1d_modexp_prep_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_modexp_setup_r2",
            vec![vec![sym("sb"), sym("i64")], vec![sym("nl"), sym("i64")], vec![sym("hw"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("omp"), sym("i64"), vec![sym("+"), sym("sb"), 1024]],
                    vec![sym("r2p"), sym("i64"), vec![sym("+"), sym("sb"), 512]],
                    vec![sym("winp"), sym("i64"), vec![sym("+"), sym("sb"), 2560]],
                    vec![sym("tmpp"), sym("i64"), vec![sym("+"), sym("sb"), 2048]],
                    vec![sym("om"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("sb"), 1024]]],
                    vec![sym("nb"), sym("i64"), vec![sym("shl"), sym("nl"), 3]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 2], 0],
                    vec![sym("call-void"), "rt_mont_rmodn_hw", sym("omp"), sym("sb"), sym("tmpp"), sym("nl")],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("j"), sym("i64"), 0],
                            vec![sym("bits"), sym("i64"), vec![sym("shl"), sym("nl"), 6]],
                            vec![sym("b"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("j"), sym("nb")],
                            vec![sym("store"), sym("i64"), sym("om"), sym("j"), 0],
                            vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 8]]
                        ],
                        vec![sym("store"), sym("i64"), sym("om"), 0, 1],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("b"), sym("bits")],
                            vec![sym("call-void"), "rt_w1d_modexp_dbl_mod", sym("omp"), sym("sb"), sym("tmpp"), sym("nl")],
                            vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), 1]]
                        ]
                    ]
                ],
                vec![sym("memcpy"), vec![sym("i64->ptr"), sym("winp")], sym("om"), sym("nb")],
                vec![sym("call-void"), "rt_w1d_modexp_dbl_mod", sym("winp"), sym("sb"), sym("tmpp"), sym("nl")],
                vec![sym("call-void"), "rt_w1d_modexp_mont_sqr_n", sym("winp"), sym("sb"), sym("nl"), 6, sym("hw")],
                vec![sym("memcpy"), vec![sym("i64->ptr"), sym("r2p")], sym("om"), sym("nb")],
                vec![
                    sym("let"),
                    vec![vec![sym("e"), sym("i64"), sym("nl")]],
                    vec![
                        sym("while"),
                        vec![sym(">"), sym("e"), 0],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("e"), 1], 0],
                            vec![
                                sym("call-void"),
                                "rt_w1d_modexp_mont_mul",
                                sym("r2p"),
                                sym("r2p"),
                                sym("winp"),
                                sym("sb"),
                                sym("nl"),
                                sym("hw")
                            ]
                        ],
                        vec![sym("set!"), sym("e"), vec![sym("shr"), sym("e"), 1]],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("e"), 0],
                            vec![sym("call-void"), "rt_w1d_modexp_mont_sqr_n", sym("winp"), sym("sb"), sym("nl"), 1, sym("hw")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_modexp_reduce_base",
            vec![
                vec![sym("sb"), sym("i64")],
                vec![sym("bp"), sym("i64")],
                vec![sym("blen"), sym("i64")],
                vec![sym("nl"), sym("i64")],
                vec![sym("hw"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("accp"), sym("i64"), vec![sym("+"), sym("sb"), 1536]],
                    vec![sym("r2p"), sym("i64"), vec![sym("+"), sym("sb"), 512]],
                    vec![sym("tmpp"), sym("i64"), vec![sym("+"), sym("sb"), 2048]],
                    vec![sym("winp"), sym("i64"), vec![sym("+"), sym("sb"), 2560]],
                    vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("sb"), 1536]]],
                    vec![sym("cbytes"), sym("i64"), vec![sym("shl"), sym("nl"), 3]],
                    vec![sym("j"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("j"), sym("cbytes")],
                    vec![sym("store"), sym("i64"), sym("ap"), sym("j"), 0],
                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 8]]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("blen"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("first"), sym("i64"), sym("blen")]],
                        vec![
                            sym("while"),
                            vec![sym(">"), sym("first"), sym("cbytes")],
                            vec![sym("set!"), sym("first"), vec![sym("-"), sym("first"), sym("cbytes")]]
                        ],
                        vec![sym("call-void"), "rt_w1d_modexp_unpack_be", sym("winp"), sym("bp"), sym("first"), sym("nl")],
                        vec![
                            sym("call-void"),
                            "rt_w1d_modexp_mont_mul",
                            sym("accp"),
                            sym("winp"),
                            sym("r2p"),
                            sym("sb"),
                            sym("nl"),
                            sym("hw")
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("pos"), sym("i64"), sym("first")]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("pos"), sym("blen")],
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_modexp_mont_mul",
                                    sym("tmpp"),
                                    sym("accp"),
                                    sym("r2p"),
                                    sym("sb"),
                                    sym("nl"),
                                    sym("hw")
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_modexp_unpack_be",
                                    sym("winp"),
                                    vec![sym("+"), sym("bp"), sym("pos")],
                                    sym("cbytes"),
                                    sym("nl")
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_modexp_mont_mul",
                                    sym("accp"),
                                    sym("winp"),
                                    sym("r2p"),
                                    sym("sb"),
                                    sym("nl"),
                                    sym("hw")
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_modexp_add_mod",
                                    sym("accp"),
                                    sym("tmpp"),
                                    sym("accp"),
                                    sym("sb"),
                                    sym("winp"),
                                    sym("nl")
                                ],
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), sym("cbytes")]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_modexp_step4",
            vec![
                vec![sym("sb"), sym("i64")],
                vec![sym("nib"), sym("i64")],
                vec![sym("nl"), sym("i64")],
                vec![sym("hw"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("accp"), sym("i64"), vec![sym("+"), sym("sb"), 1536]],
                    vec![sym("winp"), sym("i64"), vec![sym("+"), sym("sb"), 2560]],
                    vec![sym("tblp"), sym("i64"), vec![sym("+"), sym("sb"), 4128]]
                ],
                vec![sym("call-void"), "rt_w1d_modexp_mont_sqr_n", sym("accp"), sym("sb"), sym("nl"), 4, sym("hw")],
                vec![
                    sym("call-void"),
                    "rt_w1d_modexp_ct_gather",
                    sym("winp"),
                    sym("tblp"),
                    sym("nib"),
                    sym("nl"),
                    sym("hw")
                ],
                vec![
                    sym("call-void"),
                    "rt_w1d_modexp_mont_mul",
                    sym("accp"),
                    sym("accp"),
                    sym("winp"),
                    sym("sb"),
                    sym("nl"),
                    sym("hw")
                ]
            ]
        ]
    ]
}

/// Exponentiation driver and `bytes-modexp-ct` builtin entrypoint.
// local
fn xa_air_rt_w1d_modexp_entry_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_modexp_raw",
            vec![
                vec![sym("ob"), sym("i64")],
                vec![sym("oe"), sym("i64")],
                vec![sym("om"), sym("i64")],
                vec![sym("oo"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("blen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ob")], 8]],
                    vec![sym("elen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("oe")], 8]],
                    vec![sym("mlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("om")], 8]],
                    vec![sym("nl"), sym("i64"), vec![sym("shr"), vec![sym("+"), sym("mlen"), 7], 3]],
                    vec![sym("stride"), sym("i64"), vec![sym("shl"), sym("nl"), 3]],
                    vec![sym("hw"), sym("i64"), vec![sym("call"), "rt_w1d_modexp_hw_flags"]],
                    vec![sym("scr"), sym("ptr"), vec![sym("alloca"), 12800]],
                    vec![sym("sb"), sym("i64"), vec![sym("ptr->i64"), sym("scr")]],
                    vec![sym("omp"), sym("i64"), vec![sym("+"), sym("sb"), 1024]],
                    vec![sym("accp"), sym("i64"), vec![sym("+"), sym("sb"), 1536]],
                    vec![sym("tmpp"), sym("i64"), vec![sym("+"), sym("sb"), 2048]],
                    vec![sym("winp"), sym("i64"), vec![sym("+"), sym("sb"), 2560]],
                    vec![sym("tblp"), sym("i64"), vec![sym("+"), sym("sb"), 4128]]
                ],
                vec![
                    sym("call-void"),
                    "rt_w1d_modexp_unpack_be",
                    sym("sb"),
                    vec![sym("+"), sym("om"), 16],
                    sym("mlen"),
                    sym("nl")
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("w0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 0]],
                        vec![sym("inv"), sym("i64"), 1]
                    ],
                    vec![
                        sym("set!"),
                        sym("inv"),
                        vec![sym("*"), sym("inv"), vec![sym("-"), 2, vec![sym("*"), sym("w0"), sym("inv")]]]
                    ],
                    vec![
                        sym("set!"),
                        sym("inv"),
                        vec![sym("*"), sym("inv"), vec![sym("-"), 2, vec![sym("*"), sym("w0"), sym("inv")]]]
                    ],
                    vec![
                        sym("set!"),
                        sym("inv"),
                        vec![sym("*"), sym("inv"), vec![sym("-"), 2, vec![sym("*"), sym("w0"), sym("inv")]]]
                    ],
                    vec![
                        sym("set!"),
                        sym("inv"),
                        vec![sym("*"), sym("inv"), vec![sym("-"), 2, vec![sym("*"), sym("w0"), sym("inv")]]]
                    ],
                    vec![
                        sym("set!"),
                        sym("inv"),
                        vec![sym("*"), sym("inv"), vec![sym("-"), 2, vec![sym("*"), sym("w0"), sym("inv")]]]
                    ],
                    vec![
                        sym("set!"),
                        sym("inv"),
                        vec![sym("*"), sym("inv"), vec![sym("-"), 2, vec![sym("*"), sym("w0"), sym("inv")]]]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("sb"), 3072]],
                        1040,
                        vec![sym("-"), 0, sym("inv")]
                    ]
                ],
                vec![sym("call-void"), "rt_w1d_modexp_setup_r2", sym("sb"), sym("nl"), sym("hw")],
                vec![
                    sym("call-void"),
                    "rt_w1d_modexp_reduce_base",
                    sym("sb"),
                    vec![sym("+"), sym("ob"), 16],
                    sym("blen"),
                    sym("nl"),
                    sym("hw")
                ],
                vec![
                    sym("memcpy"),
                    vec![sym("i64->ptr"), sym("tblp")],
                    vec![sym("i64->ptr"), sym("omp")],
                    sym("stride")
                ],
                vec![
                    sym("memcpy"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tblp"), sym("stride")]],
                    vec![sym("i64->ptr"), sym("accp")],
                    sym("stride")
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("k"), sym("i64"), 2]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), 16],
                        vec![
                            sym("call-void"),
                            "rt_w1d_modexp_mont_mul",
                            vec![sym("+"), sym("tblp"), vec![sym("*"), sym("k"), sym("stride")]],
                            vec![sym("+"), sym("tblp"), vec![sym("*"), vec![sym("-"), sym("k"), 1], sym("stride")]],
                            vec![sym("+"), sym("tblp"), sym("stride")],
                            sym("sb"),
                            sym("nl"),
                            sym("hw")
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("elen"), 0],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), sym("accp")],
                        vec![sym("i64->ptr"), sym("omp")],
                        sym("stride")
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("es"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("oe"), 16]]],
                            vec![
                                sym("b0"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("es"), 0]]
                            ],
                            vec![sym("i"), sym("i64"), 1]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1d_modexp_ct_gather",
                            sym("accp"),
                            sym("tblp"),
                            vec![sym("shr"), sym("b0"), 4],
                            sym("nl"),
                            sym("hw")
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1d_modexp_step4",
                            sym("sb"),
                            vec![sym("and"), sym("b0"), 15],
                            sym("nl"),
                            sym("hw")
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("elen")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("eb"),
                                        sym("i64"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("es"), sym("i")]]
                                    ]
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_modexp_step4",
                                    sym("sb"),
                                    vec![sym("shr"), sym("eb"), 4],
                                    sym("nl"),
                                    sym("hw")
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_modexp_step4",
                                    sym("sb"),
                                    vec![sym("and"), sym("eb"), 15],
                                    sym("nl"),
                                    sym("hw")
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("j"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("j"), sym("stride")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("winp")], sym("j"), 0],
                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 8]]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("winp")], 0, 1],
                vec![
                    sym("call-void"),
                    "rt_w1d_modexp_mont_mul",
                    sym("tmpp"),
                    sym("accp"),
                    sym("winp"),
                    sym("sb"),
                    sym("nl"),
                    sym("hw")
                ],
                vec![
                    sym("call-void"),
                    "rt_w1d_modexp_pack_be",
                    vec![sym("+"), sym("oo"), 16],
                    sym("tmpp"),
                    sym("mlen")
                ],
                vec![
                    sym("call-void"),
                    "rt_w1d_aead_zero_buf",
                    sym("scr"),
                    vec![sym("+"), 4128, vec![sym("shl"), sym("stride"), 4]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_modexp_scrub_stack",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noinline")],
            vec![
                sym("let"),
                vec![vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 14336]]],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("buf"), 14336]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_modexp_ct",
            vec![vec![sym("base"), sym("val")], vec![sym("exp"), sym("val")], vec![sym("mod"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("base")]],
                    vec![sym("we"), sym("i64"), vec![sym("val->i64"), sym("exp")]],
                    vec![sym("wm"), sym("i64"), vec![sym("val->i64"), sym("mod")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wb"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("we"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wm"), 7], 2]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("blen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 2]], 8]
                        ],
                        vec![
                            sym("elen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("we"), 2]], 8]
                        ],
                        vec![
                            sym("mlen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wm"), 2]], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>"), vec![sym("-"), sym("mlen"), 1], 511],
                            vec![sym("u>"), sym("blen"), 512],
                            vec![sym("u>"), sym("elen"), 512]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_modexp_bad"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("mp0"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), sym("wm"), 2], 16]]
                            ],
                            vec![
                                sym("last"),
                                sym("i64"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), sym("mp0"), vec![sym("-"), sym("mlen"), 1]]
                                ]
                            ],
                            vec![sym("hi_or"), sym("i64"), 0],
                            vec![sym("i"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), vec![sym("-"), sym("mlen"), 1]],
                            vec![
                                sym("set!"),
                                sym("hi_or"),
                                vec![
                                    sym("or"),
                                    sym("hi_or"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("mp0"), sym("i")]]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("bad"),
                                    sym("i64"),
                                    vec![
                                        sym("or"),
                                        vec![sym("xor"), vec![sym("and"), sym("last"), 1], 1],
                                        vec![
                                            sym("and"),
                                            vec![sym("select"), vec![sym("=="), sym("hi_or"), 0], 1, 0],
                                            vec![sym("select"), vec![sym("<"), sym("last"), 3], 1, 0]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("bad"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_modexp_bad"]],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("nl"), sym("i64"), vec![sym("shr"), vec![sym("+"), sym("mlen"), 7], 3]],
                                vec![sym("nl2"), sym("i64"), vec![sym("*"), sym("nl"), sym("nl")]]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1d_sb_charge",
                                vec![
                                    sym("+"),
                                    vec![sym("+"), 1, vec![sym("shl"), sym("nl2"), 2]],
                                    vec![
                                        sym("shr"),
                                        vec![sym("*"), sym("nl2"), vec![sym("+"), vec![sym("shl"), sym("elen"), 3], 48]],
                                        2
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("mlen")]],
                            vec![sym("ob"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("base")], 2]],
                            vec![sym("oe"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("exp")], 2]],
                            vec![sym("om"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("mod")], 2]],
                            vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]
                        ],
                        vec![sym("call-void"), "rt_w1d_modexp_raw", sym("ob"), sym("oe"), sym("om"), sym("oo")],
                        vec![sym("call-void"), "rt_w1d_modexp_scrub_stack"],
                        vec![sym("ret"), sym("out")]
                    ]
                ]
            ]
        ]
    ]
}

/// Complete modexp routine list merged into `xa-air-rt-w1d-routines`.
pub fn xa_air_rt_w1d_modexp_routines() -> Val {
    xa_append_fast(
        xa_air_rt_w1d_modexp_mul_routines(),
        xa_append_fast(
            xa_air_rt_w1d_modexp_arith_routines(),
            xa_append_fast(
                xa_air_rt_w1d_modexp_io_routines(),
                xa_append_fast(xa_air_rt_w1d_modexp_prep_routines(), xa_air_rt_w1d_modexp_entry_routines())
            )
        )
    )
}

