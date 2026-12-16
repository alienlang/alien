// [Alien pure view (rust) | 25 fns, 0 structs | 0 effectful]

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
            "rt_d_hmac_sha384_bad_st",
            "string",
            "bytes-hmac-sha384-mac: state must be 128 bytes\n"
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
        ],
        vec![sym("data"), "rt_d_cc_bad_key", "string", "bytes-chacha20: key must be 32 bytes\n"],
        vec![sym("data"), "rt_d_cc_bad_nonce", "string", "bytes-chacha20: nonce must be 12 bytes\n"],
        vec![sym("data"), "rt_d_cc_bad_ctr", "string", "bytes-chacha20: counter out of u32 range\n"],
        vec![sym("data"), "rt_d_cc_ctr_ovf", "string", "bytes-chacha20: counter overflow\n"],
        vec![
            sym("data"),
            "rt_d_hkdf_bad_arg",
            "string",
            "bytes-hkdf-sha256: invalid label, context, or output length\n"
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
            vec![vec![sym("$x7"), sym("kp"), sym("klen"), sym("out_obj")]],
            sym("val"),
            vec![
                sym("call-void"),
                "rt_w1d_hmac_sha256_midstate_raw",
                sym("kp"),
                sym("klen"),
                vec![sym("i64->ptr"), vec![sym("+"), sym("out_obj"), 16]]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("call"), "rt_w1d_sha256_hw_flag"], 0],
                vec![sym("call-void"), "rt_w1d_aes_scrub_stack"]
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("out_obj"), 2]]]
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
            sym("val"),
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("$x8"),
                    vec![
                        sym("klen0"),
                        vec![sym("$x6"), vec![sym("-"), vec![sym("val->i64"), sym("key")], 2], 8],
                        sym("kcost"),
                        vec![sym("select"), vec![sym(">"), sym("klen0"), 64], sym("klen0"), 0]
                    ],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 2, vec![sym("shr"), sym("kcost"), 6]]]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", 64]],
                    vec![
                        sym("$x2"),
                        sym("ok"),
                        vec![sym("-"), vec![sym("val->i64"), sym("key")], 2],
                        sym("klen"),
                        vec![sym("$x6"), sym("ok"), 8],
                        sym("oo"),
                        vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]
                    ]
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
            sym("val"),
            vec![
                sym("$x9"),
                vec![sym("wk"), vec![sym("val->i64"), sym("key")]],
                vec![sym("$x16"), vec![sym("!="), vec![sym("and"), sym("wk"), 7], 2], "rt_w1d_err_not_str_val"],
                vec![
                    sym("$x8"),
                    vec![
                        sym("hp0"),
                        vec![sym("hp-get")],
                        sym("lim"),
                        vec![sym("hl-get")],
                        sym("nxt"),
                        vec![sym("+"), sym("hp0"), 88]
                    ],
                    vec![
                        sym("$x16"),
                        vec![
                            sym("or"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                            vec![sym("u<"), sym("nxt"), sym("hp0")],
                            vec![sym("u>"), sym("nxt"), sym("lim")]
                        ],
                        "rt_w1d_hmac_sha256_init_slow",
                        sym("key")
                    ],
                    vec![sym("hp-set"), sym("nxt")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("hp0")]],
                            vec![
                                sym("$x2"),
                                sym("ok"),
                                vec![sym("-"), sym("wk"), 2],
                                sym("klen"),
                                vec![sym("$x6"), sym("ok"), 8]
                            ]
                        ],
                        vec![sym("$x3"), sym("op"), 0, 22544, 8, 64, 80, 0],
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
    vec![vec![sym("routine"), "rt_w1d_hmac_sha256_mac_raw", vec![vec![sym("$x7"), sym("stp"), sym("mp"), sym("mlen"), sym("out_obj")]], sym("val"), vec![
        sym("let*"),
        vec![
            vec![sym("scratch"), sym("ptr"), vec![sym("alloca"), 160]],
            vec![sym("mblk"), sym("ptr"), vec![sym("ptr+"), sym("scratch"), 32]],
            vec![sym("sptr"), sym("ptr"), vec![sym("i64->ptr"), sym("stp")]],
            vec![sym("$x2"), sym("shani"), vec![sym("call"), "rt_w1d_sha256_hw_flag"], sym("pos"), 0]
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
                sym("$x9"),
                vec![sym("nblks"), vec![sym("shr"), sym("mlen"), 6]],
                vec![
                    sym("$x12"),
                    sym("shani"),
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
                    vec![
                        sym("$x3"),
                        sym("mblk"),
                        0,
                        vec![sym("load"), sym("i64"), sym("mptr"), 0],
                        8,
                        vec![sym("load"), sym("i64"), sym("mptr"), 8],
                        16,
                        vec![sym("load"), sym("i64"), sym("mptr"), 16],
                        24,
                        vec![sym("load"), sym("i64"), sym("mptr"), 24],
                        32,
                        vec![sym("load"), sym("i64"), sym("mptr"), 32],
                        40,
                        vec![sym("load"), sym("i64"), sym("mptr"), 40],
                        48,
                        vec![sym("load"), sym("i64"), sym("mptr"), 48],
                        56,
                        0
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("i"), 56],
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
                            vec![sym("$x23"), sym("i"), 1]
                        ]
                    ],
                    vec![sym("$x4"), sym("mblk"), sym("rem"), 128],
                    vec![
                        sym("$x3"),
                        sym("mblk"),
                        64,
                        0,
                        72,
                        0,
                        80,
                        0,
                        88,
                        0,
                        96,
                        0,
                        104,
                        0,
                        112,
                        0,
                        120,
                        vec![sym("bswap64"), vec![sym("shl"), vec![sym("+"), 64, sym("mlen")], 3]]
                    ],
                    vec![
                        sym("$x12"),
                        sym("shani"),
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
                    sym("$x9"),
                    vec![sym("i"), 0],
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
                        vec![sym("$x23"), sym("i"), 8]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("z"), sym("i")],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("z"), 56],
                            vec![sym("store"), sym("i64"), sym("mblk"), sym("z"), 0],
                            vec![sym("$x23"), sym("z"), 8]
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
                        vec![sym("$x23"), sym("i"), 1]
                    ],
                    vec![sym("$x4"), sym("mblk"), sym("rem"), 128],
                    vec![
                        sym("store"),
                        sym("i64"),
                        sym("mblk"),
                        56,
                        vec![sym("bswap64"), vec![sym("shl"), vec![sym("+"), 64, sym("mlen")], 3]]
                    ],
                    vec![
                        sym("$x12"),
                        sym("shani"),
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
            sym("$x12"),
            sym("shani"),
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
            sym("$x9"),
            vec![sym("base"), vec![sym("ptr->i64"), sym("scratch")], sym("wi"), 0],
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
                vec![sym("$x23"), sym("wi"), 8]
            ]
        ],
        vec![sym("fence")],
        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("out_obj"), 2]]]
    ]]]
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
            sym("val"),
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    vec![
                        sym("+"),
                        2,
                        vec![sym("shr"), vec![sym("$x6"), vec![sym("-"), vec![sym("val->i64"), sym("msg")], 2], 8], 6]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", 32]],
                    vec![
                        sym("$x2"),
                        sym("os"),
                        vec![sym("-"), vec![sym("val->i64"), sym("state64")], 2],
                        sym("om"),
                        vec![sym("-"), vec![sym("val->i64"), sym("msg")], 2],
                        sym("mlen"),
                        vec![sym("$x6"), sym("om"), 8],
                        sym("oo"),
                        vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]
                    ]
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
            sym("val"),
            vec![
                sym("$x9"),
                vec![sym("ws"), vec![sym("val->i64"), sym("state64")], sym("wm"), vec![sym("val->i64"), sym("msg")]],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wm"), 7], 2]
                    ],
                    "rt_w1d_err_not_str_val"
                ],
                vec![
                    sym("$x9"),
                    vec![sym("os0"), vec![sym("-"), sym("ws"), 2], sym("om0"), vec![sym("-"), sym("wm"), 2]],
                    vec![sym("$x16"), vec![sym("!="), vec![sym("$x6"), sym("os0"), 8], 64], "rt_w1d_hmac_sha256_bad_st"],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("hp0"),
                            vec![sym("hp-get")],
                            sym("lim"),
                            vec![sym("hl-get")],
                            sym("nxt"),
                            vec![sym("+"), sym("hp0"), 56]
                        ],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("or"),
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("u<"), sym("nxt"), sym("hp0")],
                                vec![sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            "rt_w1d_hmac_sha256_mac_slow",
                            sym("state64"),
                            sym("msg")
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("hp0")]],
                                vec![sym("mlen0"), sym("i64"), vec![sym("$x6"), sym("om0"), 8]]
                            ],
                            vec![sym("$x3"), sym("op"), 0, 14352, 8, 32, 48, 0],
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
            vec![vec![sym("$x7"), sym("bp"), sym("nblks"), sym("out_obj")]],
            sym("val"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("h0p"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_sha_h0"]]]
                    ],
                    vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("out_obj"), 16]]],
                    vec![sym("shani"), sym("i64"), vec![sym("call"), "rt_w1d_sha256_hw_flag"]]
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
                    sym("$x12"),
                    sym("shani"),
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
            sym("val"),
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    vec![sym("shr"), vec![sym("$x6"), vec![sym("-"), vec![sym("val->i64"), sym("blk")], 2], 8], 6]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", 32]],
                    vec![
                        sym("$x2"),
                        sym("ob"),
                        vec![sym("-"), vec![sym("val->i64"), sym("blk")], 2],
                        sym("nblks"),
                        vec![sym("shr"), vec![sym("$x6"), sym("ob"), 8], 6],
                        sym("oo"),
                        vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]
                    ]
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
            sym("val"),
            vec![
                sym("$x9"),
                vec![sym("wb"), vec![sym("val->i64"), sym("blk")]],
                vec![sym("$x16"), vec![sym("!="), vec![sym("and"), sym("wb"), 7], 2], "rt_w1d_err_not_str_val"],
                vec![
                    sym("$x8"),
                    vec![sym("ob"), vec![sym("-"), sym("wb"), 2], sym("blen"), vec![sym("$x6"), sym("ob"), 8]],
                    vec![
                        sym("$x16"),
                        vec![
                            sym("or"),
                            vec![sym("<="), sym("blen"), 0],
                            vec![sym("!="), vec![sym("and"), sym("blen"), 63], 0]
                        ],
                        "rt_w1d_sha256_mid_bad_blk"
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("hp0"),
                            vec![sym("hp-get")],
                            sym("lim"),
                            vec![sym("hl-get")],
                            sym("nxt"),
                            vec![sym("+"), sym("hp0"), 56]
                        ],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("or"),
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("u<"), sym("nxt"), sym("hp0")],
                                vec![sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            "rt_w1d_sha256_midstate_slow",
                            sym("blk")
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("hp0")]]],
                            vec![sym("$x3"), sym("op"), 0, 14352, 8, 32, 48, 0],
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
    vec![vec![sym("routine"), "rt_w1d_sha256_from_mid_raw", vec![
        vec![
            sym("$x7"),
            sym("st_p"),
            sym("hdr_obj"),
            sym("mp_i64"),
            sym("mlen"),
            sym("pfx"),
            sym("out_obj")
        ]
    ], sym("val"), vec![sym("let*"), vec![
        vec![sym("scratch"), sym("ptr"), vec![sym("alloca"), 160]],
        vec![sym("mblk"), sym("ptr"), vec![sym("ptr+"), sym("scratch"), 32]],
        vec![sym("sptr"), sym("ptr"), vec![sym("i64->ptr"), sym("st_p")]],
        vec![sym("hp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("hdr_obj"), 16]]],
        vec![sym("hlen"), sym("i64"), vec![sym("$x6"), sym("hdr_obj"), 8]],
        vec![sym("mp"), sym("ptr"), vec![sym("i64->ptr"), sym("mp_i64")]],
        vec![
            sym("$x2"),
            sym("olen"),
            vec![sym("$x6"), sym("out_obj"), 8],
            sym("tot_tail"),
            vec![sym("+"), sym("hlen"), sym("mlen")],
            sym("tot_bits_be"),
            vec![sym("bswap64"), vec![sym("shl"), vec![sym("+"), sym("pfx"), sym("tot_tail")], 3]],
            sym("shani"),
            vec![sym("call"), "rt_w1d_sha256_hw_flag"],
            sym("wipe_n"),
            96
        ]
    ], vec![
        sym("$x3"),
        sym("scratch"),
        0,
        vec![sym("load"), sym("i64"), sym("sptr"), 0],
        8,
        vec![sym("load"), sym("i64"), sym("sptr"), 8],
        16,
        vec![sym("load"), sym("i64"), sym("sptr"), 16],
        24,
        vec![sym("load"), sym("i64"), sym("sptr"), 24]
    ], vec![sym("if"), vec![sym("<"), sym("tot_tail"), 56], vec![
        sym("progn"),
        vec![sym("$x3"), sym("mblk"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0],
        vec![
            sym("$x9"),
            vec![sym("i"), 0],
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
                vec![sym("$x23"), sym("i"), 8]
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
                vec![sym("$x23"), sym("i"), 1]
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
                vec![sym("$x23"), sym("j"), 8]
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
                vec![sym("$x23"), sym("j"), 1]
            ]
        ],
        vec![sym("$x4"), sym("mblk"), sym("tot_tail"), 128],
        vec![sym("store"), sym("i64"), sym("mblk"), 56, sym("tot_bits_be")],
        vec![
            sym("$x12"),
            sym("shani"),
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
    ], vec![
        sym("$x9"),
        vec![sym("fill"), 0, sym("hpos"), 0, sym("mpos"), 0],
        vec![sym("set!"), sym("wipe_n"), 160],
        vec![
            sym("if"),
            vec![sym(">="), sym("hlen"), 64],
            vec![
                sym("$x9"),
                vec![sym("nb"), vec![sym("shr"), sym("hlen"), 6]],
                vec![
                    sym("$x12"),
                    sym("shani"),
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
                vec![sym("$x23"), sym("hi"), 1]
            ],
            vec![sym("set!"), sym("fill"), sym("hrem")]
        ],
        vec![
            sym("if"),
            vec![sym(">"), sym("fill"), 0],
            vec![
                sym("$x9"),
                vec![sym("need"), vec![sym("-"), 64, sym("fill")]],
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
                            vec![sym("$x23"), sym("k"), 1]
                        ],
                        vec![
                            sym("$x12"),
                            sym("shani"),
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
                        vec![sym("$x10"), sym("fill"), 0, sym("mpos"), sym("need")]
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
                            vec![sym("$x23"), sym("k"), 1]
                        ],
                        vec![sym("$x23"), sym("fill"), sym("mlen")],
                        vec![sym("set!"), sym("mpos"), sym("mlen")]
                    ]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym(">="), vec![sym("-"), sym("mlen"), sym("mpos")], 64],
            vec![
                sym("$x9"),
                vec![sym("nb"), vec![sym("shr"), vec![sym("-"), sym("mlen"), sym("mpos")], 6]],
                vec![
                    sym("$x12"),
                    sym("shani"),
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
                vec![sym("$x23"), sym("mpos"), vec![sym("shl"), sym("nb"), 6]]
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
                vec![sym("$x23"), sym("mi"), 1]
            ],
            vec![sym("$x23"), sym("fill"), sym("mrem")]
        ],
        vec![sym("$x4"), sym("mblk"), sym("fill"), 128],
        vec![
            sym("$x9"),
            vec![sym("zi"), vec![sym("+"), sym("fill"), 1]],
            vec![
                sym("if"),
                vec![sym(">="), sym("fill"), 56],
                vec![
                    sym("progn"),
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("zi"), 120],
                        vec![sym("$x4"), sym("mblk"), sym("zi"), 0],
                        vec![sym("$x23"), sym("zi"), 1]
                    ],
                    vec![sym("store"), sym("i64"), sym("mblk"), 120, sym("tot_bits_be")],
                    vec![
                        sym("$x12"),
                        sym("shani"),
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
                        vec![sym("$x4"), sym("mblk"), sym("zi"), 0],
                        vec![sym("$x23"), sym("zi"), 1]
                    ],
                    vec![sym("store"), sym("i64"), sym("mblk"), 56, sym("tot_bits_be")],
                    vec![
                        sym("$x12"),
                        sym("shani"),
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
    ]], vec![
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
            vec![sym("$x23"), sym("wi"), 4]
        ],
        vec![
            sym("$x11"),
            vec![sym("<"), sym("wi"), sym("olen")],
            vec![
                sym("store"),
                sym("i32"),
                sym("mblk"),
                0,
                vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), sym("wi")]]
            ],
            vec![
                sym("$x9"),
                vec![sym("bi"), 0, sym("rem"), vec![sym("-"), sym("olen"), sym("wi")]],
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
                    vec![sym("$x23"), sym("bi"), 1]
                ]
            ]
        ]
    ], vec![
        sym("$x9"),
        vec![sym("base"), vec![sym("ptr->i64"), sym("scratch")], sym("zi"), 0],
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
            vec![sym("$x23"), sym("zi"), 8]
        ]
    ], vec![sym("fence")], vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("out_obj"), 2]]]]]]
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
            sym("val"),
            vec![
                sym("$x9"),
                vec![
                    sym("pfx"),
                    vec![sym("sar"), vec![sym("val->i64"), sym("pfx_v")], 3],
                    sym("olen"),
                    vec![sym("sar"), vec![sym("val->i64"), sym("olen_v")], 3]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("hl"),
                            vec![sym("$x6"), vec![sym("-"), vec![sym("val->i64"), sym("hdr")], 2], 8],
                            sym("ml"),
                            vec![sym("$x6"), vec![sym("-"), vec![sym("val->i64"), sym("msg")], 2], 8]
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
                        vec![
                            sym("$x2"),
                            sym("os"),
                            vec![sym("-"), vec![sym("val->i64"), sym("st32")], 2],
                            sym("oh"),
                            vec![sym("-"), vec![sym("val->i64"), sym("hdr")], 2],
                            sym("om"),
                            vec![sym("-"), vec![sym("val->i64"), sym("msg")], 2],
                            sym("ml"),
                            vec![sym("$x6"), sym("om"), 8],
                            sym("oo"),
                            vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]
                        ]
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
            sym("val"),
            vec![
                sym("$x9"),
                vec![
                    sym("ws"),
                    vec![sym("val->i64"), sym("st32")],
                    sym("wh"),
                    vec![sym("val->i64"), sym("hdr")],
                    sym("wm"),
                    vec![sym("val->i64"), sym("msg")],
                    sym("wp"),
                    vec![sym("val->i64"), sym("pfx_v")],
                    sym("wo"),
                    vec![sym("val->i64"), sym("olen_v")]
                ],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wh"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wm"), 7], 2]
                    ],
                    "rt_w1d_err_not_str_val"
                ],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("wo"), 7], 0]
                    ],
                    "rt_w1d_err_not_num_val"
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("os0"),
                        vec![sym("-"), sym("ws"), 2],
                        sym("oh0"),
                        vec![sym("-"), sym("wh"), 2],
                        sym("om0"),
                        vec![sym("-"), sym("wm"), 2],
                        sym("pfx"),
                        vec![sym("sar"), sym("wp"), 3],
                        sym("olen"),
                        vec![sym("sar"), sym("wo"), 3],
                        sym("hlen"),
                        vec![sym("$x6"), sym("oh0"), 8],
                        sym("mlen"),
                        vec![sym("$x6"), sym("om0"), 8]
                    ],
                    vec![
                        sym("$x16"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("$x6"), sym("os0"), 8], 32],
                            vec![sym("<"), sym("pfx"), 0],
                            vec![sym("!="), vec![sym("and"), sym("pfx"), 63], 0],
                            vec![sym(">"), sym("pfx"), 72057594037927936],
                            vec![sym("<"), sym("olen"), 1],
                            vec![sym(">"), sym("olen"), 32],
                            vec![sym(">"), vec![sym("+"), sym("hlen"), sym("mlen")], 536870912]
                        ],
                        "rt_w1d_sha256_mid_bad_arg"
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("totb"),
                            vec![sym("and"), vec![sym("+"), sym("olen"), 24], -8],
                            sym("hp0"),
                            vec![sym("hp-get")],
                            sym("lim"),
                            vec![sym("hl-get")],
                            sym("nxt"),
                            vec![sym("+"), sym("hp0"), sym("totb")]
                        ],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("or"),
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("u<"), sym("nxt"), sym("hp0")],
                                vec![sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            "rt_w1d_sha256_from_mid_slow",
                            sym("st32"),
                            sym("hdr"),
                            sym("msg"),
                            sym("pfx_v"),
                            sym("olen_v")
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("hp0")]]],
                            vec![
                                sym("$x3"),
                                sym("op"),
                                0,
                                vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 16],
                                8,
                                sym("olen")
                            ],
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
            sym("val"),
            vec![
                sym("$x9"),
                vec![
                    sym("off"),
                    vec![sym("sar"), vec![sym("val->i64"), sym("off_v")], 3],
                    sym("slen"),
                    vec![sym("sar"), vec![sym("val->i64"), sym("slen_v")], 3]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![
                        sym("$x9"),
                        vec![sym("hl"), vec![sym("$x6"), vec![sym("-"), vec![sym("val->i64"), sym("hdr")], 2], 8]],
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
                        vec![
                            sym("$x2"),
                            sym("oh"),
                            vec![sym("-"), vec![sym("val->i64"), sym("hdr")], 2],
                            sym("od"),
                            vec![sym("-"), vec![sym("val->i64"), sym("data")], 2],
                            sym("oo"),
                            vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]
                        ]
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
            sym("val"),
            vec![
                sym("$x9"),
                vec![
                    sym("wh"),
                    vec![sym("val->i64"), sym("hdr")],
                    sym("wd"),
                    vec![sym("val->i64"), sym("data")],
                    sym("wo"),
                    vec![sym("val->i64"), sym("off_v")],
                    sym("wl"),
                    vec![sym("val->i64"), sym("slen_v")]
                ],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wh"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wd"), 7], 2]
                    ],
                    "rt_w1d_err_not_str_val"
                ],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wo"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("wl"), 7], 0]
                    ],
                    "rt_w1d_err_not_num_val"
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("oh0"),
                        vec![sym("-"), sym("wh"), 2],
                        sym("od0"),
                        vec![sym("-"), sym("wd"), 2],
                        sym("off"),
                        vec![sym("sar"), sym("wo"), 3],
                        sym("slen"),
                        vec![sym("sar"), sym("wl"), 3],
                        sym("hlen"),
                        vec![sym("$x6"), sym("oh0"), 8],
                        sym("dlen"),
                        vec![sym("$x6"), sym("od0"), 8]
                    ],
                    vec![
                        sym("$x16"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("off"), 0],
                            vec![sym("<"), sym("slen"), 0],
                            vec![sym(">"), sym("off"), sym("dlen")],
                            vec![sym(">"), sym("slen"), vec![sym("-"), sym("dlen"), sym("off")]],
                            vec![sym(">"), vec![sym("+"), sym("hlen"), sym("slen")], 536870912]
                        ],
                        "rt_w1d_sha256_slice_bad_arg"
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("hp0"),
                            vec![sym("hp-get")],
                            sym("lim"),
                            vec![sym("hl-get")],
                            sym("nxt"),
                            vec![sym("+"), sym("hp0"), 56]
                        ],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("or"),
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("u<"), sym("nxt"), sym("hp0")],
                                vec![sym("u>"), sym("nxt"), sym("lim")]
                            ],
                            "rt_w1d_sha256_slice_slow",
                            sym("hdr"),
                            sym("data"),
                            sym("off_v"),
                            sym("slen_v")
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("hp0")]]],
                            vec![sym("$x3"), sym("op"), 0, 14352, 8, 32, 48, 0],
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

/// Sharded MADV_DONTDUMP cache acquisition and rollback helpers for QUIC v1 packet protection SecretSlots.
/// Bundle layout in SecretSlot `h`: `aead_key(16/32) || iv(12) || hp_key(16/32)` (44 B suite 1, 76 B suites 2..3).
// local
fn xa_air_rt_w1d_sslot_quic_cache() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w1d_sslot_gcm_abort",
        vec![vec![sym("ep"), sym("i64")]],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![sym("$x13"), sym("ep"), vec![sym("ret")]],
        vec![
            sym("let"),
            vec![vec![sym("e"), sym("ptr"), vec![sym("i64->ptr"), sym("ep")]]],
            vec![sym("call-void"), "rt_w1d_sslot_ent_lock", sym("e")],
            vec![sym("store-rel"), sym("i64"), sym("e"), 0, 0],
            vec![sym("store-rel"), sym("i64"), sym("e"), 16, 0],
            vec![
                sym("$x9"),
                vec![sym("u"), vec![sym("-"), vec![sym("load"), sym("i64"), sym("e"), 32], 1]],
                vec![sym("store"), sym("i64"), sym("e"), 32, sym("u")],
                vec![sym("$x13"), sym("u"), vec![sym("call-void"), "rt_w1d_sslot_ent_zero", sym("e")]]
            ],
            vec![sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")]
        ]
    ], vec![sym("routine"), "rt_w1d_sslot_quic_acquire", vec![
        vec![sym("$x7"), sym("h"), sym("suite"), sym("fl")],
        vec![sym("rawbuf"), sym("ptr")],
        vec![sym("info"), sym("ptr")]
    ], sym("i64"), vec![sym("$x3"), sym("info"), 0, 0, 8, 0, 16, 0], vec![sym("$x14"), vec![sym("<="), sym("h"), 0], -1], vec![sym("let*"), vec![
        vec![
            sym("$x2"),
            sym("kl"),
            vec![sym("if"), vec![sym("=="), sym("suite"), 1], 16, 32],
            sym("want"),
            vec![sym("+"), vec![sym("+"), sym("kl"), 12], sym("kl")],
            sym("calg"),
            vec![sym("+"), 30, sym("suite")],
            sym("idx"),
            vec![sym("and"), sym("h"), 4095],
            sym("gen"),
            vec![sym("shr"), sym("h"), 12]
        ],
        vec![sym("hdr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("call"), "rt_w1d_sslot_hdr"]]],
        vec![
            sym("$x2"),
            sym("tbl"),
            vec![sym("load-acq"), sym("i64"), sym("hdr"), 8],
            sym("hasc"),
            0,
            sym("x64p"),
            0
        ]
    ], vec![
        sym("impl"),
        vec![sym("x86-64"), vec![sym("progn"), vec![sym("$x10"), sym("hasc"), 1, sym("x64p"), 1]]],
        vec![sym("aarch64"), vec![sym("set!"), sym("hasc"), 1]],
        vec![sym("portable"), vec![sym("set!"), sym("hasc"), 0]]
    ], vec![
        sym("$x14"),
        vec![sym("or"), vec![sym("<="), sym("gen"), 0], vec![sym("=="), sym("tbl"), 0]],
        -1
    ], vec![sym("let"), vec![
        vec![
            sym("sp"),
            sym("ptr"),
            vec![sym("i64->ptr"), vec![sym("+"), sym("tbl"), vec![sym("shl"), sym("idx"), 7]]]
        ]
    ], vec![sym("if"), vec![
        sym("and"),
        vec![sym("or"), vec![sym("=="), sym("suite"), 1], vec![sym("=="), sym("suite"), 2]],
        vec![
            sym("and"),
            vec![sym("!="), sym("hasc"), 0],
            vec![sym("!="), vec![sym("and"), sym("fl"), 2], 0]
        ]
    ], vec![sym("$x8"), vec![
        sym("c0"),
        vec![sym("load-acq"), sym("i64"), sym("hdr"), 32],
        sym("ctbl"),
        vec![sym("$x12"), sym("c0"), sym("c0"), vec![sym("call"), "rt_w1d_sslot_gcm_table"]]
    ], vec![sym("$x12"), sym("ctbl"), vec![
        sym("$x9"),
        vec![sym("sh"), 0, sym("st_p"), 1, sym("k"), 0],
        vec![
            sym("impl"),
            vec![sym("wasm32"), vec![sym("progn")]],
            vec![
                sym("portable"),
                vec![
                    sym("$x9"),
                    vec![sym("b"), vec![sym("tc-load"), sym("base")]],
                    vec![
                        sym("set!"),
                        sym("sh"),
                        vec![sym("and"), vec![sym("+"), vec![sym("shr"), sym("b"), 14], vec![sym("shr"), sym("b"), 18]], 15]
                    ]
                ],
                vec![
                    sym("$x15"),
                    vec![sym("!="), vec![sym("$x6"), vec![sym("sym-addr"), "rt_multicore_active"], 0], 0],
                    sym("st_p"),
                    0
                ]
            ]
        ],
        vec![
            sym("$x9"),
            vec![sym("sbase"), vec![sym("+"), sym("ctbl"), vec![sym("shl"), sym("sh"), 15]]],
            vec![
                sym("while"),
                vec![sym("<"), sym("k"), 4],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("ep"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                sym("sbase"),
                                vec![
                                    sym("shl"),
                                    vec![sym("and"), vec![sym("+"), vec![sym("+"), sym("h"), sym("calg")], sym("k")], 15],
                                    11
                                ]
                            ]
                        ],
                        vec![sym("e"), sym("ptr"), vec![sym("i64->ptr"), sym("ep")]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), vec![sym("load-acq"), sym("i64"), sym("e"), 0], sym("h")],
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), sym("e"), 8], sym("calg")],
                                vec![
                                    sym("and"),
                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("e"), 24], sym("fl")],
                                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), sym("e"), 16], 2]
                                ]
                            ]
                        ],
                        vec![
                            sym("$x12"),
                            sym("st_p"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), sym("sp"), 0], sym("gen")],
                                vec![sym("progn"), vec![sym("$x3"), sym("info"), 0, sym("ep"), 8, 2], vec![sym("ret"), 1]],
                                vec![sym("ret"), -1]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_w1d_sslot_ent_lock", sym("e")],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), vec![sym("load"), sym("i64"), sym("e"), 0], sym("h")],
                                        vec![sym("and"), vec![sym("=="), vec![sym("load"), sym("i64"), sym("e"), 8], sym("calg")], vec![sym("and"), vec![sym("=="), vec![sym("load"), sym("i64"), sym("e"), 24], sym("fl")], vec![sym("=="), vec![sym("load-acq"), sym("i64"), sym("e"), 16], 2]]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("load-acq"), sym("i64"), sym("sp"), 0], sym("gen")],
                                        vec![sym("progn"), vec![sym("store"), sym("i64"), sym("e"), 32, vec![sym("+"), vec![sym("load"), sym("i64"), sym("e"), 32], 1]], vec![sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")], vec![sym("$x3"), sym("info"), 0, sym("ep"), 8, 2], vec![sym("ret"), 1]],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")], vec![sym("ret"), -1]]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")]
                            ]
                        ]
                    ]
                ],
                vec![sym("$x23"), sym("k"), 1]
            ],
            vec![
                sym("$x14"),
                vec![sym("!="), vec![sym("call"), "rt_w1d_sslot_meta_len", sym("h")], sym("want")],
                -1
            ],
            vec![sym("call-void"), "rt_w1d_sslot_mark_shard", sym("sh")],
            vec![sym("set!"), sym("k"), 0],
            vec![
                sym("while"),
                vec![sym("<"), sym("k"), 4],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("ep"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                sym("sbase"),
                                vec![
                                    sym("shl"),
                                    vec![sym("and"), vec![sym("+"), vec![sym("+"), sym("h"), sym("calg")], sym("k")], 15],
                                    11
                                ]
                            ]
                        ],
                        vec![sym("e"), sym("ptr"), vec![sym("i64->ptr"), sym("ep")]]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("=="), vec![sym("load-acq"), sym("i64"), sym("e"), 32], 0],
                        vec![sym("call-void"), "rt_w1d_sslot_ent_lock", sym("e")],
                        vec![
                            sym("$x13"),
                            vec![sym("load"), sym("i64"), sym("e"), 32],
                            vec![
                                sym("$x9"),
                                vec![sym("got"), vec![sym("call"), "rt_w1d_sslot_read", sym("h"), sym("rawbuf")]],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), sym("got"), sym("want")],
                                        vec![sym("=="), vec![sym("load-acq"), sym("i64"), sym("sp"), 0], sym("gen")]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("$x12"), vec![sym("load"), sym("i64"), sym("e"), 16], vec![sym("call-void"), "rt_w1d_sslot_ent_zero", sym("e")]],
                                        vec![sym("$x3"), sym("e"), 8, sym("calg"), 24, sym("fl"), 32, 1],
                                        vec![sym("memcpy"), vec![sym("ptr+"), sym("e"), 40], vec![sym("ptr+"), sym("rawbuf"), sym("kl")], 12],
                                        vec![sym("if"), vec![sym("or"), vec![sym("=="), sym("suite"), 2], vec![sym("=="), sym("x64p"), 0]], vec![sym("memcpy"), vec![sym("ptr+"), sym("e"), 1600], vec![sym("ptr+"), sym("rawbuf"), vec![sym("+"), sym("kl"), 12]], sym("kl")]],
                                        vec![sym("store-rel"), sym("i64"), sym("e"), 16, 1],
                                        vec![sym("store-rel"), sym("i64"), sym("e"), 0, sym("h")],
                                        vec![sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")],
                                        vec![sym("$x3"), sym("info"), 0, sym("ep"), 8, 1, 16, vec![sym("ptr->i64"), sym("rawbuf")]],
                                        vec![sym("ret"), 1]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("rawbuf"), 96],
                                        vec![sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")],
                                        vec![sym("ret"), -1]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w1d_sslot_ent_unlock", sym("e")]
                    ]
                ],
                vec![sym("$x23"), sym("k"), 1]
            ]
        ]
    ]]]], vec![
        sym("$x9"),
        vec![sym("bp"), vec![sym("call"), "rt_w1d_sslot_borrow", sym("h"), sym("want"), sym("rawbuf")]],
        vec![sym("$x14"), vec![sym("=="), sym("bp"), 0], -1],
        vec![sym("store"), sym("i64"), sym("info"), 16, sym("bp")],
        vec![sym("ret"), 1]
    ]]]]]
}

/// RFC 9001 Section 5 header protection (AES-128/256-ECB & ChaCha20), AEAD slow dispatch, and RFC 9000 App A.3 PN.
// local
fn xa_air_rt_w1d_sslot_quic_ops() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_sslot_quic_decode_pn",
            vec![vec![sym("$x7"), sym("largest"), sym("trunc_pn"), sym("pn_len")]],
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("exp_pn"),
                    vec![sym("+"), sym("largest"), 1],
                    sym("pn_win"),
                    vec![sym("shl"), 1, vec![sym("shl"), sym("pn_len"), 3]],
                    sym("pn_hwin"),
                    vec![sym("shr"), sym("pn_win"), 1],
                    sym("pn_mask"),
                    vec![sym("-"), sym("pn_win"), 1],
                    sym("lim"),
                    vec![sym("shl"), 1, 62],
                    sym("cand"),
                    vec![
                        sym("or"),
                        vec![sym("and"), sym("exp_pn"), vec![sym("xor"), sym("pn_mask"), -1]],
                        vec![sym("and"), sym("trunc_pn"), sym("pn_mask")]
                    ]
                ],
                vec![
                    sym("$x14"),
                    vec![
                        sym("and"),
                        vec![sym("<="), sym("cand"), vec![sym("-"), sym("exp_pn"), sym("pn_hwin")]],
                        vec![sym("<"), sym("cand"), vec![sym("-"), sym("lim"), sym("pn_win")]]
                    ],
                    vec![sym("+"), sym("cand"), sym("pn_win")]
                ],
                vec![
                    sym("$x14"),
                    vec![
                        sym("and"),
                        vec![sym(">"), sym("cand"), vec![sym("+"), sym("exp_pn"), sym("pn_hwin")]],
                        vec![sym(">="), sym("cand"), sym("pn_win")]
                    ],
                    vec![sym("-"), sym("cand"), sym("pn_win")]
                ],
                vec![sym("ret"), sym("cand")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_sslot_quic_hp",
            vec![
                vec![
                    sym("$x7"),
                    sym("suite"),
                    sym("fl"),
                    sym("hpp"),
                    sym("cep"),
                    sym("cmode"),
                    sym("samplep"),
                    sym("maskp")
                ]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("suite"), 1], vec![sym("=="), sym("suite"), 2]],
                vec![
                    sym("$x9"),
                    vec![sym("c5"), 0],
                    vec![
                        sym("impl"),
                        vec![sym("x86-64"), vec![sym("set!"), sym("c5"), 1]],
                        vec![sym("aarch64"), vec![sym("set!"), sym("c5"), 1]],
                        vec![sym("portable"), vec![sym("set!"), sym("c5"), 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), vec![sym("and"), sym("fl"), 2], 0],
                            vec![sym("!="), sym("c5"), 0],
                            vec![sym("!="), sym("cep"), 0]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 40]]],
                            vec![
                                sym("$x3"),
                                sym("ctx"),
                                0,
                                sym("hpp"),
                                8,
                                sym("samplep"),
                                16,
                                sym("maskp"),
                                24,
                                vec![sym("+"), sym("cep"), 1536],
                                32,
                                sym("cmode")
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("suite"), 1],
                                vec![sym("call"), "rt_aead_aes128_ecb_hw", vec![sym("ptr->i64"), sym("ctx")]],
                                vec![sym("call"), "rt_aead_aes256_ecb_hw", vec![sym("ptr->i64"), sym("ctx")]]
                            ],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("kp_use"),
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("cep"), 0], vec![sym("=="), sym("cmode"), 2]],
                                vec![sym("+"), sym("cep"), 1600],
                                sym("hpp")
                            ]
                        ],
                        vec![
                            sym("$x12"),
                            vec![sym("and"), sym("fl"), 2],
                            vec![
                                sym("let"),
                                vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 40]]],
                                vec![sym("$x3"), sym("ctx"), 0, sym("kp_use"), 8, sym("samplep"), 16, sym("maskp"), 24, 0, 32, 0],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("suite"), 1],
                                    vec![sym("call"), "rt_aead_aes128_ecb_hw", vec![sym("ptr->i64"), sym("ctx")]],
                                    vec![sym("call"), "rt_aead_aes256_ecb_hw", vec![sym("ptr->i64"), sym("ctx")]]
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_aes_ecb_enc_sw_run",
                                    sym("kp_use"),
                                    vec![sym("if"), vec![sym("=="), sym("suite"), 1], 10, 14],
                                    sym("samplep"),
                                    sym("maskp")
                                ],
                                vec![sym("call-void"), "rt_w1d_aes_scrub_stack"]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("ctr"),
                        sym("i64"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("samplep")], 0]
                        ]
                    ],
                    vec![sym("blk"), sym("ptr"), vec![sym("alloca"), 64]]
                ],
                vec![
                    sym("call-void"),
                    "rt_w1d_chacha20_block_hw",
                    sym("hpp"),
                    vec![sym("+"), sym("samplep"), 4],
                    sym("ctr"),
                    vec![sym("ptr->i64"), sym("blk")],
                    sym("fl")
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("maskp")],
                    0,
                    vec![sym("load"), sym("i64"), sym("blk"), 0]
                ],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("blk"), 64]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_sslot_quic_aead",
            vec![
                vec![
                    sym("$x7"),
                    sym("suite"),
                    sym("fl"),
                    sym("kp"),
                    sym("cep"),
                    sym("cmode"),
                    sym("np"),
                    sym("ap"),
                    sym("alen"),
                    sym("ip"),
                    sym("plen"),
                    sym("op"),
                    sym("tagp"),
                    sym("isdec")
                ]
            ],
            sym("i64"),
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("suite"), 1], vec![sym("=="), sym("suite"), 2]],
                vec![
                    sym("let"),
                    vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 112]]],
                    vec![
                        sym("$x3"),
                        sym("ctx"),
                        0,
                        sym("kp"),
                        8,
                        sym("np"),
                        16,
                        sym("ap"),
                        24,
                        sym("alen"),
                        32,
                        sym("ip"),
                        40,
                        sym("plen"),
                        48,
                        sym("op"),
                        56,
                        sym("tagp"),
                        64,
                        sym("isdec"),
                        72,
                        sym("fl"),
                        80,
                        12,
                        88,
                        sym("cep"),
                        96,
                        sym("cmode"),
                        104,
                        0
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("and"), sym("fl"), 2],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("suite"), 1],
                            vec![sym("ret"), vec![sym("call"), "rt_aead_aes128_gcm_hw", vec![sym("ptr->i64"), sym("ctx")]]],
                            vec![sym("ret"), vec![sym("call"), "rt_aead_aes256_gcm_hw", vec![sym("ptr->i64"), sym("ctx")]]]
                        ],
                        vec![
                            sym("ret"),
                            vec![
                                sym("call"),
                                "rt_w1d_aes_gcm_sw",
                                sym("ctx"),
                                vec![sym("if"), vec![sym("=="), sym("suite"), 1], 10, 14]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("$x12"),
                vec![sym("and"), sym("fl"), 68],
                vec![
                    sym("let"),
                    vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 88]]],
                    vec![
                        sym("call-void"),
                        "rt_w1d_cc_ctx_init",
                        sym("ctx"),
                        sym("kp"),
                        sym("np"),
                        sym("ap"),
                        sym("alen")
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("call"), "rt_w1d_cc_aead_hw", sym("ctx"), sym("ip"), sym("plen"), sym("op"), sym("isdec")]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("otk"), sym("ptr"), vec![sym("alloca"), 64]], vec![sym("ok"), sym("i64"), 0]],
                vec![sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0, sym("otk")],
                vec![
                    sym("$x13"),
                    sym("isdec"),
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("plen"), 0],
                            vec![
                                sym("call-void"),
                                "rt_w1d_chacha20_xor_sw",
                                sym("kp"),
                                sym("np"),
                                1,
                                sym("ip"),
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
                            sym("tagp")
                        ],
                        vec![sym("set!"), sym("ok"), 1]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("tag"), sym("ptr"), vec![sym("alloca"), 16]]],
                        vec![
                            sym("call-void"),
                            "rt_w1d_poly1305_aead",
                            sym("otk"),
                            sym("ap"),
                            sym("alen"),
                            sym("ip"),
                            sym("plen"),
                            vec![sym("ptr->i64"), sym("tag")]
                        ],
                        vec![
                            sym("$x11"),
                            vec![
                                sym("=="),
                                vec![sym("call"), "rt_w1d_aead_tag_eq", vec![sym("ptr->i64"), sym("tag")], sym("tagp")],
                                1
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("plen"), 0],
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_chacha20_xor_sw",
                                    sym("kp"),
                                    sym("np"),
                                    1,
                                    sym("ip"),
                                    sym("plen"),
                                    sym("op")
                                ]
                            ],
                            vec![sym("set!"), sym("ok"), 1]
                        ],
                        vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("tag"), 16]
                    ]
                ],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("otk"), 64],
                vec![sym("ret"), sym("ok")]
            ]
        ]
    ]
}

/// Raw-pointer QUIC v1 packet seal executor (`rt_w1d_sslot_quic_seal_exec`).
// local
fn xa_air_rt_w1d_sslot_quic_seal_exec() -> Val {
    vec![vec![sym("routine"), "rt_w1d_sslot_quic_seal_exec", vec![
        vec![
            sym("$x7"),
            sym("suite"),
            sym("h"),
            sym("pn"),
            sym("pn_off"),
            sym("pn_len"),
            sym("ip"),
            sym("pt_len"),
            sym("op")
        ]
    ], sym("->"), vec![sym("i64")], vec![sym("attrs"), sym("noguard"), sym("noinline")], vec![sym("let*"), vec![
        vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1d_aead_hw_flags"]],
        vec![sym("rawbuf"), sym("ptr"), vec![sym("alloca"), 96]],
        vec![sym("info"), sym("ptr"), vec![sym("alloca"), 24]],
        vec![
            sym("acq"),
            sym("i64"),
            vec![
                sym("call"),
                "rt_w1d_sslot_quic_acquire",
                sym("h"),
                sym("suite"),
                sym("fl"),
                sym("rawbuf"),
                sym("info")
            ]
        ]
    ], vec![sym("$x14"), vec![sym("<"), sym("acq"), 0], -1], vec![
        sym("let*"),
        vec![
            vec![
                sym("$x2"),
                sym("cep"),
                vec![sym("load"), sym("i64"), sym("info"), 0],
                sym("cmode"),
                vec![sym("load"), sym("i64"), sym("info"), 8],
                sym("basep"),
                vec![sym("load"), sym("i64"), sym("info"), 16],
                sym("kl"),
                vec![sym("if"), vec![sym("=="), sym("suite"), 1], 16, 32],
                sym("kp"),
                vec![sym("if"), vec![sym("=="), sym("cmode"), 2], 0, sym("basep")],
                sym("ivp"),
                vec![
                    sym("if"),
                    vec![sym("=="), sym("cmode"), 2],
                    vec![sym("+"), sym("cep"), 40],
                    vec![sym("+"), sym("basep"), sym("kl")]
                ],
                sym("hpp"),
                vec![
                    sym("if"),
                    vec![sym("=="), sym("cmode"), 2],
                    vec![sym("+"), sym("cep"), 1600],
                    vec![sym("+"), sym("basep"), vec![sym("+"), sym("kl"), 12]]
                ],
                sym("hdr_len"),
                vec![sym("+"), sym("pn_off"), sym("pn_len")]
            ],
            vec![sym("optr"), sym("ptr"), vec![sym("i64->ptr"), sym("op")]],
            vec![sym("iv"), sym("ptr"), vec![sym("i64->ptr"), sym("ivp")]],
            vec![
                sym("b0"),
                sym("i64"),
                vec![
                    sym("or"),
                    vec![sym("and"), vec![sym("$x5"), sym("optr"), 0], 252],
                    vec![sym("-"), sym("pn_len"), 1]
                ]
            ],
            vec![sym("nonce"), sym("ptr"), vec![sym("alloca"), 16]],
            vec![sym("mask"), sym("ptr"), vec![sym("alloca"), 16]],
            vec![sym("$x2"), sym("ok"), 0, sym("mc"), 0]
        ],
        vec![sym("$x4"), sym("optr"), 0, sym("b0")],
        vec![
            sym("if"),
            vec![sym("=="), sym("pn_len"), 4],
            vec![
                sym("store"),
                sym("i32"),
                vec![sym("i64->ptr"), vec![sym("+"), sym("op"), sym("pn_off")]],
                0,
                vec![sym("bswap32"), vec![sym("trunc"), sym("i32"), sym("pn")]]
            ],
            vec![
                sym("$x9"),
                vec![sym("j"), 0],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("j"), sym("pn_len")],
                    vec![
                        sym("$x4"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("op"), vec![sym("+"), sym("pn_off"), sym("j")]]],
                        0,
                        vec![
                            sym("and"),
                            vec![
                                sym("shr"),
                                sym("pn"),
                                vec![sym("shl"), vec![sym("-"), vec![sym("-"), sym("pn_len"), 1], sym("j")], 3]
                            ],
                            255
                        ]
                    ],
                    vec![sym("$x23"), sym("j"), 1]
                ]
            ]
        ],
        vec![sym("store"), sym("i32"), sym("nonce"), 0, vec![sym("load"), sym("i32"), sym("iv"), 0]],
        vec![
            sym("store"),
            sym("i32"),
            sym("nonce"),
            4,
            vec![
                sym("trunc"),
                sym("i32"),
                vec![
                    sym("xor"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("iv"), 4]],
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![sym("bswap32"), vec![sym("trunc"), sym("i32"), vec![sym("shr"), sym("pn"), 32]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("store"),
            sym("i32"),
            sym("nonce"),
            8,
            vec![
                sym("trunc"),
                sym("i32"),
                vec![
                    sym("xor"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("iv"), 8]],
                    vec![sym("zext"), sym("i64"), vec![sym("bswap32"), vec![sym("trunc"), sym("i32"), sym("pn")]]]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![
                sym("and"),
                vec![sym("or"), vec![sym("=="), sym("suite"), 1], vec![sym("=="), sym("suite"), 2]],
                vec![sym("!="), vec![sym("and"), sym("fl"), 2], 0]
            ],
            vec![
                sym("let"),
                vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 112]]],
                vec![
                    sym("$x3"),
                    sym("ctx"),
                    0,
                    sym("kp"),
                    8,
                    vec![sym("ptr->i64"), sym("nonce")],
                    16,
                    sym("op"),
                    24,
                    sym("hdr_len"),
                    32,
                    sym("ip"),
                    40,
                    sym("pt_len"),
                    48,
                    vec![sym("+"), sym("op"), sym("hdr_len")],
                    56,
                    vec![sym("+"), sym("op"), vec![sym("+"), sym("hdr_len"), sym("pt_len")]],
                    64,
                    0,
                    72,
                    sym("fl"),
                    80,
                    12,
                    88,
                    sym("cep"),
                    96,
                    sym("cmode"),
                    104,
                    0
                ],
                vec![
                    sym("set!"),
                    sym("ok"),
                    vec![sym("call"), "rt_w1d_aes_gcm_hw_cached", sym("ctx"), sym("suite"), sym("cmode"), sym("pt_len")]
                ]
            ],
            vec![
                sym("set!"),
                sym("ok"),
                vec![
                    sym("call"),
                    "rt_w1d_sslot_quic_aead",
                    sym("suite"),
                    sym("fl"),
                    sym("kp"),
                    sym("cep"),
                    sym("cmode"),
                    vec![sym("ptr->i64"), sym("nonce")],
                    sym("op"),
                    sym("hdr_len"),
                    sym("ip"),
                    sym("pt_len"),
                    vec![sym("+"), sym("op"), sym("hdr_len")],
                    vec![sym("+"), sym("op"), vec![sym("+"), sym("hdr_len"), sym("pt_len")]],
                    0
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("ok"), 1],
            vec![
                sym("$x9"),
                vec![
                    sym("b0_mask"),
                    vec![sym("-"), 31, vec![sym("and"), vec![sym("shr"), sym("b0"), 3], 16]],
                    sym("c5"),
                    0
                ],
                vec![
                    sym("impl"),
                    vec![sym("x86-64"), vec![sym("set!"), sym("c5"), 1]],
                    vec![sym("aarch64"), vec![sym("set!"), sym("c5"), 1]],
                    vec![sym("portable"), vec![sym("set!"), sym("c5"), 0]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("or"), vec![sym("=="), sym("suite"), 1], vec![sym("=="), sym("suite"), 2]],
                        vec![
                            sym("and"),
                            vec![sym("!="), vec![sym("and"), sym("fl"), 2], 0],
                            vec![sym("and"), vec![sym("!="), sym("c5"), 0], vec![sym("!="), sym("cep"), 0]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("ectx"), sym("ptr"), vec![sym("alloca"), 40]]],
                        vec![
                            sym("$x3"),
                            sym("ectx"),
                            0,
                            sym("hpp"),
                            8,
                            vec![sym("+"), sym("op"), vec![sym("+"), sym("pn_off"), 4]],
                            16,
                            vec![sym("ptr->i64"), sym("mask")],
                            24,
                            vec![sym("+"), sym("cep"), 1536],
                            32,
                            sym("cmode")
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("suite"), 1],
                            vec![sym("call"), "rt_aead_aes128_ecb_hw", vec![sym("ptr->i64"), sym("ectx")]],
                            vec![sym("call"), "rt_aead_aes256_ecb_hw", vec![sym("ptr->i64"), sym("ectx")]]
                        ]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_w1d_sslot_quic_hp",
                        sym("suite"),
                        sym("fl"),
                        sym("hpp"),
                        sym("cep"),
                        sym("cmode"),
                        vec![sym("+"), sym("op"), vec![sym("+"), sym("pn_off"), 4]],
                        vec![sym("ptr->i64"), sym("mask")]
                    ]
                ],
                vec![
                    sym("$x4"),
                    sym("optr"),
                    0,
                    vec![sym("xor"), sym("b0"), vec![sym("and"), vec![sym("$x5"), sym("mask"), 0], sym("b0_mask")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("pn_len"), 4],
                    vec![
                        sym("let"),
                        vec![vec![sym("pptr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("op"), sym("pn_off")]]]],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("pptr"),
                            0,
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("xor"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("pptr"), 0]],
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("mask"), 1]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("j"), 0],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("j"), sym("pn_len")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("pptr"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("op"), vec![sym("+"), sym("pn_off"), sym("j")]]]
                                    ],
                                    vec![sym("cur"), sym("i64"), vec![sym("$x5"), sym("pptr"), 0]]
                                ],
                                vec![
                                    sym("$x4"),
                                    sym("pptr"),
                                    0,
                                    vec![sym("xor"), sym("cur"), vec![sym("$x5"), sym("mask"), vec![sym("+"), 1, sym("j")]]]
                                ]
                            ],
                            vec![sym("$x23"), sym("j"), 1]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("impl"),
            vec![sym("wasm32"), vec![sym("progn")]],
            vec![
                sym("portable"),
                vec![sym("set!"), sym("mc"), vec![sym("$x6"), vec![sym("sym-addr"), "rt_multicore_active"], 0]]
            ]
        ],
        vec![
            sym("if"),
            vec![
                sym("and"),
                vec![sym("!="), sym("cep"), 0],
                vec![sym("or"), vec![sym("!="), sym("cmode"), 2], vec![sym("!="), sym("mc"), 0]]
            ],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym("=="), sym("cmode"), 1], vec![sym("!="), sym("ok"), 1]],
                vec![sym("call-void"), "rt_w1d_sslot_gcm_abort", sym("cep")],
                vec![sym("call-void"), "rt_w1d_sslot_gcm_release", sym("cep"), sym("cmode")]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("basep"), vec![sym("ptr->i64"), sym("rawbuf")]],
            vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("rawbuf"), 96]
        ],
        vec![sym("store-rel"), sym("i64"), sym("nonce"), 0, 0],
        vec![sym("store-rel"), sym("i64"), sym("nonce"), 8, 0],
        vec![sym("store-rel"), sym("i64"), sym("mask"), 0, 0],
        vec![sym("store-rel"), sym("i64"), sym("mask"), 8, 0],
        vec![sym("ret"), sym("ok")]
    ]]]]
}

/// Zero-allocation QUIC v1 packet seal builtin entrypoints (`secret-slot-quic-1rtt-seal-into`).
// local
fn xa_air_rt_w1d_sslot_quic_seal_into() -> Val {
    vec![vec![sym("routine"), "rt_w1d_sslot_quic_seal_into", vec![
        vec![sym("affine"), sym("i64")],
        vec![sym("pkt"), sym("val")],
        vec![sym("suitev"), sym("val")],
        vec![sym("hv"), sym("val")],
        vec![sym("pnv"), sym("val")],
        vec![sym("pnoffv"), sym("val")],
        vec![sym("pnlenv"), sym("val")],
        vec![sym("pt"), sym("val")],
        vec![sym("ptlenv"), sym("val")]
    ], sym("->"), vec![sym("val")], vec![sym("$x9"), vec![
        sym("dw"),
        vec![sym("val->i64"), sym("pkt")],
        sym("sw"),
        vec![sym("val->i64"), sym("pt")],
        sym("ws"),
        vec![sym("val->i64"), sym("suitev")],
        sym("wh"),
        vec![sym("val->i64"), sym("hv")],
        sym("wo"),
        vec![sym("val->i64"), sym("pnoffv")],
        sym("wl"),
        vec![sym("val->i64"), sym("pnlenv")],
        sym("wpl"),
        vec![sym("val->i64"), sym("ptlenv")]
    ], vec![
        sym("$x16"),
        vec![sym("!="), vec![sym("and"), sym("dw"), 7], 5],
        "rt_w1d_err_not_u8v_val",
        sym("dw")
    ], vec![
        sym("$x16"),
        vec![sym("!="), vec![sym("and"), vec![sym("$x6"), sym("dw"), -5], 248], 248],
        "rt_w1d_err_not_u8v_val",
        sym("dw")
    ], vec![
        sym("$x16"),
        vec![sym("!="), vec![sym("and"), sym("sw"), 7], 5],
        "rt_w1d_err_not_u8v_val",
        sym("sw")
    ], vec![
        sym("$x16"),
        vec![sym("!="), vec![sym("and"), vec![sym("$x6"), sym("sw"), -5], 248], 248],
        "rt_w1d_err_not_u8v_val",
        sym("sw")
    ], vec![
        sym("$x11"),
        vec![
            sym("!="),
            vec![
                sym("and"),
                vec![
                    sym("or"),
                    vec![sym("or"), sym("ws"), sym("wh")],
                    vec![sym("or"), vec![sym("or"), sym("wo"), sym("wl")], sym("wpl")]
                ],
                7
            ],
            0
        ],
        vec![sym("call-void"), "rt_err_not_num"],
        vec![sym("ret"), vec![None]]
    ], vec![
        sym("$x8"),
        vec![
            sym("pn"),
            vec![sym("call"), "rt_w1d_val_to_i64", sym("pnv")],
            sym("suite"),
            vec![sym("sar"), sym("ws"), 3],
            sym("h"),
            vec![sym("sar"), sym("wh"), 3],
            sym("pn_off"),
            vec![sym("sar"), sym("wo"), 3],
            sym("pn_len"),
            vec![sym("sar"), sym("wl"), 3],
            sym("pt_len"),
            vec![sym("sar"), sym("wpl"), 3],
            sym("dlen"),
            vec![sym("$x6"), sym("dw"), 3],
            sym("srclen"),
            vec![sym("$x6"), sym("sw"), 3],
            sym("same"),
            vec![sym("if"), vec![sym("=="), sym("dw"), sym("sw")], 1, 0],
            sym("u32lim"),
            vec![sym("shl"), 1, 32]
        ],
        vec![
            sym("$x11"),
            vec![
                sym("or"),
                vec![sym("<"), sym("suite"), 1],
                vec![sym(">"), sym("suite"), 3],
                vec![sym("<"), sym("pn"), 0],
                vec![sym(">="), sym("pn"), vec![sym("shl"), 1, 62]]
            ],
            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_sslot_bad"]],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("$x16"),
            vec![
                sym("or"),
                vec![sym("<"), sym("pn_off"), 1],
                vec![sym("<"), sym("pn_len"), 1],
                vec![sym(">"), sym("pn_len"), 4],
                vec![sym("<"), sym("pt_len"), 0],
                vec![sym("<"), vec![sym("+"), sym("pn_len"), sym("pt_len")], 4]
            ],
            "rt_prim_oob_val"
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym(">="), sym("pt_len"), sym("u32lim")],
                vec![sym(">"), sym("pn_off"), vec![sym("-"), sym("dlen"), sym("pn_len")]]
            ],
            vec![
                sym("if"),
                vec![sym(">="), sym("pt_len"), sym("u32lim")],
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_too_long"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![sym("tailcall"), "rt_prim_oob_val"]
            ]
        ],
        vec![
            sym("$x9"),
            vec![sym("hdr_len"), vec![sym("+"), sym("pn_off"), sym("pn_len")]],
            vec![
                sym("$x11"),
                vec![sym(">="), sym("hdr_len"), sym("u32lim")],
                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_too_long"]],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("$x16"),
                vec![
                    sym("or"),
                    vec![sym("<"), vec![sym("-"), sym("dlen"), sym("hdr_len")], 16],
                    vec![sym(">"), sym("pt_len"), vec![sym("-"), vec![sym("-"), sym("dlen"), sym("hdr_len")], 16]]
                ],
                "rt_prim_oob_val"
            ],
            vec![
                sym("$x13"),
                sym("same"),
                vec![sym("$x16"), vec![sym(">"), sym("pt_len"), sym("srclen")], "rt_prim_oob_val"],
                vec![
                    sym("$x16"),
                    vec![sym(">"), sym("pt_len"), vec![sym("-"), sym("srclen"), sym("hdr_len")]],
                    "rt_prim_oob_val"
                ]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("sb"),
                    vec![sym("tc-load"), sym("sandbox")],
                    sym("reuse"),
                    0,
                    sym("obj"),
                    0,
                    sym("dobj"),
                    vec![sym("-"), vec![sym("val->i64"), sym("pkt")], 5]
                ],
                vec![
                    sym("$x15"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("affine"), 0],
                        vec![sym("!="), sym("sb"), 2],
                        vec![
                            sym("or"),
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("tc-load"), sym("arena-base")], 0],
                                vec![
                                    sym("and"),
                                    vec![sym("u>="), sym("dobj"), vec![sym("tc-load"), sym("nursery-start")]],
                                    vec![sym("u<"), sym("dobj"), vec![sym("tc-load"), sym("nursery-end")]]
                                ]
                            ],
                            vec![sym("=="), vec![sym("call"), "rt_w1d_vec_writable", sym("dobj")], 1]
                        ]
                    ],
                    sym("reuse"),
                    1
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sb"), 2],
                    vec![
                        sym("call-void"),
                        "rt_w1d_sb_charge",
                        vec![
                            sym("+"),
                            vec![sym("+"), 2, vec![sym("shr"), vec![sym("+"), sym("hdr_len"), sym("pt_len")], 4]],
                            vec![
                                sym("$x13"),
                                sym("reuse"),
                                vec![sym("shr"), vec![sym("and"), vec![sym("+"), sym("dlen"), 23], -8], 6],
                                0
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("reuse"), 1],
                    vec![sym("set!"), sym("obj"), vec![sym("-"), vec![sym("val->i64"), sym("pkt")], 5]],
                    vec![
                        sym("$x9"),
                        vec![sym("total"), vec![sym("and"), vec![sym("+"), sym("dlen"), 23], -8]],
                        vec![sym("set!"), sym("obj"), vec![sym("call"), "rt_alloc", sym("total")]],
                        vec![
                            sym("$x9"),
                            vec![sym("dsrc"), vec![sym("-"), vec![sym("val->i64"), sym("pkt")], 5]],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 8]],
                                vec![sym("i64->ptr"), vec![sym("+"), sym("dsrc"), 8]],
                                vec![sym("-"), sym("total"), 8]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("obj")],
                                0,
                                vec![sym("and"), vec![sym("$x6"), sym("dsrc"), 0], -5]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("res"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("obj"), 5]]],
                        vec![
                            sym("$x2"),
                            sym("ip"),
                            vec![
                                sym("+"),
                                vec![sym("+"), vec![sym("val->i64"), sym("pt")], 11],
                                vec![sym("if"), vec![sym("=="), sym("same"), 1], sym("hdr_len"), 0]
                            ],
                            sym("op"),
                            vec![sym("+"), vec![sym("val->i64"), sym("res")], 11],
                            sym("rc"),
                            vec![
                                sym("call"),
                                "rt_w1d_sslot_quic_seal_exec",
                                sym("suite"),
                                sym("h"),
                                sym("pn"),
                                sym("pn_off"),
                                sym("pn_len"),
                                sym("ip"),
                                sym("pt_len"),
                                sym("op")
                            ]
                        ]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("!="), sym("rc"), 1],
                        vec![
                            sym("$x13"),
                            sym("rc"),
                            vec![
                                sym("call-void"),
                                "rt_w1d_sslot_zero_bytes",
                                vec![sym("i64->ptr"), sym("op")],
                                vec![sym("+"), sym("hdr_len"), vec![sym("+"), sym("pt_len"), 16]]
                            ]
                        ],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_sslot_bad"]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![sym("ret"), sym("res")]
                ]
            ]
        ]
    ]]], vec![
        sym("routine"),
        "rt_b_secret_slot_quic_1rtt_seal_into",
        vec![
            vec![sym("pkt"), sym("val")],
            vec![sym("suite"), sym("val")],
            vec![sym("h"), sym("val")],
            vec![sym("pn"), sym("val")],
            vec![sym("pnoff"), sym("val")],
            vec![sym("pnlen"), sym("val")],
            vec![sym("pt"), sym("val")],
            vec![sym("ptlen"), sym("val")]
        ],
        sym("val"),
        vec![
            sym("tailcall"),
            "rt_w1d_sslot_quic_seal_into",
            0,
            sym("pkt"),
            sym("suite"),
            sym("h"),
            sym("pn"),
            sym("pnoff"),
            sym("pnlen"),
            sym("pt"),
            sym("ptlen")
        ]
    ], vec![
        sym("routine"),
        "rt_fbip_secret_slot_quic_1rtt_seal_into",
        vec![
            vec![sym("pkt"), sym("val")],
            vec![sym("suite"), sym("val")],
            vec![sym("h"), sym("val")],
            vec![sym("pn"), sym("val")],
            vec![sym("pnoff"), sym("val")],
            vec![sym("pnlen"), sym("val")],
            vec![sym("pt"), sym("val")],
            vec![sym("ptlen"), sym("val")]
        ],
        sym("val"),
        vec![
            sym("tailcall"),
            "rt_w1d_sslot_quic_seal_into",
            1,
            sym("pkt"),
            sym("suite"),
            sym("h"),
            sym("pn"),
            sym("pnoff"),
            sym("pnlen"),
            sym("pt"),
            sym("ptlen")
        ]
    ]]
}

/// Raw-pointer QUIC v1 packet open executor (`rt_w1d_sslot_quic_open_exec`).
// local
fn xa_air_rt_w1d_sslot_quic_open_exec() -> Val {
    vec![vec![sym("routine"), "rt_w1d_sslot_quic_open_exec", vec![
        vec![
            sym("$x7"),
            sym("suite"),
            sym("h"),
            sym("largest"),
            sym("pn_off"),
            sym("sp"),
            sym("op"),
            sym("pkt_len")
        ]
    ], sym("->"), vec![sym("i64")], vec![sym("attrs"), sym("noguard"), sym("noinline")], vec![sym("let*"), vec![
        vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1d_aead_hw_flags"]],
        vec![sym("rawbuf"), sym("ptr"), vec![sym("alloca"), 96]],
        vec![sym("info"), sym("ptr"), vec![sym("alloca"), 24]],
        vec![
            sym("acq"),
            sym("i64"),
            vec![
                sym("call"),
                "rt_w1d_sslot_quic_acquire",
                sym("h"),
                sym("suite"),
                sym("fl"),
                sym("rawbuf"),
                sym("info")
            ]
        ]
    ], vec![sym("$x14"), vec![sym("<"), sym("acq"), 0], -1], vec![sym("let*"), vec![
        vec![
            sym("$x2"),
            sym("cep"),
            vec![sym("load"), sym("i64"), sym("info"), 0],
            sym("cmode"),
            vec![sym("load"), sym("i64"), sym("info"), 8],
            sym("basep"),
            vec![sym("load"), sym("i64"), sym("info"), 16],
            sym("kl"),
            vec![sym("if"), vec![sym("=="), sym("suite"), 1], 16, 32],
            sym("kp"),
            vec![sym("if"), vec![sym("=="), sym("cmode"), 2], 0, sym("basep")],
            sym("ivp"),
            vec![
                sym("if"),
                vec![sym("=="), sym("cmode"), 2],
                vec![sym("+"), sym("cep"), 40],
                vec![sym("+"), sym("basep"), sym("kl")]
            ],
            sym("hpp"),
            vec![
                sym("if"),
                vec![sym("=="), sym("cmode"), 2],
                vec![sym("+"), sym("cep"), 1600],
                vec![sym("+"), sym("basep"), vec![sym("+"), sym("kl"), 12]]
            ]
        ],
        vec![sym("nonce"), sym("ptr"), vec![sym("alloca"), 16]],
        vec![sym("mask"), sym("ptr"), vec![sym("alloca"), 16]],
        vec![sym("sptr"), sym("ptr"), vec![sym("i64->ptr"), sym("sp")]],
        vec![sym("optr"), sym("ptr"), vec![sym("i64->ptr"), sym("op")]],
        vec![sym("iv"), sym("ptr"), vec![sym("i64->ptr"), sym("ivp")]],
        vec![sym("c5"), sym("i64"), 0]
    ], vec![
        sym("impl"),
        vec![sym("x86-64"), vec![sym("set!"), sym("c5"), 1]],
        vec![sym("aarch64"), vec![sym("set!"), sym("c5"), 1]],
        vec![sym("portable"), vec![sym("set!"), sym("c5"), 0]]
    ], vec![
        sym("if"),
        vec![
            sym("and"),
            vec![sym("or"), vec![sym("=="), sym("suite"), 1], vec![sym("=="), sym("suite"), 2]],
            vec![
                sym("and"),
                vec![sym("!="), vec![sym("and"), sym("fl"), 2], 0],
                vec![sym("and"), vec![sym("!="), sym("c5"), 0], vec![sym("!="), sym("cep"), 0]]
            ]
        ],
        vec![
            sym("let"),
            vec![vec![sym("ectx"), sym("ptr"), vec![sym("alloca"), 40]]],
            vec![
                sym("$x3"),
                sym("ectx"),
                0,
                sym("hpp"),
                8,
                vec![sym("+"), sym("sp"), vec![sym("+"), sym("pn_off"), 4]],
                16,
                vec![sym("ptr->i64"), sym("mask")],
                24,
                vec![sym("+"), sym("cep"), 1536],
                32,
                sym("cmode")
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("suite"), 1],
                vec![sym("call"), "rt_aead_aes128_ecb_hw", vec![sym("ptr->i64"), sym("ectx")]],
                vec![sym("call"), "rt_aead_aes256_ecb_hw", vec![sym("ptr->i64"), sym("ectx")]]
            ]
        ],
        vec![
            sym("call-void"),
            "rt_w1d_sslot_quic_hp",
            sym("suite"),
            sym("fl"),
            sym("hpp"),
            sym("cep"),
            sym("cmode"),
            vec![sym("+"), sym("sp"), vec![sym("+"), sym("pn_off"), 4]],
            vec![sym("ptr->i64"), sym("mask")]
        ]
    ], vec![
        sym("$x8"),
        vec![
            sym("prot_b0"),
            vec![sym("$x5"), sym("sptr"), 0],
            sym("b0_mask"),
            vec![sym("-"), 31, vec![sym("and"), vec![sym("shr"), sym("prot_b0"), 3], 16]],
            sym("b0"),
            vec![sym("xor"), sym("prot_b0"), vec![sym("and"), vec![sym("$x5"), sym("mask"), 0], sym("b0_mask")]],
            sym("pn_len"),
            vec![sym("+"), vec![sym("and"), sym("b0"), 3], 1],
            sym("hdr_len"),
            vec![sym("+"), sym("pn_off"), sym("pn_len")],
            sym("pt_len"),
            vec![sym("-"), vec![sym("-"), sym("pkt_len"), sym("hdr_len")], 16],
            sym("trunc_pn"),
            0
        ],
        vec![
            sym("if"),
            vec![sym("and"), vec![sym("!="), sym("op"), sym("sp")], vec![sym(">"), sym("pn_off"), 1]],
            vec![
                sym("memcpy"),
                vec![sym("i64->ptr"), vec![sym("+"), sym("op"), 1]],
                vec![sym("i64->ptr"), vec![sym("+"), sym("sp"), 1]],
                vec![sym("-"), sym("pn_off"), 1]
            ]
        ],
        vec![sym("$x4"), sym("optr"), 0, sym("b0")],
        vec![
            sym("if"),
            vec![sym("=="), sym("pn_len"), 4],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("pnb32"),
                        sym("i32"),
                        vec![
                            sym("trunc"),
                            sym("i32"),
                            vec![
                                sym("xor"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), vec![sym("+"), sym("sp"), sym("pn_off")]], 0]
                                ],
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("mask"), 1]]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("op"), sym("pn_off")]],
                    0,
                    sym("pnb32")
                ],
                vec![
                    sym("set!"),
                    sym("trunc_pn"),
                    vec![sym("zext"), sym("i64"), vec![sym("bswap32"), sym("pnb32")]]
                ]
            ],
            vec![
                sym("$x9"),
                vec![sym("j"), 0],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("j"), sym("pn_len")],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("pnb"),
                            vec![
                                sym("xor"),
                                vec![
                                    sym("$x5"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("sp"), vec![sym("+"), sym("pn_off"), sym("j")]]],
                                    0
                                ],
                                vec![sym("$x5"), sym("mask"), vec![sym("+"), 1, sym("j")]]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("trunc_pn"),
                            vec![sym("or"), vec![sym("shl"), sym("trunc_pn"), 8], sym("pnb")]
                        ],
                        vec![
                            sym("$x4"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("op"), vec![sym("+"), sym("pn_off"), sym("j")]]],
                            0,
                            sym("pnb")
                        ]
                    ],
                    vec![sym("$x23"), sym("j"), 1]
                ]
            ]
        ],
        vec![
            sym("$x8"),
            vec![
                sym("full_pn"),
                vec![sym("call"), "rt_w1d_sslot_quic_decode_pn", sym("largest"), sym("trunc_pn"), sym("pn_len")],
                sym("ok"),
                0,
                sym("aead_ran"),
                0,
                sym("mc"),
                0
            ],
            vec![
                sym("$x11"),
                vec![
                    sym("and"),
                    vec![sym(">="), sym("full_pn"), 0],
                    vec![sym("<"), sym("full_pn"), vec![sym("shl"), 1, 62]]
                ],
                vec![sym("store"), sym("i32"), sym("nonce"), 0, vec![sym("load"), sym("i32"), sym("iv"), 0]],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("nonce"),
                    4,
                    vec![
                        sym("trunc"),
                        sym("i32"),
                        vec![
                            sym("xor"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("iv"), 4]],
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("bswap32"), vec![sym("trunc"), sym("i32"), vec![sym("shr"), sym("full_pn"), 32]]]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    sym("nonce"),
                    8,
                    vec![
                        sym("trunc"),
                        sym("i32"),
                        vec![
                            sym("xor"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("iv"), 8]],
                            vec![sym("zext"), sym("i64"), vec![sym("bswap32"), vec![sym("trunc"), sym("i32"), sym("full_pn")]]]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("or"), vec![sym("=="), sym("suite"), 1], vec![sym("=="), sym("suite"), 2]],
                        vec![sym("!="), vec![sym("and"), sym("fl"), 2], 0]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 112]]],
                        vec![
                            sym("$x3"),
                            sym("ctx"),
                            0,
                            sym("kp"),
                            8,
                            vec![sym("ptr->i64"), sym("nonce")],
                            16,
                            sym("op"),
                            24,
                            sym("hdr_len"),
                            32,
                            vec![sym("+"), sym("sp"), sym("hdr_len")],
                            40,
                            sym("pt_len"),
                            48,
                            vec![sym("+"), sym("op"), sym("hdr_len")],
                            56,
                            vec![sym("+"), sym("sp"), vec![sym("+"), sym("hdr_len"), sym("pt_len")]],
                            64,
                            1,
                            72,
                            sym("fl"),
                            80,
                            12,
                            88,
                            sym("cep"),
                            96,
                            sym("cmode"),
                            104,
                            0
                        ],
                        vec![
                            sym("set!"),
                            sym("ok"),
                            vec![sym("call"), "rt_w1d_aes_gcm_hw_cached", sym("ctx"), sym("suite"), sym("cmode"), sym("pt_len")]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("ok"),
                        vec![
                            sym("call"),
                            "rt_w1d_sslot_quic_aead",
                            sym("suite"),
                            sym("fl"),
                            sym("kp"),
                            sym("cep"),
                            sym("cmode"),
                            vec![sym("ptr->i64"), sym("nonce")],
                            sym("op"),
                            sym("hdr_len"),
                            vec![sym("+"), sym("sp"), sym("hdr_len")],
                            sym("pt_len"),
                            vec![sym("+"), sym("op"), sym("hdr_len")],
                            vec![sym("+"), sym("sp"), vec![sym("+"), sym("hdr_len"), sym("pt_len")]],
                            1
                        ]
                    ]
                ],
                vec![sym("set!"), sym("aead_ran"), 1]
            ],
            vec![
                sym("impl"),
                vec![sym("wasm32"), vec![sym("progn")]],
                vec![
                    sym("portable"),
                    vec![sym("set!"), sym("mc"), vec![sym("$x6"), vec![sym("sym-addr"), "rt_multicore_active"], 0]]
                ]
            ],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), sym("cep"), 0],
                    vec![sym("or"), vec![sym("!="), sym("cmode"), 2], vec![sym("!="), sym("mc"), 0]]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("=="), sym("cmode"), 1], vec![sym("=="), sym("aead_ran"), 0]],
                    vec![sym("call-void"), "rt_w1d_sslot_gcm_abort", sym("cep")],
                    vec![sym("call-void"), "rt_w1d_sslot_gcm_release", sym("cep"), sym("cmode")]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("basep"), vec![sym("ptr->i64"), sym("rawbuf")]],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("rawbuf"), 96]
            ],
            vec![sym("store-rel"), sym("i64"), sym("nonce"), 0, 0],
            vec![sym("store-rel"), sym("i64"), sym("nonce"), 8, 0],
            vec![sym("store-rel"), sym("i64"), sym("mask"), 0, 0],
            vec![sym("store-rel"), sym("i64"), sym("mask"), 8, 0],
            vec![
                sym("$x11"),
                vec![sym("=="), sym("ok"), 1],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("op"), vec![sym("-"), sym("pkt_len"), 16]]],
                    0,
                    sym("full_pn")
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("op"), vec![sym("-"), sym("pkt_len"), 8]]],
                    0,
                    vec![sym("trunc"), sym("i32"), sym("hdr_len")]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("op"), vec![sym("-"), sym("pkt_len"), 4]]],
                    0,
                    vec![sym("trunc"), sym("i32"), sym("pt_len")]
                ],
                vec![sym("ret"), 1]
            ],
            vec![sym("call-void"), "rt_w1d_sslot_zero_bytes", sym("optr"), sym("pkt_len")],
            vec![sym("ret"), 0]
        ]
    ]]]]]
}

/// Zero-allocation QUIC v1 packet open builtin entrypoints (`secret-slot-quic-1rtt-open-into`).
// local
fn xa_air_rt_w1d_sslot_quic_open_into() -> Val {
    vec![vec![sym("routine"), "rt_w1d_sslot_quic_open_into", vec![
        vec![sym("affine"), sym("i64")],
        vec![sym("dst"), sym("val")],
        vec![sym("suitev"), sym("val")],
        vec![sym("hv"), sym("val")],
        vec![sym("largestv"), sym("val")],
        vec![sym("pnoffv"), sym("val")],
        vec![sym("pkt"), sym("val")],
        vec![sym("pktlenv"), sym("val")]
    ], sym("->"), vec![sym("val")], vec![
        sym("$x9"),
        vec![
            sym("dw"),
            vec![sym("val->i64"), sym("dst")],
            sym("sw"),
            vec![sym("val->i64"), sym("pkt")],
            sym("ws"),
            vec![sym("val->i64"), sym("suitev")],
            sym("wh"),
            vec![sym("val->i64"), sym("hv")],
            sym("wo"),
            vec![sym("val->i64"), sym("pnoffv")],
            sym("wl"),
            vec![sym("val->i64"), sym("pktlenv")]
        ],
        vec![
            sym("$x16"),
            vec![sym("!="), vec![sym("and"), sym("dw"), 7], 5],
            "rt_w1d_err_not_u8v_val",
            sym("dw")
        ],
        vec![
            sym("$x16"),
            vec![sym("!="), vec![sym("and"), vec![sym("$x6"), sym("dw"), -5], 248], 248],
            "rt_w1d_err_not_u8v_val",
            sym("dw")
        ],
        vec![
            sym("$x16"),
            vec![sym("!="), vec![sym("and"), sym("sw"), 7], 5],
            "rt_w1d_err_not_u8v_val",
            sym("sw")
        ],
        vec![
            sym("$x16"),
            vec![sym("!="), vec![sym("and"), vec![sym("$x6"), sym("sw"), -5], 248], 248],
            "rt_w1d_err_not_u8v_val",
            sym("sw")
        ],
        vec![
            sym("$x11"),
            vec![
                sym("!="),
                vec![
                    sym("and"),
                    vec![sym("or"), vec![sym("or"), sym("ws"), sym("wh")], vec![sym("or"), sym("wo"), sym("wl")]],
                    7
                ],
                0
            ],
            vec![sym("call-void"), "rt_err_not_num"],
            vec![sym("ret"), vec![None]]
        ],
        vec![
            sym("$x8"),
            vec![
                sym("largest"),
                vec![sym("call"), "rt_w1d_val_to_i64", sym("largestv")],
                sym("suite"),
                vec![sym("sar"), sym("ws"), 3],
                sym("h"),
                vec![sym("sar"), sym("wh"), 3],
                sym("pn_off"),
                vec![sym("sar"), sym("wo"), 3],
                sym("pkt_len"),
                vec![sym("sar"), sym("wl"), 3],
                sym("dlen"),
                vec![sym("$x6"), sym("dw"), 3],
                sym("srclen"),
                vec![sym("$x6"), sym("sw"), 3],
                sym("u32lim"),
                vec![sym("shl"), 1, 32]
            ],
            vec![
                sym("$x11"),
                vec![
                    sym("or"),
                    vec![sym("<"), sym("suite"), 1],
                    vec![sym(">"), sym("suite"), 3],
                    vec![sym("<"), sym("largest"), -1],
                    vec![sym(">="), sym("largest"), vec![sym("shl"), 1, 62]]
                ],
                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_sslot_bad"]],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("$x16"),
                vec![
                    sym("or"),
                    vec![sym("<"), sym("pn_off"), 1],
                    vec![sym("<"), sym("pkt_len"), 0],
                    vec![sym(">"), sym("pkt_len"), sym("srclen")],
                    vec![sym(">"), sym("pkt_len"), sym("dlen")]
                ],
                "rt_prim_oob_val"
            ],
            vec![
                sym("$x11"),
                vec![
                    sym("or"),
                    vec![sym(">="), sym("pn_off"), vec![sym("-"), sym("u32lim"), 4]],
                    vec![sym(">="), sym("pkt_len"), sym("u32lim")]
                ],
                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_too_long"]],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("sb"),
                    vec![sym("tc-load"), sym("sandbox")],
                    sym("reuse"),
                    0,
                    sym("obj"),
                    0,
                    sym("dobj"),
                    vec![sym("-"), vec![sym("val->i64"), sym("dst")], 5]
                ],
                vec![
                    sym("$x15"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("affine"), 0],
                        vec![sym("!="), sym("sb"), 2],
                        vec![
                            sym("or"),
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("tc-load"), sym("arena-base")], 0],
                                vec![
                                    sym("and"),
                                    vec![sym("u>="), sym("dobj"), vec![sym("tc-load"), sym("nursery-start")]],
                                    vec![sym("u<"), sym("dobj"), vec![sym("tc-load"), sym("nursery-end")]]
                                ]
                            ],
                            vec![sym("=="), vec![sym("call"), "rt_w1d_vec_writable", sym("dobj")], 1]
                        ]
                    ],
                    sym("reuse"),
                    1
                ],
                vec![
                    sym("$x11"),
                    vec![
                        sym("or"),
                        vec![sym("<"), sym("pkt_len"), 21],
                        vec![sym(">"), sym("pn_off"), vec![sym("-"), sym("pkt_len"), 20]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("=="), sym("reuse"), 1], vec![sym(">"), sym("pkt_len"), 0]],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sslot_zero_bytes",
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("val->i64"), sym("dst")], 11]],
                            sym("pkt_len")
                        ]
                    ],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sb"), 2],
                    vec![
                        sym("call-void"),
                        "rt_w1d_sb_charge",
                        vec![
                            sym("+"),
                            vec![sym("+"), 2, vec![sym("shr"), sym("pkt_len"), 4]],
                            vec![
                                sym("$x13"),
                                sym("reuse"),
                                vec![sym("shr"), vec![sym("and"), vec![sym("+"), sym("dlen"), 23], -8], 6],
                                0
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("reuse"), 1],
                    vec![sym("set!"), sym("obj"), vec![sym("-"), vec![sym("val->i64"), sym("dst")], 5]],
                    vec![
                        sym("$x9"),
                        vec![sym("total"), vec![sym("and"), vec![sym("+"), sym("dlen"), 23], -8]],
                        vec![sym("set!"), sym("obj"), vec![sym("call"), "rt_alloc", sym("total")]],
                        vec![
                            sym("$x9"),
                            vec![sym("dsrc"), vec![sym("-"), vec![sym("val->i64"), sym("dst")], 5]],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 8]],
                                vec![sym("i64->ptr"), vec![sym("+"), sym("dsrc"), 8]],
                                vec![sym("-"), sym("total"), 8]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("obj")],
                                0,
                                vec![sym("and"), vec![sym("$x6"), sym("dsrc"), 0], -5]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("res"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("obj"), 5]]],
                        vec![
                            sym("$x2"),
                            sym("sp"),
                            vec![sym("+"), vec![sym("val->i64"), sym("pkt")], 11],
                            sym("op"),
                            vec![sym("+"), vec![sym("val->i64"), sym("res")], 11],
                            sym("rc"),
                            vec![
                                sym("call"),
                                "rt_w1d_sslot_quic_open_exec",
                                sym("suite"),
                                sym("h"),
                                sym("largest"),
                                sym("pn_off"),
                                sym("sp"),
                                sym("op"),
                                sym("pkt_len")
                            ]
                        ]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("<"), sym("rc"), 0],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_sslot_bad"]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![sym("$x14"), vec![sym("=="), sym("rc"), 1], sym("res")],
                    vec![sym("ret"), vec![None]]
                ]
            ]
        ]
    ]], vec![
        sym("routine"),
        "rt_b_secret_slot_quic_1rtt_open_into",
        vec![
            vec![sym("dst"), sym("val")],
            vec![sym("suite"), sym("val")],
            vec![sym("h"), sym("val")],
            vec![sym("largest"), sym("val")],
            vec![sym("pnoff"), sym("val")],
            vec![sym("pkt"), sym("val")],
            vec![sym("pktlen"), sym("val")]
        ],
        sym("val"),
        vec![
            sym("tailcall"),
            "rt_w1d_sslot_quic_open_into",
            0,
            sym("dst"),
            sym("suite"),
            sym("h"),
            sym("largest"),
            sym("pnoff"),
            sym("pkt"),
            sym("pktlen")
        ]
    ], vec![
        sym("routine"),
        "rt_fbip_secret_slot_quic_1rtt_open_into",
        vec![
            vec![sym("dst"), sym("val")],
            vec![sym("suite"), sym("val")],
            vec![sym("h"), sym("val")],
            vec![sym("largest"), sym("val")],
            vec![sym("pnoff"), sym("val")],
            vec![sym("pkt"), sym("val")],
            vec![sym("pktlen"), sym("val")]
        ],
        sym("val"),
        vec![
            sym("tailcall"),
            "rt_w1d_sslot_quic_open_into",
            1,
            sym("dst"),
            sym("suite"),
            sym("h"),
            sym("largest"),
            sym("pnoff"),
            sym("pkt"),
            sym("pktlen")
        ]
    ]]
}

/// Pre-expanded HW AES-GCM cache-HIT dispatcher + fast SecretSlot AES-128/256-ECB raw and string builtins.
// local
fn xa_air_rt_w1d_sslot_ecb_routines() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w1d_aes_gcm_hw_cached",
        vec![vec![sym("ctx"), sym("ptr")], vec![sym("$x7"), sym("alg"), sym("cmode"), sym("plen")]],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("no-tc")],
        vec![
            sym("impl"),
            vec![
                sym("x86-64"),
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("=="), sym("cmode"), 2], vec![sym("<"), sym("plen"), 256]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("alg"), 1],
                        vec![sym("ret"), vec![sym("call"), "rt_aead_aes128_gcm_fast_hw", vec![sym("ptr->i64"), sym("ctx")]]],
                        vec![sym("ret"), vec![sym("call"), "rt_aead_aes256_gcm_fast_hw", vec![sym("ptr->i64"), sym("ctx")]]]
                    ]
                ]
            ],
            vec![sym("portable"), vec![sym("progn")]]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("alg"), 1],
            vec![sym("ret"), vec![sym("call"), "rt_aead_aes128_gcm_hw", vec![sym("ptr->i64"), sym("ctx")]]],
            vec![sym("ret"), vec![sym("call"), "rt_aead_aes256_gcm_hw", vec![sym("ptr->i64"), sym("ctx")]]]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_sslot_ecb_exec_slow",
        vec![vec![sym("$x7"), sym("alg"), sym("h"), sym("fl"), sym("bp"), sym("op")]],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("noinline")],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("$x2"),
                    sym("wantk"),
                    vec![sym("if"), vec![sym("=="), sym("alg"), 5], 16, 32],
                    sym("nr"),
                    vec![sym("if"), vec![sym("=="), sym("alg"), 5], 10, 14]
                ],
                vec![sym("kbuf"), sym("ptr"), vec![sym("alloca"), 96]],
                vec![sym("info"), sym("ptr"), vec![sym("alloca"), 16]],
                vec![sym("c5"), sym("i64"), 0]
            ],
            vec![
                sym("impl"),
                vec![sym("x86-64"), vec![sym("set!"), sym("c5"), 1]],
                vec![sym("aarch64"), vec![sym("set!"), sym("c5"), 1]],
                vec![sym("portable"), vec![sym("set!"), sym("c5"), 0]]
            ],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym("!="), vec![sym("and"), sym("fl"), 2], 0], vec![sym("!="), sym("c5"), 0]],
                vec![
                    sym("$x9"),
                    vec![
                        sym("klen"),
                        vec![
                            sym("call"),
                            "rt_w1d_sslot_gcm_acquire",
                            sym("h"),
                            sym("alg"),
                            sym("fl"),
                            sym("kbuf"),
                            sym("info")
                        ]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("!="), sym("klen"), sym("wantk")],
                        vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 96],
                        vec![sym("ret"), -1]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("$x2"),
                                sym("cep"),
                                vec![sym("load"), sym("i64"), sym("info"), 0],
                                sym("cmode"),
                                vec![sym("load"), sym("i64"), sym("info"), 8]
                            ],
                            vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 40]],
                            vec![sym("mc"), sym("i64"), 0]
                        ],
                        vec![
                            sym("$x3"),
                            sym("ctx"),
                            0,
                            vec![sym("ptr->i64"), sym("kbuf")],
                            8,
                            sym("bp"),
                            16,
                            sym("op"),
                            24,
                            sym("cep"),
                            32,
                            sym("cmode")
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("alg"), 5],
                            vec![sym("call"), "rt_aead_aes128_ecb_hw", vec![sym("ptr->i64"), sym("ctx")]],
                            vec![sym("call"), "rt_aead_aes256_ecb_hw", vec![sym("ptr->i64"), sym("ctx")]]
                        ],
                        vec![
                            sym("impl"),
                            vec![sym("wasm32"), vec![sym("progn")]],
                            vec![
                                sym("portable"),
                                vec![sym("set!"), sym("mc"), vec![sym("$x6"), vec![sym("sym-addr"), "rt_multicore_active"], 0]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("cep"), 0],
                                vec![sym("or"), vec![sym("!="), sym("cmode"), 2], vec![sym("!="), sym("mc"), 0]]
                            ],
                            vec![sym("call-void"), "rt_w1d_sslot_gcm_release", sym("cep"), sym("cmode")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("cmode"), 2],
                            vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 32]
                        ],
                        vec![sym("ret"), 1]
                    ]
                ]
            ],
            vec![
                sym("$x9"),
                vec![sym("kp"), vec![sym("call"), "rt_w1d_sslot_borrow", sym("h"), sym("wantk"), sym("kbuf")]],
                vec![sym("$x14"), vec![sym("=="), sym("kp"), 0], -1],
                vec![
                    sym("$x12"),
                    vec![sym("and"), sym("fl"), 2],
                    vec![
                        sym("let"),
                        vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 40]]],
                        vec![sym("$x3"), sym("ctx"), 0, sym("kp"), 8, sym("bp"), 16, sym("op"), 24, 0, 32, 0],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("alg"), 5],
                            vec![sym("call"), "rt_aead_aes128_ecb_hw", vec![sym("ptr->i64"), sym("ctx")]],
                            vec![sym("call"), "rt_aead_aes256_ecb_hw", vec![sym("ptr->i64"), sym("ctx")]]
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_w1d_aes_ecb_enc_sw_run", sym("kp"), sym("nr"), sym("bp"), sym("op")],
                        vec![sym("call-void"), "rt_w1d_aes_scrub_stack"]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("kp"), vec![sym("ptr->i64"), sym("kbuf")]],
                    vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("kbuf"), 32]
                ],
                vec![sym("ret"), 1]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_sslot_ecb_exec",
        vec![vec![sym("$x7"), sym("alg"), sym("h"), sym("bp"), sym("op"), sym("olen")]],
        sym("i64"),
        vec![sym("$x14"), vec![sym("<="), sym("h"), 0], -1],
        vec![
            sym("$x8"),
            vec![
                sym("f0"),
                vec![
                    sym("load-acq"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_aead_hw_flags"]]],
                    0
                ],
                sym("fl"),
                vec![sym("$x12"), sym("f0"), sym("f0"), vec![sym("call"), "rt_w1d_aead_hw_flags"]],
                sym("fast_arch"),
                0,
                sym("mc"),
                1
            ],
            vec![
                sym("impl"),
                vec![sym("x86-64"), vec![sym("set!"), sym("fast_arch"), 1]],
                vec![sym("aarch64"), vec![sym("set!"), sym("fast_arch"), 1]],
                vec![sym("portable"), vec![sym("set!"), sym("fast_arch"), 0]]
            ],
            vec![
                sym("impl"),
                vec![sym("wasm32"), vec![sym("progn")]],
                vec![
                    sym("portable"),
                    vec![sym("set!"), sym("mc"), vec![sym("$x6"), vec![sym("sym-addr"), "rt_multicore_active"], 0]]
                ]
            ],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), sym("fast_arch"), 0],
                    vec![sym("=="), sym("mc"), 0],
                    vec![sym("!="), vec![sym("and"), sym("fl"), 2], 0]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("hdr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("call"), "rt_w1d_sslot_hdr"]]],
                        vec![
                            sym("$x2"),
                            sym("ctbl"),
                            vec![sym("load-acq"), sym("i64"), sym("hdr"), 32],
                            sym("tbl"),
                            vec![sym("load-acq"), sym("i64"), sym("hdr"), 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("ctbl"), 0], vec![sym("!="), sym("tbl"), 0]],
                        vec![
                            sym("$x9"),
                            vec![sym("sh"), 0],
                            vec![
                                sym("impl"),
                                vec![sym("wasm32"), vec![sym("progn")]],
                                vec![
                                    sym("portable"),
                                    vec![
                                        sym("$x9"),
                                        vec![sym("b"), vec![sym("tc-load"), sym("base")]],
                                        vec![
                                            sym("set!"),
                                            sym("sh"),
                                            vec![sym("and"), vec![sym("+"), vec![sym("shr"), sym("b"), 14], vec![sym("shr"), sym("b"), 18]], 15]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("ep"),
                                        sym("i64"),
                                        vec![
                                            sym("+"),
                                            vec![sym("+"), sym("ctbl"), vec![sym("shl"), sym("sh"), 15]],
                                            vec![sym("shl"), vec![sym("and"), vec![sym("+"), sym("h"), sym("alg")], 15], 11]
                                        ]
                                    ],
                                    vec![sym("e"), sym("ptr"), vec![sym("i64->ptr"), sym("ep")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), vec![sym("load"), sym("i64"), sym("e"), 0], sym("h")],
                                        vec![sym("=="), vec![sym("load"), sym("i64"), sym("e"), 8], sym("alg")],
                                        vec![sym("=="), vec![sym("load"), sym("i64"), sym("e"), 24], sym("fl")],
                                        vec![sym("=="), vec![sym("load"), sym("i64"), sym("e"), 16], 2]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("sp"),
                                                sym("ptr"),
                                                vec![
                                                    sym("i64->ptr"),
                                                    vec![sym("+"), sym("tbl"), vec![sym("shl"), vec![sym("and"), sym("h"), 4095], 7]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("load"), sym("i64"), sym("sp"), 0], vec![sym("shr"), sym("h"), 12]],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 40]]],
                                                vec![
                                                    sym("$x3"),
                                                    sym("ctx"),
                                                    0,
                                                    0,
                                                    8,
                                                    sym("bp"),
                                                    16,
                                                    sym("op"),
                                                    24,
                                                    sym("ep"),
                                                    32,
                                                    vec![sym("if"), vec![sym("=="), sym("olen"), 5], 6, 2]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("alg"), 5],
                                                    vec![sym("call"), "rt_aead_aes128_ecb_hw", vec![sym("ptr->i64"), sym("ctx")]],
                                                    vec![sym("call"), "rt_aead_aes256_ecb_hw", vec![sym("ptr->i64"), sym("ctx")]]
                                                ],
                                                vec![sym("ret"), 1]
                                            ],
                                            vec![sym("ret"), -1]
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
                vec![sym("=="), sym("olen"), 16],
                vec![
                    sym("tailcall"),
                    "rt_w1d_sslot_ecb_exec_slow",
                    sym("alg"),
                    sym("h"),
                    sym("fl"),
                    sym("bp"),
                    sym("op")
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("tmp"), sym("ptr"), vec![sym("alloca"), 16]],
                        vec![
                            sym("rc"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_w1d_sslot_ecb_exec_slow",
                                sym("alg"),
                                sym("h"),
                                sym("fl"),
                                sym("bp"),
                                vec![sym("ptr->i64"), sym("tmp")]
                            ]
                        ]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("<"), sym("rc"), 0],
                        vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("tmp"), 16],
                        vec![sym("ret"), -1]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        vec![sym("i64->ptr"), sym("op")],
                        0,
                        vec![sym("load"), sym("i32"), sym("tmp"), 0]
                    ],
                    vec![
                        sym("store"),
                        sym("i8"),
                        vec![sym("i64->ptr"), sym("op")],
                        4,
                        vec![sym("load"), sym("i8"), sym("tmp"), 4]
                    ],
                    vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("tmp"), 16],
                    vec![sym("ret"), 1]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_sslot_ecb_str_slow",
        vec![vec![sym("$x7"), sym("alg"), sym("h")], vec![sym("blk"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard"), sym("noinline")],
        vec![
            sym("if"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            vec![sym("call-void"), "rt_w1d_sb_charge", 4]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", 16]],
                vec![
                    sym("rc"),
                    sym("i64"),
                    vec![
                        sym("call"),
                        "rt_w1d_sslot_ecb_exec",
                        sym("alg"),
                        sym("h"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("blk")], 2], 16],
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16],
                        16
                    ]
                ]
            ],
            vec![
                sym("$x11"),
                vec![sym("<"), sym("rc"), 0],
                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_sslot_bad"]],
                vec![sym("ret"), vec![None]]
            ],
            vec![sym("ret"), sym("out")]
        ]
    ], vec![
        sym("routine"),
        "rt_w1d_sslot_ecb_str",
        vec![vec![sym("alg"), sym("i64")], vec![sym("hv"), sym("val")], vec![sym("blk"), sym("val")]],
        sym("val"),
        vec![
            sym("$x9"),
            vec![sym("wh"), vec![sym("val->i64"), sym("hv")], sym("wb"), vec![sym("val->i64"), sym("blk")]],
            vec![
                sym("$x11"),
                vec![sym("!="), vec![sym("and"), sym("wh"), 7], 0],
                vec![sym("call-void"), "rt_err_not_num"],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("$x11"),
                vec![sym("!="), vec![sym("and"), sym("wb"), 7], 2],
                vec![sym("call-void"), "rt_err_not_str"],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("$x11"),
                vec![sym("!="), vec![sym("$x6"), vec![sym("-"), sym("wb"), 2], 8], 16],
                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_sslot_bad"]],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("h"),
                    vec![sym("sar"), sym("wh"), 3],
                    sym("hp0"),
                    vec![sym("hp-get")],
                    sym("lim"),
                    vec![sym("hl-get")],
                    sym("nxt"),
                    vec![sym("+"), sym("hp0"), 40]
                ],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                        vec![sym("u<"), sym("nxt"), sym("hp0")],
                        vec![sym("u>"), sym("nxt"), sym("lim")]
                    ],
                    "rt_w1d_sslot_ecb_str_slow",
                    sym("alg"),
                    sym("h"),
                    sym("blk")
                ],
                vec![sym("hp-set"), sym("nxt")],
                vec![
                    sym("let"),
                    vec![vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("hp0")]]],
                    vec![sym("$x3"), sym("op"), 0, 10256, 8, 16, 32, 0],
                    vec![
                        sym("$x11"),
                        vec![
                            sym("<"),
                            vec![
                                sym("call"),
                                "rt_w1d_sslot_ecb_exec",
                                sym("alg"),
                                sym("h"),
                                vec![sym("+"), vec![sym("-"), sym("wb"), 2], 16],
                                vec![sym("+"), sym("hp0"), 16],
                                16
                            ],
                            0
                        ],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_sslot_bad"]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("hp0"), 2]]]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_b_secret_slot_aes256_ecb",
        vec![vec![sym("hv"), sym("val")], vec![sym("blk"), sym("val")]],
        sym("val"),
        vec![sym("tailcall"), "rt_w1d_sslot_ecb_str", 6, sym("hv"), sym("blk")]
    ]]
}

/// Zero-allocation FBIP `!u8-vec` SecretSlot ECB/HP & word builtins (`secret-slot-aes{128,256}-ecb-into`, `-ecb-u64`, `-hp-mask5`).
// local
fn xa_air_rt_w1d_sslot_ecb_into_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_sslot_ecb_into",
            vec![
                vec![sym("$x7"), sym("affine"), sym("alg")],
                vec![sym("dst"), sym("val")],
                vec![sym("hv"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("olenv"), sym("val")]
            ],
            sym("val"),
            vec![
                sym("$x9"),
                vec![
                    sym("dw"),
                    vec![sym("val->i64"), sym("dst")],
                    sym("sw"),
                    vec![sym("val->i64"), sym("src")],
                    sym("wh"),
                    vec![sym("val->i64"), sym("hv")],
                    sym("wo"),
                    vec![sym("val->i64"), sym("olenv")]
                ],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("dw"), 7], 5],
                        vec![sym("!="), vec![sym("and"), vec![sym("$x6"), sym("dw"), -5], 248], 248]
                    ],
                    "rt_w1d_err_not_u8v_val",
                    sym("dw")
                ],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("sw"), 7], 5],
                        vec![sym("!="), vec![sym("and"), vec![sym("$x6"), sym("sw"), -5], 248], 248]
                    ],
                    "rt_w1d_err_not_u8v_val",
                    sym("sw")
                ],
                vec![
                    sym("$x11"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wh"), sym("wo")], 7], 0],
                    vec![sym("call-void"), "rt_err_not_num"],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("h"),
                        vec![sym("sar"), sym("wh"), 3],
                        sym("olen"),
                        vec![sym("sar"), sym("wo"), 3],
                        sym("dlen"),
                        vec![sym("$x6"), sym("dw"), 3],
                        sym("slen"),
                        vec![sym("$x6"), sym("sw"), 3]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("and"), vec![sym("!="), sym("olen"), 5], vec![sym("!="), sym("olen"), 16]],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_sslot_bad"]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("$x16"),
                        vec![sym("or"), vec![sym("<"), sym("slen"), 16], vec![sym("<"), sym("dlen"), sym("olen")]],
                        "rt_prim_oob_val"
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("sb"),
                            vec![sym("tc-load"), sym("sandbox")],
                            sym("reuse"),
                            0,
                            sym("obj"),
                            0,
                            sym("dobj"),
                            vec![sym("-"), vec![sym("val->i64"), sym("dst")], 5]
                        ],
                        vec![
                            sym("$x15"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("affine"), 0],
                                vec![sym("!="), sym("sb"), 2],
                                vec![
                                    sym("or"),
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), vec![sym("tc-load"), sym("arena-base")], 0],
                                        vec![
                                            sym("and"),
                                            vec![sym("u>="), sym("dobj"), vec![sym("tc-load"), sym("nursery-start")]],
                                            vec![sym("u<"), sym("dobj"), vec![sym("tc-load"), sym("nursery-end")]]
                                        ]
                                    ],
                                    vec![sym("=="), vec![sym("call"), "rt_w1d_vec_writable", sym("dobj")], 1]
                                ]
                            ],
                            sym("reuse"),
                            1
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sb"), 2],
                            vec![
                                sym("call-void"),
                                "rt_w1d_sb_charge",
                                vec![
                                    sym("+"),
                                    4,
                                    vec![
                                        sym("$x13"),
                                        sym("reuse"),
                                        vec![sym("shr"), vec![sym("and"), vec![sym("+"), sym("dlen"), 23], -8], 6],
                                        0
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("reuse"), 1],
                            vec![sym("set!"), sym("obj"), vec![sym("-"), vec![sym("val->i64"), sym("dst")], 5]],
                            vec![
                                sym("$x9"),
                                vec![sym("total"), vec![sym("and"), vec![sym("+"), sym("dlen"), 23], -8]],
                                vec![sym("set!"), sym("obj"), vec![sym("call"), "rt_alloc", sym("total")]],
                                vec![
                                    sym("$x9"),
                                    vec![sym("dsrc"), vec![sym("-"), vec![sym("val->i64"), sym("dst")], 5]],
                                    vec![
                                        sym("memcpy"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 8]],
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("dsrc"), 8]],
                                        vec![sym("-"), sym("total"), 8]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("obj")],
                                        0,
                                        vec![sym("and"), vec![sym("$x6"), sym("dsrc"), 0], -5]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("res"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("obj"), 5]]]],
                            vec![
                                sym("$x11"),
                                vec![
                                    sym("<"),
                                    vec![
                                        sym("call"),
                                        "rt_w1d_sslot_ecb_exec",
                                        sym("alg"),
                                        sym("h"),
                                        vec![sym("+"), vec![sym("val->i64"), sym("src")], 11],
                                        vec![sym("+"), vec![sym("val->i64"), sym("res")], 11],
                                        sym("olen")
                                    ],
                                    0
                                ],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_sslot_bad"]],
                                vec![sym("ret"), vec![None]]
                            ],
                            vec![sym("ret"), sym("res")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_secret_slot_aes128_ecb_into",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("h"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("olen"), sym("val")]
            ],
            sym("val"),
            vec![sym("tailcall"), "rt_w1d_sslot_ecb_into", 0, 5, sym("dst"), sym("h"), sym("src"), sym("olen")]
        ],
        vec![
            sym("routine"),
            "rt_fbip_secret_slot_aes128_ecb_into",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("h"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("olen"), sym("val")]
            ],
            sym("val"),
            vec![sym("tailcall"), "rt_w1d_sslot_ecb_into", 1, 5, sym("dst"), sym("h"), sym("src"), sym("olen")]
        ],
        vec![
            sym("routine"),
            "rt_b_secret_slot_aes256_ecb_into",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("h"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("olen"), sym("val")]
            ],
            sym("val"),
            vec![sym("tailcall"), "rt_w1d_sslot_ecb_into", 0, 6, sym("dst"), sym("h"), sym("src"), sym("olen")]
        ],
        vec![
            sym("routine"),
            "rt_fbip_secret_slot_aes256_ecb_into",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("h"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("olen"), sym("val")]
            ],
            sym("val"),
            vec![sym("tailcall"), "rt_w1d_sslot_ecb_into", 1, 6, sym("dst"), sym("h"), sym("src"), sym("olen")]
        ],
        vec![
            sym("routine"),
            "rt_w1d_sslot_ecb_word",
            vec![
                vec![sym("mask5"), sym("i64")],
                vec![sym("hv"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("offv"), sym("val")]
            ],
            sym("val"),
            vec![
                sym("$x9"),
                vec![
                    sym("wh"),
                    vec![sym("val->i64"), sym("hv")],
                    sym("ws"),
                    vec![sym("val->i64"), sym("src")],
                    sym("wo"),
                    vec![sym("val->i64"), sym("offv")]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("!="), vec![sym("and"), vec![sym("or"), sym("wh"), sym("wo")], 7], 0],
                    vec![sym("call-void"), "rt_err_not_num"],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("tag"), vec![sym("and"), sym("ws"), 7], sym("slen"), 0, sym("sbase"), 0],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("tag"), 2],
                        vec![
                            sym("progn"),
                            vec![
                                sym("$x10"),
                                sym("slen"),
                                vec![sym("$x6"), vec![sym("-"), sym("ws"), 2], 8],
                                sym("sbase"),
                                vec![sym("+"), vec![sym("-"), sym("ws"), 2], 16]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("tag"), 5],
                                vec![sym("=="), vec![sym("and"), vec![sym("$x6"), sym("ws"), -5], 248], 248]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("$x10"),
                                    sym("slen"),
                                    vec![sym("$x6"), sym("ws"), 3],
                                    sym("sbase"),
                                    vec![sym("+"), sym("ws"), 11]
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_sslot_bad"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("h"), vec![sym("sar"), sym("wh"), 3], sym("off"), vec![sym("sar"), sym("wo"), 3]],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("or"),
                                vec![sym("<"), sym("off"), 0],
                                vec![sym("<"), sym("slen"), 16],
                                vec![sym(">"), sym("off"), vec![sym("-"), sym("slen"), 16]]
                            ],
                            "rt_prim_oob_val"
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![sym("call-void"), "rt_w1d_sb_charge", 4]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("out16"), sym("ptr"), vec![sym("alloca"), 16]]],
                            vec![sym("$x3"), sym("out16"), 0, 0, 8, 0],
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("rc"),
                                    vec![
                                        sym("call"),
                                        "rt_w1d_sslot_ecb_exec",
                                        5,
                                        sym("h"),
                                        vec![sym("+"), sym("sbase"), sym("off")],
                                        vec![sym("ptr->i64"), sym("out16")],
                                        vec![sym("$x12"), sym("mask5"), 5, 16]
                                    ],
                                    sym("w"),
                                    vec![sym("load"), sym("i64"), sym("out16"), 0]
                                ],
                                vec![sym("store-rel"), sym("i64"), sym("out16"), 0, 0],
                                vec![sym("store-rel"), sym("i64"), sym("out16"), 8, 0],
                                vec![sym("fence")],
                                vec![
                                    sym("$x11"),
                                    vec![sym("<"), sym("rc"), 0],
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_sslot_bad"]],
                                    vec![sym("ret"), vec![None]]
                                ],
                                vec![
                                    sym("$x12"),
                                    sym("mask5"),
                                    vec![
                                        sym("ret"),
                                        vec![sym("fix-word"), vec![sym("shl"), vec![sym("and"), sym("w"), 1099511627775], 3]]
                                    ],
                                    vec![sym("tailcall"), "rt_w1d_u64_to_val", sym("w")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_secret_slot_aes128_ecb_u64",
            vec![vec![sym("hv"), sym("val")], vec![sym("src"), sym("val")], vec![sym("offv"), sym("val")]],
            sym("val"),
            vec![sym("tailcall"), "rt_w1d_sslot_ecb_word", 0, sym("hv"), sym("src"), sym("offv")]
        ],
        vec![
            sym("routine"),
            "rt_b_secret_slot_aes128_hp_mask5",
            vec![vec![sym("hv"), sym("val")], vec![sym("src"), sym("val")], vec![sym("offv"), sym("val")]],
            sym("val"),
            vec![sym("tailcall"), "rt_w1d_sslot_ecb_word", 1, sym("hv"), sym("src"), sym("offv")]
        ]
    ]
}

/// Native fast stack-only HKDF-SHA256 expand and TLS 1.3 HKDF-Expand-Label string builtins.
// local
fn xa_air_rt_w1d_hkdf_builtins() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_hkdf_expand_slow",
            vec![vec![sym("prk"), sym("val")], vec![sym("info"), sym("val")], vec![sym("olen"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noinline")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("$x8"),
                    vec![
                        sym("p0"),
                        vec![sym("$x6"), vec![sym("-"), vec![sym("val->i64"), sym("prk")], 2], 8],
                        sym("i0"),
                        vec![sym("$x6"), vec![sym("-"), vec![sym("val->i64"), sym("info")], 2], 8]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_w1d_sb_charge",
                        vec![
                            sym("+"),
                            2,
                            vec![
                                sym("shr"),
                                vec![
                                    sym("+"),
                                    vec![sym("if"), vec![sym(">"), sym("p0"), 64], sym("p0"), 0],
                                    vec![sym("*"), vec![sym("shr"), vec![sym("+"), sym("olen"), 31], 5], vec![sym("+"), sym("i0"), 64]]
                                ],
                                6
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("olen")]],
                    vec![
                        sym("$x2"),
                        sym("pk"),
                        vec![sym("-"), vec![sym("val->i64"), sym("prk")], 2],
                        sym("ik"),
                        vec![sym("-"), vec![sym("val->i64"), sym("info")], 2]
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![
                        sym("<"),
                        vec![
                            sym("call"),
                            "rt_zc_hkdf_sha256_expand_raw",
                            vec![sym("+"), sym("pk"), 16],
                            vec![sym("$x6"), sym("pk"), 8],
                            vec![sym("+"), sym("ik"), 16],
                            vec![sym("$x6"), sym("ik"), 8],
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16],
                            sym("olen")
                        ],
                        0
                    ],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_hkdf_bad_arg"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![sym("ret"), sym("out")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_hkdf_sha256_expand",
            vec![vec![sym("prk"), sym("val")], vec![sym("info"), sym("val")], vec![sym("olenv"), sym("val")]],
            sym("val"),
            vec![
                sym("$x9"),
                vec![
                    sym("wp"),
                    vec![sym("val->i64"), sym("prk")],
                    sym("wi"),
                    vec![sym("val->i64"), sym("info")],
                    sym("wo"),
                    vec![sym("val->i64"), sym("olenv")]
                ],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wi"), 7], 2]
                    ],
                    "rt_w1d_err_not_str_val"
                ],
                vec![
                    sym("$x11"),
                    vec![sym("!="), vec![sym("and"), sym("wo"), 7], 0],
                    vec![sym("call-void"), "rt_err_not_num"],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("olen"), vec![sym("sar"), sym("wo"), 3]],
                    vec![
                        sym("$x11"),
                        vec![sym("or"), vec![sym("<"), sym("olen"), 0], vec![sym(">"), sym("olen"), 8160]],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_hkdf_bad_arg"]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("total"),
                            vec![sym("and"), vec![sym("+"), sym("olen"), 24], -8],
                            sym("hp0"),
                            vec![sym("hp-get")],
                            sym("nxt"),
                            vec![sym("+"), sym("hp0"), sym("total")]
                        ],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("or"),
                                vec![sym(">"), sym("olen"), 256],
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("u<"), sym("nxt"), sym("hp0")],
                                vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                            ],
                            "rt_w1d_hkdf_expand_slow",
                            sym("prk"),
                            sym("info"),
                            sym("olen")
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("hp0")]],
                                vec![sym("$x2"), sym("pk"), vec![sym("-"), sym("wp"), 2], sym("ik"), vec![sym("-"), sym("wi"), 2]]
                            ],
                            vec![
                                sym("$x3"),
                                sym("op"),
                                0,
                                vec![sym("or"), vec![sym("shl"), sym("total"), 8], 16],
                                8,
                                sym("olen"),
                                vec![sym("-"), sym("total"), 8],
                                0
                            ],
                            vec![
                                sym("$x11"),
                                vec![
                                    sym("<"),
                                    vec![
                                        sym("call"),
                                        "rt_zc_hkdf_sha256_expand_raw",
                                        vec![sym("+"), sym("pk"), 16],
                                        vec![sym("$x6"), sym("pk"), 8],
                                        vec![sym("+"), sym("ik"), 16],
                                        vec![sym("$x6"), sym("ik"), 8],
                                        vec![sym("+"), sym("hp0"), 16],
                                        sym("olen")
                                    ],
                                    0
                                ],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_hkdf_bad_arg"]],
                                vec![sym("ret"), vec![None]]
                            ],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("hp0"), 2]]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_hkdf_expand_label_slow",
            vec![
                vec![sym("sec"), sym("val")],
                vec![sym("lbl"), sym("val")],
                vec![sym("ctx"), sym("val")],
                vec![sym("olen"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noinline")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("$x8"),
                    vec![
                        sym("s0"),
                        vec![sym("$x6"), vec![sym("-"), vec![sym("val->i64"), sym("sec")], 2], 8],
                        sym("l0"),
                        vec![sym("$x6"), vec![sym("-"), vec![sym("val->i64"), sym("lbl")], 2], 8],
                        sym("c0"),
                        vec![sym("$x6"), vec![sym("-"), vec![sym("val->i64"), sym("ctx")], 2], 8]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_w1d_sb_charge",
                        vec![
                            sym("+"),
                            3,
                            vec![
                                sym("shr"),
                                vec![
                                    sym("+"),
                                    vec![sym("if"), vec![sym(">"), sym("s0"), 64], sym("s0"), 0],
                                    vec![
                                        sym("*"),
                                        vec![sym("shr"), vec![sym("+"), sym("olen"), 31], 5],
                                        vec![sym("+"), vec![sym("+"), sym("l0"), sym("c0")], 74]
                                    ]
                                ],
                                6
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("olen")]],
                    vec![sym("args"), sym("ptr"), vec![sym("alloca"), 64]],
                    vec![
                        sym("$x2"),
                        sym("sk"),
                        vec![sym("-"), vec![sym("val->i64"), sym("sec")], 2],
                        sym("lk"),
                        vec![sym("-"), vec![sym("val->i64"), sym("lbl")], 2],
                        sym("ck"),
                        vec![sym("-"), vec![sym("val->i64"), sym("ctx")], 2]
                    ]
                ],
                vec![
                    sym("$x3"),
                    sym("args"),
                    0,
                    vec![sym("+"), sym("sk"), 16],
                    8,
                    vec![sym("$x6"), sym("sk"), 8],
                    16,
                    vec![sym("+"), sym("lk"), 16],
                    24,
                    vec![sym("$x6"), sym("lk"), 8],
                    32,
                    vec![sym("+"), sym("ck"), 16],
                    40,
                    vec![sym("$x6"), sym("ck"), 8],
                    48,
                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16],
                    56,
                    sym("olen")
                ],
                vec![
                    sym("$x11"),
                    vec![sym("<"), vec![sym("call"), "rt_zc_hkdf_sha256_expand_label_raw", sym("args")], 0],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_hkdf_bad_arg"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![sym("ret"), sym("out")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_hkdf_sha256_expand_label",
            vec![
                vec![sym("sec"), sym("val")],
                vec![sym("lbl"), sym("val")],
                vec![sym("ctx"), sym("val")],
                vec![sym("olenv"), sym("val")]
            ],
            sym("val"),
            vec![
                sym("$x9"),
                vec![
                    sym("ws"),
                    vec![sym("val->i64"), sym("sec")],
                    sym("wl"),
                    vec![sym("val->i64"), sym("lbl")],
                    sym("wc"),
                    vec![sym("val->i64"), sym("ctx")],
                    sym("wo"),
                    vec![sym("val->i64"), sym("olenv")]
                ],
                vec![
                    sym("$x16"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("ws"), 7], 2],
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wl"), 7], 2],
                            vec![sym("!="), vec![sym("and"), sym("wc"), 7], 2]
                        ]
                    ],
                    "rt_w1d_err_not_str_val"
                ],
                vec![
                    sym("$x11"),
                    vec![sym("!="), vec![sym("and"), sym("wo"), 7], 0],
                    vec![sym("call-void"), "rt_err_not_num"],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("olen"),
                        vec![sym("sar"), sym("wo"), 3],
                        sym("sk"),
                        vec![sym("-"), sym("ws"), 2],
                        sym("lk"),
                        vec![sym("-"), sym("wl"), 2],
                        sym("ck"),
                        vec![sym("-"), sym("wc"), 2],
                        sym("llen"),
                        vec![sym("$x6"), sym("lk"), 8],
                        sym("clen"),
                        vec![sym("$x6"), sym("ck"), 8]
                    ],
                    vec![
                        sym("$x11"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("olen"), 0],
                            vec![sym(">"), sym("olen"), 8160],
                            vec![sym("<"), sym("llen"), 1],
                            vec![sym(">"), sym("llen"), 249],
                            vec![sym(">"), sym("clen"), 255]
                        ],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_hkdf_bad_arg"]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("total"),
                            vec![sym("and"), vec![sym("+"), sym("olen"), 24], -8],
                            sym("hp0"),
                            vec![sym("hp-get")],
                            sym("nxt"),
                            vec![sym("+"), sym("hp0"), sym("total")]
                        ],
                        vec![
                            sym("$x16"),
                            vec![
                                sym("or"),
                                vec![sym(">"), sym("olen"), 256],
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("u<"), sym("nxt"), sym("hp0")],
                                vec![sym("u>"), sym("nxt"), vec![sym("hl-get")]]
                            ],
                            "rt_w1d_hkdf_expand_label_slow",
                            sym("sec"),
                            sym("lbl"),
                            sym("ctx"),
                            sym("olen")
                        ],
                        vec![sym("hp-set"), sym("nxt")],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("hp0")]],
                                vec![sym("args"), sym("ptr"), vec![sym("alloca"), 64]]
                            ],
                            vec![
                                sym("$x3"),
                                sym("op"),
                                0,
                                vec![sym("or"), vec![sym("shl"), sym("total"), 8], 16],
                                8,
                                sym("olen"),
                                vec![sym("-"), sym("total"), 8],
                                0
                            ],
                            vec![
                                sym("$x3"),
                                sym("args"),
                                0,
                                vec![sym("+"), sym("sk"), 16],
                                8,
                                vec![sym("$x6"), sym("sk"), 8],
                                16,
                                vec![sym("+"), sym("lk"), 16],
                                24,
                                sym("llen"),
                                32,
                                vec![sym("+"), sym("ck"), 16],
                                40,
                                sym("clen"),
                                48,
                                vec![sym("+"), sym("hp0"), 16],
                                56,
                                sym("olen")
                            ],
                            vec![
                                sym("$x11"),
                                vec![sym("<"), vec![sym("call"), "rt_zc_hkdf_sha256_expand_label_raw", sym("args")], 0],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_hkdf_bad_arg"]],
                                vec![sym("ret"), vec![None]]
                            ],
                            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("hp0"), 2]]]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Eagerly parse a list of `(name params rets attrs src)` Alien-S v2 specs into AIR routine forms.
pub fn xa_air_rt_w1d_parse_one_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_air_rt_w1d_parse_one_loop(tail(xs), cons(head(xa_std_parse_lisp(nth(4, head(xs)))), acc))
    }
}

/// Wrap `(name params rets attrs src)` Alien-S v2 specs as lazy `'parse-one` routine shells preserving ABI headers.
pub fn xa_air_rt_w1d_parse_one_lazy_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let s = head(xs);
        let at = nth(3, s);
        let sh = if at.is_none() {
            vec![
                sym("routine"),
                nth(0, s),
                nth(1, s),
                sym("->"),
                nth(2, s),
                vec![sym("xa-lazy-rt"), sym("parse-one"), nth(4, s)]
            ]
        } else {
            vec![
                sym("routine"),
                nth(0, s),
                nth(1, s),
                sym("->"),
                nth(2, s),
                at,
                vec![sym("xa-lazy-rt"), sym("parse-one"), nth(4, s)]
            ]
        };
        xa_air_rt_w1d_parse_one_lazy_loop(tail(xs), cons(sh, acc))
    }
}

/// Readable lazy Alien-S v2 specs for keyed HMAC-SHA384 midstate builtins (`bytes-hmac-sha384-init`,
/// `bytes-hmac-sha384-mac`). Dispatches short messages (< 112 B) to fused inner+outer AVX-512VL on x86-64
/// (writing the 48-byte big-endian tag into the private stack `mblk` buffer) and otherwise uses AVX-512VL /
/// BMI2 / ARMv8.2 SHA-512 leaves with constant-time SW fallback.
// local
fn xa_air_rt_w1d_hmac384_specs() -> Val {
    vec![
        vec![
            "rt_w1d_sha512_blks_fl",
            vec![
                vec![sym("st"), sym("ptr")],
                vec![sym("blk"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("fl"), sym("i64")],
                vec![sym("kp"), sym("i64")]
            ],
            None,
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_sha512_blks_fl\" ((st ptr) (blk i64) (n i64) (fl i64) (kp i64)) -> () (attrs noguard)\n        (if (!= (and fl 4) 0) (if (== (call \"rt_sha512_blocks_avx512\" (ptr->i64 st) blk n kp) 1) (ret)))\n        (if (!= (and fl 2) 0) (if (== (call \"rt_sha512_blocks_hw\" (ptr->i64 st) blk n kp) 1) (ret)))\n        (call-void \"rt_w1d_sha512_blocks\" st blk n))"
        ],
        vec![
            "rt_w1d_hmac_sha384_bad_st",
            None,
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            "(routine \"rt_w1d_hmac_sha384_bad_st\" () -> (val) (attrs noguard noreturn)\n        (call-void \"rt_fatal_str\" (data \"rt_d_hmac_sha384_bad_st\")) (ret (nil)))"
        ],
        vec![
            "rt_w1d_hmac_sha384_init_impl",
            vec![vec![sym("key"), sym("val")]],
            vec![sym("val")],
            None,
            "(routine \"rt_w1d_hmac_sha384_init_impl\" ((key val)) -> (val)\n        (let ((wk i64 (val->i64 key)))\n          (if (!= (and wk 7) 2) (tailcall \"rt_w1d_err_not_str_val\"))\n          (let* ((hp0 i64 (hp-get)) (lim i64 (hl-get)) (nxt i64 (+ hp0 152)))\n            (let ((out val (nil)))\n              (if (or (== (tc-load sandbox) 2) (!= (tc-load arena-depth) 0) (u< nxt hp0) (u> nxt lim))\n                (progn\n                  (if (== (tc-load sandbox) 2)\n                    (let* ((k0 i64 (load i64 (i64->ptr (- wk 2)) 8)))\n                      (call-void \"rt_w1d_sb_charge\" (+ 2 (shr (select (> k0 128) k0 0) 7)))))\n                  (set! out (call \"rt_str_alloc\" 128)))\n                (progn\n                  (hp-set nxt)\n                  (store i64 (i64->ptr hp0) 0 38928) (store i64 (i64->ptr hp0) 8 128) (store i64 (i64->ptr hp0) 144 0)\n                  (set! out (i64->val (or hp0 2)))))\n              (let* ((scr ptr (alloca 256))\n                     (iv ptr (i64->ptr (val->i64 (data \"rt_d_sha384_iv\"))))\n                     (hcp ptr (i64->ptr (val->i64 (data \"rt_d_hmac_consts\"))))\n                     (ok i64 (- (val->i64 key) 2)) (kp i64 (+ ok 16)) (klen i64 (load i64 (i64->ptr ok) 8))\n                     (oo i64 (- (val->i64 out) 2)) (ip_c i64 (load i64 hcp 0)) (op_c i64 (load i64 hcp 16)) (j i64 0)\n                     (outp ptr (i64->ptr (+ oo 16))))\n                (memset scr (trunc i8 0) 128)\n                (if (> klen 128)\n                  (call-void \"rt_w1d_sha512_raw\" kp klen (ptr->i64 scr) 48)\n                  (if (> klen 0) (memcpy scr (i64->ptr kp) klen)))\n                (while (< j 128)\n                  (let ((kw i64 (load i64 scr j)))\n                    (store i64 (ptr+ scr 128) j (xor kw op_c))\n                    (store i64 scr j (xor kw ip_c)))\n                  (set! j (+ j 8)))\n                (memcpy outp iv 64)\n                (memcpy (ptr+ outp 64) iv 64)\n                (call-void \"rt_w1d_sha512_blocks\" outp (ptr->i64 scr) 1)\n                (call-void \"rt_w1d_sha512_blocks\" (ptr+ outp 64) (+ (ptr->i64 scr) 128) 1)\n                (call-void \"rt_w1d_aead_zero_buf\" scr 256)\n                (ret out))))))"
        ],
        vec![
            "rt_w1d_hmac_sha384_mac_raw",
            vec![
                vec![sym("stp"), sym("i64")],
                vec![sym("mp"), sym("i64")],
                vec![sym("mlen"), sym("i64")],
                vec![sym("out_obj"), sym("i64")]
            ],
            vec![sym("val")],
            None,
            "(routine \"rt_w1d_hmac_sha384_mac_raw\" ((stp i64) (mp i64) (mlen i64) (out_obj i64)) -> (val)\n        (let* ((f0 i64 (load i64 (i64->ptr (val->i64 (data \"rt_d_sha512_hw_flags\"))) 0))\n               (fl i64 (if (!= f0 0) f0 (call \"rt_w1d_sha512_hw_flags\")))\n               (scr ptr (alloca 320)) (mblk ptr (ptr+ scr 64)) (sptr ptr (i64->ptr stp))\n               (kp i64 (val->i64 (data \"rt_d_sha512_k\"))) (pos i64 0) (wipe_n i64 192))\n          (impl\n            (x86-64\n              (if (and (< mlen 112) (!= (and fl 4) 0))\n                (let ((mptr ptr (i64->ptr mp)) (op ptr (i64->ptr (+ out_obj 16))))\n                  (if (== mlen 64)\n                    (progn\n                      (vstore (vec i8 16) mblk 0 (vload (vec i8 16) mptr 0))\n                      (vstore (vec i8 16) mblk 16 (vload (vec i8 16) mptr 16))\n                      (vstore (vec i8 16) mblk 32 (vload (vec i8 16) mptr 32))\n                      (vstore (vec i8 16) mblk 48 (vload (vec i8 16) mptr 48))\n                      (store i64 mblk 64 128) (store i64 mblk 72 0) (store i64 mblk 80 0) (store i64 mblk 88 0)\n                      (store i64 mblk 96 0) (store i64 mblk 104 0) (store i64 mblk 112 0) (store i64 mblk 120 (bswap64 1536)))\n                    (progn\n                      (if (> mlen 0) (memcpy mblk mptr mlen))\n                      (memset (ptr+ mblk mlen) (trunc i8 0) (- 112 mlen))\n                      (store i8 mblk mlen (trunc i8 128))\n                      (store i64 mblk 112 0)\n                      (store i64 mblk 120 (bswap64 (shl (+ mlen 128) 3)))))\n                  (call \"rt_sha512_blocks_avx512\" stp (ptr->i64 mblk) -1 kp)\n                  (store i64 op 0 (load i64 mblk 0)) (store i64 op 8 (load i64 mblk 8))\n                  (store i64 op 16 (load i64 mblk 16)) (store i64 op 24 (load i64 mblk 24))\n                  (store i64 op 32 (load i64 mblk 32)) (store i64 op 40 (load i64 mblk 40))\n                  (call-void \"rt_w1d_aead_zero_buf\" mblk 128)\n                  (ret (i64->val (or out_obj 2))))))\n            (portable (progn)))\n          (memcpy scr sptr 64)\n          (if (>= mlen 128)\n            (let ((nb i64 (shr mlen 7)))\n              (call-void \"rt_w1d_sha512_blks_fl\" scr mp nb fl kp)\n              (set! pos (shl nb 7))))\n          (let* ((rem i64 (- mlen pos)) (mptr ptr (i64->ptr (+ mp pos)))\n                 (tot i64 (+ mlen 128)) (hi_b i64 (bswap64 (shr tot 61))) (lo_b i64 (bswap64 (shl tot 3)))\n                 (nb i64 (if (< rem 112) 1 2)) (bo i64 (if (< rem 112) 112 240)))\n            (if (== nb 2) (set! wipe_n 320))\n            (memset mblk (trunc i8 0) (shl nb 7))\n            (if (> rem 0) (memcpy mblk mptr rem))\n            (store i8 mblk rem (trunc i8 128))\n            (store i64 mblk bo hi_b)\n            (store i64 mblk (+ bo 8) lo_b)\n            (call-void \"rt_w1d_sha512_blks_fl\" scr (ptr->i64 mblk) nb fl kp))\n          (memset mblk (trunc i8 0) 128)\n          (let ((i i64 0))\n            (while (< i 48)\n              (store i64 mblk i (bswap64 (load i64 scr i)))\n              (set! i (+ i 8))))\n          (store i8 mblk 48 (trunc i8 128))\n          (store i64 mblk 120 (bswap64 1408))\n          (memcpy scr (ptr+ sptr 64) 64)\n          (call-void \"rt_w1d_sha512_blks_fl\" scr (ptr->i64 mblk) 1 fl kp)\n          (let ((i i64 0))\n            (while (< i 48)\n              (store i64 (i64->ptr (+ out_obj 16)) i (bswap64 (load i64 scr i)))\n              (set! i (+ i 8))))\n          (call-void \"rt_w1d_aead_zero_buf\" scr wipe_n)\n          (ret (i64->val (or out_obj 2)))))"
        ],
        vec![
            "rt_w1d_hmac_sha384_mac_impl",
            vec![vec![sym("state128"), sym("val")], vec![sym("msg"), sym("val")]],
            vec![sym("val")],
            None,
            "(routine \"rt_w1d_hmac_sha384_mac_impl\" ((state128 val) (msg val)) -> (val)\n        (let ((ws i64 (val->i64 state128)) (wm i64 (val->i64 msg)))\n          (if (or (!= (and ws 7) 2) (!= (and wm 7) 2)) (tailcall \"rt_w1d_err_not_str_val\"))\n          (if (!= (load i64 (i64->ptr (- ws 2)) 8) 128) (tailcall \"rt_w1d_hmac_sha384_bad_st\"))\n          (let* ((hp0 i64 (hp-get)) (lim i64 (hl-get)) (nxt i64 (+ hp0 72)))\n            (let ((out val (nil)))\n              (if (or (== (tc-load sandbox) 2) (!= (tc-load arena-depth) 0) (u< nxt hp0) (u> nxt lim))\n                (progn\n                  (if (== (tc-load sandbox) 2)\n                    (call-void \"rt_w1d_sb_charge\" (+ 2 (shr (load i64 (i64->ptr (- wm 2)) 8) 7))))\n                  (set! out (call \"rt_str_alloc\" 48)))\n                (progn\n                  (hp-set nxt)\n                  (store i64 (i64->ptr hp0) 0 18448) (store i64 (i64->ptr hp0) 8 48) (store i64 (i64->ptr hp0) 64 0)\n                  (set! out (i64->val (or hp0 2)))))\n              (let* ((os i64 (- (val->i64 state128) 2)) (om i64 (- (val->i64 msg) 2)) (oo i64 (- (val->i64 out) 2)))\n                (tailcall \"rt_w1d_hmac_sha384_mac_raw\" (+ os 16) (+ om 16) (load i64 (i64->ptr om) 8) oo))))))"
        ]
    ]
}

/// Thin builtin entry wrappers for `bytes-hmac-sha384-{init,mac}` forwarding to lazy `'parse-one` implementations.
// local
fn xa_air_rt_w1d_hmac384_entries() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_bytes_hmac_sha384_init",
            vec![vec![sym("key"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_w1d_hmac_sha384_init_impl", sym("key")]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_hmac_sha384_mac",
            vec![vec![sym("state128"), sym("val")], vec![sym("msg"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_w1d_hmac_sha384_mac_impl", sym("state128"), sym("msg")]
        ]
    ]
}

/// Unexpanded compact keyed HMAC-SHA256, SHA-256 midstate, QUIC 1-RTT, SecretSlot ECB & HKDF routine list.
// local
fn xa_air_rt_w1d_hmac_raw() -> Val {
    xa_air_rt_w1d_concat(
        vec![
            xa_air_rt_w1d_hmac_init_raw_routine(),
            xa_air_rt_w1d_hmac_init_builtin(),
            xa_air_rt_w1d_hmac_mac_raw_routine(),
            xa_air_rt_w1d_hmac_mac_builtin(),
            xa_air_rt_w1d_hmac384_entries(),
            xa_air_rt_w1d_sha256_midstate_routines(),
            xa_air_rt_w1d_sha256_from_mid_raw_routine(),
            xa_air_rt_w1d_sha256_from_mid_builtin(),
            xa_air_rt_w1d_sha256_slice_builtin(),
            xa_air_rt_w1d_sslot_quic_cache(),
            xa_air_rt_w1d_sslot_quic_ops(),
            xa_air_rt_w1d_sslot_quic_seal_exec(),
            xa_air_rt_w1d_sslot_quic_seal_into(),
            xa_air_rt_w1d_sslot_quic_open_exec(),
            xa_air_rt_w1d_sslot_quic_open_into(),
            xa_air_rt_w1d_sslot_ecb_routines(),
            xa_air_rt_w1d_sslot_ecb_into_routines(),
            xa_air_rt_w1d_hkdf_builtins()
        ]
    )
}

/// Complete keyed HMAC-SHA256, HMAC-SHA384, SHA-256 midstate, QUIC 1-RTT, SecretSlot ECB & HKDF routine list (eagerly expanded).
pub fn xa_air_rt_w1d_hmac_routines() -> Val {
    xa_append_fast(
        xa_air_rt_w1n_expand_list(xa_air_rt_w1d_hmac_raw(), None, xa_air_rt_w1n_stmpl(), None),
        xa_air_rt_w1d_parse_one_loop(xa_air_rt_w1d_hmac384_specs(), None)
    )
}

/// Lazy keyed HMAC-SHA256, HMAC-SHA384, SHA-256 midstate, QUIC 1-RTT, SecretSlot ECB & HKDF routine list (expanded on demand).
pub fn xa_air_rt_w1d_hmac_routines_lazy() -> Val {
    xa_append_fast(
        xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_hmac_raw(), sym("w2p"), None, None),
        xa_air_rt_w1d_parse_one_lazy_loop(xa_air_rt_w1d_hmac384_specs(), None)
    )
}

