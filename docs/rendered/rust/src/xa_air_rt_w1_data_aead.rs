// [Alien pure view (rust) | 10 fns, 0 structs | 0 effectful]

/// Data definitions for AEAD: lazy CPUID flag word, public AES Rcon, and error strings.
pub fn xa_air_rt_w1d_aead_data() -> Val {
    vec![
        vec![sym("data"), "rt_d_aead_hw_flags", "raw", vec![0, 0, 0, 0, 0, 0, 0, 0]],
        vec![sym("data"), "rt_d_aead_bad_key", "string", "AEAD: invalid key length\n"],
        vec![sym("data"), "rt_d_aead_bad_nonce", "string", "AEAD: invalid nonce length\n"],
        vec![sym("data"), "rt_d_aead_bad_blk", "string", "AES-128-ECB: block must be 16 bytes\n"],
        vec![
            sym("data"),
            "rt_d_aead_too_long",
            "string",
            "AEAD: plaintext exceeds the per-nonce length limit\n"
        ],
        vec![
            sym("data"),
            "rt_d_aes_rcon",
            "raw",
            vec![1, 2, 4, 8, 16, 32, 64, 128, 27, 54, 0, 0, 0, 0, 0, 0]
        ]
    ]
}

/// Portable AES-128/256 key expansion (16 B -> 176 B, 32 B -> 240 B) and single-block encryption with `nr` rounds.
// local
fn xa_air_rt_w1d_aead_aes_sw() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_aes_gf8_mul",
            vec![vec![sym("x"), sym("i64")], vec![sym("y"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("a"), sym("i64"), sym("x")],
                    vec![sym("b"), sym("i64"), sym("y")],
                    vec![sym("p"), sym("i64"), 0],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), 8],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("lo"), sym("i64"), vec![sym("and"), sym("b"), 72340172838076673]],
                            vec![sym("hi"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("a"), 7], 72340172838076673]]
                        ],
                        vec![
                            sym("set!"),
                            sym("p"),
                            vec![sym("xor"), sym("p"), vec![sym("and"), sym("a"), vec![sym("*"), sym("lo"), 255]]]
                        ],
                        vec![
                            sym("set!"),
                            sym("a"),
                            vec![
                                sym("xor"),
                                vec![sym("and"), vec![sym("shl"), sym("a"), 1], -72340172838076674],
                                vec![sym("*"), sym("hi"), 27]
                            ]
                        ],
                        vec![sym("set!"), sym("b"), vec![sym("shr"), sym("b"), 1]]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), sym("p")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_aes_byte_rot",
            vec![vec![sym("x"), sym("i64")], vec![sym("n"), sym("i64")], vec![sym("mask"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("ret"),
                vec![
                    sym("or"),
                    vec![sym("and"), vec![sym("shl"), sym("x"), sym("n")], sym("mask")],
                    vec![
                        sym("and"),
                        vec![sym("shr"), sym("x"), vec![sym("-"), 8, sym("n")]],
                        vec![sym("xor"), sym("mask"), -1]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_aes_sub_bytes",
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("a2"), sym("i64"), vec![sym("call"), "rt_w1d_aes_gf8_mul", sym("x"), sym("x")]],
                    vec![sym("a3"), sym("i64"), vec![sym("call"), "rt_w1d_aes_gf8_mul", sym("a2"), sym("x")]],
                    vec![sym("a6"), sym("i64"), vec![sym("call"), "rt_w1d_aes_gf8_mul", sym("a3"), sym("a3")]],
                    vec![sym("a12"), sym("i64"), vec![sym("call"), "rt_w1d_aes_gf8_mul", sym("a6"), sym("a6")]],
                    vec![sym("a15"), sym("i64"), vec![sym("call"), "rt_w1d_aes_gf8_mul", sym("a12"), sym("a3")]],
                    vec![sym("a30"), sym("i64"), vec![sym("call"), "rt_w1d_aes_gf8_mul", sym("a15"), sym("a15")]],
                    vec![sym("a60"), sym("i64"), vec![sym("call"), "rt_w1d_aes_gf8_mul", sym("a30"), sym("a30")]],
                    vec![sym("a120"), sym("i64"), vec![sym("call"), "rt_w1d_aes_gf8_mul", sym("a60"), sym("a60")]],
                    vec![sym("a240"), sym("i64"), vec![sym("call"), "rt_w1d_aes_gf8_mul", sym("a120"), sym("a120")]],
                    vec![sym("a252"), sym("i64"), vec![sym("call"), "rt_w1d_aes_gf8_mul", sym("a240"), sym("a12")]],
                    vec![sym("a"), sym("i64"), vec![sym("call"), "rt_w1d_aes_gf8_mul", sym("a252"), sym("a2")]],
                    vec![
                        sym("r1"),
                        sym("i64"),
                        vec![sym("call"), "rt_w1d_aes_byte_rot", sym("a"), 1, -72340172838076674]
                    ],
                    vec![
                        sym("r2"),
                        sym("i64"),
                        vec![sym("call"), "rt_w1d_aes_byte_rot", sym("a"), 2, -217020518514230020]
                    ],
                    vec![
                        sym("r3"),
                        sym("i64"),
                        vec![sym("call"), "rt_w1d_aes_byte_rot", sym("a"), 3, -506381209866536712]
                    ],
                    vec![
                        sym("r4"),
                        sym("i64"),
                        vec![sym("call"), "rt_w1d_aes_byte_rot", sym("a"), 4, -1085102592571150096]
                    ]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("xor"),
                        vec![sym("xor"), vec![sym("xor"), sym("a"), sym("r1")], vec![sym("xor"), sym("r2"), sym("r3")]],
                        vec![sym("xor"), sym("r4"), 7161677110969590627]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_aes128_expand_sw",
            vec![vec![sym("kp"), sym("i64")], vec![sym("rk"), sym("ptr")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("rc"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_aes_rcon"]]]
                    ]
                ],
                vec![sym("memcpy"), sym("rk"), vec![sym("i64->ptr"), sym("kp")], 16],
                vec![
                    sym("let"),
                    vec![vec![sym("r"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("r"), 10],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("po"), sym("i64"), vec![sym("*"), sym("r"), 16]],
                                vec![sym("no"), sym("i64"), vec![sym("+"), sym("po"), 16]],
                                vec![
                                    sym("word"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i32"), sym("rk"), vec![sym("+"), sym("po"), 12]]
                                    ]
                                ],
                                vec![
                                    sym("rot"),
                                    sym("i64"),
                                    vec![sym("or"), vec![sym("shr"), sym("word"), 8], vec![sym("shl"), sym("word"), 24]]
                                ],
                                vec![sym("sb"), sym("i64"), vec![sym("call"), "rt_w1d_aes_sub_bytes", sym("rot")]],
                                vec![
                                    sym("first"),
                                    sym("i32"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![
                                            sym("xor"),
                                            sym("sb"),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("rc"), sym("r")]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("rk"),
                                sym("no"),
                                vec![
                                    sym("trunc"),
                                    sym("i32"),
                                    vec![
                                        sym("xor"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("rk"), sym("po")]],
                                        vec![sym("zext"), sym("i64"), sym("first")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("j"), sym("i64"), 4]],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("j"), 16],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        sym("rk"),
                                        vec![sym("+"), sym("no"), sym("j")],
                                        vec![
                                            sym("trunc"),
                                            sym("i8"),
                                            vec![
                                                sym("xor"),
                                                vec![
                                                    sym("zext"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i8"), sym("rk"), vec![sym("+"), sym("po"), sym("j")]]
                                                ],
                                                vec![
                                                    sym("zext"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i8"), sym("rk"), vec![sym("+"), sym("no"), vec![sym("-"), sym("j"), 4]]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("r"), vec![sym("+"), sym("r"), 1]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_aes256_expand_sw",
            vec![vec![sym("kp"), sym("i64")], vec![sym("rk"), sym("ptr")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("rc"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_aes_rcon"]]]
                    ]
                ],
                vec![sym("memcpy"), sym("rk"), vec![sym("i64->ptr"), sym("kp")], 32],
                vec![
                    sym("let"),
                    vec![vec![sym("i"), sym("i64"), 8]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), 60],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("prev"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i32"), sym("rk"), vec![sym("*"), vec![sym("-"), sym("i"), 1], 4]]
                                    ]
                                ],
                                vec![sym("m"), sym("i64"), vec![sym("and"), sym("i"), 7]],
                                vec![
                                    sym("rot"),
                                    sym("i64"),
                                    vec![sym("or"), vec![sym("shr"), sym("prev"), 8], vec![sym("shl"), sym("prev"), 24]]
                                ],
                                vec![
                                    sym("tw"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("m"), 0],
                                        vec![
                                            sym("xor"),
                                            vec![sym("call"), "rt_w1d_aes_sub_bytes", sym("rot")],
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), sym("rc"), vec![sym("-"), vec![sym("shr"), sym("i"), 3], 1]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("m"), 4],
                                            vec![sym("call"), "rt_w1d_aes_sub_bytes", sym("prev")],
                                            sym("prev")
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("rk"),
                                vec![sym("*"), sym("i"), 4],
                                vec![
                                    sym("trunc"),
                                    sym("i32"),
                                    vec![
                                        sym("xor"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i32"), sym("rk"), vec![sym("*"), vec![sym("-"), sym("i"), 8], 4]]
                                        ],
                                        sym("tw")
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_aes_xtime",
            vec![vec![sym("x"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("hi"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("x"), 7], 1]],
                    vec![sym("m"), sym("i64"), vec![sym("-"), 0, sym("hi")]]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("and"),
                        vec![sym("xor"), vec![sym("shl"), sym("x"), 1], vec![sym("and"), sym("m"), 27]],
                        255
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_aes_enc_sw",
            vec![
                vec![sym("rk"), sym("ptr")],
                vec![sym("nr"), sym("i64")],
                vec![sym("inp"), sym("i64")],
                vec![sym("outp"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("st"), sym("ptr"), vec![sym("alloca"), 32]],
                    vec![sym("ip"), sym("ptr"), vec![sym("i64->ptr"), sym("inp")]],
                    vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("outp")]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), 16],
                    vec![
                        sym("store"),
                        sym("i8"),
                        sym("st"),
                        sym("i"),
                        vec![
                            sym("trunc"),
                            sym("i8"),
                            vec![
                                sym("xor"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("ip"), sym("i")]],
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("rk"), sym("i")]]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("r"), sym("i64"), 1]],
                    vec![
                        sym("while"),
                        vec![sym("<="), sym("r"), sym("nr")],
                        vec![
                            sym("let"),
                            vec![vec![sym("ro"), sym("i64"), vec![sym("*"), sym("r"), 16]]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("st"),
                                0,
                                vec![sym("call"), "rt_w1d_aes_sub_bytes", vec![sym("load"), sym("i64"), sym("st"), 0]]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("st"),
                                8,
                                vec![sym("call"), "rt_w1d_aes_sub_bytes", vec![sym("load"), sym("i64"), sym("st"), 8]]
                            ],
                            vec![sym("store"), sym("i8"), sym("st"), 16, vec![sym("load"), sym("i8"), sym("st"), 0]],
                            vec![sym("store"), sym("i8"), sym("st"), 17, vec![sym("load"), sym("i8"), sym("st"), 5]],
                            vec![sym("store"), sym("i8"), sym("st"), 18, vec![sym("load"), sym("i8"), sym("st"), 10]],
                            vec![sym("store"), sym("i8"), sym("st"), 19, vec![sym("load"), sym("i8"), sym("st"), 15]],
                            vec![sym("store"), sym("i8"), sym("st"), 20, vec![sym("load"), sym("i8"), sym("st"), 4]],
                            vec![sym("store"), sym("i8"), sym("st"), 21, vec![sym("load"), sym("i8"), sym("st"), 9]],
                            vec![sym("store"), sym("i8"), sym("st"), 22, vec![sym("load"), sym("i8"), sym("st"), 14]],
                            vec![sym("store"), sym("i8"), sym("st"), 23, vec![sym("load"), sym("i8"), sym("st"), 3]],
                            vec![sym("store"), sym("i8"), sym("st"), 24, vec![sym("load"), sym("i8"), sym("st"), 8]],
                            vec![sym("store"), sym("i8"), sym("st"), 25, vec![sym("load"), sym("i8"), sym("st"), 13]],
                            vec![sym("store"), sym("i8"), sym("st"), 26, vec![sym("load"), sym("i8"), sym("st"), 2]],
                            vec![sym("store"), sym("i8"), sym("st"), 27, vec![sym("load"), sym("i8"), sym("st"), 7]],
                            vec![sym("store"), sym("i8"), sym("st"), 28, vec![sym("load"), sym("i8"), sym("st"), 12]],
                            vec![sym("store"), sym("i8"), sym("st"), 29, vec![sym("load"), sym("i8"), sym("st"), 1]],
                            vec![sym("store"), sym("i8"), sym("st"), 30, vec![sym("load"), sym("i8"), sym("st"), 6]],
                            vec![sym("store"), sym("i8"), sym("st"), 31, vec![sym("load"), sym("i8"), sym("st"), 11]],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("r"), sym("nr")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("c"), sym("i64"), 0]],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("c"), 16],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![
                                                    sym("a0"),
                                                    sym("i64"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("st"), vec![sym("+"), 16, sym("c")]]]
                                                ],
                                                vec![
                                                    sym("a1"),
                                                    sym("i64"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("st"), vec![sym("+"), 17, sym("c")]]]
                                                ],
                                                vec![
                                                    sym("a2"),
                                                    sym("i64"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("st"), vec![sym("+"), 18, sym("c")]]]
                                                ],
                                                vec![
                                                    sym("a3"),
                                                    sym("i64"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("st"), vec![sym("+"), 19, sym("c")]]]
                                                ],
                                                vec![
                                                    sym("t0"),
                                                    sym("i64"),
                                                    vec![sym("xor"), vec![sym("xor"), sym("a0"), sym("a1")], vec![sym("xor"), sym("a2"), sym("a3")]]
                                                ],
                                                vec![
                                                    sym("x0"),
                                                    sym("i64"),
                                                    vec![sym("call"), "rt_w1d_aes_xtime", vec![sym("xor"), sym("a0"), sym("a1")]]
                                                ],
                                                vec![
                                                    sym("x1"),
                                                    sym("i64"),
                                                    vec![sym("call"), "rt_w1d_aes_xtime", vec![sym("xor"), sym("a1"), sym("a2")]]
                                                ],
                                                vec![
                                                    sym("x2"),
                                                    sym("i64"),
                                                    vec![sym("call"), "rt_w1d_aes_xtime", vec![sym("xor"), sym("a2"), sym("a3")]]
                                                ],
                                                vec![
                                                    sym("x3"),
                                                    sym("i64"),
                                                    vec![sym("call"), "rt_w1d_aes_xtime", vec![sym("xor"), sym("a3"), sym("a0")]]
                                                ]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i8"),
                                                sym("st"),
                                                sym("c"),
                                                vec![
                                                    sym("trunc"),
                                                    sym("i8"),
                                                    vec![
                                                        sym("xor"),
                                                        vec![sym("xor"), sym("a0"), vec![sym("xor"), sym("t0"), sym("x0")]],
                                                        vec![
                                                            sym("zext"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i8"), sym("rk"), vec![sym("+"), sym("ro"), sym("c")]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i8"),
                                                sym("st"),
                                                vec![sym("+"), sym("c"), 1],
                                                vec![
                                                    sym("trunc"),
                                                    sym("i8"),
                                                    vec![
                                                        sym("xor"),
                                                        vec![sym("xor"), sym("a1"), vec![sym("xor"), sym("t0"), sym("x1")]],
                                                        vec![
                                                            sym("zext"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i8"), sym("rk"), vec![sym("+"), sym("ro"), vec![sym("+"), sym("c"), 1]]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i8"),
                                                sym("st"),
                                                vec![sym("+"), sym("c"), 2],
                                                vec![
                                                    sym("trunc"),
                                                    sym("i8"),
                                                    vec![
                                                        sym("xor"),
                                                        vec![sym("xor"), sym("a2"), vec![sym("xor"), sym("t0"), sym("x2")]],
                                                        vec![
                                                            sym("zext"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i8"), sym("rk"), vec![sym("+"), sym("ro"), vec![sym("+"), sym("c"), 2]]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i8"),
                                                sym("st"),
                                                vec![sym("+"), sym("c"), 3],
                                                vec![
                                                    sym("trunc"),
                                                    sym("i8"),
                                                    vec![
                                                        sym("xor"),
                                                        vec![sym("xor"), sym("a3"), vec![sym("xor"), sym("t0"), sym("x3")]],
                                                        vec![
                                                            sym("zext"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i8"), sym("rk"), vec![sym("+"), sym("ro"), vec![sym("+"), sym("c"), 3]]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 4]]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("k"), sym("i64"), 0]],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("k"), 16],
                                        vec![
                                            sym("store"),
                                            sym("i8"),
                                            sym("op"),
                                            sym("k"),
                                            vec![
                                                sym("trunc"),
                                                sym("i8"),
                                                vec![
                                                    sym("xor"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("st"), vec![sym("+"), 16, sym("k")]]],
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i8"), sym("rk"), vec![sym("+"), sym("ro"), sym("k")]]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("r"), vec![sym("+"), sym("r"), 1]]
                    ]
                ]
            ]
        ]
    ]
}

/// Portable GHASH + AES-128/256-GCM fallback (`rt_w1d_ghash_mul_sw`, `rt_w1d_ghash_update_sw`, `rt_w1d_aes_gcm_sw`).
// local
fn xa_air_rt_w1d_aead_gcm_sw() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_ghash_mul_sw",
            vec![vec![sym("x"), sym("ptr")], vec![sym("h"), sym("ptr")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("xh"), sym("i64"), vec![sym("load"), sym("i64"), sym("x"), 0]],
                    vec![sym("xl"), sym("i64"), vec![sym("load"), sym("i64"), sym("x"), 8]],
                    vec![sym("vh"), sym("i64"), vec![sym("load"), sym("i64"), sym("h"), 0]],
                    vec![sym("vl"), sym("i64"), vec![sym("load"), sym("i64"), sym("h"), 8]],
                    vec![sym("zh"), sym("i64"), 0],
                    vec![sym("zl"), sym("i64"), 0],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), 128],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("bit"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("i"), 64],
                                    vec![sym("and"), vec![sym("shr"), sym("xh"), vec![sym("-"), 63, sym("i")]], 1],
                                    vec![sym("and"), vec![sym("shr"), sym("xl"), vec![sym("-"), 127, sym("i")]], 1]
                                ]
                            ],
                            vec![sym("mask"), sym("i64"), vec![sym("-"), 0, sym("bit")]]
                        ],
                        vec![sym("set!"), sym("zh"), vec![sym("xor"), sym("zh"), vec![sym("and"), sym("vh"), sym("mask")]]],
                        vec![sym("set!"), sym("zl"), vec![sym("xor"), sym("zl"), vec![sym("and"), sym("vl"), sym("mask")]]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("lsb"), sym("i64"), vec![sym("and"), sym("vl"), 1]],
                                vec![sym("rm"), sym("i64"), vec![sym("-"), 0, sym("lsb")]]
                            ],
                            vec![
                                sym("set!"),
                                sym("vl"),
                                vec![sym("or"), vec![sym("shr"), sym("vl"), 1], vec![sym("shl"), sym("vh"), 63]]
                            ],
                            vec![
                                sym("set!"),
                                sym("vh"),
                                vec![sym("xor"), vec![sym("shr"), sym("vh"), 1], vec![sym("and"), sym("rm"), -2233785415175766016]]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("store"), sym("i64"), sym("x"), 0, sym("zh")],
                vec![sym("store"), sym("i64"), sym("x"), 8, sym("zl")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_ghash_update_sw",
            vec![
                vec![sym("x"), sym("ptr")],
                vec![sym("h"), sym("ptr")],
                vec![sym("bp"), sym("i64")],
                vec![sym("blen"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("pos"), sym("i64"), 0], vec![sym("tmp"), sym("ptr"), vec![sym("alloca"), 16]]],
                vec![
                    sym("while"),
                    vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("blen")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bp"), sym("pos")]]],
                            vec![sym("bh"), sym("i64"), vec![sym("bswap64"), vec![sym("load"), sym("i64"), sym("p"), 0]]],
                            vec![sym("bl"), sym("i64"), vec![sym("bswap64"), vec![sym("load"), sym("i64"), sym("p"), 8]]]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("x"),
                            0,
                            vec![sym("xor"), vec![sym("load"), sym("i64"), sym("x"), 0], sym("bh")]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("x"),
                            8,
                            vec![sym("xor"), vec![sym("load"), sym("i64"), sym("x"), 8], sym("bl")]
                        ],
                        vec![sym("call-void"), "rt_w1d_ghash_mul_sw", sym("x"), sym("h")]
                    ],
                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("pos"), sym("blen")],
                    vec![
                        sym("let"),
                        vec![vec![sym("rem"), sym("i64"), vec![sym("-"), sym("blen"), sym("pos")]]],
                        vec![sym("store"), sym("i64"), sym("tmp"), 0, 0],
                        vec![sym("store"), sym("i64"), sym("tmp"), 8, 0],
                        vec![
                            sym("memcpy"),
                            sym("tmp"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("bp"), sym("pos")]],
                            sym("rem")
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("x"),
                            0,
                            vec![
                                sym("xor"),
                                vec![sym("load"), sym("i64"), sym("x"), 0],
                                vec![sym("bswap64"), vec![sym("load"), sym("i64"), sym("tmp"), 0]]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("x"),
                            8,
                            vec![
                                sym("xor"),
                                vec![sym("load"), sym("i64"), sym("x"), 8],
                                vec![sym("bswap64"), vec![sym("load"), sym("i64"), sym("tmp"), 8]]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w1d_ghash_mul_sw", sym("x"), sym("h")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_gcm_tag_sw",
            vec![
                vec![sym("x"), sym("ptr")],
                vec![sym("h"), sym("ptr")],
                vec![sym("ej0"), sym("ptr")],
                vec![sym("alen"), sym("i64")],
                vec![sym("ilen"), sym("i64")],
                vec![sym("tp"), sym("ptr")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("store"),
                sym("i64"),
                sym("x"),
                0,
                vec![sym("xor"), vec![sym("load"), sym("i64"), sym("x"), 0], vec![sym("shl"), sym("alen"), 3]]
            ],
            vec![
                sym("store"),
                sym("i64"),
                sym("x"),
                8,
                vec![sym("xor"), vec![sym("load"), sym("i64"), sym("x"), 8], vec![sym("shl"), sym("ilen"), 3]]
            ],
            vec![sym("call-void"), "rt_w1d_ghash_mul_sw", sym("x"), sym("h")],
            vec![
                sym("store"),
                sym("i64"),
                sym("tp"),
                0,
                vec![
                    sym("xor"),
                    vec![sym("bswap64"), vec![sym("load"), sym("i64"), sym("x"), 0]],
                    vec![sym("load"), sym("i64"), sym("ej0"), 0]
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                sym("tp"),
                8,
                vec![
                    sym("xor"),
                    vec![sym("bswap64"), vec![sym("load"), sym("i64"), sym("x"), 8]],
                    vec![sym("load"), sym("i64"), sym("ej0"), 8]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_aes_gcm_sw",
            vec![vec![sym("ctx"), sym("ptr")], vec![sym("nr"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("kp"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 0]],
                    vec![sym("np"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 8]],
                    vec![sym("ap"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 16]],
                    vec![sym("alen"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 24]],
                    vec![sym("inp"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 32]],
                    vec![sym("ilen"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 40]],
                    vec![sym("outp"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 48]],
                    vec![sym("tagp"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 56]],
                    vec![sym("isdec"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 64]],
                    vec![sym("rk"), sym("ptr"), vec![sym("alloca"), 240]],
                    vec![sym("hraw"), sym("ptr"), vec![sym("alloca"), 16]],
                    vec![sym("h"), sym("ptr"), vec![sym("alloca"), 16]],
                    vec![sym("x"), sym("ptr"), vec![sym("alloca"), 16]],
                    vec![sym("j0"), sym("ptr"), vec![sym("alloca"), 16]],
                    vec![sym("ej0"), sym("ptr"), vec![sym("alloca"), 16]],
                    vec![sym("ks"), sym("ptr"), vec![sym("alloca"), 16]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("nr"), 14],
                    vec![sym("call-void"), "rt_w1d_aes256_expand_sw", sym("kp"), sym("rk")],
                    vec![sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), sym("rk")]
                ],
                vec![sym("store"), sym("i64"), sym("hraw"), 0, 0],
                vec![sym("store"), sym("i64"), sym("hraw"), 8, 0],
                vec![
                    sym("call-void"),
                    "rt_w1d_aes_enc_sw",
                    sym("rk"),
                    sym("nr"),
                    vec![sym("ptr->i64"), sym("hraw")],
                    vec![sym("ptr->i64"), sym("hraw")]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("h"),
                    0,
                    vec![sym("bswap64"), vec![sym("load"), sym("i64"), sym("hraw"), 0]]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("h"),
                    8,
                    vec![sym("bswap64"), vec![sym("load"), sym("i64"), sym("hraw"), 8]]
                ],
                vec![sym("memcpy"), sym("j0"), vec![sym("i64->ptr"), sym("np")], 12],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("j0"),
                    12,
                    vec![sym("bswap32"), vec![sym("trunc"), sym("i32"), 1]]
                ],
                vec![
                    sym("call-void"),
                    "rt_w1d_aes_enc_sw",
                    sym("rk"),
                    sym("nr"),
                    vec![sym("ptr->i64"), sym("j0")],
                    vec![sym("ptr->i64"), sym("ej0")]
                ],
                vec![sym("store"), sym("i64"), sym("x"), 0, 0],
                vec![sym("store"), sym("i64"), sym("x"), 8, 0],
                vec![sym("call-void"), "rt_w1d_ghash_update_sw", sym("x"), sym("h"), sym("ap"), sym("alen")],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("isdec"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("tag"), sym("ptr"), vec![sym("alloca"), 16]]],
                        vec![sym("call-void"), "rt_w1d_ghash_update_sw", sym("x"), sym("h"), sym("inp"), sym("ilen")],
                        vec![
                            sym("call-void"),
                            "rt_w1d_gcm_tag_sw",
                            sym("x"),
                            sym("h"),
                            sym("ej0"),
                            sym("alen"),
                            sym("ilen"),
                            sym("tag")
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("call"), "rt_w1d_aead_tag_eq", vec![sym("ptr->i64"), sym("tag")], sym("tagp")],
                                1
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("ctr"), sym("i64"), 2], vec![sym("pos"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("pos"), sym("ilen")],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("j0"),
                            12,
                            vec![sym("bswap32"), vec![sym("trunc"), sym("i32"), sym("ctr")]]
                        ],
                        vec![sym("set!"), sym("ctr"), vec![sym("and"), vec![sym("+"), sym("ctr"), 1], 4294967295]],
                        vec![
                            sym("call-void"),
                            "rt_w1d_aes_enc_sw",
                            sym("rk"),
                            sym("nr"),
                            vec![sym("ptr->i64"), sym("j0")],
                            vec![sym("ptr->i64"), sym("ks")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("rem"), sym("i64"), vec![sym("-"), sym("ilen"), sym("pos")]]],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("rem"), 16],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("ip"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("inp"), sym("pos")]]],
                                        vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("outp"), sym("pos")]]]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        sym("op"),
                                        0,
                                        vec![
                                            sym("xor"),
                                            vec![sym("load"), sym("i64"), sym("ip"), 0],
                                            vec![sym("load"), sym("i64"), sym("ks"), 0]
                                        ]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        sym("op"),
                                        8,
                                        vec![
                                            sym("xor"),
                                            vec![sym("load"), sym("i64"), sym("ip"), 8],
                                            vec![sym("load"), sym("i64"), sym("ks"), 8]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("k"), sym("i64"), 0]],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("k"), sym("rem")],
                                        vec![
                                            sym("store"),
                                            sym("i8"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("outp"), vec![sym("+"), sym("pos"), sym("k")]]],
                                            0,
                                            vec![
                                                sym("trunc"),
                                                sym("i8"),
                                                vec![
                                                    sym("xor"),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("load"),
                                                            sym("i8"),
                                                            vec![sym("i64->ptr"), vec![sym("+"), sym("inp"), vec![sym("+"), sym("pos"), sym("k")]]],
                                                            0
                                                        ]
                                                    ],
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("ks"), sym("k")]]
                                                ]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                    ],
                                    vec![sym("set!"), sym("pos"), sym("ilen")]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("isdec"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_w1d_ghash_update_sw", sym("x"), sym("h"), sym("outp"), sym("ilen")],
                        vec![
                            sym("call-void"),
                            "rt_w1d_gcm_tag_sw",
                            sym("x"),
                            sym("h"),
                            sym("ej0"),
                            sym("alen"),
                            sym("ilen"),
                            vec![sym("i64->ptr"), sym("tagp")]
                        ]
                    ]
                ],
                vec![sym("ret"), 1]
            ]
        ]
    ]
}

/// Portable RFC 8439 ChaCha20 1-block and XOR stream routines (`rt_w1d_chacha20_block_sw`, `rt_w1d_chacha20_xor_sw`).
// local
fn xa_air_rt_w1d_aead_chacha_sw() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_chacha20_block_sw",
            vec![
                vec![sym("kp"), sym("i64")],
                vec![sym("np"), sym("i64")],
                vec![sym("ctr"), sym("i64")],
                vec![sym("out64"), sym("ptr")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("k"), sym("ptr"), vec![sym("i64->ptr"), sym("kp")]],
                    vec![sym("n"), sym("ptr"), vec![sym("i64->ptr"), sym("np")]],
                    vec![sym("s0"), sym("i64"), 1634760805],
                    vec![sym("s1"), sym("i64"), 857760878],
                    vec![sym("s2"), sym("i64"), 2036477234],
                    vec![sym("s3"), sym("i64"), 1797285236],
                    vec![
                        sym("s4"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("k"), 0]]
                    ],
                    vec![
                        sym("s5"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("k"), 4]]
                    ],
                    vec![
                        sym("s6"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("k"), 8]]
                    ],
                    vec![
                        sym("s7"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("k"), 12]]
                    ],
                    vec![
                        sym("s8"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("k"), 16]]
                    ],
                    vec![
                        sym("s9"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("k"), 20]]
                    ],
                    vec![
                        sym("s10"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("k"), 24]]
                    ],
                    vec![
                        sym("s11"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("k"), 28]]
                    ],
                    vec![sym("s12"), sym("i64"), sym("ctr")],
                    vec![
                        sym("s13"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("n"), 0]]
                    ],
                    vec![
                        sym("s14"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("n"), 4]]
                    ],
                    vec![
                        sym("s15"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("n"), 8]]
                    ],
                    vec![sym("x0"), sym("i64"), sym("s0")],
                    vec![sym("x1"), sym("i64"), sym("s1")],
                    vec![sym("x2"), sym("i64"), sym("s2")],
                    vec![sym("x3"), sym("i64"), sym("s3")],
                    vec![sym("x4"), sym("i64"), sym("s4")],
                    vec![sym("x5"), sym("i64"), sym("s5")],
                    vec![sym("x6"), sym("i64"), sym("s6")],
                    vec![sym("x7"), sym("i64"), sym("s7")],
                    vec![sym("x8"), sym("i64"), sym("s8")],
                    vec![sym("x9"), sym("i64"), sym("s9")],
                    vec![sym("x10"), sym("i64"), sym("s10")],
                    vec![sym("x11"), sym("i64"), sym("s11")],
                    vec![sym("x12"), sym("i64"), sym("s12")],
                    vec![sym("x13"), sym("i64"), sym("s13")],
                    vec![sym("x14"), sym("i64"), sym("s14")],
                    vec![sym("x15"), sym("i64"), sym("s15")],
                    vec![sym("r"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("r"), 10],
                    vec![sym("set!"), sym("x0"), vec![sym("+"), sym("x0"), sym("x4")]],
                    vec![sym("set!"), sym("x12"), vec![sym("rotr32"), vec![sym("xor"), sym("x12"), sym("x0")], 16]],
                    vec![sym("set!"), sym("x8"), vec![sym("+"), sym("x8"), sym("x12")]],
                    vec![sym("set!"), sym("x4"), vec![sym("rotr32"), vec![sym("xor"), sym("x4"), sym("x8")], 20]],
                    vec![sym("set!"), sym("x0"), vec![sym("+"), sym("x0"), sym("x4")]],
                    vec![sym("set!"), sym("x12"), vec![sym("rotr32"), vec![sym("xor"), sym("x12"), sym("x0")], 24]],
                    vec![sym("set!"), sym("x8"), vec![sym("+"), sym("x8"), sym("x12")]],
                    vec![sym("set!"), sym("x4"), vec![sym("rotr32"), vec![sym("xor"), sym("x4"), sym("x8")], 25]],
                    vec![sym("set!"), sym("x1"), vec![sym("+"), sym("x1"), sym("x5")]],
                    vec![sym("set!"), sym("x13"), vec![sym("rotr32"), vec![sym("xor"), sym("x13"), sym("x1")], 16]],
                    vec![sym("set!"), sym("x9"), vec![sym("+"), sym("x9"), sym("x13")]],
                    vec![sym("set!"), sym("x5"), vec![sym("rotr32"), vec![sym("xor"), sym("x5"), sym("x9")], 20]],
                    vec![sym("set!"), sym("x1"), vec![sym("+"), sym("x1"), sym("x5")]],
                    vec![sym("set!"), sym("x13"), vec![sym("rotr32"), vec![sym("xor"), sym("x13"), sym("x1")], 24]],
                    vec![sym("set!"), sym("x9"), vec![sym("+"), sym("x9"), sym("x13")]],
                    vec![sym("set!"), sym("x5"), vec![sym("rotr32"), vec![sym("xor"), sym("x5"), sym("x9")], 25]],
                    vec![sym("set!"), sym("x2"), vec![sym("+"), sym("x2"), sym("x6")]],
                    vec![sym("set!"), sym("x14"), vec![sym("rotr32"), vec![sym("xor"), sym("x14"), sym("x2")], 16]],
                    vec![sym("set!"), sym("x10"), vec![sym("+"), sym("x10"), sym("x14")]],
                    vec![sym("set!"), sym("x6"), vec![sym("rotr32"), vec![sym("xor"), sym("x6"), sym("x10")], 20]],
                    vec![sym("set!"), sym("x2"), vec![sym("+"), sym("x2"), sym("x6")]],
                    vec![sym("set!"), sym("x14"), vec![sym("rotr32"), vec![sym("xor"), sym("x14"), sym("x2")], 24]],
                    vec![sym("set!"), sym("x10"), vec![sym("+"), sym("x10"), sym("x14")]],
                    vec![sym("set!"), sym("x6"), vec![sym("rotr32"), vec![sym("xor"), sym("x6"), sym("x10")], 25]],
                    vec![sym("set!"), sym("x3"), vec![sym("+"), sym("x3"), sym("x7")]],
                    vec![sym("set!"), sym("x15"), vec![sym("rotr32"), vec![sym("xor"), sym("x15"), sym("x3")], 16]],
                    vec![sym("set!"), sym("x11"), vec![sym("+"), sym("x11"), sym("x15")]],
                    vec![sym("set!"), sym("x7"), vec![sym("rotr32"), vec![sym("xor"), sym("x7"), sym("x11")], 20]],
                    vec![sym("set!"), sym("x3"), vec![sym("+"), sym("x3"), sym("x7")]],
                    vec![sym("set!"), sym("x15"), vec![sym("rotr32"), vec![sym("xor"), sym("x15"), sym("x3")], 24]],
                    vec![sym("set!"), sym("x11"), vec![sym("+"), sym("x11"), sym("x15")]],
                    vec![sym("set!"), sym("x7"), vec![sym("rotr32"), vec![sym("xor"), sym("x7"), sym("x11")], 25]],
                    vec![sym("set!"), sym("x0"), vec![sym("+"), sym("x0"), sym("x5")]],
                    vec![sym("set!"), sym("x15"), vec![sym("rotr32"), vec![sym("xor"), sym("x15"), sym("x0")], 16]],
                    vec![sym("set!"), sym("x10"), vec![sym("+"), sym("x10"), sym("x15")]],
                    vec![sym("set!"), sym("x5"), vec![sym("rotr32"), vec![sym("xor"), sym("x5"), sym("x10")], 20]],
                    vec![sym("set!"), sym("x0"), vec![sym("+"), sym("x0"), sym("x5")]],
                    vec![sym("set!"), sym("x15"), vec![sym("rotr32"), vec![sym("xor"), sym("x15"), sym("x0")], 24]],
                    vec![sym("set!"), sym("x10"), vec![sym("+"), sym("x10"), sym("x15")]],
                    vec![sym("set!"), sym("x5"), vec![sym("rotr32"), vec![sym("xor"), sym("x5"), sym("x10")], 25]],
                    vec![sym("set!"), sym("x1"), vec![sym("+"), sym("x1"), sym("x6")]],
                    vec![sym("set!"), sym("x12"), vec![sym("rotr32"), vec![sym("xor"), sym("x12"), sym("x1")], 16]],
                    vec![sym("set!"), sym("x11"), vec![sym("+"), sym("x11"), sym("x12")]],
                    vec![sym("set!"), sym("x6"), vec![sym("rotr32"), vec![sym("xor"), sym("x6"), sym("x11")], 20]],
                    vec![sym("set!"), sym("x1"), vec![sym("+"), sym("x1"), sym("x6")]],
                    vec![sym("set!"), sym("x12"), vec![sym("rotr32"), vec![sym("xor"), sym("x12"), sym("x1")], 24]],
                    vec![sym("set!"), sym("x11"), vec![sym("+"), sym("x11"), sym("x12")]],
                    vec![sym("set!"), sym("x6"), vec![sym("rotr32"), vec![sym("xor"), sym("x6"), sym("x11")], 25]],
                    vec![sym("set!"), sym("x2"), vec![sym("+"), sym("x2"), sym("x7")]],
                    vec![sym("set!"), sym("x13"), vec![sym("rotr32"), vec![sym("xor"), sym("x13"), sym("x2")], 16]],
                    vec![sym("set!"), sym("x8"), vec![sym("+"), sym("x8"), sym("x13")]],
                    vec![sym("set!"), sym("x7"), vec![sym("rotr32"), vec![sym("xor"), sym("x7"), sym("x8")], 20]],
                    vec![sym("set!"), sym("x2"), vec![sym("+"), sym("x2"), sym("x7")]],
                    vec![sym("set!"), sym("x13"), vec![sym("rotr32"), vec![sym("xor"), sym("x13"), sym("x2")], 24]],
                    vec![sym("set!"), sym("x8"), vec![sym("+"), sym("x8"), sym("x13")]],
                    vec![sym("set!"), sym("x7"), vec![sym("rotr32"), vec![sym("xor"), sym("x7"), sym("x8")], 25]],
                    vec![sym("set!"), sym("x3"), vec![sym("+"), sym("x3"), sym("x4")]],
                    vec![sym("set!"), sym("x14"), vec![sym("rotr32"), vec![sym("xor"), sym("x14"), sym("x3")], 16]],
                    vec![sym("set!"), sym("x9"), vec![sym("+"), sym("x9"), sym("x14")]],
                    vec![sym("set!"), sym("x4"), vec![sym("rotr32"), vec![sym("xor"), sym("x4"), sym("x9")], 20]],
                    vec![sym("set!"), sym("x3"), vec![sym("+"), sym("x3"), sym("x4")]],
                    vec![sym("set!"), sym("x14"), vec![sym("rotr32"), vec![sym("xor"), sym("x14"), sym("x3")], 24]],
                    vec![sym("set!"), sym("x9"), vec![sym("+"), sym("x9"), sym("x14")]],
                    vec![sym("set!"), sym("x4"), vec![sym("rotr32"), vec![sym("xor"), sym("x4"), sym("x9")], 25]],
                    vec![sym("set!"), sym("r"), vec![sym("+"), sym("r"), 1]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    0,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x0"), sym("s0")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    4,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x1"), sym("s1")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    8,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x2"), sym("s2")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    12,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x3"), sym("s3")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    16,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x4"), sym("s4")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    20,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x5"), sym("s5")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    24,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x6"), sym("s6")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    28,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x7"), sym("s7")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    32,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x8"), sym("s8")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    36,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x9"), sym("s9")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    40,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x10"), sym("s10")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    44,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x11"), sym("s11")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    48,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x12"), sym("s12")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    52,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x13"), sym("s13")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    56,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x14"), sym("s14")]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("out64"),
                    60,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("x15"), sym("s15")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_chacha20_xor_sw",
            vec![
                vec![sym("kp"), sym("i64")],
                vec![sym("np"), sym("i64")],
                vec![sym("ctr"), sym("i64")],
                vec![sym("inp"), sym("i64")],
                vec![sym("ilen"), sym("i64")],
                vec![sym("outp"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("ks"), sym("ptr"), vec![sym("alloca"), 64]], vec![sym("pos"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("pos"), sym("ilen")],
                    vec![sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), sym("ctr"), sym("ks")],
                    vec![sym("set!"), sym("ctr"), vec![sym("and"), vec![sym("+"), sym("ctr"), 1], 4294967295]],
                    vec![
                        sym("let"),
                        vec![vec![sym("rem"), sym("i64"), vec![sym("-"), sym("ilen"), sym("pos")]]],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("rem"), 64],
                            vec![
                                sym("let"),
                                vec![vec![sym("j"), sym("i64"), 0]],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("j"), 64],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("outp"), vec![sym("+"), sym("pos"), sym("j")]]],
                                        0,
                                        vec![
                                            sym("xor"),
                                            vec![
                                                sym("load"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("inp"), vec![sym("+"), sym("pos"), sym("j")]]],
                                                0
                                            ],
                                            vec![sym("load"), sym("i64"), sym("ks"), sym("j")]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 8]]
                                ],
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 64]]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("k"), sym("i64"), 0]],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("k"), sym("rem")],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("outp"), vec![sym("+"), sym("pos"), sym("k")]]],
                                        0,
                                        vec![
                                            sym("trunc"),
                                            sym("i8"),
                                            vec![
                                                sym("xor"),
                                                vec![
                                                    sym("zext"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("load"),
                                                        sym("i8"),
                                                        vec![sym("i64->ptr"), vec![sym("+"), sym("inp"), vec![sym("+"), sym("pos"), sym("k")]]],
                                                        0
                                                    ]
                                                ],
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("ks"), sym("k")]]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                ],
                                vec![sym("set!"), sym("pos"), sym("ilen")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Fast constant-time 5x26-bit Poly1305 (Donna layout) for RFC 8439 AEAD MAC.
// local
fn xa_air_rt_w1d_aead_poly1305() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_poly1305_blk",
            vec![vec![sym("st"), sym("ptr")], vec![sym("bp"), sym("i64")], vec![sym("hibit"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), sym("bp")]],
                    vec![
                        sym("t0"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("p"), 0]]
                    ],
                    vec![
                        sym("t1"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("p"), 4]]
                    ],
                    vec![
                        sym("t2"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("p"), 8]]
                    ],
                    vec![
                        sym("t3"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("p"), 12]]
                    ],
                    vec![
                        sym("h0"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("load"), sym("i64"), sym("st"), 0], vec![sym("and"), sym("t0"), 67108863]]
                    ],
                    vec![
                        sym("h1"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("load"), sym("i64"), sym("st"), 8],
                            vec![
                                sym("and"),
                                vec![sym("or"), vec![sym("shr"), sym("t0"), 26], vec![sym("shl"), sym("t1"), 6]],
                                67108863
                            ]
                        ]
                    ],
                    vec![
                        sym("h2"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("load"), sym("i64"), sym("st"), 16],
                            vec![
                                sym("and"),
                                vec![sym("or"), vec![sym("shr"), sym("t1"), 20], vec![sym("shl"), sym("t2"), 12]],
                                67108863
                            ]
                        ]
                    ],
                    vec![
                        sym("h3"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("load"), sym("i64"), sym("st"), 24],
                            vec![
                                sym("and"),
                                vec![sym("or"), vec![sym("shr"), sym("t2"), 14], vec![sym("shl"), sym("t3"), 18]],
                                67108863
                            ]
                        ]
                    ],
                    vec![
                        sym("h4"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("load"), sym("i64"), sym("st"), 32],
                            vec![sym("or"), vec![sym("shr"), sym("t3"), 8], sym("hibit")]
                        ]
                    ],
                    vec![sym("r0"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 40]],
                    vec![sym("r1"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 48]],
                    vec![sym("r2"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 56]],
                    vec![sym("r3"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 64]],
                    vec![sym("r4"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 72]],
                    vec![sym("s1"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 80]],
                    vec![sym("s2"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 88]],
                    vec![sym("s3"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 96]],
                    vec![sym("s4"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 104]],
                    vec![
                        sym("d0"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("*"), sym("h0"), sym("r0")], vec![sym("*"), sym("h1"), sym("s4")]],
                            vec![
                                sym("+"),
                                vec![sym("+"), vec![sym("*"), sym("h2"), sym("s3")], vec![sym("*"), sym("h3"), sym("s2")]],
                                vec![sym("*"), sym("h4"), sym("s1")]
                            ]
                        ]
                    ],
                    vec![
                        sym("d1"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("*"), sym("h0"), sym("r1")], vec![sym("*"), sym("h1"), sym("r0")]],
                            vec![
                                sym("+"),
                                vec![sym("+"), vec![sym("*"), sym("h2"), sym("s4")], vec![sym("*"), sym("h3"), sym("s3")]],
                                vec![sym("*"), sym("h4"), sym("s2")]
                            ]
                        ]
                    ],
                    vec![
                        sym("d2"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("*"), sym("h0"), sym("r2")], vec![sym("*"), sym("h1"), sym("r1")]],
                            vec![
                                sym("+"),
                                vec![sym("+"), vec![sym("*"), sym("h2"), sym("r0")], vec![sym("*"), sym("h3"), sym("s4")]],
                                vec![sym("*"), sym("h4"), sym("s3")]
                            ]
                        ]
                    ],
                    vec![
                        sym("d3"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("*"), sym("h0"), sym("r3")], vec![sym("*"), sym("h1"), sym("r2")]],
                            vec![
                                sym("+"),
                                vec![sym("+"), vec![sym("*"), sym("h2"), sym("r1")], vec![sym("*"), sym("h3"), sym("r0")]],
                                vec![sym("*"), sym("h4"), sym("s4")]
                            ]
                        ]
                    ],
                    vec![
                        sym("d4"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("*"), sym("h0"), sym("r4")], vec![sym("*"), sym("h1"), sym("r3")]],
                            vec![
                                sym("+"),
                                vec![sym("+"), vec![sym("*"), sym("h2"), sym("r2")], vec![sym("*"), sym("h3"), sym("r1")]],
                                vec![sym("*"), sym("h4"), sym("r0")]
                            ]
                        ]
                    ],
                    vec![sym("c"), sym("i64"), vec![sym("shr"), sym("d0"), 26]]
                ],
                vec![sym("set!"), sym("h0"), vec![sym("and"), sym("d0"), 67108863]],
                vec![sym("set!"), sym("d1"), vec![sym("+"), sym("d1"), sym("c")]],
                vec![sym("set!"), sym("c"), vec![sym("shr"), sym("d1"), 26]],
                vec![sym("set!"), sym("h1"), vec![sym("and"), sym("d1"), 67108863]],
                vec![sym("set!"), sym("d2"), vec![sym("+"), sym("d2"), sym("c")]],
                vec![sym("set!"), sym("c"), vec![sym("shr"), sym("d2"), 26]],
                vec![sym("set!"), sym("h2"), vec![sym("and"), sym("d2"), 67108863]],
                vec![sym("set!"), sym("d3"), vec![sym("+"), sym("d3"), sym("c")]],
                vec![sym("set!"), sym("c"), vec![sym("shr"), sym("d3"), 26]],
                vec![sym("set!"), sym("h3"), vec![sym("and"), sym("d3"), 67108863]],
                vec![sym("set!"), sym("d4"), vec![sym("+"), sym("d4"), sym("c")]],
                vec![sym("set!"), sym("c"), vec![sym("shr"), sym("d4"), 26]],
                vec![sym("set!"), sym("h4"), vec![sym("and"), sym("d4"), 67108863]],
                vec![sym("set!"), sym("h0"), vec![sym("+"), sym("h0"), vec![sym("*"), sym("c"), 5]]],
                vec![sym("set!"), sym("c"), vec![sym("shr"), sym("h0"), 26]],
                vec![sym("set!"), sym("h0"), vec![sym("and"), sym("h0"), 67108863]],
                vec![sym("set!"), sym("h1"), vec![sym("+"), sym("h1"), sym("c")]],
                vec![sym("store"), sym("i64"), sym("st"), 0, sym("h0")],
                vec![sym("store"), sym("i64"), sym("st"), 8, sym("h1")],
                vec![sym("store"), sym("i64"), sym("st"), 16, sym("h2")],
                vec![sym("store"), sym("i64"), sym("st"), 24, sym("h3")],
                vec![sym("store"), sym("i64"), sym("st"), 32, sym("h4")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_poly1305_padded",
            vec![vec![sym("st"), sym("ptr")], vec![sym("bp"), sym("i64")], vec![sym("blen"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("pos"), sym("i64"), 0], vec![sym("tmp"), sym("ptr"), vec![sym("alloca"), 16]]],
                vec![
                    sym("while"),
                    vec![sym("<="), vec![sym("+"), sym("pos"), 16], sym("blen")],
                    vec![
                        sym("call-void"),
                        "rt_w1d_poly1305_blk",
                        sym("st"),
                        vec![sym("+"), sym("bp"), sym("pos")],
                        16777216
                    ],
                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 16]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("pos"), sym("blen")],
                    vec![
                        sym("let"),
                        vec![vec![sym("rem"), sym("i64"), vec![sym("-"), sym("blen"), sym("pos")]]],
                        vec![sym("store"), sym("i64"), sym("tmp"), 0, 0],
                        vec![sym("store"), sym("i64"), sym("tmp"), 8, 0],
                        vec![
                            sym("memcpy"),
                            sym("tmp"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("bp"), sym("pos")]],
                            sym("rem")
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1d_poly1305_blk",
                            sym("st"),
                            vec![sym("ptr->i64"), sym("tmp")],
                            16777216
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_poly1305_aead",
            vec![
                vec![sym("otk"), sym("ptr")],
                vec![sym("ap"), sym("i64")],
                vec![sym("alen"), sym("i64")],
                vec![sym("cp"), sym("i64")],
                vec![sym("clen"), sym("i64")],
                vec![sym("tagp"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("st"), sym("ptr"), vec![sym("alloca"), 128]],
                    vec![sym("lb"), sym("ptr"), vec![sym("alloca"), 16]],
                    vec![
                        sym("t0"),
                        sym("i64"),
                        vec![
                            sym("and"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("otk"), 0]],
                            268435455
                        ]
                    ],
                    vec![
                        sym("t1"),
                        sym("i64"),
                        vec![
                            sym("and"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("otk"), 4]],
                            268435452
                        ]
                    ],
                    vec![
                        sym("t2"),
                        sym("i64"),
                        vec![
                            sym("and"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("otk"), 8]],
                            268435452
                        ]
                    ],
                    vec![
                        sym("t3"),
                        sym("i64"),
                        vec![
                            sym("and"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("otk"), 12]],
                            268435452
                        ]
                    ],
                    vec![sym("r0"), sym("i64"), vec![sym("and"), sym("t0"), 67108863]],
                    vec![
                        sym("r1"),
                        sym("i64"),
                        vec![
                            sym("and"),
                            vec![sym("or"), vec![sym("shr"), sym("t0"), 26], vec![sym("shl"), sym("t1"), 6]],
                            67108863
                        ]
                    ],
                    vec![
                        sym("r2"),
                        sym("i64"),
                        vec![
                            sym("and"),
                            vec![sym("or"), vec![sym("shr"), sym("t1"), 20], vec![sym("shl"), sym("t2"), 12]],
                            67108863
                        ]
                    ],
                    vec![
                        sym("r3"),
                        sym("i64"),
                        vec![
                            sym("and"),
                            vec![sym("or"), vec![sym("shr"), sym("t2"), 14], vec![sym("shl"), sym("t3"), 18]],
                            67108863
                        ]
                    ],
                    vec![sym("r4"), sym("i64"), vec![sym("shr"), sym("t3"), 8]]
                ],
                vec![sym("store"), sym("i64"), sym("st"), 0, 0],
                vec![sym("store"), sym("i64"), sym("st"), 8, 0],
                vec![sym("store"), sym("i64"), sym("st"), 16, 0],
                vec![sym("store"), sym("i64"), sym("st"), 24, 0],
                vec![sym("store"), sym("i64"), sym("st"), 32, 0],
                vec![sym("store"), sym("i64"), sym("st"), 40, sym("r0")],
                vec![sym("store"), sym("i64"), sym("st"), 48, sym("r1")],
                vec![sym("store"), sym("i64"), sym("st"), 56, sym("r2")],
                vec![sym("store"), sym("i64"), sym("st"), 64, sym("r3")],
                vec![sym("store"), sym("i64"), sym("st"), 72, sym("r4")],
                vec![sym("store"), sym("i64"), sym("st"), 80, vec![sym("*"), sym("r1"), 5]],
                vec![sym("store"), sym("i64"), sym("st"), 88, vec![sym("*"), sym("r2"), 5]],
                vec![sym("store"), sym("i64"), sym("st"), 96, vec![sym("*"), sym("r3"), 5]],
                vec![sym("store"), sym("i64"), sym("st"), 104, vec![sym("*"), sym("r4"), 5]],
                vec![sym("call-void"), "rt_w1d_poly1305_padded", sym("st"), sym("ap"), sym("alen")],
                vec![sym("call-void"), "rt_w1d_poly1305_padded", sym("st"), sym("cp"), sym("clen")],
                vec![sym("store"), sym("i64"), sym("lb"), 0, sym("alen")],
                vec![sym("store"), sym("i64"), sym("lb"), 8, sym("clen")],
                vec![sym("call-void"), "rt_w1d_poly1305_blk", sym("st"), vec![sym("ptr->i64"), sym("lb")], 16777216],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("h0"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 0]],
                        vec![sym("h1"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 8]],
                        vec![sym("h2"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 16]],
                        vec![sym("h3"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 24]],
                        vec![sym("h4"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 32]],
                        vec![sym("c"), sym("i64"), vec![sym("shr"), sym("h1"), 26]]
                    ],
                    vec![sym("set!"), sym("h1"), vec![sym("and"), sym("h1"), 67108863]],
                    vec![sym("set!"), sym("h2"), vec![sym("+"), sym("h2"), sym("c")]],
                    vec![sym("set!"), sym("c"), vec![sym("shr"), sym("h2"), 26]],
                    vec![sym("set!"), sym("h2"), vec![sym("and"), sym("h2"), 67108863]],
                    vec![sym("set!"), sym("h3"), vec![sym("+"), sym("h3"), sym("c")]],
                    vec![sym("set!"), sym("c"), vec![sym("shr"), sym("h3"), 26]],
                    vec![sym("set!"), sym("h3"), vec![sym("and"), sym("h3"), 67108863]],
                    vec![sym("set!"), sym("h4"), vec![sym("+"), sym("h4"), sym("c")]],
                    vec![sym("set!"), sym("c"), vec![sym("shr"), sym("h4"), 26]],
                    vec![sym("set!"), sym("h4"), vec![sym("and"), sym("h4"), 67108863]],
                    vec![sym("set!"), sym("h0"), vec![sym("+"), sym("h0"), vec![sym("*"), sym("c"), 5]]],
                    vec![sym("set!"), sym("c"), vec![sym("shr"), sym("h0"), 26]],
                    vec![sym("set!"), sym("h0"), vec![sym("and"), sym("h0"), 67108863]],
                    vec![sym("set!"), sym("h1"), vec![sym("+"), sym("h1"), sym("c")]],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("g0"), sym("i64"), vec![sym("+"), sym("h0"), 5]],
                            vec![sym("gc"), sym("i64"), vec![sym("shr"), sym("g0"), 26]],
                            vec![sym("g1"), sym("i64"), vec![sym("+"), sym("h1"), sym("gc")]],
                            vec![sym("gc1"), sym("i64"), vec![sym("shr"), sym("g1"), 26]],
                            vec![sym("g2"), sym("i64"), vec![sym("+"), sym("h2"), sym("gc1")]],
                            vec![sym("gc2"), sym("i64"), vec![sym("shr"), sym("g2"), 26]],
                            vec![sym("g3"), sym("i64"), vec![sym("+"), sym("h3"), sym("gc2")]],
                            vec![sym("gc3"), sym("i64"), vec![sym("shr"), sym("g3"), 26]],
                            vec![sym("g4"), sym("i64"), vec![sym("-"), vec![sym("+"), sym("h4"), sym("gc3")], 67108864]],
                            vec![sym("mask"), sym("i64"), vec![sym("-"), vec![sym("shr"), sym("g4"), 63], 1]],
                            vec![sym("nmask"), sym("i64"), vec![sym("xor"), sym("mask"), -1]]
                        ],
                        vec![
                            sym("set!"),
                            sym("h0"),
                            vec![
                                sym("or"),
                                vec![sym("and"), sym("h0"), sym("nmask")],
                                vec![sym("and"), sym("g0"), vec![sym("and"), sym("mask"), 67108863]]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("h1"),
                            vec![
                                sym("or"),
                                vec![sym("and"), sym("h1"), sym("nmask")],
                                vec![sym("and"), sym("g1"), vec![sym("and"), sym("mask"), 67108863]]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("h2"),
                            vec![
                                sym("or"),
                                vec![sym("and"), sym("h2"), sym("nmask")],
                                vec![sym("and"), sym("g2"), vec![sym("and"), sym("mask"), 67108863]]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("h3"),
                            vec![
                                sym("or"),
                                vec![sym("and"), sym("h3"), sym("nmask")],
                                vec![sym("and"), sym("g3"), vec![sym("and"), sym("mask"), 67108863]]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("h4"),
                            vec![sym("or"), vec![sym("and"), sym("h4"), sym("nmask")], vec![sym("and"), sym("g4"), sym("mask")]]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("f0"),
                                    sym("i64"),
                                    vec![
                                        sym("+"),
                                        vec![sym("and"), vec![sym("or"), sym("h0"), vec![sym("shl"), sym("h1"), 26]], 4294967295],
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("otk"), 16]]
                                    ]
                                ],
                                vec![
                                    sym("f1"),
                                    sym("i64"),
                                    vec![
                                        sym("+"),
                                        vec![
                                            sym("+"),
                                            vec![
                                                sym("and"),
                                                vec![sym("or"), vec![sym("shr"), sym("h1"), 6], vec![sym("shl"), sym("h2"), 20]],
                                                4294967295
                                            ],
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("otk"), 20]]
                                        ],
                                        vec![sym("shr"), sym("f0"), 32]
                                    ]
                                ],
                                vec![
                                    sym("f2"),
                                    sym("i64"),
                                    vec![
                                        sym("+"),
                                        vec![
                                            sym("+"),
                                            vec![
                                                sym("and"),
                                                vec![sym("or"), vec![sym("shr"), sym("h2"), 12], vec![sym("shl"), sym("h3"), 14]],
                                                4294967295
                                            ],
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("otk"), 24]]
                                        ],
                                        vec![sym("shr"), sym("f1"), 32]
                                    ]
                                ],
                                vec![
                                    sym("f3"),
                                    sym("i64"),
                                    vec![
                                        sym("+"),
                                        vec![
                                            sym("+"),
                                            vec![
                                                sym("and"),
                                                vec![sym("or"), vec![sym("shr"), sym("h3"), 18], vec![sym("shl"), sym("h4"), 8]],
                                                4294967295
                                            ],
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("otk"), 28]]
                                        ],
                                        vec![sym("shr"), sym("f2"), 32]
                                    ]
                                ],
                                vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("tagp")]]
                            ],
                            vec![sym("store"), sym("i32"), sym("tp"), 0, vec![sym("trunc"), sym("i32"), sym("f0")]],
                            vec![sym("store"), sym("i32"), sym("tp"), 4, vec![sym("trunc"), sym("i32"), sym("f1")]],
                            vec![sym("store"), sym("i32"), sym("tp"), 8, vec![sym("trunc"), sym("i32"), sym("f2")]],
                            vec![sym("store"), sym("i32"), sym("tp"), 12, vec![sym("trunc"), sym("i32"), sym("f3")]]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Lazy HW capability fetch, CT tag compare, and AES-128 ECB plus AES-128/256 GCM builtin entrypoints.
// local
fn xa_air_rt_w1d_aead_aes_builtins() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_aead_hw_flags",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("p"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_aead_hw_flags"]]]
                    ],
                    vec![sym("f"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 0]]
                ],
                vec![sym("if"), vec![sym("!="), sym("f"), 0], vec![sym("ret"), sym("f")]],
                vec![
                    sym("let"),
                    vec![vec![sym("v"), sym("i64"), vec![sym("call"), "rt_aead_hw_probe", 0]]],
                    vec![sym("store"), sym("i64"), sym("p"), 0, sym("v")],
                    vec![sym("ret"), sym("v")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_aead_tag_eq",
            vec![vec![sym("a"), sym("i64")], vec![sym("b"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("pa"), sym("ptr"), vec![sym("i64->ptr"), sym("a")]],
                    vec![sym("pb"), sym("ptr"), vec![sym("i64->ptr"), sym("b")]],
                    vec![
                        sym("d"),
                        sym("i64"),
                        vec![
                            sym("or"),
                            vec![
                                sym("xor"),
                                vec![sym("load"), sym("i64"), sym("pa"), 0],
                                vec![sym("load"), sym("i64"), sym("pb"), 0]
                            ],
                            vec![
                                sym("xor"),
                                vec![sym("load"), sym("i64"), sym("pa"), 8],
                                vec![sym("load"), sym("i64"), sym("pb"), 8]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("if"), vec![sym("=="), sym("d"), 0], 1, 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_aes_gcm_dispatch",
            vec![vec![sym("ctx"), sym("ptr")], vec![sym("nr"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1d_aead_hw_flags"], 2], 0],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("nr"), 14],
                    vec![sym("ret"), vec![sym("call"), "rt_aead_aes256_gcm_hw", vec![sym("ptr->i64"), sym("ctx")]]],
                    vec![sym("ret"), vec![sym("call"), "rt_aead_aes128_gcm_hw", vec![sym("ptr->i64"), sym("ctx")]]]
                ]
            ],
            vec![sym("ret"), vec![sym("call"), "rt_w1d_aes_gcm_sw", sym("ctx"), sym("nr")]]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_aes128_ecb_block",
            vec![vec![sym("key"), sym("val")], vec![sym("blk"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wk"), sym("i64"), vec![sym("val->i64"), sym("key")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("blk")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wk"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wb"), 7], 2]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wk"), 2]], 8],
                        16
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_bad_key"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wb"), 2]], 8],
                        16
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_bad_blk"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", 1]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", 16]],
                        vec![
                            sym("kp"),
                            sym("i64"),
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("key")], 2], 16]
                        ],
                        vec![
                            sym("bp"),
                            sym("i64"),
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("blk")], 2], 16]
                        ],
                        vec![
                            sym("op"),
                            sym("i64"),
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16]
                        ],
                        vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1d_aead_hw_flags"]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("fl"), 2], 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 24]]],
                            vec![sym("store"), sym("i64"), sym("ctx"), 0, sym("kp")],
                            vec![sym("store"), sym("i64"), sym("ctx"), 8, sym("bp")],
                            vec![sym("store"), sym("i64"), sym("ctx"), 16, sym("op")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("rc"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_aead_aes128_ecb_hw", vec![sym("ptr->i64"), sym("ctx")]]
                                    ]
                                ],
                                vec![sym("set!"), sym("rc"), sym("rc")]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("rk"), sym("ptr"), vec![sym("alloca"), 176]]],
                            vec![sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), sym("rk")],
                            vec![sym("call-void"), "rt_w1d_aes_enc_sw", sym("rk"), 10, sym("bp"), sym("op")]
                        ]
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_aes_gcm_seal_k",
            vec![
                vec![sym("key"), sym("val")],
                vec![sym("nonce"), sym("val")],
                vec![sym("aad"), sym("val")],
                vec![sym("pt"), sym("val")],
                vec![sym("klen"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wk"), sym("i64"), vec![sym("val->i64"), sym("key")]],
                    vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("nonce")]],
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("aad")]],
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pt")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wk"), 7], 2],
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wn"), 7], 2],
                            vec![
                                sym("or"),
                                vec![sym("!="), vec![sym("and"), sym("wa"), 7], 2],
                                vec![sym("!="), vec![sym("and"), sym("wp"), 7], 2]
                            ]
                        ]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wk"), 2]], 8],
                        sym("klen")
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_bad_key"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wn"), 2]], 8],
                        12
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_bad_nonce"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("alen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 2]], 8]
                        ],
                        vec![
                            sym("plen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 2]], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("plen"), 68719476704],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_too_long"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            vec![sym("+"), 1, vec![sym("shr"), vec![sym("+"), sym("alen"), sym("plen")], 4]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", vec![sym("+"), sym("plen"), 16]]],
                            vec![
                                sym("op"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16]
                            ],
                            vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 72]]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("ctx"),
                            0,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("key")], 2], 16]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("ctx"),
                            8,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("nonce")], 2], 16]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("ctx"),
                            16,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("aad")], 2], 16]
                        ],
                        vec![sym("store"), sym("i64"), sym("ctx"), 24, sym("alen")],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("ctx"),
                            32,
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("pt")], 2], 16]
                        ],
                        vec![sym("store"), sym("i64"), sym("ctx"), 40, sym("plen")],
                        vec![sym("store"), sym("i64"), sym("ctx"), 48, sym("op")],
                        vec![sym("store"), sym("i64"), sym("ctx"), 56, vec![sym("+"), sym("op"), sym("plen")]],
                        vec![sym("store"), sym("i64"), sym("ctx"), 64, 0],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("call"),
                                    "rt_w1d_aes_gcm_dispatch",
                                    sym("ctx"),
                                    vec![sym("if"), vec![sym("=="), sym("klen"), 32], 14, 10]
                                ],
                                1
                            ],
                            vec![sym("ret"), sym("out")],
                            vec![sym("ret"), vec![None]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_aes_gcm_open_k",
            vec![
                vec![sym("key"), sym("val")],
                vec![sym("nonce"), sym("val")],
                vec![sym("aad"), sym("val")],
                vec![sym("ct"), sym("val")],
                vec![sym("klen"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wk"), sym("i64"), vec![sym("val->i64"), sym("key")]],
                    vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("nonce")]],
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("aad")]],
                    vec![sym("wc"), sym("i64"), vec![sym("val->i64"), sym("ct")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wk"), 7], 2],
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wn"), 7], 2],
                            vec![
                                sym("or"),
                                vec![sym("!="), vec![sym("and"), sym("wa"), 7], 2],
                                vec![sym("!="), vec![sym("and"), sym("wc"), 7], 2]
                            ]
                        ]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wk"), 2]], 8],
                        sym("klen")
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_bad_key"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wn"), 2]], 8],
                        12
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_bad_nonce"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("alen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 2]], 8]
                        ],
                        vec![
                            sym("clen0"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wc"), 2]], 8]
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("clen0"), 16], vec![sym("ret"), vec![None]]],
                    vec![sym("if"), vec![sym(">"), sym("clen0"), 68719476720], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("let"),
                        vec![vec![sym("clen"), sym("i64"), vec![sym("-"), sym("clen0"), 16]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![
                                sym("call-void"),
                                "rt_w1d_sb_charge",
                                vec![sym("+"), 1, vec![sym("shr"), vec![sym("+"), sym("alen"), sym("clen")], 4]]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("clen")]],
                                vec![sym("cp"), sym("i64"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("ct")], 2], 16]],
                                vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 72]]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("ctx"),
                                0,
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("key")], 2], 16]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("ctx"),
                                8,
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("nonce")], 2], 16]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("ctx"),
                                16,
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("aad")], 2], 16]
                            ],
                            vec![sym("store"), sym("i64"), sym("ctx"), 24, sym("alen")],
                            vec![sym("store"), sym("i64"), sym("ctx"), 32, sym("cp")],
                            vec![sym("store"), sym("i64"), sym("ctx"), 40, sym("clen")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("ctx"),
                                48,
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16]
                            ],
                            vec![sym("store"), sym("i64"), sym("ctx"), 56, vec![sym("+"), sym("cp"), sym("clen")]],
                            vec![sym("store"), sym("i64"), sym("ctx"), 64, 1],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("call"),
                                        "rt_w1d_aes_gcm_dispatch",
                                        sym("ctx"),
                                        vec![sym("if"), vec![sym("=="), sym("klen"), 32], 14, 10]
                                    ],
                                    1
                                ],
                                vec![sym("ret"), sym("out")],
                                vec![sym("ret"), vec![None]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_aes128_gcm_seal",
            vec![
                vec![sym("key"), sym("val")],
                vec![sym("nonce"), sym("val")],
                vec![sym("aad"), sym("val")],
                vec![sym("pt"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_w1d_aes_gcm_seal_k", sym("key"), sym("nonce"), sym("aad"), sym("pt"), 16]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_aes128_gcm_open",
            vec![
                vec![sym("key"), sym("val")],
                vec![sym("nonce"), sym("val")],
                vec![sym("aad"), sym("val")],
                vec![sym("ct"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_w1d_aes_gcm_open_k", sym("key"), sym("nonce"), sym("aad"), sym("ct"), 16]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_aes256_gcm_seal",
            vec![
                vec![sym("key"), sym("val")],
                vec![sym("nonce"), sym("val")],
                vec![sym("aad"), sym("val")],
                vec![sym("pt"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_w1d_aes_gcm_seal_k", sym("key"), sym("nonce"), sym("aad"), sym("pt"), 32]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_aes256_gcm_open",
            vec![
                vec![sym("key"), sym("val")],
                vec![sym("nonce"), sym("val")],
                vec![sym("aad"), sym("val")],
                vec![sym("ct"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_w1d_aes_gcm_open_k", sym("key"), sym("nonce"), sym("aad"), sym("ct"), 32]
        ]
    ]
}

/// ChaCha20-Poly1305 XOR dispatcher and seal/open builtin entrypoints.
// local
fn xa_air_rt_w1d_aead_cc_builtins() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_chacha20_xor_dispatch",
            vec![
                vec![sym("kp"), sym("i64")],
                vec![sym("np"), sym("i64")],
                vec![sym("inp"), sym("i64")],
                vec![sym("ilen"), sym("i64")],
                vec![sym("outp"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("done"), sym("i64"), 0], vec![sym("ctr"), sym("i64"), 1]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym(">="), sym("ilen"), 256],
                        vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1d_aead_hw_flags"], 4], 0]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 48]]],
                        vec![sym("store"), sym("i64"), sym("ctx"), 0, sym("kp")],
                        vec![sym("store"), sym("i64"), sym("ctx"), 8, sym("np")],
                        vec![sym("store"), sym("i64"), sym("ctx"), 16, 1],
                        vec![sym("store"), sym("i64"), sym("ctx"), 24, sym("inp")],
                        vec![sym("store"), sym("i64"), sym("ctx"), 32, sym("ilen")],
                        vec![sym("store"), sym("i64"), sym("ctx"), 40, sym("outp")],
                        vec![
                            sym("set!"),
                            sym("done"),
                            vec![sym("call"), "rt_aead_chacha20_avx2", vec![sym("ptr->i64"), sym("ctx")]]
                        ],
                        vec![sym("set!"), sym("ctr"), vec![sym("+"), 1, vec![sym("shr"), sym("done"), 6]]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("done"), sym("ilen")],
                    vec![
                        sym("call-void"),
                        "rt_w1d_chacha20_xor_sw",
                        sym("kp"),
                        sym("np"),
                        sym("ctr"),
                        vec![sym("+"), sym("inp"), sym("done")],
                        vec![sym("-"), sym("ilen"), sym("done")],
                        vec![sym("+"), sym("outp"), sym("done")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_chacha20_poly1305_seal",
            vec![
                vec![sym("key"), sym("val")],
                vec![sym("nonce"), sym("val")],
                vec![sym("aad"), sym("val")],
                vec![sym("pt"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wk"), sym("i64"), vec![sym("val->i64"), sym("key")]],
                    vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("nonce")]],
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("aad")]],
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pt")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wk"), 7], 2],
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wn"), 7], 2],
                            vec![
                                sym("or"),
                                vec![sym("!="), vec![sym("and"), sym("wa"), 7], 2],
                                vec![sym("!="), vec![sym("and"), sym("wp"), 7], 2]
                            ]
                        ]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wk"), 2]], 8],
                        32
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_bad_key"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wn"), 2]], 8],
                        12
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_bad_nonce"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("alen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 2]], 8]
                        ],
                        vec![
                            sym("plen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 2]], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("plen"), 274877906880],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_too_long"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            vec![sym("+"), 1, vec![sym("shr"), vec![sym("+"), sym("alen"), sym("plen")], 5]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", vec![sym("+"), sym("plen"), 16]]],
                            vec![
                                sym("kp"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("key")], 2], 16]
                            ],
                            vec![
                                sym("np"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("nonce")], 2], 16]
                            ],
                            vec![
                                sym("ap"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("aad")], 2], 16]
                            ],
                            vec![sym("pp"), sym("i64"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("pt")], 2], 16]],
                            vec![
                                sym("op"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16]
                            ],
                            vec![sym("otk"), sym("ptr"), vec![sym("alloca"), 64]]
                        ],
                        vec![sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0, sym("otk")],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("plen"), 0],
                            vec![
                                sym("call-void"),
                                "rt_w1d_chacha20_xor_dispatch",
                                sym("kp"),
                                sym("np"),
                                sym("pp"),
                                sym("plen"),
                                sym("op")
                            ]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1d_poly1305_aead",
                            sym("otk"),
                            sym("ap"),
                            sym("alen"),
                            sym("op"),
                            sym("plen"),
                            vec![sym("+"), sym("op"), sym("plen")]
                        ],
                        vec![sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_chacha20_poly1305_open",
            vec![
                vec![sym("key"), sym("val")],
                vec![sym("nonce"), sym("val")],
                vec![sym("aad"), sym("val")],
                vec![sym("ct"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wk"), sym("i64"), vec![sym("val->i64"), sym("key")]],
                    vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("nonce")]],
                    vec![sym("wa"), sym("i64"), vec![sym("val->i64"), sym("aad")]],
                    vec![sym("wc"), sym("i64"), vec![sym("val->i64"), sym("ct")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wk"), 7], 2],
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wn"), 7], 2],
                            vec![
                                sym("or"),
                                vec![sym("!="), vec![sym("and"), sym("wa"), 7], 2],
                                vec![sym("!="), vec![sym("and"), sym("wc"), 7], 2]
                            ]
                        ]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wk"), 2]], 8],
                        32
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_bad_key"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wn"), 2]], 8],
                        12
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_bad_nonce"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("alen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wa"), 2]], 8]
                        ],
                        vec![
                            sym("clen0"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wc"), 2]], 8]
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("clen0"), 16], vec![sym("ret"), vec![None]]],
                    vec![sym("if"), vec![sym(">"), sym("clen0"), 274877906896], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("let"),
                        vec![vec![sym("clen"), sym("i64"), vec![sym("-"), sym("clen0"), 16]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![
                                sym("call-void"),
                                "rt_w1d_sb_charge",
                                vec![sym("+"), 1, vec![sym("shr"), vec![sym("+"), sym("alen"), sym("clen")], 5]]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("clen")]],
                                vec![
                                    sym("kp"),
                                    sym("i64"),
                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("key")], 2], 16]
                                ],
                                vec![
                                    sym("np"),
                                    sym("i64"),
                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("nonce")], 2], 16]
                                ],
                                vec![
                                    sym("ap"),
                                    sym("i64"),
                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("aad")], 2], 16]
                                ],
                                vec![sym("cp"), sym("i64"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("ct")], 2], 16]],
                                vec![
                                    sym("op"),
                                    sym("i64"),
                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16]
                                ],
                                vec![sym("otk"), sym("ptr"), vec![sym("alloca"), 64]],
                                vec![sym("tag"), sym("ptr"), vec![sym("alloca"), 16]]
                            ],
                            vec![sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0, sym("otk")],
                            vec![
                                sym("call-void"),
                                "rt_w1d_poly1305_aead",
                                sym("otk"),
                                sym("ap"),
                                sym("alen"),
                                sym("cp"),
                                sym("clen"),
                                vec![sym("ptr->i64"), sym("tag")]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![
                                        sym("call"),
                                        "rt_w1d_aead_tag_eq",
                                        vec![sym("ptr->i64"), sym("tag")],
                                        vec![sym("+"), sym("cp"), sym("clen")]
                                    ],
                                    1
                                ],
                                vec![sym("ret"), vec![None]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("clen"), 0],
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_chacha20_xor_dispatch",
                                    sym("kp"),
                                    sym("np"),
                                    sym("cp"),
                                    sym("clen"),
                                    sym("op")
                                ]
                            ],
                            vec![sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Portable stubs for the 5 x86-64 HW leaf labels on targets without hand-written leaves (Apple, WASM, Windows).
pub fn xa_air_rt_w1d_aead_nonx64_stubs() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_aead_hw_probe",
            vec![vec![sym("dummy"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), 1]
        ],
        vec![
            sym("routine"),
            "rt_aead_aes128_ecb_hw",
            vec![vec![sym("ctx"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_aead_aes128_gcm_hw",
            vec![vec![sym("ctx"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_aead_aes256_gcm_hw",
            vec![vec![sym("ctx"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_aead_chacha20_avx2",
            vec![vec![sym("ctx"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), 0]
        ]
    ]
}

/// Linux AArch64 HW leaf stubs: the `a64-aead-hw` attribute makes the AArch64 backend replace each body with the
/// hand-written AESE/AESMC + PMULL/PMULL2 leaf from `xa_comp_aead_a64.aln` (tree-shaken with the AEAD builtins).
pub fn xa_air_rt_w1d_aead_a64_stubs() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_aead_hw_probe",
            vec![vec![sym("dummy"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("a64-aead-hw")],
            vec![sym("ret"), 1]
        ],
        vec![
            sym("routine"),
            "rt_aead_aes128_ecb_hw",
            vec![vec![sym("ctx"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("a64-aead-hw")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_aead_aes128_gcm_hw",
            vec![vec![sym("ctx"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("a64-aead-hw")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_aead_aes256_gcm_hw",
            vec![vec![sym("ctx"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("a64-aead-hw")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_aead_chacha20_avx2",
            vec![vec![sym("ctx"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), 0]
        ]
    ]
}

/// Complete AEAD routine list merged into `xa-air-rt-w1d-routines`.
pub fn xa_air_rt_w1d_aead_routines() -> Val {
    xa_append_fast(
        xa_air_rt_w1d_aead_aes_sw(),
        xa_append_fast(
            xa_air_rt_w1d_aead_gcm_sw(),
            xa_append_fast(
                xa_air_rt_w1d_aead_chacha_sw(),
                xa_append_fast(
                    xa_air_rt_w1d_aead_poly1305(),
                    xa_append_fast(xa_air_rt_w1d_aead_aes_builtins(), xa_air_rt_w1d_aead_cc_builtins())
                )
            )
        )
    )
}

