// [Alien pure view (rust) | 10 fns, 0 structs | 0 effectful]

/// RFC 7693 Section 2.6 BLAKE2b IV[0..7] as (low32 high32) halves (Stage-0 stays in 61-bit fixnums).
// local
fn xa_air_rt_w1d_b2b_iv_halves() -> Val {
    vec![
        vec![4089235720, 1779033703],
        vec![2227873595, 3144134277],
        vec![4271175723, 1013904242],
        vec![1595750129, 2773480762],
        vec![2917565137, 1359893119],
        vec![725511199, 2600822924],
        vec![4215389547, 528734635],
        vec![327033209, 1541459225]
    ]
}

/// Serialize a list of (low32 high32) 64-bit word pairs into little-endian bytes for static .rodata.
// local
fn xa_air_rt_w1d_b2b_u64_bytes(hs: Val, acc: Val) -> Val {
    if hs.is_none() {
        reverse(acc)
    } else {
        let p = head(hs);
        let lo = head(p);
        let hi = head(tail(p));
        xa_air_rt_w1d_b2b_u64_bytes(tail(hs), cons(
            ((hi >> 24) & 255),
            cons(
                ((hi >> 16) & 255),
                cons(
                    ((hi >> 8) & 255),
                    cons(
                        (hi & 255),
                        cons(((lo >> 24) & 255), cons(((lo >> 16) & 255), cons(((lo >> 8) & 255), cons((lo & 255), acc))))
                    )
                )
            )
        ))
    }
}

/// Static BLAKE2b data: 64-byte little-endian IV table and parameter validation error message.
pub fn xa_air_rt_w1d_blake2b_data() -> Val {
    vec![
        vec![
            sym("data"),
            "rt_d_blake2b_iv",
            "raw",
            xa_air_rt_w1d_b2b_u64_bytes(xa_air_rt_w1d_b2b_iv_halves(), None)
        ],
        vec![
            sym("data"),
            "rt_d_blake2b_bad",
            "string",
            "bytes-blake2b: invalid out-len (1..64), key (0..64), salt (0..16), or personal (0..16)\n"
        ]
    ]
}

/// RFC 7693 Section 2.7 message-word permutation rows for rounds 0..11 (rows 10 and 11 repeat 0 and 1).
// local
fn xa_air_rt_w1d_b2b_sigma() -> Val {
    vec![
        vec![0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
        vec![14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3],
        vec![11, 8, 12, 0, 5, 2, 15, 13, 10, 14, 3, 6, 7, 1, 9, 4],
        vec![7, 9, 3, 1, 13, 12, 11, 14, 2, 6, 5, 10, 4, 0, 15, 8],
        vec![9, 0, 5, 7, 2, 4, 10, 15, 14, 1, 11, 12, 6, 8, 3, 13],
        vec![2, 12, 6, 10, 0, 11, 8, 3, 4, 13, 7, 5, 15, 14, 1, 9],
        vec![12, 5, 1, 15, 14, 13, 4, 10, 0, 7, 6, 3, 9, 2, 8, 11],
        vec![13, 11, 7, 14, 12, 1, 3, 9, 5, 0, 15, 4, 8, 6, 2, 10],
        vec![6, 15, 14, 9, 11, 3, 0, 8, 12, 2, 13, 7, 1, 4, 10, 5],
        vec![10, 2, 8, 4, 7, 6, 1, 5, 15, 11, 9, 14, 3, 12, 13, 0],
        vec![0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15],
        vec![14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3]
    ]
}

/// Emit one RFC 7693 G(v, a, b, c, d, m[mx], m[my]) quarter-round; two-step rotates match xa-air-rotl-match.
// local
fn xa_air_rt_w1d_b2b_g(va: Val, vb: Val, vc: Val, vd: Val, mx: Val, my: Val) -> Val {
    vec![
        vec![
            sym("set!"),
            va,
            vec![sym("+"), vec![sym("+"), va, vb], vec![sym("load"), sym("i64"), sym("bp"), (mx * 8)]]
        ],
        vec![sym("set!"), vd, vec![sym("xor"), vd, va]],
        vec![sym("set!"), vd, vec![sym("or"), vec![sym("shr"), vd, 32], vec![sym("shl"), vd, 32]]],
        vec![sym("set!"), vc, vec![sym("+"), vc, vd]],
        vec![sym("set!"), vb, vec![sym("xor"), vb, vc]],
        vec![sym("set!"), vb, vec![sym("or"), vec![sym("shr"), vb, 24], vec![sym("shl"), vb, 40]]],
        vec![
            sym("set!"),
            va,
            vec![sym("+"), vec![sym("+"), va, vb], vec![sym("load"), sym("i64"), sym("bp"), (my * 8)]]
        ],
        vec![sym("set!"), vd, vec![sym("xor"), vd, va]],
        vec![sym("set!"), vd, vec![sym("or"), vec![sym("shr"), vd, 16], vec![sym("shl"), vd, 48]]],
        vec![sym("set!"), vc, vec![sym("+"), vc, vd]],
        vec![sym("set!"), vb, vec![sym("xor"), vb, vc]],
        vec![sym("set!"), vb, vec![sym("or"), vec![sym("shr"), vb, 63], vec![sym("shl"), vb, 1]]]
    ]
}

/// Emit all eight G quarter-rounds (four column, four diagonal) for one SIGMA row.
// local
fn xa_air_rt_w1d_b2b_round(row: Val) -> Val {
    let __th_1 = xa_air_rt_w1d_b2b_g(sym("v3"), sym("v4"), sym("v9"), sym("v14"), nth(14, row), nth(15, row));
    let __th_2 = xa_append_fast(
        xa_air_rt_w1d_b2b_g(sym("v2"), sym("v7"), sym("v8"), sym("v13"), nth(12, row), nth(13, row)),
        __th_1
    );
    let __th_3 = xa_append_fast(
        xa_air_rt_w1d_b2b_g(sym("v1"), sym("v6"), sym("v11"), sym("v12"), nth(10, row), nth(11, row)),
        __th_2
    );
    let __th_4 = xa_append_fast(
        xa_air_rt_w1d_b2b_g(sym("v0"), sym("v5"), sym("v10"), sym("v15"), nth(8, row), nth(9, row)),
        __th_3
    );
    let __th_5 = xa_append_fast(
        xa_air_rt_w1d_b2b_g(sym("v3"), sym("v7"), sym("v11"), sym("v15"), nth(6, row), nth(7, row)),
        __th_4
    );
    let __th_6 = xa_append_fast(
        xa_air_rt_w1d_b2b_g(sym("v2"), sym("v6"), sym("v10"), sym("v14"), nth(4, row), nth(5, row)),
        __th_5
    );
    let __th_7 = xa_append_fast(
        xa_air_rt_w1d_b2b_g(sym("v1"), sym("v5"), sym("v9"), sym("v13"), nth(2, row), nth(3, row)),
        __th_6
    );
    xa_append_fast(
        xa_air_rt_w1d_b2b_g(sym("v0"), sym("v4"), sym("v8"), sym("v12"), nth(0, row), nth(1, row)),
        __th_7
    )
}

/// Flatten all twelve unrolled BLAKE2b rounds in order with compile-time constant message offsets.
// local
fn xa_air_rt_w1d_b2b_rounds(rows: Val, acc: Val) -> Val {
    if rows.is_none() {
        acc
    } else {
        xa_air_rt_w1d_b2b_rounds(tail(rows), xa_append_fast(acc, xa_air_rt_w1d_b2b_round(head(rows))))
    }
}

/// Fully unrolled constant-time 12-round RFC 7693 compression function `rt_w1d_blake2b_compress`.
// local
fn xa_air_rt_w1d_blake2b_compress_routine() -> Val {
    let rounds = xa_air_rt_w1d_b2b_rounds(xa_air_rt_w1d_b2b_sigma(), None);
    vec![
        sym("routine"),
        "rt_w1d_blake2b_compress",
        vec![
            vec![sym("st"), sym("ptr")],
            vec![sym("blk"), sym("i64")],
            vec![sym("t0"), sym("i64")],
            vec![sym("t1"), sym("i64")],
            vec![sym("f0"), sym("i64")]
        ],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let*"),
            vec![
                vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("blk")]],
                vec![
                    sym("iv"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_blake2b_iv"]]]
                ],
                vec![sym("v0"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 0]],
                vec![sym("v1"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 8]],
                vec![sym("v2"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 16]],
                vec![sym("v3"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 24]],
                vec![sym("v4"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 32]],
                vec![sym("v5"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 40]],
                vec![sym("v6"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 48]],
                vec![sym("v7"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 56]],
                vec![sym("v8"), sym("i64"), vec![sym("load"), sym("i64"), sym("iv"), 0]],
                vec![sym("v9"), sym("i64"), vec![sym("load"), sym("i64"), sym("iv"), 8]],
                vec![sym("v10"), sym("i64"), vec![sym("load"), sym("i64"), sym("iv"), 16]],
                vec![sym("v11"), sym("i64"), vec![sym("load"), sym("i64"), sym("iv"), 24]],
                vec![
                    sym("v12"),
                    sym("i64"),
                    vec![sym("xor"), vec![sym("load"), sym("i64"), sym("iv"), 32], sym("t0")]
                ],
                vec![
                    sym("v13"),
                    sym("i64"),
                    vec![sym("xor"), vec![sym("load"), sym("i64"), sym("iv"), 40], sym("t1")]
                ],
                vec![
                    sym("v14"),
                    sym("i64"),
                    vec![sym("xor"), vec![sym("load"), sym("i64"), sym("iv"), 48], sym("f0")]
                ],
                vec![sym("v15"), sym("i64"), vec![sym("load"), sym("i64"), sym("iv"), 56]]
            ],
            cons(sym("progn"), rounds),
            vec![
                sym("store"),
                sym("i64"),
                sym("st"),
                0,
                vec![
                    sym("xor"),
                    vec![sym("load"), sym("i64"), sym("st"), 0],
                    vec![sym("xor"), sym("v0"), sym("v8")]
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                sym("st"),
                8,
                vec![
                    sym("xor"),
                    vec![sym("load"), sym("i64"), sym("st"), 8],
                    vec![sym("xor"), sym("v1"), sym("v9")]
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                sym("st"),
                16,
                vec![
                    sym("xor"),
                    vec![sym("load"), sym("i64"), sym("st"), 16],
                    vec![sym("xor"), sym("v2"), sym("v10")]
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                sym("st"),
                24,
                vec![
                    sym("xor"),
                    vec![sym("load"), sym("i64"), sym("st"), 24],
                    vec![sym("xor"), sym("v3"), sym("v11")]
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                sym("st"),
                32,
                vec![
                    sym("xor"),
                    vec![sym("load"), sym("i64"), sym("st"), 32],
                    vec![sym("xor"), sym("v4"), sym("v12")]
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                sym("st"),
                40,
                vec![
                    sym("xor"),
                    vec![sym("load"), sym("i64"), sym("st"), 40],
                    vec![sym("xor"), sym("v5"), sym("v13")]
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                sym("st"),
                48,
                vec![
                    sym("xor"),
                    vec![sym("load"), sym("i64"), sym("st"), 48],
                    vec![sym("xor"), sym("v6"), sym("v14")]
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                sym("st"),
                56,
                vec![
                    sym("xor"),
                    vec![sym("load"), sym("i64"), sym("st"), 56],
                    vec![sym("xor"), sym("v7"), sym("v15")]
                ]
            ]
        ]
    ]
}

/// BLAKE2b multi-block driver and builtin entrypoints (`bytes-blake2b` and `bytes-blake2b-param`).
// local
fn xa_air_rt_w1d_blake2b_drivers() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_blake2b_zero128",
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
            vec![sym("store"), sym("i64"), sym("p"), 56, 0],
            vec![sym("store"), sym("i64"), sym("p"), 64, 0],
            vec![sym("store"), sym("i64"), sym("p"), 72, 0],
            vec![sym("store"), sym("i64"), sym("p"), 80, 0],
            vec![sym("store"), sym("i64"), sym("p"), 88, 0],
            vec![sym("store"), sym("i64"), sym("p"), 96, 0],
            vec![sym("store"), sym("i64"), sym("p"), 104, 0],
            vec![sym("store"), sym("i64"), sym("p"), 112, 0],
            vec![sym("store"), sym("i64"), sym("p"), 120, 0]
        ],
        vec![
            sym("routine"),
            "rt_w1d_blake2b_raw",
            vec![
                vec![sym("od"), sym("i64")],
                vec![sym("ok"), sym("i64")],
                vec![sym("os"), sym("i64")],
                vec![sym("op"), sym("i64")],
                vec![sym("oo"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("od")], 8]],
                    vec![sym("klen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ok")], 8]],
                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("os")], 8]],
                    vec![sym("plen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("op")], 8]],
                    vec![sym("olen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("oo")], 8]],
                    vec![
                        sym("iv"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_blake2b_iv"]]]
                    ],
                    vec![sym("scr"), sym("ptr"), vec![sym("alloca"), 192]],
                    vec![sym("st"), sym("ptr"), sym("scr")],
                    vec![sym("blk"), sym("ptr"), vec![sym("ptr+"), sym("scr"), 64]],
                    vec![sym("t0"), sym("i64"), 0],
                    vec![sym("t1"), sym("i64"), 0]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("st"),
                    0,
                    vec![
                        sym("xor"),
                        vec![sym("load"), sym("i64"), sym("iv"), 0],
                        vec![sym("or"), vec![sym("or"), sym("olen"), vec![sym("shl"), sym("klen"), 8]], 16842752]
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("st"), 8, vec![sym("load"), sym("i64"), sym("iv"), 8]],
                vec![sym("store"), sym("i64"), sym("st"), 16, vec![sym("load"), sym("i64"), sym("iv"), 16]],
                vec![sym("store"), sym("i64"), sym("st"), 24, vec![sym("load"), sym("i64"), sym("iv"), 24]],
                vec![sym("store"), sym("i64"), sym("st"), 32, vec![sym("load"), sym("i64"), sym("iv"), 32]],
                vec![sym("store"), sym("i64"), sym("st"), 40, vec![sym("load"), sym("i64"), sym("iv"), 40]],
                vec![sym("store"), sym("i64"), sym("st"), 48, vec![sym("load"), sym("i64"), sym("iv"), 48]],
                vec![sym("store"), sym("i64"), sym("st"), 56, vec![sym("load"), sym("i64"), sym("iv"), 56]],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("slen"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), sym("blk"), 0, 0],
                        vec![sym("store"), sym("i64"), sym("blk"), 8, 0],
                        vec![sym("memcpy"), sym("blk"), vec![sym("i64->ptr"), vec![sym("+"), sym("os"), 16]], sym("slen")],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("st"),
                            32,
                            vec![
                                sym("xor"),
                                vec![sym("load"), sym("i64"), sym("st"), 32],
                                vec![sym("load"), sym("i64"), sym("blk"), 0]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("st"),
                            40,
                            vec![
                                sym("xor"),
                                vec![sym("load"), sym("i64"), sym("st"), 40],
                                vec![sym("load"), sym("i64"), sym("blk"), 8]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("plen"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), sym("blk"), 0, 0],
                        vec![sym("store"), sym("i64"), sym("blk"), 8, 0],
                        vec![sym("memcpy"), sym("blk"), vec![sym("i64->ptr"), vec![sym("+"), sym("op"), 16]], sym("plen")],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("st"),
                            48,
                            vec![
                                sym("xor"),
                                vec![sym("load"), sym("i64"), sym("st"), 48],
                                vec![sym("load"), sym("i64"), sym("blk"), 0]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("st"),
                            56,
                            vec![
                                sym("xor"),
                                vec![sym("load"), sym("i64"), sym("st"), 56],
                                vec![sym("load"), sym("i64"), sym("blk"), 8]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("klen"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_w1d_blake2b_zero128", sym("blk")],
                        vec![sym("memcpy"), sym("blk"), vec![sym("i64->ptr"), vec![sym("+"), sym("ok"), 16]], sym("klen")],
                        vec![sym("set!"), sym("t0"), 128],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("dlen"), 0],
                            vec![
                                sym("call-void"),
                                "rt_w1d_blake2b_compress",
                                sym("st"),
                                vec![sym("ptr->i64"), sym("blk")],
                                128,
                                0,
                                -1
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1d_blake2b_compress",
                                sym("st"),
                                vec![sym("ptr->i64"), sym("blk")],
                                128,
                                0,
                                0
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym(">"), sym("dlen"), 0], vec![sym("=="), sym("klen"), 0]],
                    vec![
                        sym("let"),
                        vec![vec![sym("pos"), sym("i64"), 0], vec![sym("dp"), sym("i64"), vec![sym("+"), sym("od"), 16]]],
                        vec![
                            sym("while"),
                            vec![sym(">"), vec![sym("-"), sym("dlen"), sym("pos")], 128],
                            vec![
                                sym("let"),
                                vec![vec![sym("nt0"), sym("i64"), vec![sym("+"), sym("t0"), 128]]],
                                vec![
                                    sym("set!"),
                                    sym("t1"),
                                    vec![sym("+"), sym("t1"), vec![sym("select"), vec![sym("u<"), sym("nt0"), sym("t0")], 1, 0]]
                                ],
                                vec![sym("set!"), sym("t0"), sym("nt0")]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1d_blake2b_compress",
                                sym("st"),
                                vec![sym("+"), sym("dp"), sym("pos")],
                                sym("t0"),
                                sym("t1"),
                                0
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 128]]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("rem"), sym("i64"), vec![sym("-"), sym("dlen"), sym("pos")]],
                                vec![sym("nt0"), sym("i64"), vec![sym("+"), sym("t0"), sym("rem")]]
                            ],
                            vec![
                                sym("set!"),
                                sym("t1"),
                                vec![sym("+"), sym("t1"), vec![sym("select"), vec![sym("u<"), sym("nt0"), sym("t0")], 1, 0]]
                            ],
                            vec![sym("set!"), sym("t0"), sym("nt0")],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("rem"), 128],
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_blake2b_compress",
                                    sym("st"),
                                    vec![sym("+"), sym("dp"), sym("pos")],
                                    sym("t0"),
                                    sym("t1"),
                                    -1
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_w1d_blake2b_zero128", sym("blk")],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("rem"), 0],
                                        vec![
                                            sym("memcpy"),
                                            sym("blk"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("dp"), sym("pos")]],
                                            sym("rem")
                                        ]
                                    ],
                                    vec![
                                        sym("call-void"),
                                        "rt_w1d_blake2b_compress",
                                        sym("st"),
                                        vec![sym("ptr->i64"), sym("blk")],
                                        sym("t0"),
                                        sym("t1"),
                                        -1
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("memcpy"), vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]], sym("st"), sym("olen")],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("scr"), 192],
                vec![
                    sym("call-void"),
                    "rt_w1d_blake2b_compress",
                    sym("st"),
                    vec![sym("ptr->i64"), sym("blk")],
                    0,
                    0,
                    0
                ],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("st"), 64]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_blake2b_param",
            vec![
                vec![sym("data"), sym("val")],
                vec![sym("olen_v"), sym("val")],
                vec![sym("key"), sym("val")],
                vec![sym("salt"), sym("val")],
                vec![sym("pers"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wd"), sym("i64"), vec![sym("val->i64"), sym("data")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("olen_v")]],
                    vec![sym("wk"), sym("i64"), vec![sym("val->i64"), sym("key")]],
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("salt")]],
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pers")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wd"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wk"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 2]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wo"), 7], 0],
                    vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("olen"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                        vec![
                            sym("dlen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wd"), 2]], 8]
                        ],
                        vec![
                            sym("klen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wk"), 2]], 8]
                        ],
                        vec![
                            sym("slen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("ws"), 2]], 8]
                        ],
                        vec![
                            sym("plen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 2]], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>"), vec![sym("-"), sym("olen"), 1], 63],
                            vec![sym("u>"), sym("klen"), 64],
                            vec![sym("u>"), sym("slen"), 16],
                            vec![sym("u>"), sym("plen"), 16]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_blake2b_bad"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            vec![
                                sym("+"),
                                vec![sym("+"), 1, vec![sym("select"), vec![sym(">"), sym("klen"), 0], 1, 0]],
                                vec![sym("shr"), sym("dlen"), 7]
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("olen")]],
                            vec![sym("od"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("data")], 2]],
                            vec![sym("ok"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("key")], 2]],
                            vec![sym("os"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("salt")], 2]],
                            vec![sym("op"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("pers")], 2]],
                            vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]
                        ],
                        vec![sym("call-void"), "rt_w1d_blake2b_raw", sym("od"), sym("ok"), sym("os"), sym("op"), sym("oo")],
                        vec![sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_blake2b",
            vec![vec![sym("data"), sym("val")], vec![sym("olen_v"), sym("val")], vec![sym("key"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("tailcall"),
                "rt_b_bytes_blake2b_param",
                sym("data"),
                sym("olen_v"),
                sym("key"),
                vec![sym("data"), "rt_d_empty"],
                vec![sym("data"), "rt_d_empty"]
            ]
        ]
    ]
}

/// Complete BLAKE2b routine list merged into `xa-air-rt-w1d-routines`.
pub fn xa_air_rt_w1d_blake2b_routines() -> Val {
    cons(xa_air_rt_w1d_blake2b_compress_routine(), xa_air_rt_w1d_blake2b_drivers())
}

