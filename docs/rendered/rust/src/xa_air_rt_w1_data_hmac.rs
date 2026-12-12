// [Alien pure view (rust) | 10 fns, 0 structs | 0 effectful]

/// Static error strings for invalid midstate/block arguments passed to HMAC-SHA256 and SHA-256 midstate builtins.
pub fn xa_air_rt_w1d_hmac_data() -> Val {
    vec![
        vec![
            sym("data"),
            "rt_d_hmac_sha256_bad_st",
            "string",
            "bytes-hmac-sha256-mac: state must be 64 bytes\n"
        ],
        vec![
            sym("data"),
            "rt_d_sha256_mid_bad_blk",
            "string",
            "bytes-sha256-midstate: input length must be a positive multiple of 64\n"
        ],
        vec![
            sym("data"),
            "rt_d_sha256_mid_bad_arg",
            "string",
            "bytes-sha256-from-midstate: invalid state, prefix, or output length\n"
        ],
        vec![
            sym("data"),
            "rt_d_sha256_slice_bad_arg",
            "string",
            "bytes-sha256-slice: invalid offset, length, or total size\n"
        ]
    ]
}

/// Precompute 64-byte opaque HMAC-SHA256 midstate `ipad_st[32] || opad_st[32]` into `out_obj + 16`, wiping scratch.
// local
fn xa_air_rt_w1d_hmac_init_raw_routine() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_hmac_sha256_init_raw",
            vec![vec![sym("kp"), sym("i64")], vec![sym("klen"), sym("i64")], vec![sym("out_obj"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("scratch"), sym("ptr"), vec![sym("alloca"), 128]],
                    vec![sym("opad"), sym("ptr"), vec![sym("ptr+"), sym("scratch"), 64]],
                    vec![
                        sym("shani"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sha_ni"]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("klen"), 32],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("kptr"), sym("ptr"), vec![sym("i64->ptr"), sym("kp")]],
                            vec![sym("k0"), sym("i64"), vec![sym("load"), sym("i64"), sym("kptr"), 0]],
                            vec![sym("k1"), sym("i64"), vec![sym("load"), sym("i64"), sym("kptr"), 8]],
                            vec![sym("k2"), sym("i64"), vec![sym("load"), sym("i64"), sym("kptr"), 16]],
                            vec![sym("k3"), sym("i64"), vec![sym("load"), sym("i64"), sym("kptr"), 24]],
                            vec![
                                sym("hcp"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_hmac_consts"]]]
                            ],
                            vec![
                                sym("ip16"),
                                vec![sym("vec"), sym("i8"), 16],
                                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("hcp"), 0]
                            ],
                            vec![
                                sym("op16"),
                                vec![sym("vec"), sym("i8"), 16],
                                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("hcp"), 16]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), sym("scratch"), 0, vec![sym("xor"), sym("k0"), 3906369333256140342]],
                        vec![sym("store"), sym("i64"), sym("scratch"), 8, vec![sym("xor"), sym("k1"), 3906369333256140342]],
                        vec![sym("store"), sym("i64"), sym("scratch"), 16, vec![sym("xor"), sym("k2"), 3906369333256140342]],
                        vec![sym("store"), sym("i64"), sym("scratch"), 24, vec![sym("xor"), sym("k3"), 3906369333256140342]],
                        vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("scratch"), 32, sym("ip16")],
                        vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("scratch"), 48, sym("ip16")],
                        vec![sym("store"), sym("i64"), sym("scratch"), 64, vec![sym("xor"), sym("k0"), 6655295901103053916]],
                        vec![sym("store"), sym("i64"), sym("scratch"), 72, vec![sym("xor"), sym("k1"), 6655295901103053916]],
                        vec![sym("store"), sym("i64"), sym("scratch"), 80, vec![sym("xor"), sym("k2"), 6655295901103053916]],
                        vec![sym("store"), sym("i64"), sym("scratch"), 88, vec![sym("xor"), sym("k3"), 6655295901103053916]],
                        vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("scratch"), 96, sym("op16")],
                        vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("scratch"), 112, sym("op16")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("klen"), 64],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_sha256_raw",
                                sym("kp"),
                                sym("klen"),
                                vec![sym("ptr->i64"), sym("scratch")]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("k0"), sym("i64"), vec![sym("load"), sym("i64"), sym("scratch"), 0]],
                                    vec![sym("k1"), sym("i64"), vec![sym("load"), sym("i64"), sym("scratch"), 8]],
                                    vec![sym("k2"), sym("i64"), vec![sym("load"), sym("i64"), sym("scratch"), 16]],
                                    vec![sym("k3"), sym("i64"), vec![sym("load"), sym("i64"), sym("scratch"), 24]],
                                    vec![
                                        sym("hcp"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_hmac_consts"]]]
                                    ],
                                    vec![
                                        sym("ip16"),
                                        vec![sym("vec"), sym("i8"), 16],
                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("hcp"), 0]
                                    ],
                                    vec![
                                        sym("op16"),
                                        vec![sym("vec"), sym("i8"), 16],
                                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("hcp"), 16]
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), sym("scratch"), 0, vec![sym("xor"), sym("k0"), 3906369333256140342]],
                                vec![sym("store"), sym("i64"), sym("scratch"), 8, vec![sym("xor"), sym("k1"), 3906369333256140342]],
                                vec![sym("store"), sym("i64"), sym("scratch"), 16, vec![sym("xor"), sym("k2"), 3906369333256140342]],
                                vec![sym("store"), sym("i64"), sym("scratch"), 24, vec![sym("xor"), sym("k3"), 3906369333256140342]],
                                vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("scratch"), 32, sym("ip16")],
                                vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("scratch"), 48, sym("ip16")],
                                vec![sym("store"), sym("i64"), sym("scratch"), 64, vec![sym("xor"), sym("k0"), 6655295901103053916]],
                                vec![sym("store"), sym("i64"), sym("scratch"), 72, vec![sym("xor"), sym("k1"), 6655295901103053916]],
                                vec![sym("store"), sym("i64"), sym("scratch"), 80, vec![sym("xor"), sym("k2"), 6655295901103053916]],
                                vec![sym("store"), sym("i64"), sym("scratch"), 88, vec![sym("xor"), sym("k3"), 6655295901103053916]],
                                vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("scratch"), 96, sym("op16")],
                                vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("scratch"), 112, sym("op16")]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("kptr"), sym("ptr"), vec![sym("i64->ptr"), sym("kp")]], vec![sym("i"), sym("i64"), 0]],
                            vec![sym("store"), sym("i64"), sym("scratch"), 0, 0],
                            vec![sym("store"), sym("i64"), sym("scratch"), 8, 0],
                            vec![sym("store"), sym("i64"), sym("scratch"), 16, 0],
                            vec![sym("store"), sym("i64"), sym("scratch"), 24, 0],
                            vec![sym("store"), sym("i64"), sym("scratch"), 32, 0],
                            vec![sym("store"), sym("i64"), sym("scratch"), 40, 0],
                            vec![sym("store"), sym("i64"), sym("scratch"), 48, 0],
                            vec![sym("store"), sym("i64"), sym("scratch"), 56, 0],
                            vec![
                                sym("while"),
                                vec![sym("<="), vec![sym("+"), sym("i"), 8], sym("klen")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("scratch"),
                                    sym("i"),
                                    vec![sym("load"), sym("i64"), sym("kptr"), sym("i")]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("klen")],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    sym("scratch"),
                                    sym("i"),
                                    vec![sym("load"), sym("i8"), sym("kptr"), sym("i")]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("j"), sym("i64"), 0]],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("j"), 8],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("kw"), sym("i64"), vec![sym("loadx"), sym("i64"), sym("scratch"), sym("j"), 8, 0]]],
                                        vec![
                                            sym("storex"),
                                            sym("i64"),
                                            sym("scratch"),
                                            sym("j"),
                                            8,
                                            0,
                                            vec![sym("xor"), sym("kw"), 3906369333256140342]
                                        ],
                                        vec![
                                            sym("storex"),
                                            sym("i64"),
                                            sym("opad"),
                                            sym("j"),
                                            8,
                                            0,
                                            vec![sym("xor"), sym("kw"), 6655295901103053916]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("h0p"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_sha_h0"]]]
                        ],
                        vec![
                            sym("h0a"),
                            vec![sym("vec"), sym("i8"), 16],
                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("h0p"), 0]
                        ],
                        vec![
                            sym("h0b"),
                            vec![sym("vec"), sym("i8"), 16],
                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("h0p"), 16]
                        ],
                        vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("out_obj"), 16]]]
                    ],
                    vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("op"), 0, sym("h0a")],
                    vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("op"), 16, sym("h0b")],
                    vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("op"), 32, sym("h0a")],
                    vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("op"), 48, sym("h0b")],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("shani"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_sha256_blocks_shani",
                                sym("op"),
                                vec![sym("ptr->i64"), sym("scratch")],
                                1
                            ],
                            vec![
                                sym("call-void"),
                                "rt_sha256_blocks_shani",
                                vec![sym("ptr+"), sym("op"), 32],
                                vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 64],
                                1
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_w1d_sha256_blocks_scalar",
                                sym("op"),
                                vec![sym("ptr->i64"), sym("scratch")],
                                1
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1d_sha256_blocks_scalar",
                                vec![sym("ptr+"), sym("op"), 32],
                                vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 64],
                                1
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("base"), sym("i64"), vec![sym("ptr->i64"), sym("scratch")]],
                        vec![sym("wi"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("wi"), 128],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("base"), sym("wi")]],
                            0,
                            0
                        ],
                        vec![sym("set!"), sym("wi"), vec![sym("+"), sym("wi"), 8]]
                    ]
                ],
                vec![sym("fence")],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("out_obj"), 2]]]
            ]
        ]
    ]
}

/// Frameless tailcall entrypoint `bytes-hmac-sha256-init(key) -> str(64)` plus GC-safe slow/sandbox helper.
// local
fn xa_air_rt_w1d_hmac_init_builtin() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_hmac_sha256_init_slow",
            vec![vec![sym("key"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("klen0"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("key")], 2]],
                                8
                            ]
                        ],
                        vec![
                            sym("kcost"),
                            sym("i64"),
                            vec![sym("select"), vec![sym(">"), sym("klen0"), 64], sym("klen0"), 0]
                        ]
                    ],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 2, vec![sym("shr"), sym("kcost"), 6]]]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", 64]],
                    vec![sym("ok"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("key")], 2]],
                    vec![sym("klen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ok")], 8]],
                    vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1d_hmac_sha256_init_raw",
                    vec![sym("+"), sym("ok"), 16],
                    sym("klen"),
                    sym("oo")
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_hmac_sha256_init",
            vec![vec![sym("key"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("wk"), sym("i64"), vec![sym("val->i64"), sym("key")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wk"), 7], 2],
                    vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("hp0"), sym("i64"), vec![sym("hp-get")]],
                        vec![sym("lim"), sym("i64"), vec![sym("hl-get")]],
                        vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("hp0"), 88]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                            vec![sym("u<"), sym("nxt"), sym("hp0")],
                            vec![sym("u>"), sym("nxt"), sym("lim")]
                        ],
                        vec![sym("tailcall"), "rt_w1d_hmac_sha256_init_slow", sym("key")]
                    ],
                    vec![sym("hp-set"), sym("nxt")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("hp0")]],
                            vec![sym("ok"), sym("i64"), vec![sym("-"), sym("wk"), 2]],
                            vec![sym("klen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ok")], 8]]
                        ],
                        vec![sym("store"), sym("i64"), sym("op"), 0, 22544],
                        vec![sym("store"), sym("i64"), sym("op"), 8, 64],
                        vec![sym("store"), sym("i64"), sym("op"), 80, 0],
                        vec![
                            sym("tailcall"),
                            "rt_w1d_hmac_sha256_init_raw",
                            vec![sym("+"), sym("ok"), 16],
                            sym("klen"),
                            sym("hp0")
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Compute 32-byte HMAC-SHA256 tag from precomputed 64-byte midstate `stp` into `out_obj + 16`, wiping scratch.
// local
fn xa_air_rt_w1d_hmac_mac_raw_routine() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_hmac_sha256_mac_raw",
            vec![
                vec![sym("stp"), sym("i64")],
                vec![sym("mp"), sym("i64")],
                vec![sym("mlen"), sym("i64")],
                vec![sym("out_obj"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("scratch"), sym("ptr"), vec![sym("alloca"), 160]],
                    vec![sym("mblk"), sym("ptr"), vec![sym("ptr+"), sym("scratch"), 32]],
                    vec![sym("sptr"), sym("ptr"), vec![sym("i64->ptr"), sym("stp")]],
                    vec![
                        sym("shani"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sha_ni"]], 0]
                    ],
                    vec![sym("pos"), sym("i64"), 0]
                ],
                vec![
                    sym("vstore"),
                    vec![sym("vec"), sym("i8"), 16],
                    sym("scratch"),
                    0,
                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sptr"), 0]
                ],
                vec![
                    sym("vstore"),
                    vec![sym("vec"), sym("i8"), 16],
                    sym("scratch"),
                    16,
                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sptr"), 16]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("mlen"), 64],
                    vec![
                        sym("let"),
                        vec![vec![sym("nblks"), sym("i64"), vec![sym("shr"), sym("mlen"), 6]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("shani"), 0],
                            vec![sym("call-void"), "rt_sha256_blocks_shani", sym("scratch"), sym("mp"), sym("nblks")],
                            vec![sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("scratch"), sym("mp"), sym("nblks")]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("shl"), sym("nblks"), 6]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("rem"), sym("i64"), vec![sym("-"), sym("mlen"), sym("pos")]],
                        vec![sym("mptr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("mp"), sym("pos")]]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("rem"), 56],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), sym("mblk"), 0, vec![sym("load"), sym("i64"), sym("mptr"), 0]],
                            vec![sym("store"), sym("i64"), sym("mblk"), 8, vec![sym("load"), sym("i64"), sym("mptr"), 8]],
                            vec![sym("store"), sym("i64"), sym("mblk"), 16, vec![sym("load"), sym("i64"), sym("mptr"), 16]],
                            vec![sym("store"), sym("i64"), sym("mblk"), 24, vec![sym("load"), sym("i64"), sym("mptr"), 24]],
                            vec![sym("store"), sym("i64"), sym("mblk"), 32, vec![sym("load"), sym("i64"), sym("mptr"), 32]],
                            vec![sym("store"), sym("i64"), sym("mblk"), 40, vec![sym("load"), sym("i64"), sym("mptr"), 40]],
                            vec![sym("store"), sym("i64"), sym("mblk"), 48, vec![sym("load"), sym("i64"), sym("mptr"), 48]],
                            vec![sym("store"), sym("i64"), sym("mblk"), 56, 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("i"), sym("i64"), 56]],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("i"), sym("rem")],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        sym("mblk"),
                                        sym("i"),
                                        vec![sym("load"), sym("i8"), sym("mptr"), sym("i")]
                                    ],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ]
                            ],
                            vec![sym("store"), sym("i8"), sym("mblk"), sym("rem"), vec![sym("trunc"), sym("i8"), 128]],
                            vec![sym("store"), sym("i64"), sym("mblk"), 64, 0],
                            vec![sym("store"), sym("i64"), sym("mblk"), 72, 0],
                            vec![sym("store"), sym("i64"), sym("mblk"), 80, 0],
                            vec![sym("store"), sym("i64"), sym("mblk"), 88, 0],
                            vec![sym("store"), sym("i64"), sym("mblk"), 96, 0],
                            vec![sym("store"), sym("i64"), sym("mblk"), 104, 0],
                            vec![sym("store"), sym("i64"), sym("mblk"), 112, 0],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("mblk"),
                                120,
                                vec![sym("bswap64"), vec![sym("shl"), vec![sym("+"), 64, sym("mlen")], 3]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("shani"), 0],
                                vec![
                                    sym("call-void"),
                                    "rt_sha256_blocks_shani",
                                    sym("scratch"),
                                    vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 32],
                                    2
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_sha256_blocks_scalar",
                                    sym("scratch"),
                                    vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 32],
                                    2
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("i"), sym("i64"), 0]],
                            vec![
                                sym("while"),
                                vec![sym("<="), vec![sym("+"), sym("i"), 8], sym("rem")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("mblk"),
                                    sym("i"),
                                    vec![sym("load"), sym("i64"), sym("mptr"), sym("i")]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("z"), sym("i64"), sym("i")]],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("z"), 56],
                                    vec![sym("store"), sym("i64"), sym("mblk"), sym("z"), 0],
                                    vec![sym("set!"), sym("z"), vec![sym("+"), sym("z"), 8]]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("rem")],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    sym("mblk"),
                                    sym("i"),
                                    vec![sym("load"), sym("i8"), sym("mptr"), sym("i")]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![sym("store"), sym("i8"), sym("mblk"), sym("rem"), vec![sym("trunc"), sym("i8"), 128]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                sym("mblk"),
                                56,
                                vec![sym("bswap64"), vec![sym("shl"), vec![sym("+"), 64, sym("mlen")], 3]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("shani"), 0],
                                vec![
                                    sym("call-void"),
                                    "rt_sha256_blocks_shani",
                                    sym("scratch"),
                                    vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 32],
                                    1
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_sha256_blocks_scalar",
                                    sym("scratch"),
                                    vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 32],
                                    1
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    32,
                    vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 0]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    36,
                    vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 4]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    40,
                    vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 8]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    44,
                    vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 12]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    48,
                    vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 16]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    52,
                    vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 20]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    56,
                    vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 24]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("scratch"),
                    60,
                    vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 28]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("hcp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_hmac_consts"]]]
                        ]
                    ],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i8"), 16],
                        sym("scratch"),
                        64,
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("hcp"), 32]
                    ],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i8"), 16],
                        sym("scratch"),
                        80,
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("hcp"), 48]
                    ]
                ],
                vec![
                    sym("vstore"),
                    vec![sym("vec"), sym("i8"), 16],
                    sym("scratch"),
                    0,
                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sptr"), 32]
                ],
                vec![
                    sym("vstore"),
                    vec![sym("vec"), sym("i8"), 16],
                    sym("scratch"),
                    16,
                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sptr"), 48]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("shani"), 0],
                    vec![
                        sym("call-void"),
                        "rt_sha256_blocks_shani",
                        sym("scratch"),
                        vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 32],
                        1
                    ],
                    vec![
                        sym("call-void"),
                        "rt_w1d_sha256_blocks_scalar",
                        sym("scratch"),
                        vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 32],
                        1
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("out_obj"), 16]]]],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        0,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 0]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        4,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 4]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        8,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 8]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        12,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 12]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        16,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 16]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        20,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 20]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        24,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 24]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        sym("op"),
                        28,
                        vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), 28]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("base"), sym("i64"), vec![sym("ptr->i64"), sym("scratch")]],
                        vec![sym("wi"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("wi"), 160],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("base"), sym("wi")]],
                            0,
                            0
                        ],
                        vec![sym("set!"), sym("wi"), vec![sym("+"), sym("wi"), 8]]
                    ]
                ],
                vec![sym("fence")],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("out_obj"), 2]]]
            ]
        ]
    ]
}

/// Frameless tailcall entrypoint `bytes-hmac-sha256-mac(state64, msg) -> str(32)` plus error and GC-safe slow helpers.
// local
fn xa_air_rt_w1d_hmac_mac_builtin() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_hmac_sha256_bad_st",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_hmac_sha256_bad_st"]],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_w1d_hmac_sha256_mac_slow",
            vec![vec![sym("state64"), sym("val")], vec![sym("msg"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    vec![
                        sym("+"),
                        2,
                        vec![
                            sym("shr"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("msg")], 2]],
                                8
                            ],
                            6
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", 32]],
                    vec![sym("os"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("state64")], 2]],
                    vec![sym("om"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("msg")], 2]],
                    vec![sym("mlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("om")], 8]],
                    vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1d_hmac_sha256_mac_raw",
                    vec![sym("+"), sym("os"), 16],
                    vec![sym("+"), sym("om"), 16],
                    sym("mlen"),
                    sym("oo")
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_hmac_sha256_mac",
            vec![vec![sym("state64"), sym("val")], vec![sym("msg"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("state64")]],
                    vec![sym("wm"), sym("i64"), vec![sym("val->i64"), sym("msg")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wm"), 7], 2]
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("os0"), sym("i64"), vec![sym("-"), sym("ws"), 2]],
                        vec![sym("om0"), sym("i64"), vec![sym("-"), sym("wm"), 2]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("os0")], 8], 64],
                        vec![sym("tailcall"), "rt_w1d_hmac_sha256_bad_st"]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("hp0"), sym("i64"), vec![sym("hp-get")]],
                            vec![sym("lim"), sym("i64"), vec![sym("hl-get")]],
                            vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("hp0"), 56]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("u<"), sym("nxt"), sym("hp0")],
                                vec![sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            vec![sym("tailcall"), "rt_w1d_hmac_sha256_mac_slow", sym("state64"), sym("msg")]
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("hp0")]],
                                vec![sym("mlen0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("om0")], 8]]
                            ],
                            vec![sym("store"), sym("i64"), sym("op"), 0, 14352],
                            vec![sym("store"), sym("i64"), sym("op"), 8, 32],
                            vec![sym("store"), sym("i64"), sym("op"), 48, 0],
                            vec![
                                sym("tailcall"),
                                "rt_w1d_hmac_sha256_mac_raw",
                                vec![sym("+"), sym("os0"), 16],
                                vec![sym("+"), sym("om0"), 16],
                                sym("mlen0"),
                                sym("hp0")
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Compress `nblks` 64-byte blocks starting from SHA-256 IV into raw 32-byte midstate `out_obj + 16`.
// local
fn xa_air_rt_w1d_sha256_midstate_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_sha256_mid_bad_blk",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_sha256_mid_bad_blk"]],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_w1d_sha256_midstate_raw",
            vec![vec![sym("bp"), sym("i64")], vec![sym("nblks"), sym("i64")], vec![sym("out_obj"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("h0p"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_sha_h0"]]]
                    ],
                    vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("out_obj"), 16]]],
                    vec![
                        sym("shani"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sha_ni"]], 0]
                    ]
                ],
                vec![
                    sym("vstore"),
                    vec![sym("vec"), sym("i8"), 16],
                    sym("op"),
                    0,
                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("h0p"), 0]
                ],
                vec![
                    sym("vstore"),
                    vec![sym("vec"), sym("i8"), 16],
                    sym("op"),
                    16,
                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("h0p"), 16]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("shani"), 0],
                    vec![sym("call-void"), "rt_sha256_blocks_shani", sym("op"), sym("bp"), sym("nblks")],
                    vec![sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("op"), sym("bp"), sym("nblks")]
                ],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("out_obj"), 2]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_sha256_midstate_slow",
            vec![vec![sym("blk"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    vec![
                        sym("shr"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("blk")], 2]],
                            8
                        ],
                        6
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", 32]],
                    vec![sym("ob"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("blk")], 2]],
                    vec![
                        sym("nblks"),
                        sym("i64"),
                        vec![sym("shr"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ob")], 8], 6]
                    ],
                    vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1d_sha256_midstate_raw",
                    vec![sym("+"), sym("ob"), 16],
                    sym("nblks"),
                    sym("oo")
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_sha256_midstate",
            vec![vec![sym("blk"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("blk")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wb"), 7], 2],
                    vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("ob"), sym("i64"), vec![sym("-"), sym("wb"), 2]],
                        vec![sym("blen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ob")], 8]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<="), sym("blen"), 0],
                            vec![sym("!="), vec![sym("and"), sym("blen"), 63], 0]
                        ],
                        vec![sym("tailcall"), "rt_w1d_sha256_mid_bad_blk"]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("hp0"), sym("i64"), vec![sym("hp-get")]],
                            vec![sym("lim"), sym("i64"), vec![sym("hl-get")]],
                            vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("hp0"), 56]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("u<"), sym("nxt"), sym("hp0")],
                                vec![sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            vec![sym("tailcall"), "rt_w1d_sha256_midstate_slow", sym("blk")]
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("hp0")]]],
                            vec![sym("store"), sym("i64"), sym("op"), 0, 14352],
                            vec![sym("store"), sym("i64"), sym("op"), 8, 32],
                            vec![sym("store"), sym("i64"), sym("op"), 48, 0],
                            vec![
                                sym("tailcall"),
                                "rt_w1d_sha256_midstate_raw",
                                vec![sym("+"), sym("ob"), 16],
                                vec![sym("shr"), sym("blen"), 6],
                                sym("hp0")
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Finalize SHA-256 from precomputed 32-byte midstate over `hdr || span[mp_i64..mp_i64+mlen)` with total byte length
/// `pfx + len(hdr) + mlen`, writing `out_len` (`1..32`) bytes into `out_obj + 16` and scrubbing stack scratch.
// local
fn xa_air_rt_w1d_sha256_from_mid_raw_routine() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_sha256_from_mid_raw",
            vec![
                vec![sym("st_p"), sym("i64")],
                vec![sym("hdr_obj"), sym("i64")],
                vec![sym("mp_i64"), sym("i64")],
                vec![sym("mlen"), sym("i64")],
                vec![sym("pfx"), sym("i64")],
                vec![sym("out_obj"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("scratch"), sym("ptr"), vec![sym("alloca"), 160]],
                    vec![sym("mblk"), sym("ptr"), vec![sym("ptr+"), sym("scratch"), 32]],
                    vec![sym("sptr"), sym("ptr"), vec![sym("i64->ptr"), sym("st_p")]],
                    vec![sym("hp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("hdr_obj"), 16]]],
                    vec![
                        sym("hlen"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hdr_obj")], 8]
                    ],
                    vec![sym("mp"), sym("ptr"), vec![sym("i64->ptr"), sym("mp_i64")]],
                    vec![
                        sym("olen"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("out_obj")], 8]
                    ],
                    vec![sym("tot_tail"), sym("i64"), vec![sym("+"), sym("hlen"), sym("mlen")]],
                    vec![
                        sym("tot_bits_be"),
                        sym("i64"),
                        vec![sym("bswap64"), vec![sym("shl"), vec![sym("+"), sym("pfx"), sym("tot_tail")], 3]]
                    ],
                    vec![
                        sym("shani"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sha_ni"]], 0]
                    ],
                    vec![sym("wipe_n"), sym("i64"), 96]
                ],
                vec![sym("store"), sym("i64"), sym("scratch"), 0, vec![sym("load"), sym("i64"), sym("sptr"), 0]],
                vec![sym("store"), sym("i64"), sym("scratch"), 8, vec![sym("load"), sym("i64"), sym("sptr"), 8]],
                vec![sym("store"), sym("i64"), sym("scratch"), 16, vec![sym("load"), sym("i64"), sym("sptr"), 16]],
                vec![sym("store"), sym("i64"), sym("scratch"), 24, vec![sym("load"), sym("i64"), sym("sptr"), 24]],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("tot_tail"), 56],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), sym("mblk"), 0, 0],
                        vec![sym("store"), sym("i64"), sym("mblk"), 8, 0],
                        vec![sym("store"), sym("i64"), sym("mblk"), 16, 0],
                        vec![sym("store"), sym("i64"), sym("mblk"), 24, 0],
                        vec![sym("store"), sym("i64"), sym("mblk"), 32, 0],
                        vec![sym("store"), sym("i64"), sym("mblk"), 40, 0],
                        vec![sym("store"), sym("i64"), sym("mblk"), 48, 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("i"), sym("i64"), 0]],
                            vec![
                                sym("while"),
                                vec![sym("<="), vec![sym("+"), sym("i"), 8], sym("hlen")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("mblk"),
                                    sym("i"),
                                    vec![sym("load"), sym("i64"), sym("hp"), sym("i")]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("hlen")],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    sym("mblk"),
                                    sym("i"),
                                    vec![sym("load"), sym("i8"), sym("hp"), sym("i")]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("j"), sym("i64"), 0],
                                vec![sym("dst"), sym("ptr"), vec![sym("ptr+"), sym("mblk"), sym("hlen")]]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<="), vec![sym("+"), sym("j"), 8], sym("mlen")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("dst"),
                                    sym("j"),
                                    vec![sym("load"), sym("i64"), sym("mp"), sym("j")]
                                ],
                                vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 8]]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("j"), sym("mlen")],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    sym("dst"),
                                    sym("j"),
                                    vec![sym("load"), sym("i8"), sym("mp"), sym("j")]
                                ],
                                vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                            ]
                        ],
                        vec![sym("store"), sym("i8"), sym("mblk"), sym("tot_tail"), vec![sym("trunc"), sym("i8"), 128]],
                        vec![sym("store"), sym("i64"), sym("mblk"), 56, sym("tot_bits_be")],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("shani"), 0],
                            vec![
                                sym("call-void"),
                                "rt_sha256_blocks_shani",
                                sym("scratch"),
                                vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 32],
                                1
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1d_sha256_blocks_scalar",
                                sym("scratch"),
                                vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 32],
                                1
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("fill"), sym("i64"), 0],
                            vec![sym("hpos"), sym("i64"), 0],
                            vec![sym("mpos"), sym("i64"), 0]
                        ],
                        vec![sym("set!"), sym("wipe_n"), 160],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("hlen"), 64],
                            vec![
                                sym("let"),
                                vec![vec![sym("nb"), sym("i64"), vec![sym("shr"), sym("hlen"), 6]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("shani"), 0],
                                    vec![
                                        sym("call-void"),
                                        "rt_sha256_blocks_shani",
                                        sym("scratch"),
                                        vec![sym("+"), sym("hdr_obj"), 16],
                                        sym("nb")
                                    ],
                                    vec![
                                        sym("call-void"),
                                        "rt_w1d_sha256_blocks_scalar",
                                        sym("scratch"),
                                        vec![sym("+"), sym("hdr_obj"), 16],
                                        sym("nb")
                                    ]
                                ],
                                vec![sym("set!"), sym("hpos"), vec![sym("shl"), sym("nb"), 6]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("hrem"), sym("i64"), vec![sym("-"), sym("hlen"), sym("hpos")]],
                                vec![sym("hsrc"), sym("ptr"), vec![sym("ptr+"), sym("hp"), sym("hpos")]],
                                vec![sym("hi"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("hi"), sym("hrem")],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    sym("mblk"),
                                    sym("hi"),
                                    vec![sym("load"), sym("i8"), sym("hsrc"), sym("hi")]
                                ],
                                vec![sym("set!"), sym("hi"), vec![sym("+"), sym("hi"), 1]]
                            ],
                            vec![sym("set!"), sym("fill"), sym("hrem")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("fill"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("need"), sym("i64"), vec![sym("-"), 64, sym("fill")]]],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("mlen"), sym("need")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("k"), sym("i64"), 0],
                                            vec![sym("dst"), sym("ptr"), vec![sym("ptr+"), sym("mblk"), sym("fill")]]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("k"), sym("need")],
                                            vec![
                                                sym("store"),
                                                sym("i8"),
                                                sym("dst"),
                                                sym("k"),
                                                vec![sym("load"), sym("i8"), sym("mp"), sym("k")]
                                            ],
                                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("shani"), 0],
                                            vec![
                                                sym("call-void"),
                                                "rt_sha256_blocks_shani",
                                                sym("scratch"),
                                                vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 32],
                                                1
                                            ],
                                            vec![
                                                sym("call-void"),
                                                "rt_w1d_sha256_blocks_scalar",
                                                sym("scratch"),
                                                vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 32],
                                                1
                                            ]
                                        ],
                                        vec![sym("set!"), sym("fill"), 0],
                                        vec![sym("set!"), sym("mpos"), sym("need")]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("k"), sym("i64"), 0],
                                            vec![sym("dst"), sym("ptr"), vec![sym("ptr+"), sym("mblk"), sym("fill")]]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("k"), sym("mlen")],
                                            vec![
                                                sym("store"),
                                                sym("i8"),
                                                sym("dst"),
                                                sym("k"),
                                                vec![sym("load"), sym("i8"), sym("mp"), sym("k")]
                                            ],
                                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                        ],
                                        vec![sym("set!"), sym("fill"), vec![sym("+"), sym("fill"), sym("mlen")]],
                                        vec![sym("set!"), sym("mpos"), sym("mlen")]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), vec![sym("-"), sym("mlen"), sym("mpos")], 64],
                            vec![
                                sym("let"),
                                vec![vec![sym("nb"), sym("i64"), vec![sym("shr"), vec![sym("-"), sym("mlen"), sym("mpos")], 6]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("shani"), 0],
                                    vec![
                                        sym("call-void"),
                                        "rt_sha256_blocks_shani",
                                        sym("scratch"),
                                        vec![sym("+"), sym("mp_i64"), sym("mpos")],
                                        sym("nb")
                                    ],
                                    vec![
                                        sym("call-void"),
                                        "rt_w1d_sha256_blocks_scalar",
                                        sym("scratch"),
                                        vec![sym("+"), sym("mp_i64"), sym("mpos")],
                                        sym("nb")
                                    ]
                                ],
                                vec![sym("set!"), sym("mpos"), vec![sym("+"), sym("mpos"), vec![sym("shl"), sym("nb"), 6]]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("mrem"), sym("i64"), vec![sym("-"), sym("mlen"), sym("mpos")]],
                                vec![sym("msrc"), sym("ptr"), vec![sym("ptr+"), sym("mp"), sym("mpos")]],
                                vec![sym("mi"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("mi"), sym("mrem")],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    sym("mblk"),
                                    vec![sym("+"), sym("fill"), sym("mi")],
                                    vec![sym("load"), sym("i8"), sym("msrc"), sym("mi")]
                                ],
                                vec![sym("set!"), sym("mi"), vec![sym("+"), sym("mi"), 1]]
                            ],
                            vec![sym("set!"), sym("fill"), vec![sym("+"), sym("fill"), sym("mrem")]]
                        ],
                        vec![sym("store"), sym("i8"), sym("mblk"), sym("fill"), vec![sym("trunc"), sym("i8"), 128]],
                        vec![
                            sym("let"),
                            vec![vec![sym("zi"), sym("i64"), vec![sym("+"), sym("fill"), 1]]],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("fill"), 56],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("zi"), 120],
                                        vec![sym("store"), sym("i8"), sym("mblk"), sym("zi"), vec![sym("trunc"), sym("i8"), 0]],
                                        vec![sym("set!"), sym("zi"), vec![sym("+"), sym("zi"), 1]]
                                    ],
                                    vec![sym("store"), sym("i64"), sym("mblk"), 120, sym("tot_bits_be")],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("shani"), 0],
                                        vec![
                                            sym("call-void"),
                                            "rt_sha256_blocks_shani",
                                            sym("scratch"),
                                            vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 32],
                                            2
                                        ],
                                        vec![
                                            sym("call-void"),
                                            "rt_w1d_sha256_blocks_scalar",
                                            sym("scratch"),
                                            vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 32],
                                            2
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("zi"), 56],
                                        vec![sym("store"), sym("i8"), sym("mblk"), sym("zi"), vec![sym("trunc"), sym("i8"), 0]],
                                        vec![sym("set!"), sym("zi"), vec![sym("+"), sym("zi"), 1]]
                                    ],
                                    vec![sym("store"), sym("i64"), sym("mblk"), 56, sym("tot_bits_be")],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("shani"), 0],
                                        vec![
                                            sym("call-void"),
                                            "rt_sha256_blocks_shani",
                                            sym("scratch"),
                                            vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 32],
                                            1
                                        ],
                                        vec![
                                            sym("call-void"),
                                            "rt_w1d_sha256_blocks_scalar",
                                            sym("scratch"),
                                            vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 32],
                                            1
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
                        vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("out_obj"), 16]]],
                        vec![sym("wi"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<="), vec![sym("+"), sym("wi"), 4], sym("olen")],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("op"),
                            sym("wi"),
                            vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), sym("wi")]]
                        ],
                        vec![sym("set!"), sym("wi"), vec![sym("+"), sym("wi"), 4]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("wi"), sym("olen")],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("mblk"),
                                0,
                                vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), sym("wi")]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("bi"), sym("i64"), 0],
                                    vec![sym("rem"), sym("i64"), vec![sym("-"), sym("olen"), sym("wi")]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("bi"), sym("rem")],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        sym("op"),
                                        vec![sym("+"), sym("wi"), sym("bi")],
                                        vec![sym("load"), sym("i8"), sym("mblk"), sym("bi")]
                                    ],
                                    vec![sym("set!"), sym("bi"), vec![sym("+"), sym("bi"), 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("base"), sym("i64"), vec![sym("ptr->i64"), sym("scratch")]],
                        vec![sym("zi"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("zi"), sym("wipe_n")],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("base"), sym("zi")]],
                            0,
                            0
                        ],
                        vec![sym("set!"), sym("zi"), vec![sym("+"), sym("zi"), 8]]
                    ]
                ],
                vec![sym("fence")],
                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("out_obj"), 2]]]
            ]
        ]
    ]
}

/// Frameless tailcall entrypoint `bytes-sha256-from-midstate(st32, hdr, msg, prefix_bytes, out_len)` plus slow/error helpers.
// local
fn xa_air_rt_w1d_sha256_from_mid_builtin() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_sha256_mid_bad_arg",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_sha256_mid_bad_arg"]],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_w1d_sha256_from_mid_slow",
            vec![
                vec![sym("st32"), sym("val")],
                vec![sym("hdr"), sym("val")],
                vec![sym("msg"), sym("val")],
                vec![sym("pfx_v"), sym("val")],
                vec![sym("olen_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("pfx"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("pfx_v")], 3]],
                    vec![sym("olen"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("olen_v")], 3]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("hl"),
                                sym("i64"),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("hdr")], 2]],
                                    8
                                ]
                            ],
                            vec![
                                sym("ml"),
                                sym("i64"),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("msg")], 2]],
                                    8
                                ]
                            ]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            vec![sym("+"), 1, vec![sym("shr"), vec![sym("+"), vec![sym("+"), sym("hl"), sym("ml")], 8], 6]]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("olen")]],
                        vec![sym("os"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("st32")], 2]],
                        vec![sym("oh"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("hdr")], 2]],
                        vec![sym("om"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("msg")], 2]],
                        vec![sym("ml"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("om")], 8]],
                        vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1d_sha256_from_mid_raw",
                        vec![sym("+"), sym("os"), 16],
                        sym("oh"),
                        vec![sym("+"), sym("om"), 16],
                        sym("ml"),
                        sym("pfx"),
                        sym("oo")
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_sha256_from_midstate",
            vec![
                vec![sym("st32"), sym("val")],
                vec![sym("hdr"), sym("val")],
                vec![sym("msg"), sym("val")],
                vec![sym("pfx_v"), sym("val")],
                vec![sym("olen_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("val->i64"), sym("st32")]],
                    vec![sym("wh"), sym("i64"), vec![sym("val->i64"), sym("hdr")]],
                    vec![sym("wm"), sym("i64"), vec![sym("val->i64"), sym("msg")]],
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("pfx_v")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("olen_v")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wh"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wm"), 7], 2]
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("wo"), 7], 0]
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("os0"), sym("i64"), vec![sym("-"), sym("ws"), 2]],
                        vec![sym("oh0"), sym("i64"), vec![sym("-"), sym("wh"), 2]],
                        vec![sym("om0"), sym("i64"), vec![sym("-"), sym("wm"), 2]],
                        vec![sym("pfx"), sym("i64"), vec![sym("sar"), sym("wp"), 3]],
                        vec![sym("olen"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                        vec![sym("hlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("oh0")], 8]],
                        vec![sym("mlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("om0")], 8]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("os0")], 8], 32],
                            vec![sym("<"), sym("pfx"), 0],
                            vec![sym("!="), vec![sym("and"), sym("pfx"), 63], 0],
                            vec![sym(">"), sym("pfx"), 72057594037927936],
                            vec![sym("<"), sym("olen"), 1],
                            vec![sym(">"), sym("olen"), 32],
                            vec![sym(">"), vec![sym("+"), sym("hlen"), sym("mlen")], 536870912]
                        ],
                        vec![sym("tailcall"), "rt_w1d_sha256_mid_bad_arg"]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("totb"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("olen"), 24], -8]],
                            vec![sym("hp0"), sym("i64"), vec![sym("hp-get")]],
                            vec![sym("lim"), sym("i64"), vec![sym("hl-get")]],
                            vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("hp0"), sym("totb")]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("u<"), sym("nxt"), sym("hp0")],
                                vec![sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            vec![
                                sym("tailcall"),
                                "rt_w1d_sha256_from_mid_slow",
                                sym("st32"),
                                sym("hdr"),
                                sym("msg"),
                                sym("pfx_v"),
                                sym("olen_v")
                            ]
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("hp0")]]],
                            vec![sym("store"), sym("i64"), sym("op"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16]],
                            vec![sym("store"), sym("i64"), sym("op"), 8, sym("olen")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("nxt")], -8, 0],
                            vec![
                                sym("tailcall"),
                                "rt_w1d_sha256_from_mid_raw",
                                vec![sym("+"), sym("os0"), 16],
                                sym("oh0"),
                                vec![sym("+"), sym("om0"), 16],
                                sym("mlen"),
                                sym("pfx"),
                                sym("hp0")
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Frameless tailcall entrypoint `bytes-sha256-slice(hdr, data, off, slen) -> str(32)` computing zero-copy
/// SHA-256(hdr || data[off..off+slen)) via the shared SHA-NI / scalar streaming core.
// local
fn xa_air_rt_w1d_sha256_slice_builtin() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_sha256_slice_bad_arg",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_sha256_slice_bad_arg"]],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("routine"),
            "rt_w1d_sha256_slice_slow",
            vec![
                vec![sym("hdr"), sym("val")],
                vec![sym("data"), sym("val")],
                vec![sym("off_v"), sym("val")],
                vec![sym("slen_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("off"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("off_v")], 3]],
                    vec![sym("slen"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("slen_v")], 3]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("hl"),
                                sym("i64"),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("hdr")], 2]],
                                    8
                                ]
                            ]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            vec![sym("+"), 1, vec![sym("shr"), vec![sym("+"), vec![sym("+"), sym("hl"), sym("slen")], 8], 6]]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", 32]],
                        vec![sym("oh"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("hdr")], 2]],
                        vec![sym("od"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("data")], 2]],
                        vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1d_sha256_from_mid_raw",
                        vec![sym("val->i64"), vec![sym("data"), "rt_d_sha_h0"]],
                        sym("oh"),
                        vec![sym("+"), vec![sym("+"), sym("od"), 16], sym("off")],
                        sym("slen"),
                        0,
                        sym("oo")
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_sha256_slice",
            vec![
                vec![sym("hdr"), sym("val")],
                vec![sym("data"), sym("val")],
                vec![sym("off_v"), sym("val")],
                vec![sym("slen_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("wh"), sym("i64"), vec![sym("val->i64"), sym("hdr")]],
                    vec![sym("wd"), sym("i64"), vec![sym("val->i64"), sym("data")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("off_v")]],
                    vec![sym("wl"), sym("i64"), vec![sym("val->i64"), sym("slen_v")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wh"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wd"), 7], 2]
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wo"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("wl"), 7], 0]
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("oh0"), sym("i64"), vec![sym("-"), sym("wh"), 2]],
                        vec![sym("od0"), sym("i64"), vec![sym("-"), sym("wd"), 2]],
                        vec![sym("off"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                        vec![sym("slen"), sym("i64"), vec![sym("sar"), sym("wl"), 3]],
                        vec![sym("hlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("oh0")], 8]],
                        vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("od0")], 8]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("off"), 0],
                            vec![sym("<"), sym("slen"), 0],
                            vec![sym(">"), sym("off"), sym("dlen")],
                            vec![sym(">"), sym("slen"), vec![sym("-"), sym("dlen"), sym("off")]],
                            vec![sym(">"), vec![sym("+"), sym("hlen"), sym("slen")], 536870912]
                        ],
                        vec![sym("tailcall"), "rt_w1d_sha256_slice_bad_arg"]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("hp0"), sym("i64"), vec![sym("hp-get")]],
                            vec![sym("lim"), sym("i64"), vec![sym("hl-get")]],
                            vec![sym("nxt"), sym("i64"), vec![sym("+"), sym("hp0"), 56]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("u<"), sym("nxt"), sym("hp0")],
                                vec![sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            vec![
                                sym("tailcall"),
                                "rt_w1d_sha256_slice_slow",
                                sym("hdr"),
                                sym("data"),
                                sym("off_v"),
                                sym("slen_v")
                            ]
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("hp0")]]],
                            vec![sym("store"), sym("i64"), sym("op"), 0, 14352],
                            vec![sym("store"), sym("i64"), sym("op"), 8, 32],
                            vec![sym("store"), sym("i64"), sym("op"), 48, 0],
                            vec![
                                sym("tailcall"),
                                "rt_w1d_sha256_from_mid_raw",
                                vec![sym("val->i64"), vec![sym("data"), "rt_d_sha_h0"]],
                                sym("oh0"),
                                vec![sym("+"), vec![sym("+"), sym("od0"), 16], sym("off")],
                                sym("slen"),
                                0,
                                sym("hp0")
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Complete keyed HMAC-SHA256 & SHA-256 midstate routine list merged into `xa-air-rt-w1d-routines`.
pub fn xa_air_rt_w1d_hmac_routines() -> Val {
    xa_air_rt_w1d_concat(
        vec![
            xa_air_rt_w1d_hmac_init_raw_routine(),
            xa_air_rt_w1d_hmac_init_builtin(),
            xa_air_rt_w1d_hmac_mac_raw_routine(),
            xa_air_rt_w1d_hmac_mac_builtin(),
            xa_air_rt_w1d_sha256_midstate_routines(),
            xa_air_rt_w1d_sha256_from_mid_raw_routine(),
            xa_air_rt_w1d_sha256_from_mid_builtin(),
            xa_air_rt_w1d_sha256_slice_builtin()
        ]
    )
}

