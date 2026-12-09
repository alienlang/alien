// [Alien pure view (rust) | 9 fns, 0 structs | 0 effectful]

/// Serialize a list of unsigned 32-bit integers into little-endian bytes for static .rodata.
// local
fn xa_air_rt_w1d_sha1_u32_bytes(ws: Val, acc: Val) -> Val {
    if ws.is_none() {
        reverse(acc)
    } else {
        let w = head(ws);
        xa_air_rt_w1d_sha1_u32_bytes(tail(ws), cons(((w >> 24) & 255), cons(((w >> 16) & 255), cons(((w >> 8) & 255), cons((w & 255), acc)))))
    }
}

/// Static FIPS 180-4 Section 5.3.1 SHA-1 initial hash values H0..H4 in native little-endian u32 order.
pub fn xa_air_rt_w1d_sha1_data() -> Val {
    vec![
        vec![
            sym("data"),
            "rt_d_sha1_iv",
            "raw",
            xa_air_rt_w1d_sha1_u32_bytes(vec![1732584193, 4023233417, 2562383102, 271733878, 3285377520], None)
        ]
    ]
}

/// Emit the core state-update pair for one SHA-1 round `rnd` using current schedule word `w`.
// local
fn xa_air_rt_w1d_sha1_step(rnd: Val, va: Val, vb: Val, vc: Val, vd: Val, ve: Val) -> Val {
    let fexpr = (if (rnd < 20) { vec![sym("xor"), vd, vec![sym("and"), vb, vec![sym("xor"), vc, vd]]] } else { (if (rnd < 40) { vec![sym("xor"), vb, vec![sym("xor"), vc, vd]] } else { (if (rnd < 60) { vec![sym("or"), vec![sym("and"), vb, vc], vec![sym("and"), vd, vec![sym("or"), vb, vc]]] } else { vec![sym("xor"), vb, vec![sym("xor"), vc, vd]] }) }) });
    let kconst = (if (rnd < 20) { 1518500249 } else { (if (rnd < 40) { 1859775393 } else { (if (rnd < 60) { -1894007588 } else { -899497514 }) }) });
    vec![
        vec![
            sym("set!"),
            ve,
            vec![
                sym("+"),
                vec![sym("+"), vec![sym("+"), ve, vec![sym("rotr32"), va, 27]], vec![sym("+"), fexpr, kconst]],
                sym("w")
            ]
        ],
        vec![sym("set!"), vb, vec![sym("rotr32"), vb, 2]]
    ]
}

/// Emit cyclic 16-word message-schedule expansion and state update for SHA-1 round `rnd` in 16..79.
// local
fn xa_air_rt_w1d_sha1_sched_step(rnd: Val, va: Val, vb: Val, vc: Val, vd: Val, ve: Val) -> Val {
    let s = (rnd & 15);
    let i2 = ((s + 2) & 15);
    let i8 = ((s + 8) & 15);
    let i13 = ((s + 13) & 15);
    let wload = vec![
        sym("set!"),
        sym("w"),
        vec![
            sym("rotr32"),
            vec![
                sym("xor"),
                vec![
                    sym("xor"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("wp"), (i13 * 4)]],
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("wp"), (i8 * 4)]]
                ],
                vec![
                    sym("xor"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("wp"), (i2 * 4)]],
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("wp"), (s * 4)]]
                ]
            ],
            31
        ]
    ];
    let step = xa_air_rt_w1d_sha1_step(rnd, va, vb, vc, vd, ve);
    if (rnd < 77) {
        cons(
            wload,
            cons(
                vec![sym("store"), sym("i32"), sym("wp"), (s * 4), vec![sym("trunc"), sym("i32"), sym("w")]],
                step
            )
        )
    } else {
        cons(wload, step)
    }
}

/// Flatten all 80 unrolled SHA-1 rounds while rotating the five working variable names each step.
// local
fn xa_air_rt_w1d_sha1_rounds(rnd: Val, stvars: Val, acc: Val) -> Val {
    if (rnd >= 80) {
        acc
    } else {
        let va = nth(0, stvars);
        let vb = nth(1, stvars);
        let vc = nth(2, stvars);
        let vd = nth(3, stvars);
        let ve = nth(4, stvars);
        let nst = vec![ve, va, vb, vc, vd];
        let stmts = (if (rnd < 16) { {
            let step = xa_air_rt_w1d_sha1_step(rnd, va, vb, vc, vd, ve);
            if ((rnd & 1) == 0) {
                cons(
                    vec![
                        sym("set!"),
                        sym("qw"),
                        vec![sym("bswap64"), vec![sym("load"), sym("i64"), sym("bp"), (rnd * 4)]]
                    ],
                    cons(
                        vec![sym("set!"), sym("w"), vec![sym("shr"), sym("qw"), 32]],
                        cons(
                            vec![sym("store"), sym("i32"), sym("wp"), (rnd * 4), vec![sym("trunc"), sym("i32"), sym("w")]],
                            step
                        )
                    )
                )
            } else {
                cons(
                    vec![sym("set!"), sym("w"), sym("qw")],
                    cons(
                        vec![sym("store"), sym("i32"), sym("wp"), (rnd * 4), vec![sym("trunc"), sym("i32"), sym("w")]],
                        step
                    )
                )
            }
        } } else { xa_air_rt_w1d_sha1_sched_step(rnd, va, vb, vc, vd, ve) });
        xa_air_rt_w1d_sha1_rounds((rnd + 1), nst, xa_append_fast(acc, stmts))
    }
}

/// Fully unrolled constant-time 80-round FIPS 180-4 SHA-1 multi-block compressor `rt_w1d_sha1_compress`.
// local
fn xa_air_rt_w1d_sha1_compress_routine() -> Val {
    let rounds = xa_air_rt_w1d_sha1_rounds(0, vec![sym("a"), sym("b"), sym("c"), sym("d"), sym("e")], None);
    vec![
        sym("routine"),
        "rt_w1d_sha1_compress",
        vec![
            vec![sym("st"), sym("ptr")],
            vec![sym("blk"), sym("i64")],
            vec![sym("nblks"), sym("i64")],
            vec![sym("wp"), sym("ptr")]
        ],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("blk")]],
                vec![sym("rem"), sym("i64"), sym("nblks")],
                vec![sym("qw"), sym("i64"), 0],
                vec![sym("w"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym(">"), sym("rem"), 0],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("a"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 0]]
                        ],
                        vec![
                            sym("b"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 4]]
                        ],
                        vec![
                            sym("c"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 8]]
                        ],
                        vec![
                            sym("d"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 12]]
                        ],
                        vec![
                            sym("e"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 16]]
                        ]
                    ],
                    cons(sym("progn"), rounds),
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        0,
                        vec![
                            sym("trunc"),
                            sym("i32"),
                            vec![sym("+"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 0]], sym("a")]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        4,
                        vec![
                            sym("trunc"),
                            sym("i32"),
                            vec![sym("+"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 4]], sym("b")]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        8,
                        vec![
                            sym("trunc"),
                            sym("i32"),
                            vec![sym("+"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 8]], sym("c")]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        12,
                        vec![
                            sym("trunc"),
                            sym("i32"),
                            vec![
                                sym("+"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 12]],
                                sym("d")
                            ]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        16,
                        vec![
                            sym("trunc"),
                            sym("i32"),
                            vec![
                                sym("+"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 16]],
                                sym("e")
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("bp"), vec![sym("ptr+"), sym("bp"), 64]],
                    vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 1]]
                ]
            ]
        ]
    ]
}

/// SHA-1 block-zero helper, HW leaf stub, raw driver and `bytes-sha1` builtin entrypoint.
// local
fn xa_air_rt_w1d_sha1_hash_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_sha1_blocks_shani",
            vec![vec![sym("st"), sym("ptr")], vec![sym("blk"), sym("i64")], vec![sym("nblks"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("hw-sha1")],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_w1d_sha1_zero64",
            vec![vec![sym("p"), sym("ptr")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("store"), sym("i64"), sym("p"), 0, 0],
            vec![sym("store"), sym("i64"), sym("p"), 8, 0],
            vec![sym("store"), sym("i64"), sym("p"), 16, 0],
            vec![sym("store"), sym("i64"), sym("p"), 24, 0],
            vec![sym("store"), sym("i64"), sym("p"), 32, 0],
            vec![sym("store"), sym("i64"), sym("p"), 40, 0],
            vec![sym("store"), sym("i64"), sym("p"), 48, 0],
            vec![sym("store"), sym("i64"), sym("p"), 56, 0]
        ],
        vec![
            sym("routine"),
            "rt_w1d_sha1_raw",
            vec![vec![sym("mp"), sym("i64")], vec![sym("mlen"), sym("i64")], vec![sym("op"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("iv"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_sha1_iv"]]]
                    ],
                    vec![
                        sym("shani"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sha_ni"]], 0]
                    ],
                    vec![sym("scr"), sym("ptr"), vec![sym("alloca"), 224]],
                    vec![sym("st"), sym("ptr"), sym("scr")],
                    vec![sym("wp"), sym("ptr"), vec![sym("ptr+"), sym("scr"), 24]],
                    vec![sym("blk"), sym("ptr"), vec![sym("ptr+"), sym("scr"), 88]],
                    vec![sym("nfull"), sym("i64"), vec![sym("shr"), sym("mlen"), 6]],
                    vec![sym("rem"), sym("i64"), vec![sym("and"), sym("mlen"), 63]]
                ],
                vec![sym("store"), sym("i64"), sym("st"), 0, vec![sym("load"), sym("i64"), sym("iv"), 0]],
                vec![sym("store"), sym("i64"), sym("st"), 8, vec![sym("load"), sym("i64"), sym("iv"), 8]],
                vec![sym("store"), sym("i32"), sym("st"), 16, vec![sym("load"), sym("i32"), sym("iv"), 16]],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("nfull"), 0],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("shani"), 1],
                        vec![sym("call-void"), "rt_sha1_blocks_shani", sym("st"), sym("mp"), sym("nfull")],
                        vec![sym("call-void"), "rt_w1d_sha1_compress", sym("st"), sym("mp"), sym("nfull"), sym("wp")]
                    ]
                ],
                vec![sym("call-void"), "rt_w1d_sha1_zero64", sym("blk")],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("rem"), 56],
                    vec![sym("call-void"), "rt_w1d_sha1_zero64", vec![sym("ptr+"), sym("blk"), 64]]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("rem"), 0],
                    vec![
                        sym("memcpy"),
                        sym("blk"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("mp"), vec![sym("shl"), sym("nfull"), 6]]],
                        sym("rem")
                    ]
                ],
                vec![sym("store"), sym("i8"), sym("blk"), sym("rem"), vec![sym("trunc"), sym("i8"), 128]],
                vec![
                    sym("let"),
                    vec![vec![sym("nb"), sym("i64"), vec![sym("if"), vec![sym(">="), sym("rem"), 56], 2, 1]]],
                    vec![
                        sym("store"),
                        sym("i64"),
                        sym("blk"),
                        vec![sym("-"), vec![sym("shl"), sym("nb"), 6], 8],
                        vec![sym("bswap64"), vec![sym("shl"), sym("mlen"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("shani"), 1],
                        vec![
                            sym("call-void"),
                            "rt_sha1_blocks_shani",
                            sym("st"),
                            vec![sym("ptr->i64"), sym("blk")],
                            sym("nb")
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sha1_compress",
                            sym("st"),
                            vec![sym("ptr->i64"), sym("blk")],
                            sym("nb"),
                            sym("wp")
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("o"), sym("ptr"), vec![sym("i64->ptr"), sym("op")]]],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("o"),
                        0,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), 0]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("o"),
                        4,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), 4]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("o"),
                        8,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), 8]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("o"),
                        12,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), 12]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("o"),
                        16,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), 16]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("shani"), 1],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), sym("st"), 0, 0],
                        vec![sym("store"), sym("i64"), sym("st"), 8, 0],
                        vec![sym("store"), sym("i64"), sym("st"), 16, 0],
                        vec![sym("call-void"), "rt_w1d_sha1_zero64", sym("blk")],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("rem"), 56],
                            vec![sym("call-void"), "rt_w1d_sha1_zero64", vec![sym("ptr+"), sym("blk"), 64]]
                        ]
                    ],
                    vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("scr"), 224]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_sha1",
            vec![vec![sym("data"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("wd"), sym("i64"), vec![sym("val->i64"), sym("data")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wd"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![
                        sym("call-void"),
                        "rt_w1d_sb_charge",
                        vec![
                            sym("+"),
                            1,
                            vec![
                                sym("shr"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wd"), 2]], 8],
                                6
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", 20]],
                        vec![sym("od"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("data")], 2]],
                        vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_w1d_sha1_raw",
                        vec![sym("+"), sym("od"), 16],
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("od")], 8],
                        vec![sym("+"), sym("oo"), 16]
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ]
    ]
}

/// RFC 2104 HMAC-SHA1 raw driver and `bytes-hmac-sha1` builtin entrypoint.
// local
fn xa_air_rt_w1d_hmac_sha1_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_hmac_sha1_raw",
            vec![
                vec![sym("kp"), sym("i64")],
                vec![sym("klen"), sym("i64")],
                vec![sym("mp"), sym("i64")],
                vec![sym("mlen"), sym("i64")],
                vec![sym("op"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("iv"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_sha1_iv"]]]
                    ],
                    vec![
                        sym("hcp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_hmac_consts"]]]
                    ],
                    vec![
                        sym("shani"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sha_ni"]], 0]
                    ],
                    vec![sym("ip_c"), sym("i64"), vec![sym("load"), sym("i64"), sym("hcp"), 0]],
                    vec![sym("op_c"), sym("i64"), vec![sym("load"), sym("i64"), sym("hcp"), 16]],
                    vec![sym("scr"), sym("ptr"), vec![sym("alloca"), 408]],
                    vec![sym("st"), sym("ptr"), sym("scr")],
                    vec![sym("wp"), sym("ptr"), vec![sym("ptr+"), sym("scr"), 24]],
                    vec![sym("ipad"), sym("ptr"), vec![sym("ptr+"), sym("scr"), 88]],
                    vec![sym("blk"), sym("ptr"), vec![sym("ptr+"), sym("scr"), 152]],
                    vec![sym("opad"), sym("ptr"), vec![sym("ptr+"), sym("scr"), 280]],
                    vec![sym("oblk"), sym("ptr"), vec![sym("ptr+"), sym("scr"), 344]],
                    vec![sym("nfull"), sym("i64"), vec![sym("shr"), sym("mlen"), 6]],
                    vec![sym("rem"), sym("i64"), vec![sym("and"), sym("mlen"), 63]],
                    vec![sym("j"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_w1d_sha1_zero64", sym("ipad")],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("klen"), 64],
                    vec![
                        sym("call-void"),
                        "rt_w1d_sha1_raw",
                        sym("kp"),
                        sym("klen"),
                        vec![sym("ptr->i64"), sym("ipad")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("klen"), 0],
                        vec![sym("memcpy"), sym("ipad"), vec![sym("i64->ptr"), sym("kp")], sym("klen")]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("j"), 64],
                    vec![
                        sym("let"),
                        vec![vec![sym("kw"), sym("i64"), vec![sym("load"), sym("i64"), sym("ipad"), sym("j")]]],
                        vec![sym("store"), sym("i64"), sym("opad"), sym("j"), vec![sym("xor"), sym("kw"), sym("op_c")]],
                        vec![sym("store"), sym("i64"), sym("ipad"), sym("j"), vec![sym("xor"), sym("kw"), sym("ip_c")]]
                    ],
                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 8]]
                ],
                vec![sym("store"), sym("i64"), sym("st"), 0, vec![sym("load"), sym("i64"), sym("iv"), 0]],
                vec![sym("store"), sym("i64"), sym("st"), 8, vec![sym("load"), sym("i64"), sym("iv"), 8]],
                vec![sym("store"), sym("i32"), sym("st"), 16, vec![sym("load"), sym("i32"), sym("iv"), 16]],
                vec![sym("call-void"), "rt_w1d_sha1_zero64", sym("blk")],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("rem"), 56],
                    vec![sym("call-void"), "rt_w1d_sha1_zero64", vec![sym("ptr+"), sym("blk"), 64]]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("rem"), 0],
                    vec![
                        sym("memcpy"),
                        sym("blk"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("mp"), vec![sym("shl"), sym("nfull"), 6]]],
                        sym("rem")
                    ]
                ],
                vec![sym("store"), sym("i8"), sym("blk"), sym("rem"), vec![sym("trunc"), sym("i8"), 128]],
                vec![
                    sym("let"),
                    vec![vec![sym("nb"), sym("i64"), vec![sym("if"), vec![sym(">="), sym("rem"), 56], 2, 1]]],
                    vec![
                        sym("store"),
                        sym("i64"),
                        sym("blk"),
                        vec![sym("-"), vec![sym("shl"), sym("nb"), 6], 8],
                        vec![sym("bswap64"), vec![sym("shl"), vec![sym("+"), sym("mlen"), 64], 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("shani"), 1],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("nfull"), 0],
                            vec![
                                sym("call-void"),
                                "rt_sha1_blocks_shani",
                                sym("st"),
                                vec![sym("ptr->i64"), sym("ipad")],
                                vec![sym("+"), sym("nb"), 1]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_sha1_blocks_shani", sym("st"), vec![sym("ptr->i64"), sym("ipad")], 1],
                                vec![sym("call-void"), "rt_sha1_blocks_shani", sym("st"), sym("mp"), sym("nfull")],
                                vec![
                                    sym("call-void"),
                                    "rt_sha1_blocks_shani",
                                    sym("st"),
                                    vec![sym("ptr->i64"), sym("blk")],
                                    sym("nb")
                                ]
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_w1d_sha1_compress",
                                sym("st"),
                                vec![sym("ptr->i64"), sym("ipad")],
                                1,
                                sym("wp")
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("nfull"), 0],
                                vec![sym("call-void"), "rt_w1d_sha1_compress", sym("st"), sym("mp"), sym("nfull"), sym("wp")]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1d_sha1_compress",
                                sym("st"),
                                vec![sym("ptr->i64"), sym("blk")],
                                sym("nb"),
                                sym("wp")
                            ]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_w1d_sha1_zero64", sym("oblk")],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("oblk"),
                    0,
                    vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), 0]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("oblk"),
                    4,
                    vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), 4]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("oblk"),
                    8,
                    vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), 8]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("oblk"),
                    12,
                    vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), 12]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("oblk"),
                    16,
                    vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), 16]]
                ],
                vec![sym("store"), sym("i8"), sym("oblk"), 20, vec![sym("trunc"), sym("i8"), 128]],
                vec![sym("store"), sym("i64"), sym("oblk"), 56, vec![sym("bswap64"), 672]],
                vec![sym("store"), sym("i64"), sym("st"), 0, vec![sym("load"), sym("i64"), sym("iv"), 0]],
                vec![sym("store"), sym("i64"), sym("st"), 8, vec![sym("load"), sym("i64"), sym("iv"), 8]],
                vec![sym("store"), sym("i32"), sym("st"), 16, vec![sym("load"), sym("i32"), sym("iv"), 16]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("shani"), 1],
                    vec![sym("call-void"), "rt_sha1_blocks_shani", sym("st"), vec![sym("ptr->i64"), sym("opad")], 2],
                    vec![
                        sym("call-void"),
                        "rt_w1d_sha1_compress",
                        sym("st"),
                        vec![sym("ptr->i64"), sym("opad")],
                        2,
                        sym("wp")
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("o"), sym("ptr"), vec![sym("i64->ptr"), sym("op")]]],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("o"),
                        0,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), 0]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("o"),
                        4,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), 4]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("o"),
                        8,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), 8]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("o"),
                        12,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), 12]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("o"),
                        16,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), 16]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("shani"), 1],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), sym("st"), 0, 0],
                        vec![sym("store"), sym("i64"), sym("st"), 8, 0],
                        vec![sym("store"), sym("i64"), sym("st"), 16, 0],
                        vec![sym("call-void"), "rt_w1d_sha1_zero64", sym("ipad")],
                        vec![sym("call-void"), "rt_w1d_sha1_zero64", sym("blk")],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("rem"), 56],
                            vec![sym("call-void"), "rt_w1d_sha1_zero64", vec![sym("ptr+"), sym("blk"), 64]]
                        ],
                        vec![sym("call-void"), "rt_w1d_sha1_zero64", sym("opad")],
                        vec![sym("call-void"), "rt_w1d_sha1_zero64", sym("oblk")]
                    ],
                    vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("scr"), 408]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_hmac_sha1",
            vec![vec![sym("key"), sym("val")], vec![sym("msg"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wk"), sym("i64"), vec![sym("val->i64"), sym("key")]],
                    vec![sym("wm"), sym("i64"), vec![sym("val->i64"), sym("msg")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wk"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wm"), 7], 2]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("klen0"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wk"), 2]], 8]
                            ],
                            vec![
                                sym("mlen0"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wm"), 2]], 8]
                            ],
                            vec![
                                sym("kcost"),
                                sym("i64"),
                                vec![sym("select"), vec![sym(">"), sym("klen0"), 64], sym("klen0"), 0]
                            ]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            vec![sym("+"), 2, vec![sym("shr"), vec![sym("+"), sym("kcost"), sym("mlen0")], 6]]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", 20]],
                        vec![sym("ok"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("key")], 2]],
                        vec![sym("om"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("msg")], 2]],
                        vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_w1d_hmac_sha1_raw",
                        vec![sym("+"), sym("ok"), 16],
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ok")], 8],
                        vec![sym("+"), sym("om"), 16],
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("om")], 8],
                        vec![sym("+"), sym("oo"), 16]
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ]
    ]
}

/// Complete SHA-1 and HMAC-SHA1 routine list merged into `xa-air-rt-w1d-routines`.
pub fn xa_air_rt_w1d_sha1_routines() -> Val {
    cons(
        xa_air_rt_w1d_sha1_compress_routine(),
        xa_append_fast(xa_air_rt_w1d_sha1_hash_routines(), xa_air_rt_w1d_hmac_sha1_routines())
    )
}

