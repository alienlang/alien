// [Alien pure view (rust) | 17 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }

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

/// Compact constant-time 80-round FIPS 180-4 SHA-1 multi-block SW fallback compressor `rt_w1d_sha1_compress`.
// local
fn xa_air_rt_w1d_sha1_compress_routine() -> Val {
    vec![sym("routine"), "rt_w1d_sha1_compress", vec![
        vec![sym("st"), sym("ptr")],
        vec![sym("$x7"), sym("blk"), sym("nblks")],
        vec![sym("wp"), sym("ptr")]
    ], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![
        sym("let"),
        vec![
            vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("blk")]],
            vec![sym("rem"), sym("i64"), sym("nblks")]
        ],
        vec![
            sym("while"),
            vec![sym(">"), sym("rem"), 0],
            vec![
                sym("$x9"),
                vec![
                    sym("a"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 0]],
                    sym("b"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 4]],
                    sym("c"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 8]],
                    sym("d"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 12]],
                    sym("e"),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 16]],
                    sym("rnd"),
                    0
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("rnd"), 80],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("s"),
                            vec![sym("and"), sym("rnd"), 15],
                            sym("s4"),
                            vec![sym("shl"), sym("s"), 2],
                            sym("w"),
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("rnd"), 16],
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("bp"), sym("s4")]]
                                ],
                                vec![
                                    sym("rotr32"),
                                    vec![
                                        sym("xor"),
                                        vec![
                                            sym("xor"),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i32"),
                                                    sym("wp"),
                                                    vec![sym("shl"), vec![sym("and"), vec![sym("+"), sym("s"), 13], 15], 2]
                                                ]
                                            ],
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i32"),
                                                    sym("wp"),
                                                    vec![sym("shl"), vec![sym("and"), vec![sym("+"), sym("s"), 8], 15], 2]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("xor"),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i32"),
                                                    sym("wp"),
                                                    vec![sym("shl"), vec![sym("and"), vec![sym("+"), sym("s"), 2], 15], 2]
                                                ]
                                            ],
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("wp"), sym("s4")]]
                                        ]
                                    ],
                                    31
                                ]
                            ],
                            sym("f"),
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("rnd"), 20],
                                vec![sym("xor"), sym("d"), vec![sym("and"), sym("b"), vec![sym("xor"), sym("c"), sym("d")]]],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("rnd"), 40],
                                    vec![sym("xor"), sym("b"), vec![sym("xor"), sym("c"), sym("d")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("rnd"), 60],
                                        vec![
                                            sym("or"),
                                            vec![sym("and"), sym("b"), sym("c")],
                                            vec![sym("and"), sym("d"), vec![sym("or"), sym("b"), sym("c")]]
                                        ],
                                        vec![sym("xor"), sym("b"), vec![sym("xor"), sym("c"), sym("d")]]
                                    ]
                                ]
                            ],
                            sym("k"),
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("rnd"), 20],
                                1518500249,
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("rnd"), 40],
                                    1859775393,
                                    vec![sym("if"), vec![sym("<"), sym("rnd"), 60], -1894007588, -899497514]
                                ]
                            ],
                            sym("t0"),
                            vec![
                                sym("+"),
                                vec![
                                    sym("+"),
                                    vec![sym("+"), sym("e"), vec![sym("rotr32"), sym("a"), 27]],
                                    vec![sym("+"), sym("f"), sym("k")]
                                ],
                                sym("w")
                            ]
                        ],
                        vec![sym("store"), sym("i32"), sym("wp"), sym("s4"), vec![sym("trunc"), sym("i32"), sym("w")]],
                        vec![
                            sym("$x10"),
                            sym("e"),
                            sym("d"),
                            sym("d"),
                            sym("c"),
                            sym("c"),
                            vec![sym("rotr32"), sym("b"), 2],
                            sym("b"),
                            sym("a"),
                            sym("a"),
                            sym("t0")
                        ],
                        vec![sym("$x23"), sym("rnd"), 1]
                    ]
                ],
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
                vec![sym("$x24"), sym("rem"), 1]
            ]
        ]
    ]]
}

/// SHA-1 block-zero helper, HW leaf stub, raw driver and `bytes-sha1` builtin entrypoint.
// local
fn xa_air_rt_w1d_sha1_hash_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_sha1_blocks_shani",
            vec![vec![sym("st"), sym("ptr")], vec![sym("$x7"), sym("blk"), sym("nblks")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline"), sym("hw-sha1")],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_w1d_sha1_zero64",
            vec![vec![sym("p"), sym("ptr")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("$x3"), sym("p"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0, 56, 0]
        ],
        vec![
            sym("routine"),
            "rt_w1d_sha1_raw",
            vec![vec![sym("$x7"), sym("mp"), sym("mlen"), sym("op")]],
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
                    vec![sym("shani"), sym("i64"), vec![sym("call"), "rt_w1d_sha256_hw_flag"]],
                    vec![sym("scr"), sym("ptr"), vec![sym("alloca"), 224]],
                    vec![sym("st"), sym("ptr"), sym("scr")],
                    vec![sym("wp"), sym("ptr"), vec![sym("ptr+"), sym("scr"), 24]],
                    vec![sym("blk"), sym("ptr"), vec![sym("ptr+"), sym("scr"), 88]],
                    vec![
                        sym("$x2"),
                        sym("nfull"),
                        vec![sym("shr"), sym("mlen"), 6],
                        sym("rem"),
                        vec![sym("and"), sym("mlen"), 63]
                    ]
                ],
                vec![
                    sym("$x3"),
                    sym("st"),
                    0,
                    vec![sym("load"), sym("i64"), sym("iv"), 0],
                    8,
                    vec![sym("load"), sym("i64"), sym("iv"), 8]
                ],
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
                vec![sym("$x4"), sym("blk"), sym("rem"), 128],
                vec![
                    sym("$x9"),
                    vec![sym("nb"), vec![sym("if"), vec![sym(">="), sym("rem"), 56], 2, 1]],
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
                        vec![sym("$x3"), sym("st"), 0, 0, 8, 0, 16, 0],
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
                sym("$x9"),
                vec![sym("wd"), vec![sym("val->i64"), sym("data")]],
                vec![
                    sym("$x11"),
                    vec![sym("!="), vec![sym("and"), sym("wd"), 7], 2],
                    vec![sym("call-void"), "rt_err_not_str"],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![
                        sym("call-void"),
                        "rt_w1d_sb_charge",
                        vec![sym("+"), 1, vec![sym("shr"), vec![sym("$x6"), vec![sym("-"), sym("wd"), 2], 8], 6]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", 20]],
                        vec![
                            sym("$x2"),
                            sym("od"),
                            vec![sym("-"), vec![sym("val->i64"), sym("data")], 2],
                            sym("oo"),
                            vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]
                        ]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_w1d_sha1_raw",
                        vec![sym("+"), sym("od"), 16],
                        vec![sym("$x6"), sym("od"), 8],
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
    vec![vec![sym("routine"), "rt_w1d_hmac_sha1_raw", vec![vec![sym("$x7"), sym("kp"), sym("klen"), sym("mp"), sym("mlen"), sym("op")]], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![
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
                sym("$x2"),
                sym("shani"),
                vec![sym("call"), "rt_w1d_sha256_hw_flag"],
                sym("ip_c"),
                vec![sym("load"), sym("i64"), sym("hcp"), 0],
                sym("op_c"),
                vec![sym("load"), sym("i64"), sym("hcp"), 16]
            ],
            vec![sym("scr"), sym("ptr"), vec![sym("alloca"), 408]],
            vec![sym("st"), sym("ptr"), sym("scr")],
            vec![sym("wp"), sym("ptr"), vec![sym("ptr+"), sym("scr"), 24]],
            vec![sym("ipad"), sym("ptr"), vec![sym("ptr+"), sym("scr"), 88]],
            vec![sym("blk"), sym("ptr"), vec![sym("ptr+"), sym("scr"), 152]],
            vec![sym("opad"), sym("ptr"), vec![sym("ptr+"), sym("scr"), 280]],
            vec![sym("oblk"), sym("ptr"), vec![sym("ptr+"), sym("scr"), 344]],
            vec![
                sym("$x2"),
                sym("nfull"),
                vec![sym("shr"), sym("mlen"), 6],
                sym("rem"),
                vec![sym("and"), sym("mlen"), 63],
                sym("j"),
                0
            ]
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
                sym("$x9"),
                vec![sym("kw"), vec![sym("load"), sym("i64"), sym("ipad"), sym("j")]],
                vec![sym("store"), sym("i64"), sym("opad"), sym("j"), vec![sym("xor"), sym("kw"), sym("op_c")]],
                vec![sym("store"), sym("i64"), sym("ipad"), sym("j"), vec![sym("xor"), sym("kw"), sym("ip_c")]]
            ],
            vec![sym("$x23"), sym("j"), 8]
        ],
        vec![
            sym("$x3"),
            sym("st"),
            0,
            vec![sym("load"), sym("i64"), sym("iv"), 0],
            8,
            vec![sym("load"), sym("i64"), sym("iv"), 8]
        ],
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
        vec![sym("$x4"), sym("blk"), sym("rem"), 128],
        vec![
            sym("$x9"),
            vec![sym("nb"), vec![sym("if"), vec![sym(">="), sym("rem"), 56], 2, 1]],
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
                    sym("$x13"),
                    sym("nfull"),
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
        vec![sym("$x4"), sym("oblk"), 20, 128],
        vec![sym("store"), sym("i64"), sym("oblk"), 56, vec![sym("bswap64"), 672]],
        vec![
            sym("$x3"),
            sym("st"),
            0,
            vec![sym("load"), sym("i64"), sym("iv"), 0],
            8,
            vec![sym("load"), sym("i64"), sym("iv"), 8]
        ],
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
                vec![sym("$x3"), sym("st"), 0, 0, 8, 0, 16, 0],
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
    ]], vec![
        sym("routine"),
        "rt_b_bytes_hmac_sha1",
        vec![vec![sym("key"), sym("val")], vec![sym("msg"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("$x9"),
            vec![sym("wk"), vec![sym("val->i64"), sym("key")], sym("wm"), vec![sym("val->i64"), sym("msg")]],
            vec![
                sym("$x11"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), sym("wk"), 7], 2],
                    vec![sym("!="), vec![sym("and"), sym("wm"), 7], 2]
                ],
                vec![sym("call-void"), "rt_err_not_str"],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![
                    sym("$x8"),
                    vec![
                        sym("klen0"),
                        vec![sym("$x6"), vec![sym("-"), sym("wk"), 2], 8],
                        sym("mlen0"),
                        vec![sym("$x6"), vec![sym("-"), sym("wm"), 2], 8],
                        sym("kcost"),
                        vec![sym("select"), vec![sym(">"), sym("klen0"), 64], sym("klen0"), 0]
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
                    vec![
                        sym("$x2"),
                        sym("ok"),
                        vec![sym("-"), vec![sym("val->i64"), sym("key")], 2],
                        sym("om"),
                        vec![sym("-"), vec![sym("val->i64"), sym("msg")], 2],
                        sym("oo"),
                        vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]
                    ]
                ],
                vec![
                    sym("call-void"),
                    "rt_w1d_hmac_sha1_raw",
                    vec![sym("+"), sym("ok"), 16],
                    vec![sym("$x6"), sym("ok"), 8],
                    vec![sym("+"), sym("om"), 16],
                    vec![sym("$x6"), sym("om"), 8],
                    vec![sym("+"), sym("oo"), 16]
                ],
                vec![sym("ret"), sym("out")]
            ]
        ]
    ]]
}

/// Generated routine `rt_w1d_aes_dec_planes(rkp, nr, pl)`: constant-time 4-block bitsliced AES decryption in place.
// local
fn xa_air_rt_w1d_aes_dec_planes_routine() -> Val {
    vec![sym("routine"), "rt_w1d_aes_dec_planes", vec![vec![sym("rkp"), sym("ptr")], vec![sym("nr"), sym("i64")], vec![sym("pl"), sym("ptr")]], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![sym("let*"), vec![
        vec![sym("top"), sym("i64"), vec![sym("shl"), sym("nr"), 6]],
        vec![sym("r"), sym("i64"), vec![sym("-"), sym("nr"), 1]]
    ], vec![
        sym("store"),
        sym("i64"),
        sym("pl"),
        0,
        vec![
            sym("xor"),
            vec![sym("load"), sym("i64"), sym("pl"), 0],
            vec![sym("load"), sym("i64"), sym("rkp"), sym("top")]
        ]
    ], vec![
        sym("store"),
        sym("i64"),
        sym("pl"),
        8,
        vec![
            sym("xor"),
            vec![sym("load"), sym("i64"), sym("pl"), 8],
            vec![sym("load"), sym("i64"), sym("rkp"), vec![sym("+"), sym("top"), 8]]
        ]
    ], vec![
        sym("store"),
        sym("i64"),
        sym("pl"),
        16,
        vec![
            sym("xor"),
            vec![sym("load"), sym("i64"), sym("pl"), 16],
            vec![sym("load"), sym("i64"), sym("rkp"), vec![sym("+"), sym("top"), 16]]
        ]
    ], vec![
        sym("store"),
        sym("i64"),
        sym("pl"),
        24,
        vec![
            sym("xor"),
            vec![sym("load"), sym("i64"), sym("pl"), 24],
            vec![sym("load"), sym("i64"), sym("rkp"), vec![sym("+"), sym("top"), 24]]
        ]
    ], vec![
        sym("store"),
        sym("i64"),
        sym("pl"),
        32,
        vec![
            sym("xor"),
            vec![sym("load"), sym("i64"), sym("pl"), 32],
            vec![sym("load"), sym("i64"), sym("rkp"), vec![sym("+"), sym("top"), 32]]
        ]
    ], vec![
        sym("store"),
        sym("i64"),
        sym("pl"),
        40,
        vec![
            sym("xor"),
            vec![sym("load"), sym("i64"), sym("pl"), 40],
            vec![sym("load"), sym("i64"), sym("rkp"), vec![sym("+"), sym("top"), 40]]
        ]
    ], vec![
        sym("store"),
        sym("i64"),
        sym("pl"),
        48,
        vec![
            sym("xor"),
            vec![sym("load"), sym("i64"), sym("pl"), 48],
            vec![sym("load"), sym("i64"), sym("rkp"), vec![sym("+"), sym("top"), 48]]
        ]
    ], vec![
        sym("store"),
        sym("i64"),
        sym("pl"),
        56,
        vec![
            sym("xor"),
            vec![sym("load"), sym("i64"), sym("pl"), 56],
            vec![sym("load"), sym("i64"), sym("rkp"), vec![sym("+"), sym("top"), 56]]
        ]
    ], vec![sym("while"), vec![sym(">="), sym("r"), 0], vec![
        sym("let*"),
        cons(
            vec![sym("ro"), sym("i64"), vec![sym("shl"), sym("r"), 6]],
            xa_air_rt_w1d_aes_plane_binds("q", 1, 0, None)
        ),
        vec![
            sym("store"),
            sym("i64"),
            sym("pl"),
            0,
            vec![sym("xor"), vec![sym("xor"), sym("q7"), sym("q5")], vec![sym("xor"), sym("q2"), -1]]
        ],
        vec![
            sym("store"),
            sym("i64"),
            sym("pl"),
            8,
            vec![sym("xor"), vec![sym("xor"), sym("q0"), sym("q6")], sym("q3")]
        ],
        vec![
            sym("store"),
            sym("i64"),
            sym("pl"),
            16,
            vec![sym("xor"), vec![sym("xor"), sym("q1"), sym("q7")], vec![sym("xor"), sym("q4"), -1]]
        ],
        vec![
            sym("store"),
            sym("i64"),
            sym("pl"),
            24,
            vec![sym("xor"), vec![sym("xor"), sym("q2"), sym("q0")], sym("q5")]
        ],
        vec![
            sym("store"),
            sym("i64"),
            sym("pl"),
            32,
            vec![sym("xor"), vec![sym("xor"), sym("q3"), sym("q1")], sym("q6")]
        ],
        vec![
            sym("store"),
            sym("i64"),
            sym("pl"),
            40,
            vec![sym("xor"), vec![sym("xor"), sym("q4"), sym("q2")], sym("q7")]
        ],
        vec![
            sym("store"),
            sym("i64"),
            sym("pl"),
            48,
            vec![sym("xor"), vec![sym("xor"), sym("q5"), sym("q3")], sym("q0")]
        ],
        vec![
            sym("store"),
            sym("i64"),
            sym("pl"),
            56,
            vec![sym("xor"), vec![sym("xor"), sym("q6"), sym("q4")], sym("q1")]
        ],
        vec![sym("call-void"), "rt_w1d_aes_bp_sbox_planes", sym("pl"), -1],
        vec![
            sym("let*"),
            vec![
                vec![sym("s0"), sym("i64"), vec![sym("load"), sym("i64"), sym("pl"), 0]],
                vec![sym("s1"), sym("i64"), vec![sym("load"), sym("i64"), sym("pl"), 8]],
                vec![sym("s2"), sym("i64"), vec![sym("load"), sym("i64"), sym("pl"), 16]],
                vec![sym("s3"), sym("i64"), vec![sym("load"), sym("i64"), sym("pl"), 24]],
                vec![sym("s4"), sym("i64"), vec![sym("load"), sym("i64"), sym("pl"), 32]],
                vec![sym("s5"), sym("i64"), vec![sym("load"), sym("i64"), sym("pl"), 40]],
                vec![sym("s6"), sym("i64"), vec![sym("load"), sym("i64"), sym("pl"), 48]],
                vec![sym("s7"), sym("i64"), vec![sym("load"), sym("i64"), sym("pl"), 56]],
                vec![
                    sym("c0"),
                    sym("i64"),
                    vec![
                        sym("xor"),
                        vec![sym("xor"), vec![sym("xor"), sym("s7"), sym("s5")], vec![sym("xor"), sym("s2"), -1]],
                        vec![sym("load"), sym("i64"), sym("rkp"), sym("ro")]
                    ]
                ],
                vec![
                    sym("c1"),
                    sym("i64"),
                    vec![
                        sym("xor"),
                        vec![sym("xor"), vec![sym("xor"), sym("s0"), sym("s6")], sym("s3")],
                        vec![sym("load"), sym("i64"), sym("rkp"), vec![sym("+"), sym("ro"), 8]]
                    ]
                ],
                vec![
                    sym("c2"),
                    sym("i64"),
                    vec![
                        sym("xor"),
                        vec![sym("xor"), vec![sym("xor"), sym("s1"), sym("s7")], vec![sym("xor"), sym("s4"), -1]],
                        vec![sym("load"), sym("i64"), sym("rkp"), vec![sym("+"), sym("ro"), 16]]
                    ]
                ],
                vec![
                    sym("c3"),
                    sym("i64"),
                    vec![
                        sym("xor"),
                        vec![sym("xor"), vec![sym("xor"), sym("s2"), sym("s0")], sym("s5")],
                        vec![sym("load"), sym("i64"), sym("rkp"), vec![sym("+"), sym("ro"), 24]]
                    ]
                ],
                vec![
                    sym("c4"),
                    sym("i64"),
                    vec![
                        sym("xor"),
                        vec![sym("xor"), vec![sym("xor"), sym("s3"), sym("s1")], sym("s6")],
                        vec![sym("load"), sym("i64"), sym("rkp"), vec![sym("+"), sym("ro"), 32]]
                    ]
                ],
                vec![
                    sym("c5"),
                    sym("i64"),
                    vec![
                        sym("xor"),
                        vec![sym("xor"), vec![sym("xor"), sym("s4"), sym("s2")], sym("s7")],
                        vec![sym("load"), sym("i64"), sym("rkp"), vec![sym("+"), sym("ro"), 40]]
                    ]
                ],
                vec![
                    sym("c6"),
                    sym("i64"),
                    vec![
                        sym("xor"),
                        vec![sym("xor"), vec![sym("xor"), sym("s5"), sym("s3")], sym("s0")],
                        vec![sym("load"), sym("i64"), sym("rkp"), vec![sym("+"), sym("ro"), 48]]
                    ]
                ],
                vec![
                    sym("c7"),
                    sym("i64"),
                    vec![
                        sym("xor"),
                        vec![sym("xor"), vec![sym("xor"), sym("s6"), sym("s4")], sym("s1")],
                        vec![sym("load"), sym("i64"), sym("rkp"), vec![sym("+"), sym("ro"), 56]]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym(">"), sym("r"), 0],
                cons(
                    sym("let*"),
                    cons(
                        xa_append_fast(
                            xa_air_rt_w1d_aes_plane_binds("d", 4, 0, None),
                            xa_append_fast(
                                vec![
                                    vec![sym("b0"), sym("i64"), vec![sym("xor"), sym("c0"), sym("d6")]],
                                    vec![sym("b1"), sym("i64"), vec![sym("xor"), sym("c1"), vec![sym("xor"), sym("d7"), sym("d6")]]],
                                    vec![sym("b2"), sym("i64"), vec![sym("xor"), sym("c2"), vec![sym("xor"), sym("d0"), sym("d7")]]],
                                    vec![sym("b3"), sym("i64"), vec![sym("xor"), sym("c3"), vec![sym("xor"), sym("d1"), sym("d6")]]],
                                    vec![
                                        sym("b4"),
                                        sym("i64"),
                                        vec![sym("xor"), sym("c4"), vec![sym("xor"), vec![sym("xor"), sym("d2"), sym("d7")], sym("d6")]]
                                    ],
                                    vec![sym("b5"), sym("i64"), vec![sym("xor"), sym("c5"), vec![sym("xor"), sym("d3"), sym("d7")]]],
                                    vec![sym("b6"), sym("i64"), vec![sym("xor"), sym("c6"), sym("d4")]],
                                    vec![sym("b7"), sym("i64"), vec![sym("xor"), sym("c7"), sym("d5")]]
                                ],
                                xa_append_fast(
                                    xa_air_rt_w1d_aes_plane_binds("v", 3, 0, None),
                                    vec![
                                        vec![sym("t0"), sym("i64"), vec![sym("xor"), sym("b0"), sym("v0")]],
                                        vec![sym("t1"), sym("i64"), vec![sym("xor"), sym("b1"), sym("v1")]],
                                        vec![sym("t2"), sym("i64"), vec![sym("xor"), sym("b2"), sym("v2")]],
                                        vec![sym("t3"), sym("i64"), vec![sym("xor"), sym("b3"), sym("v3")]],
                                        vec![sym("t4"), sym("i64"), vec![sym("xor"), sym("b4"), sym("v4")]],
                                        vec![sym("t5"), sym("i64"), vec![sym("xor"), sym("b5"), sym("v5")]],
                                        vec![sym("t6"), sym("i64"), vec![sym("xor"), sym("b6"), sym("v6")]],
                                        vec![sym("t7"), sym("i64"), vec![sym("xor"), sym("b7"), sym("v7")]]
                                    ]
                                )
                            )
                        ),
                        xa_air_rt_w1d_aes_mc_stores(None, 0, None)
                    )
                ),
                vec![
                    sym("progn"),
                    vec![sym("store"), sym("i64"), sym("pl"), 0, sym("c0")],
                    vec![sym("store"), sym("i64"), sym("pl"), 8, sym("c1")],
                    vec![sym("store"), sym("i64"), sym("pl"), 16, sym("c2")],
                    vec![sym("store"), sym("i64"), sym("pl"), 24, sym("c3")],
                    vec![sym("store"), sym("i64"), sym("pl"), 32, sym("c4")],
                    vec![sym("store"), sym("i64"), sym("pl"), 40, sym("c5")],
                    vec![sym("store"), sym("i64"), sym("pl"), 48, sym("c6")],
                    vec![sym("store"), sym("i64"), sym("pl"), 56, sym("c7")]
                ]
            ]
        ]
    ], vec![sym("set!"), sym("r"), vec![sym("-"), sym("r"), 1]]]]]
}

/// Portable constant-time bitsliced AES-128/256 inverse block cipher and ECB builtins.
// local
fn xa_air_rt_w1d_aes_blk_sw() -> Val {
    cons(
        xa_air_rt_w1d_aes_dec_planes_routine(),
        vec![
            vec![
                sym("routine"),
                "rt_w1d_aes_dec_sw",
                vec![vec![sym("rk"), sym("ptr")], vec![sym("$x7"), sym("nr"), sym("inp"), sym("outp")]],
                sym("->"),
                None,
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("rkp"), sym("ptr"), vec![sym("alloca"), 960]],
                        vec![sym("pl"), sym("ptr"), vec![sym("alloca"), 64]]
                    ],
                    vec![sym("call-void"), "rt_w1d_aes_pack_rk", sym("rk"), sym("nr"), sym("rkp")],
                    vec![sym("call-void"), "rt_w1d_aes_pack1", sym("inp"), sym("pl"), 0],
                    vec![sym("call-void"), "rt_w1d_aes_dec_planes", sym("rkp"), sym("nr"), sym("pl")],
                    vec![sym("call-void"), "rt_w1d_aes_unpack1", sym("pl"), 0, sym("outp")],
                    vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("pl"), 64],
                    vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("rkp"), 960]
                ]
            ],
            vec![
                sym("routine"),
                "rt_w1d_aes_ecb_dec_sw_run",
                vec![vec![sym("$x7"), sym("kp"), sym("nr"), sym("bp"), sym("op")]],
                sym("->"),
                None,
                vec![sym("attrs"), sym("noguard"), sym("noinline")],
                vec![
                    sym("let"),
                    vec![vec![sym("rk"), sym("ptr"), vec![sym("alloca"), 240]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("nr"), 14],
                        vec![sym("call-void"), "rt_w1d_aes256_expand_sw", sym("kp"), sym("rk")],
                        vec![sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), sym("rk")]
                    ],
                    vec![sym("call-void"), "rt_w1d_aes_dec_sw", sym("rk"), sym("nr"), sym("bp"), sym("op")],
                    vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("rk"), 240]
                ]
            ],
            vec![
                sym("routine"),
                "rt_w1d_aes_ecb_op",
                vec![
                    vec![sym("key"), sym("val")],
                    vec![sym("blk"), sym("val")],
                    vec![sym("$x7"), sym("klen"), sym("isdec")]
                ],
                sym("->"),
                vec![sym("val")],
                vec![
                    sym("$x9"),
                    vec![sym("wk"), vec![sym("val->i64"), sym("key")], sym("wb"), vec![sym("val->i64"), sym("blk")]],
                    vec![
                        sym("$x11"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wk"), 7], 2],
                            vec![sym("!="), vec![sym("and"), sym("wb"), 7], 2]
                        ],
                        vec![sym("call-void"), "rt_err_not_str"],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("!="), vec![sym("$x6"), vec![sym("-"), sym("wk"), 2], 8], sym("klen")],
                        vec![
                            sym("$x13"),
                            sym("isdec"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("klen"), 32],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aes256_ecb_bad_key"]],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_bad_key"]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("klen"), 32],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aes256_dec_bad_key"]],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aes128_dec_bad_key"]]
                            ]
                        ],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("!="), vec![sym("$x6"), vec![sym("-"), sym("wb"), 2], 8], 16],
                        vec![
                            sym("$x13"),
                            sym("isdec"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("klen"), 32],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aes256_ecb_bad_blk"]],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aead_bad_blk"]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("klen"), 32],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aes256_dec_bad_blk"]],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aes128_dec_bad_blk"]]
                            ]
                        ],
                        vec![sym("ret"), vec![None]]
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
                                sym("$x2"),
                                sym("kp"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("key")], 2], 16],
                                sym("bp"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("blk")], 2], 16],
                                sym("op"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16],
                                sym("nr"),
                                vec![sym("if"), vec![sym("=="), sym("klen"), 32], 14, 10],
                                sym("fl"),
                                vec![sym("call"), "rt_w1d_aead_hw_flags"]
                            ]
                        ],
                        vec![
                            sym("$x12"),
                            vec![sym("and"), sym("fl"), 2],
                            vec![
                                sym("let"),
                                vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 40]]],
                                vec![
                                    sym("$x3"),
                                    sym("ctx"),
                                    0,
                                    sym("kp"),
                                    8,
                                    sym("bp"),
                                    16,
                                    sym("op"),
                                    24,
                                    sym("nr"),
                                    32,
                                    sym("isdec")
                                ],
                                vec![sym("call"), "rt_aead_aes_ecb_hw", vec![sym("ptr->i64"), sym("ctx")]]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("$x12"),
                                    sym("isdec"),
                                    vec![sym("call-void"), "rt_w1d_aes_ecb_dec_sw_run", sym("kp"), sym("nr"), sym("bp"), sym("op")],
                                    vec![sym("call-void"), "rt_w1d_aes_ecb_enc_sw_run", sym("kp"), sym("nr"), sym("bp"), sym("op")]
                                ],
                                vec![sym("call-void"), "rt_w1d_aes_scrub_stack"]
                            ]
                        ],
                        vec![sym("ret"), sym("out")]
                    ]
                ]
            ],
            vec![
                sym("routine"),
                "rt_b_bytes_aes256_ecb_block",
                vec![vec![sym("key"), sym("val")], vec![sym("blk"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("tailcall"), "rt_w1d_aes_ecb_op", sym("key"), sym("blk"), 32, 0]
            ],
            vec![
                sym("routine"),
                "rt_b_bytes_aes128_ecb_decrypt_block",
                vec![vec![sym("key"), sym("val")], vec![sym("blk"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("tailcall"), "rt_w1d_aes_ecb_op", sym("key"), sym("blk"), 16, 1]
            ],
            vec![
                sym("routine"),
                "rt_b_bytes_aes256_ecb_decrypt_block",
                vec![vec![sym("key"), sym("val")], vec![sym("blk"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("tailcall"), "rt_w1d_aes_ecb_op", sym("key"), sym("blk"), 32, 1]
            ]
        ]
    )
}

/// AES-128 CBC-MAC and AES-128 CTR32BE runtime builtins (`bytes-aes128-cbc-mac`, `bytes-aes128-ctr32be`).
// local
fn xa_air_rt_w1d_aes_mode_builtins() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_aes_cbcmac_sw_run",
            vec![vec![sym("$x7"), sym("kp"), sym("bp"), sym("blen"), sym("op")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noinline")],
            vec![
                sym("let"),
                vec![
                    vec![sym("optr"), sym("ptr"), vec![sym("i64->ptr"), sym("op")]],
                    vec![sym("rk"), sym("ptr"), vec![sym("alloca"), 176]],
                    vec![sym("rkp"), sym("ptr"), vec![sym("alloca"), 704]],
                    vec![sym("pl"), sym("ptr"), vec![sym("alloca"), 64]],
                    vec![sym("tmp"), sym("ptr"), vec![sym("alloca"), 16]],
                    vec![sym("pos"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), sym("rk")],
                vec![sym("call-void"), "rt_w1d_aes_pack_rk", sym("rk"), 10, sym("rkp")],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("pos"), sym("blen")],
                    vec![
                        sym("let"),
                        vec![vec![sym("cur"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("bp"), sym("pos")]]]],
                        vec![
                            sym("$x3"),
                            sym("tmp"),
                            0,
                            vec![
                                sym("xor"),
                                vec![sym("load"), sym("i64"), sym("optr"), 0],
                                vec![sym("load"), sym("i64"), sym("cur"), 0]
                            ],
                            8,
                            vec![
                                sym("xor"),
                                vec![sym("load"), sym("i64"), sym("optr"), 8],
                                vec![sym("load"), sym("i64"), sym("cur"), 8]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w1d_aes_pack1", vec![sym("ptr->i64"), sym("tmp")], sym("pl"), 0],
                        vec![sym("call-void"), "rt_w1d_aes_enc_planes", sym("rkp"), 10, sym("pl")],
                        vec![sym("call-void"), "rt_w1d_aes_unpack1", sym("pl"), 0, sym("op")]
                    ],
                    vec![sym("$x23"), sym("pos"), 16]
                ],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("tmp"), 16],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("pl"), 64],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("rkp"), 704],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("rk"), 176]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_aes_ctr_sw_run",
            vec![vec![sym("$x7"), sym("kp"), sym("ivp"), sym("dp"), sym("dlen"), sym("op")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noinline")],
            vec![
                sym("let"),
                vec![
                    vec![sym("rk"), sym("ptr"), vec![sym("alloca"), 176]],
                    vec![sym("rkp"), sym("ptr"), vec![sym("alloca"), 704]],
                    vec![sym("pl"), sym("ptr"), vec![sym("alloca"), 64]],
                    vec![sym("ctr"), sym("ptr"), vec![sym("alloca"), 16]],
                    vec![sym("ks"), sym("ptr"), vec![sym("alloca"), 64]],
                    vec![sym("pos"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), sym("rk")],
                vec![sym("call-void"), "rt_w1d_aes_pack_rk", sym("rk"), 10, sym("rkp")],
                vec![sym("memcpy"), sym("ctr"), vec![sym("i64->ptr"), sym("ivp")], 16],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("pos"), sym("dlen")],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("rem"),
                            vec![sym("-"), sym("dlen"), sym("pos")],
                            sym("nb0"),
                            vec![sym("shr"), vec![sym("+"), sym("rem"), 15], 4],
                            sym("nb"),
                            vec![sym("if"), vec![sym(">"), sym("nb0"), 4], 4, sym("nb0")],
                            sym("l"),
                            0
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("l"), sym("nb")],
                            vec![
                                sym("call-void"),
                                "rt_w1d_aes_pack1",
                                vec![sym("ptr->i64"), sym("ctr")],
                                sym("pl"),
                                vec![sym("shl"), sym("l"), 4]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("ctr"),
                                12,
                                vec![
                                    sym("bswap32"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![
                                            sym("+"),
                                            vec![sym("zext"), sym("i64"), vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("ctr"), 12]]],
                                            1
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("$x23"), sym("l"), 1]
                        ],
                        vec![sym("call-void"), "rt_w1d_aes_enc_planes", sym("rkp"), 10, sym("pl")],
                        vec![sym("set!"), sym("l"), 0],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("l"), sym("nb")],
                            vec![
                                sym("call-void"),
                                "rt_w1d_aes_unpack1",
                                sym("pl"),
                                vec![sym("shl"), sym("l"), 4],
                                vec![sym("+"), vec![sym("ptr->i64"), sym("ks")], vec![sym("shl"), sym("l"), 4]]
                            ],
                            vec![sym("$x23"), sym("l"), 1]
                        ],
                        vec![
                            sym("$x9"),
                            vec![sym("chunk"), vec![sym("if"), vec![sym(">="), sym("rem"), 64], 64, sym("rem")], sym("j"), 0],
                            vec![
                                sym("while"),
                                vec![sym("<="), vec![sym("+"), sym("j"), 8], sym("chunk")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("op"), vec![sym("+"), sym("pos"), sym("j")]]],
                                    0,
                                    vec![
                                        sym("xor"),
                                        vec![sym("$x6"), vec![sym("+"), sym("dp"), vec![sym("+"), sym("pos"), sym("j")]], 0],
                                        vec![sym("load"), sym("i64"), sym("ks"), sym("j")]
                                    ]
                                ],
                                vec![sym("$x23"), sym("j"), 8]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("j"), sym("chunk")],
                                vec![
                                    sym("$x4"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("op"), vec![sym("+"), sym("pos"), sym("j")]]],
                                    0,
                                    vec![
                                        sym("xor"),
                                        vec![
                                            sym("$x5"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("dp"), vec![sym("+"), sym("pos"), sym("j")]]],
                                            0
                                        ],
                                        vec![sym("$x5"), sym("ks"), sym("j")]
                                    ]
                                ],
                                vec![sym("$x23"), sym("j"), 1]
                            ],
                            vec![sym("$x23"), sym("pos"), sym("chunk")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("ctr"), 16],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("ks"), 64],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("pl"), 64],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("rkp"), 704],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("rk"), 176]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_aes128_cbc_mac",
            vec![vec![sym("key"), sym("val")], vec![sym("iv"), sym("val")], vec![sym("blks"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("$x9"),
                vec![
                    sym("wk"),
                    vec![sym("val->i64"), sym("key")],
                    sym("wi"),
                    vec![sym("val->i64"), sym("iv")],
                    sym("wb"),
                    vec![sym("val->i64"), sym("blks")]
                ],
                vec![
                    sym("$x11"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wk"), 7], 2],
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wi"), 7], 2],
                            vec![sym("!="), vec![sym("and"), sym("wb"), 7], 2]
                        ]
                    ],
                    vec![sym("call-void"), "rt_err_not_str"],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("!="), vec![sym("$x6"), vec![sym("-"), sym("wk"), 2], 8], 16],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aes128_cbc_bad_key"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("ilen"),
                        vec![sym("$x6"), vec![sym("-"), sym("wi"), 2], 8],
                        sym("blen"),
                        vec![sym("$x6"), vec![sym("-"), sym("wb"), 2], 8]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("!="), sym("ilen"), 16],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aes128_cbc_bad_iv"]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("!="), vec![sym("and"), sym("blen"), 15], 0],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aes128_cbc_bad_blks"]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("nblks"), vec![sym("shr"), sym("blen"), 4]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, sym("nblks")]]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", 16]],
                                vec![
                                    sym("$x2"),
                                    sym("kp"),
                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("key")], 2], 16],
                                    sym("ivp"),
                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("iv")], 2], 16],
                                    sym("bp"),
                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("blks")], 2], 16],
                                    sym("op"),
                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16],
                                    sym("fl"),
                                    vec![sym("call"), "rt_w1d_aead_hw_flags"]
                                ]
                            ],
                            vec![
                                sym("$x12"),
                                vec![sym("and"), sym("fl"), 2],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 40]]],
                                    vec![
                                        sym("$x3"),
                                        sym("ctx"),
                                        0,
                                        sym("kp"),
                                        8,
                                        sym("ivp"),
                                        16,
                                        sym("bp"),
                                        24,
                                        sym("nblks"),
                                        32,
                                        sym("op")
                                    ],
                                    vec![sym("call"), "rt_aead_aes128_cbcmac_hw", vec![sym("ptr->i64"), sym("ctx")]]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("memcpy"), vec![sym("i64->ptr"), sym("op")], vec![sym("i64->ptr"), sym("ivp")], 16],
                                    vec![
                                        sym("$x11"),
                                        vec![sym(">"), sym("nblks"), 0],
                                        vec![sym("call-void"), "rt_w1d_aes_cbcmac_sw_run", sym("kp"), sym("bp"), sym("blen"), sym("op")],
                                        vec![sym("call-void"), "rt_w1d_aes_scrub_stack"]
                                    ]
                                ]
                            ],
                            vec![sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_aes128_ctr32be",
            vec![vec![sym("key"), sym("val")], vec![sym("iv"), sym("val")], vec![sym("data"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("$x9"),
                vec![
                    sym("wk"),
                    vec![sym("val->i64"), sym("key")],
                    sym("wi"),
                    vec![sym("val->i64"), sym("iv")],
                    sym("wd"),
                    vec![sym("val->i64"), sym("data")]
                ],
                vec![
                    sym("$x11"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wk"), 7], 2],
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wi"), 7], 2],
                            vec![sym("!="), vec![sym("and"), sym("wd"), 7], 2]
                        ]
                    ],
                    vec![sym("call-void"), "rt_err_not_str"],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("!="), vec![sym("$x6"), vec![sym("-"), sym("wk"), 2], 8], 16],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aes128_ctr_bad_key"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("!="), vec![sym("$x6"), vec![sym("-"), sym("wi"), 2], 8], 16],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_aes128_ctr_bad_iv"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("dlen"), vec![sym("$x6"), vec![sym("-"), sym("wd"), 2], 8]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("dlen"), 4]]]
                    ],
                    vec![sym("$x14"), vec![sym("=="), sym("dlen"), 0], vec![sym("call"), "rt_str_alloc", 0]],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc_any", sym("dlen")]],
                            vec![
                                sym("$x2"),
                                sym("kp"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("key")], 2], 16],
                                sym("ivp"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("iv")], 2], 16],
                                sym("dp"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("data")], 2], 16],
                                sym("op"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16],
                                sym("fl"),
                                vec![sym("call"), "rt_w1d_aead_hw_flags"]
                            ]
                        ],
                        vec![
                            sym("$x12"),
                            vec![sym("and"), sym("fl"), 2],
                            vec![
                                sym("let"),
                                vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 40]]],
                                vec![
                                    sym("$x3"),
                                    sym("ctx"),
                                    0,
                                    sym("kp"),
                                    8,
                                    sym("ivp"),
                                    16,
                                    sym("dp"),
                                    24,
                                    sym("dlen"),
                                    32,
                                    sym("op")
                                ],
                                vec![sym("call"), "rt_aead_aes128_ctr_hw", vec![sym("ptr->i64"), sym("ctx")]]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_aes_ctr_sw_run",
                                    sym("kp"),
                                    sym("ivp"),
                                    sym("dp"),
                                    sym("dlen"),
                                    sym("op")
                                ],
                                vec![sym("call-void"), "rt_w1d_aes_scrub_stack"]
                            ]
                        ],
                        vec![sym("ret"), sym("out")]
                    ]
                ]
            ]
        ]
    ]
}

/// Readable lazy Alien-S v2 specs (part 1: error trap, AES block helper, feed, and CBC-MAC core) for AES-128-CCM*.
// local
fn xa_air_rt_w1d_aes_ccm_core_specs() -> Val {
    vec![
        vec![
            "rt_w1d_ccm_bad",
            None,
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            "(routine \"rt_w1d_ccm_bad\" () -> (val) (attrs noguard noreturn)\n        (call-void \"rt_fatal_str\" (data \"rt_d_aes128_ccm_bad\")) (ret (nil)))"
        ],
        vec![
            "rt_w1d_ccm_aes",
            vec![
                vec![sym("kp"), sym("i64")],
                vec![sym("ivp"), sym("i64")],
                vec![sym("dp"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("op"), sym("i64")],
                vec![sym("fl"), sym("i64")]
            ],
            None,
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_ccm_aes\" ((kp i64) (ivp i64) (dp i64) (n i64) (op i64) (fl i64)) -> () (attrs noguard)\n        (if (<= n 0) (ret))\n        (if (!= (and fl 256) 0)\n          (if (!= (and fl 2) 0)\n            (let ((ctx ptr (alloca 40)))\n              (store i64 ctx 0 kp) (store i64 ctx 8 ivp) (store i64 ctx 16 dp) (store i64 ctx 24 n) (store i64 ctx 32 ivp)\n              (call \"rt_aead_aes128_cbcmac_hw\" (ptr->i64 ctx)))\n            (call-void \"rt_w1d_aes_cbcmac_sw_run\" kp dp (shl n 4) ivp))\n          (if (!= (and fl 2) 0)\n            (let ((ctx ptr (alloca 40)))\n              (store i64 ctx 0 kp) (store i64 ctx 8 ivp) (store i64 ctx 16 dp) (store i64 ctx 24 n) (store i64 ctx 32 op)\n              (call \"rt_aead_aes128_ctr_hw\" (ptr->i64 ctx)))\n            (call-void \"rt_w1d_aes_ctr_sw_run\" kp ivp dp n op))))"
        ],
        vec![
            "rt_w1d_ccm_feed",
            vec![
                vec![sym("kp"), sym("i64")],
                vec![sym("out16"), sym("i64")],
                vec![sym("bp"), sym("i64")],
                vec![sym("len"), sym("i64")],
                vec![sym("fl"), sym("i64")]
            ],
            None,
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_ccm_feed\" ((kp i64) (out16 i64) (bp i64) (len i64) (fl i64)) -> () (attrs noguard)\n        (let* ((nf i64 (shr len 4)) (tl i64 (and len 15)) (mfl i64 (or fl 256)))\n          (if (> nf 0) (call-void \"rt_w1d_ccm_aes\" kp out16 bp nf 0 mfl))\n          (if (> tl 0)\n            (let ((buf ptr (alloca 16)))\n              (store i64 buf 0 0) (store i64 buf 8 0)\n              (memcpy buf (i64->ptr (+ bp (shl nf 4))) tl)\n              (call-void \"rt_w1d_ccm_aes\" kp out16 (ptr->i64 buf) 1 0 mfl)\n              (call-void \"rt_w1d_aead_zero_buf\" buf 16)))))"
        ],
        vec![
            "rt_w1d_ccm_mac",
            vec![vec![sym("args"), sym("ptr")], vec![sym("out16"), sym("i64")], vec![sym("fl"), sym("i64")]],
            None,
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_ccm_mac\" ((args ptr) (out16 i64) (fl i64)) -> () (attrs noguard)\n        (let* ((kp i64 (load i64 args 0)) (np i64 (load i64 args 8)) (nlen i64 (load i64 args 16))\n               (ap i64 (load i64 args 24)) (alen i64 (load i64 args 32))\n               (pp i64 (load i64 args 40)) (plen i64 (load i64 args 48)) (tlen i64 (load i64 args 56))\n               (lval i64 (- 15 nlen)) (k i64 0) (mfl i64 (or fl 256))\n               (buf ptr (alloca 16)) (bi i64 (ptr->i64 buf)))\n          (store i64 (i64->ptr out16) 0 0) (store i64 (i64->ptr out16) 8 0)\n          (store i64 buf 0 0) (store i64 buf 8 0)\n          (store i8 buf 0 (trunc i8 (or (if (> alen 0) 64 0) (or (shl (shr (- tlen 2) 1) 3) (- lval 1)))))\n          (memcpy (ptr+ buf 1) (i64->ptr np) nlen)\n          (while (< k lval)\n            (store i8 buf (- 15 k) (trunc i8 (and (shr plen (shl k 3)) 255)))\n            (set! k (+ k 1)))\n          (call-void \"rt_w1d_ccm_aes\" kp out16 bi 1 0 mfl)\n          (if (> alen 0)\n            (let* ((hlen i64 (if (< alen 65280) 2 (if (< alen 4294967296) 6 10)))\n                   (take i64 (if (< (- 16 hlen) alen) (- 16 hlen) alen)))\n              (store i64 buf 0 0) (store i64 buf 8 0)\n              (if (== hlen 2)\n                (progn\n                  (store i8 buf 0 (trunc i8 (and (shr alen 8) 255)))\n                  (store i8 buf 1 (trunc i8 (and alen 255))))\n                (if (== hlen 6)\n                  (progn\n                    (store i8 buf 0 (trunc i8 255)) (store i8 buf 1 (trunc i8 254))\n                    (store i32 buf 2 (bswap32 (trunc i32 alen))))\n                  (progn\n                    (store i8 buf 0 (trunc i8 255)) (store i8 buf 1 (trunc i8 255))\n                    (store i64 buf 2 (bswap64 alen)))))\n              (memcpy (ptr+ buf hlen) (i64->ptr ap) take)\n              (call-void \"rt_w1d_ccm_aes\" kp out16 bi 1 0 mfl)\n              (if (> alen take) (call-void \"rt_w1d_ccm_feed\" kp out16 (+ ap take) (- alen take) fl))))\n          (call-void \"rt_w1d_ccm_feed\" kp out16 pp plen fl)\n          (call-void \"rt_w1d_aead_zero_buf\" buf 16)))"
        ]
    ]
}

/// Readable lazy Alien-S v2 specs (part 2: fused x86-64 / portable driver and builtin entry) for AES-128-CCM*.
// local
fn xa_air_rt_w1d_aes_ccm_run_specs() -> Val {
    vec![
        vec![
            "rt_w1d_ccm_mask_out",
            vec![vec![sym("op"), sym("i64")], vec![sym("plen"), sym("i64")], vec![sym("ok"), sym("i64")]],
            None,
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_ccm_mask_out\" ((op i64) (plen i64) (ok i64)) -> () (attrs noguard)\n        (let* ((mask i64 (- 0 ok)) (n8 i64 (and plen -8)) (i i64 0))\n          (while (< i n8)\n            (let ((p ptr (i64->ptr (+ op i))))\n              (store i64 p 0 (and (load i64 p 0) mask)))\n            (set! i (+ i 8)))\n          (while (< i plen)\n            (let ((p ptr (i64->ptr (+ op i))))\n              (store i8 p 0 (trunc i8 (and (zext i64 (load i8 p 0)) mask))))\n            (set! i (+ i 1)))))"
        ],
        vec![
            "rt_w1d_ccm_run",
            vec![vec![sym("args"), sym("ptr")], vec![sym("op"), sym("i64")], vec![sym("is_open"), sym("i64")]],
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_ccm_run\" ((args ptr) (op i64) (is_open i64)) -> (i64) (attrs noguard)\n        (let* ((f0 i64 (load-acq i64 (i64->ptr (val->i64 (data \"rt_d_aead_hw_flags\"))) 0))\n               (fl i64 (and (if (!= f0 0) f0 (call \"rt_w1d_aead_hw_flags\")) 2))\n               (kp i64 (load i64 args 0)) (np i64 (load i64 args 8)) (nlen i64 (load i64 args 16))\n               (ap i64 (load i64 args 24)) (alen i64 (load i64 args 32))\n               (pp i64 (load i64 args 40)) (plen i64 (load i64 args 48)) (tlen i64 (load i64 args 56))\n               (lval i64 (- 15 nlen)) (ok i64 1)\n               (st ptr (alloca 48)) (a0 ptr st) (tm ptr (ptr+ st 16)) (s0 ptr (ptr+ st 32)))\n          (store i64 a0 0 0) (store i64 a0 8 0)\n          (store i8 a0 0 (trunc i8 (- lval 1)))\n          (memcpy (ptr+ a0 1) (i64->ptr np) nlen)\n          (impl\n            (x86-64\n              (if (and (!= (and fl 2) 0) (> tlen 0) (<= alen 240))\n                (let* ((hdr ptr (alloca 272)) (ctx ptr (alloca 72))\n                       (bpos i64 (if (> alen 0) (and (+ (+ 18 alen) 15) -16) 16)))\n                  (store i8 hdr 0 (trunc i8 (or (if (> alen 0) 64 0) (or (shl (shr (- tlen 2) 1) 3) (- lval 1)))))\n                  (memcpy (ptr+ hdr 1) (i64->ptr np) nlen)\n                  (let ((k i64 0))\n                    (while (< k lval)\n                      (store i8 hdr (- 15 k) (trunc i8 (and (shr plen (shl k 3)) 255)))\n                      (set! k (+ k 1))))\n                  (if (> alen 0)\n                    (progn\n                      (store i8 hdr 16 (trunc i8 (and (shr alen 8) 255)))\n                      (store i8 hdr 17 (trunc i8 (and alen 255)))\n                      (memcpy (ptr+ hdr 18) (i64->ptr ap) alen)\n                      (let ((pa i64 (- bpos (+ 18 alen))))\n                        (if (> pa 0) (memset (ptr+ hdr (+ 18 alen)) (trunc i8 0) pa)))))\n                  (store i64 ctx 0 kp) (store i64 ctx 8 (ptr->i64 a0)) (store i64 ctx 16 (ptr->i64 hdr))\n                  (store i64 ctx 24 (if (== is_open 0) -1 -2)) (store i64 ctx 32 (shr bpos 4))\n                  (store i64 ctx 40 pp) (store i64 ctx 48 plen) (store i64 ctx 56 op) (store i64 ctx 64 (ptr->i64 tm))\n                  (call \"rt_aead_aes128_cbcmac_hw\" (ptr->i64 ctx))\n                  (if (== is_open 0)\n                    (memcpy (i64->ptr (+ op plen)) tm tlen)\n                    (let ((diff i64 0) (i i64 0))\n                      (if (== tlen 8)\n                        (set! diff (xor (load i64 tm 0) (load i64 (i64->ptr (+ pp plen)) 0)))\n                        (while (< i tlen)\n                          (set! diff (or diff (xor (zext i64 (load i8 tm i))\n                                                   (zext i64 (load i8 (i64->ptr (+ pp (+ plen i))) 0)))))\n                          (set! i (+ i 1))))\n                      (set! ok (select (== diff 0) 1 0))\n                      (call-void \"rt_w1d_ccm_mask_out\" op plen ok)))\n                  (call-void \"rt_w1d_aead_zero_buf\" hdr bpos)\n                  (call-void \"rt_w1d_aead_zero_buf\" st 32)\n                  (ret ok))))\n            (portable (progn)))\n          (if (== tlen 0)\n            (progn\n              (store i8 a0 15 (trunc i8 1))\n              (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) pp plen op fl))\n            (progn\n              (store i64 s0 0 0) (store i64 s0 8 0)\n              (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) (ptr->i64 s0) 16 (ptr->i64 s0) fl)\n              (store i8 a0 15 (trunc i8 1))\n              (if (== is_open 0)\n                (progn\n                  (call-void \"rt_w1d_ccm_mac\" args (ptr->i64 tm) fl)\n                  (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) pp plen op fl)\n                  (let ((i i64 0))\n                    (while (< i tlen)\n                      (store i8 (i64->ptr (+ op (+ plen i))) 0\n                        (trunc i8 (xor (zext i64 (load i8 tm i)) (zext i64 (load i8 s0 i)))))\n                      (set! i (+ i 1)))))\n                (progn\n                  (call-void \"rt_w1d_ccm_aes\" kp (ptr->i64 a0) pp plen op fl)\n                  (store i64 args 40 op)\n                  (call-void \"rt_w1d_ccm_mac\" args (ptr->i64 tm) fl)\n                  (let ((diff i64 0) (i i64 0))\n                    (while (< i tlen)\n                      (set! diff (or diff (xor (xor (zext i64 (load i8 tm i)) (zext i64 (load i8 s0 i)))\n                                               (zext i64 (load i8 (i64->ptr (+ pp (+ plen i))) 0)))))\n                      (set! i (+ i 1)))\n                    (set! ok (select (== diff 0) 1 0))\n                    (call-void \"rt_w1d_ccm_mask_out\" op plen ok))))))\n          (call-void \"rt_w1d_aead_zero_buf\" st 48)\n          (if (== (and fl 2) 0) (call-void \"rt_w1d_aes_scrub_stack\"))\n          (ret ok)))"
        ],
        vec![
            "rt_w1d_ccm_entry",
            vec![
                vec![sym("is_open"), sym("i64")],
                vec![sym("key"), sym("val")],
                vec![sym("nonce"), sym("val")],
                vec![sym("aad"), sym("val")],
                vec![sym("data"), sym("val")],
                vec![sym("tlenv"), sym("val")]
            ],
            vec![sym("val")],
            None,
            "(routine \"rt_w1d_ccm_entry\" ((is_open i64) (key val) (nonce val) (aad val) (data val) (tlenv val)) -> (val)\n        (let ((wk i64 (val->i64 key)) (wn i64 (val->i64 nonce)) (wa i64 (val->i64 aad))\n              (wd i64 (val->i64 data)) (wt i64 (val->i64 tlenv)))\n          (if (or (!= (and wk 7) 2) (or (!= (and wn 7) 2) (or (!= (and wa 7) 2) (!= (and wd 7) 2))))\n            (tailcall \"rt_w1d_err_not_str_val\"))\n          (if (!= (and wt 7) 0) (tailcall \"rt_w1d_err_not_num_val\"))\n          (let* ((ok i64 (- wk 2)) (on i64 (- wn 2)) (oa i64 (- wa 2)) (od i64 (- wd 2))\n                 (klen i64 (load i64 (i64->ptr ok) 8)) (nlen i64 (load i64 (i64->ptr on) 8))\n                 (alen i64 (load i64 (i64->ptr oa) 8)) (dlen i64 (load i64 (i64->ptr od) 8)) (tlen i64 (sar wt 3)))\n            (if (or (!= klen 16) (< nlen 7) (> nlen 13)\n                    (and (!= tlen 0) (or (< tlen 4) (> tlen 16) (!= (and tlen 1) 0))))\n              (tailcall \"rt_w1d_ccm_bad\"))\n            (if (and (!= is_open 0) (< dlen tlen)) (ret (nil)))\n            (let* ((plen i64 (if (== is_open 0) dlen (- dlen tlen)))\n                   (lval i64 (- 15 nlen))\n                   (out_len i64 (if (== is_open 0) (+ plen tlen) plen)))\n              (if (or (< plen 0) (> plen (- 268435456 tlen))\n                      (and (== lval 2) (>= plen 65536))\n                      (and (== lval 3) (>= plen 16777216)))\n                (tailcall \"rt_w1d_ccm_bad\"))\n              (let* ((totb i64 (and (+ out_len 24) -8)) (hp0 i64 (hp-get)) (lim i64 (hl-get)) (nxt i64 (+ hp0 totb))\n                     (fast i64 (select (or (> out_len 256) (== (tc-load sandbox) 2) (!= (tc-load arena-depth) 0)\n                                           (u< nxt hp0) (u> nxt lim)) 0 1)))\n                (let ((out val (nil)))\n                  (if (!= fast 0)\n                    (progn\n                      (hp-set nxt)\n                      (store i64 (i64->ptr hp0) 0 (or (shl totb 8) 16))\n                      (store i64 (i64->ptr hp0) 8 out_len)\n                      (store i64 (i64->ptr hp0) (- totb 8) 0)\n                      (set! out (i64->val (or hp0 2))))\n                    (progn\n                      (if (== (tc-load sandbox) 2)\n                        (call-void \"rt_w1d_sb_charge\" (+ 3 (shr (+ alen (shl plen 1)) 4))))\n                      (set! out (call \"rt_str_alloc_any\" out_len))))\n                  (let* ((args ptr (alloca 64))\n                         (ok2 i64 (- (val->i64 key) 2)) (on2 i64 (- (val->i64 nonce) 2))\n                         (oa2 i64 (- (val->i64 aad) 2)) (od2 i64 (- (val->i64 data) 2)) (oo i64 (- (val->i64 out) 2)))\n                    (store i64 args 0 (+ ok2 16)) (store i64 args 8 (+ on2 16)) (store i64 args 16 nlen)\n                    (store i64 args 24 (+ oa2 16)) (store i64 args 32 alen)\n                    (store i64 args 40 (+ od2 16)) (store i64 args 48 plen) (store i64 args 56 tlen)\n                    (let ((rc i64 (call \"rt_w1d_ccm_run\" args (+ oo 16) is_open)))\n                      (ret (i64->val (select (== rc 1) (val->i64 out) 7)))))))))))"
        ]
    ]
}

/// Thin builtin entry wrappers for `bytes-aes128-ccm-star-{seal,open}` forwarding to `rt_w1d_ccm_entry`.
// local
fn xa_air_rt_w1d_aes_ccm_entries() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_bytes_aes128_ccm_star_seal",
            vec![
                vec![sym("key"), sym("val")],
                vec![sym("nonce"), sym("val")],
                vec![sym("aad"), sym("val")],
                vec![sym("pt"), sym("val")],
                vec![sym("tlen"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("tailcall"),
                "rt_w1d_ccm_entry",
                0,
                sym("key"),
                sym("nonce"),
                sym("aad"),
                sym("pt"),
                sym("tlen")
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_bytes_aes128_ccm_star_open",
            vec![
                vec![sym("key"), sym("val")],
                vec![sym("nonce"), sym("val")],
                vec![sym("aad"), sym("val")],
                vec![sym("ct"), sym("val")],
                vec![sym("tlen"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("tailcall"),
                "rt_w1d_ccm_entry",
                1,
                sym("key"),
                sym("nonce"),
                sym("aad"),
                sym("ct"),
                sym("tlen")
            ]
        ]
    ]
}

/// Readable lazy Alien-S v2 specs (part 1): original 4-bit op 16 `rt_w1d_ecc_p256_vmul`, field dispatch `rt_w1d_p256_op`,
/// and dedicated op 27 `rt_w1d_p256_inv` (x86-64 half-delta safegcd or portable 12-mul addition chain).
// local
fn xa_air_rt_w1d_ecc_vmul4_inv_specs() -> Val {
    vec![
        vec![
            "rt_w1d_ecc_p256_vmul",
            vec![vec![sym("sb"), sym("i64")], vec![sym("kp"), sym("i64")], vec![sym("hw"), sym("i64")]],
            None,
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_ecc_p256_vmul\" ((sb i64) (kp i64) (hw i64)) -> () (attrs noguard)\n        (let* ((k ptr (i64->ptr kp))\n               (k0 i64 (load i64 k 0)) (k1 i64 (load i64 k 8)) (k2 i64 (load i64 k 16))\n               (k3 i64 (load i64 k 24)) (k4 i64 (load i64 k 32))\n               (w0 i64 (or k0 (shl k1 52))) (w1 i64 (or (shr k1 12) (shl k2 40)))\n               (w2 i64 (or (shr k2 24) (shl k3 28))) (w3 i64 (or (shr k3 36) (shl k4 16)))\n               (qt ptr (alloca 512)) (qti i64 (ptr->i64 qt)) (u ptr (alloca 32))\n               (z0 ptr (alloca 32)) (ny ptr (alloca 32))\n               (z0i i64 (ptr->i64 z0)) (nyi i64 (ptr->i64 ny)) (m i64 0))\n          (while (< m 8)\n            (memcpy (ptr+ qt (shl m 6)) (i64->ptr (+ (+ sb 800) (* m 96))) 64)\n            (set! m (+ m 1)))\n          (store i64 u 0 (or (shr w0 1) (shl w1 63)))\n          (store i64 u 8 (or (shr w1 1) (shl w2 63)))\n          (store i64 u 16 (or (shr w2 1) (shl w3 63)))\n          (store i64 u 24 (shr w3 1))\n          (memset z0 (trunc i8 0) 32)\n          (let ((idx63 i64 (and (shr (load i64 u 24) 60) 7)))\n            (if (!= hw 0)\n              (call-void \"rt_ecc_lookup_hw\" sb qti 2 8 idx63)\n              (call-void \"rt_w1d_ecc_lookup\" sb qti 8 8 idx63))\n            (memcpy (i64->ptr (+ sb 64)) (i64->ptr (+ sb 672)) 32))\n          (let ((j i64 62))\n            (while (>= j 1)\n              (let* ((wj i64 (load i64 u (shl (shr j 4) 3)))\n                     (vj i64 (and (shr wj (shl (and j 15) 2)) 15))\n                     (neg i64 (xor (shr vj 3) 1))\n                     (idx i64 (and (xor vj (- 0 neg)) 7)))\n                (if (!= hw 0)\n                  (progn\n                    (call-void \"rt_p256_dbl_hw\" sb 4)\n                    (call-void \"rt_ecc_lookup_hw\" (+ sb 96) qti 2 8 idx)\n                    (call-void \"rt_p256_madd_hw\" sb (+ sb 96) neg (+ sb 320)))\n                  (progn\n                    (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 4)\n                    (call-void \"rt_w1d_ecc_lookup\" (+ sb 96) qti 8 8 idx)\n                    (call-void \"rt_w1d_ecc_p256_madd_sw\" sb (+ sb 96) neg (+ sb 320)))))\n              (set! j (- j 1))))\n          (let* ((v0 i64 (and (load i64 u 0) 15)) (neg0 i64 (xor (shr v0 3) 1))\n                 (idx0 i64 (and (xor v0 (- 0 neg0)) 7)))\n            (if (!= hw 0)\n              (progn\n                (call-void \"rt_p256_dbl_hw\" sb 4)\n                (call-void \"rt_ecc_lookup_hw\" (+ sb 192) qti 2 8 idx0)\n                (call-void \"rt_p256_sub_hw\" nyi z0i (+ sb 224)))\n              (progn\n                (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 4)\n                (call-void \"rt_w1d_ecc_lookup\" (+ sb 192) qti 8 8 idx0)\n                (call-void \"rt_w1d_ecc_sub\" nyi z0i (+ sb 224) 1)))\n            (call-void \"rt_w1d_ecc_cmov\" (+ sb 224) nyi 4 (- 0 neg0))\n            (memcpy (i64->ptr (+ sb 256)) (i64->ptr (+ sb 672)) 32))\n          (call-void \"rt_w1d_aead_zero_buf\" qt 512)\n          (call-void \"rt_w1d_aead_zero_buf\" u 32)\n          (call-void \"rt_w1d_aead_zero_buf\" ny 32)))"
        ],
        vec![
            "rt_w1d_p256_op",
            vec![
                vec![sym("k"), sym("i64")],
                vec![sym("d"), sym("i64")],
                vec![sym("a"), sym("i64")],
                vec![sym("b"), sym("i64")],
                vec![sym("hw"), sym("i64")],
                vec![sym("tp"), sym("i64")]
            ],
            None,
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_p256_op\" ((k i64) (d i64) (a i64) (b i64) (hw i64) (tp i64)) -> () (attrs noguard)\n        (if (== k 0)\n          (if (!= hw 0) (call-void \"rt_p256_mont_mul_hw\" d a b) (call-void \"rt_w1d_ecc_mul\" d a b 1 tp))\n          (if (== k 1)\n            (if (!= hw 0) (call-void \"rt_p256_mont_sq_hw\" d a b) (call-void \"rt_w1d_ecc_sqr\" d a b 1 tp))\n            (if (== k 2)\n              (if (!= hw 0) (call-void \"rt_p256_add_hw\" d a b) (call-void \"rt_w1d_ecc_add\" d a b 1))\n              (if (!= hw 0) (call-void \"rt_p256_sub_hw\" d a b) (call-void \"rt_w1d_ecc_sub\" d a b 1))))))"
        ],
        vec![
            "rt_w1d_p256_inv",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("ap"), sym("i64")],
                vec![sym("hw"), sym("i64")],
                vec![sym("tp"), sym("i64")]
            ],
            None,
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_p256_inv\" ((dp i64) (ap i64) (hw i64) (tp i64)) -> () (attrs noguard)\n        (if (!= hw 0) (progn (call-void \"rt_p256_mont_sq_hw\" dp ap 0) (ret)))\n        (let* ((t ptr (alloca 192))\n               (i0 i64 (ptr->i64 t)) (i1 i64 (+ i0 32)) (i2 i64 (+ i0 64))\n               (i3 i64 (+ i0 96)) (i4 i64 (+ i0 128)) (ai i64 (+ i0 160)))\n          (memcpy (i64->ptr ai) (i64->ptr ap) 32)\n          (call-void \"rt_w1d_ecc_sqr\" i0 ai 1 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 ai 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i1 i0 1 1 tp) (call-void \"rt_w1d_ecc_mul\" i1 i1 ai 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i2 i1 3 1 tp) (call-void \"rt_w1d_ecc_mul\" i2 i2 i1 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i3 i2 6 1 tp) (call-void \"rt_w1d_ecc_mul\" i3 i3 i2 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i2 i3 3 1 tp) (call-void \"rt_w1d_ecc_mul\" i2 i2 i1 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i3 i2 15 1 tp) (call-void \"rt_w1d_ecc_mul\" i3 i3 i2 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i4 i3 2 1 tp) (call-void \"rt_w1d_ecc_mul\" i4 i4 i0 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i4 32 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 ai 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 128 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 i4 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 32 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 i4 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 30 1 tp) (call-void \"rt_w1d_ecc_mul\" i0 i0 i3 1 tp)\n          (call-void \"rt_w1d_ecc_sqr\" i0 i0 2 1 tp) (call-void \"rt_w1d_ecc_mul\" i1 i0 ai 1 tp)\n          (memcpy (i64->ptr dp) (i64->ptr i1) 32)\n          (call-void \"rt_w1d_aead_zero_buf\" t 192)))"
        ],
        vec![
            "rt_w1d_ecc_x25519_ladder",
            vec![
                vec![sym("sb"), sym("i64")],
                vec![sym("kp"), sym("i64")],
                vec![sym("hw"), sym("i64")],
                vec![sym("tp"), sym("i64")]
            ],
            None,
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_ecc_x25519_ladder\" ((sb i64) (kp i64) (hw i64) (tp i64)) -> () (attrs noguard)\n        (let* ((k ptr (alloca 32)) (ki i64 (ptr->i64 k)) (kp0 ptr (i64->ptr kp)) (swap i64 0) (i i64 254))\n          (store i64 k 0  (or (and (load i64 kp0 0) 4294967295) (shl (load i64 kp0 8) 32)))\n          (store i64 k 8  (or (and (load i64 kp0 16) 4294967295) (shl (load i64 kp0 24) 32)))\n          (store i64 k 16 (or (and (load i64 kp0 32) 4294967295) (shl (load i64 kp0 40) 32)))\n          (store i64 k 24 (or (and (load i64 kp0 48) 4294967295) (shl (load i64 kp0 56) 32)))\n          (while (>= i 0)\n            (let* ((w i64 (load i64 (i64->ptr ki) (shl (shr i 6) 3)))\n                   (bit i64 (and (shr w (and i 63)) 1))\n                   (sw i64 (xor swap bit)))\n              (set! swap bit)\n              (call-void \"rt_w1d_ecc_cswap\" (+ sb 32) (+ sb 96) 8 (- 0 sw))\n              (if (!= hw 0)\n                (progn\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 160) (+ sb 32) (+ sb 64))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 224) (+ sb 32) (+ sb 64))\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 320) (+ sb 96) (+ sb 128))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 352) (+ sb 96) (+ sb 128))\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 192) (+ sb 160) 1)\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 256) (+ sb 224) 1)\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 384) (+ sb 352) (+ sb 160))\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 416) (+ sb 320) (+ sb 224))\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 96) (+ sb 384) (+ sb 416))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 128) (+ sb 384) (+ sb 416))\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 96) (+ sb 96) 1)\n                  (call-void \"rt_fe25519_sq_hw\" (+ sb 128) (+ sb 128) 1)\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 128) (+ sb 128) sb)\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 32) (+ sb 192) (+ sb 256))\n                  (call-void \"rt_fe25519_sub_hw\" (+ sb 288) (+ sb 192) (+ sb 256))\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 160) (+ sb 288) (+ sb 448))\n                  (call-void \"rt_fe25519_add_hw\" (+ sb 160) (+ sb 160) (+ sb 192))\n                  (call-void \"rt_fe25519_mul_hw\" (+ sb 64) (+ sb 288) (+ sb 160)))\n                (progn\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 160) (+ sb 32) (+ sb 64) 0)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 224) (+ sb 32) (+ sb 64) 0)\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 320) (+ sb 96) (+ sb 128) 0)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 352) (+ sb 96) (+ sb 128) 0)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 192) (+ sb 160) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 256) (+ sb 224) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 384) (+ sb 352) (+ sb 160) 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 416) (+ sb 320) (+ sb 224) 0 tp)\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 96) (+ sb 384) (+ sb 416) 0)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 128) (+ sb 384) (+ sb 416) 0)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 96) (+ sb 96) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_sqr\" (+ sb 128) (+ sb 128) 1 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 128) (+ sb 128) sb 0 tp)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 32) (+ sb 192) (+ sb 256) 0 tp)\n                  (call-void \"rt_w1d_ecc_sub\" (+ sb 288) (+ sb 192) (+ sb 256) 0)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 160) (+ sb 288) (+ sb 448) 0 tp)\n                  (call-void \"rt_w1d_ecc_add\" (+ sb 160) (+ sb 160) (+ sb 192) 0)\n                  (call-void \"rt_w1d_ecc_mul\" (+ sb 64) (+ sb 288) (+ sb 160) 0 tp))))\n            (set! i (- i 1)))\n          (call-void \"rt_w1d_ecc_cswap\" (+ sb 32) (+ sb 96) 8 (- 0 swap))\n          (call-void \"rt_w1d_aead_zero_buf\" (i64->ptr ki) 32)))"
        ]
    ]
}

/// Readable lazy Alien-S v2 specs (part 2): dedicated op 26 `rt_w1d_ecc_p256_vmul5` (5-bit 16-entry affine multiply).
// local
fn xa_air_rt_w1d_ecc_vmul5_specs() -> Val {
    vec![
        vec![
            "rt_w1d_ecc_p256_vmul5",
            vec![vec![sym("sb"), sym("i64")], vec![sym("kp"), sym("i64")], vec![sym("hw"), sym("i64")]],
            None,
            vec![sym("attrs"), sym("noguard")],
            "(routine \"rt_w1d_ecc_p256_vmul5\" ((sb i64) (kp i64) (hw i64)) -> () (attrs noguard)\n        (let* ((buf ptr (alloca 2144))\n               (qti i64 (ptr->i64 buf)) (hsi i64 (+ qti 1024)) (sci i64 (+ qti 1504))\n               (p0x i64 sci) (p0y i64 (+ sci 32)) (p2x i64 (+ sci 64)) (p2y i64 (+ sci 96))\n               (zacc i64 (+ sci 128)) (zinv i64 (+ sci 160))\n               (t0 i64 (+ sci 192)) (t1 i64 (+ sci 224)) (t2 i64 (+ sci 256))\n               (t3 i64 (+ sci 288)) (t4 i64 (+ sci 320)) (t5 i64 (+ sci 352))\n               (tp i64 (+ sci 384)) (ui i64 (+ sci 448)) (z0i i64 (+ sci 480))\n               (nyi i64 (+ sci 512)) (qpi i64 (+ sci 544)) (stp i64 (+ sci 608))\n               (c1 i64 (+ sb 672)) (qx0 i64 (+ sb 800)) (qy0 i64 (+ sb 832)) (i i64 1))\n          (memcpy buf (i64->ptr qx0) 64)\n          (call-void \"rt_w1d_p256_op\" 2 zacc qy0 qy0 hw tp)\n          (call-void \"rt_w1d_p256_op\" 1 t0 qy0 1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 0 t1 qx0 t0 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t1 t1 t1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 p0x t1 t1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 t2 qx0 c1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 qx0 c1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 0 t2 t2 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 t2 t2 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t2 t3 t2 hw tp)\n          (call-void \"rt_w1d_p256_op\" 1 t3 t2 1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t4 p0x p0x hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 p2x t3 t4 hw tp)\n          (call-void \"rt_w1d_p256_op\" 1 t3 t0 1 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 t3 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 t3 t3 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 2 p0y t3 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 t3 p0x p2x hw tp)\n          (call-void \"rt_w1d_p256_op\" 0 t3 t2 t3 hw tp)\n          (call-void \"rt_w1d_p256_op\" 3 p2y t3 p0y hw tp)\n          (while (< i 16)\n            (let* ((px i64 (if (== i 1) p0x (+ qti (shl (- i 1) 6)))) (py i64 (+ px 32))\n                   (qi i64 (+ qti (shl i 6))) (qyi i64 (+ qi 32)) (hi i64 (+ hsi (shl (- i 1) 5))))\n              (call-void \"rt_w1d_p256_op\" 3 hi p2x px hw tp)\n              (call-void \"rt_w1d_p256_op\" 1 t0 hi 1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t1 px t0 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 p2x p2x t0 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t2 p2x t1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t4 p2y py hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t3 py t2 hw tp)\n              (if (< i 15) (call-void \"rt_w1d_p256_op\" 0 p2y p2y t2 hw tp))\n              (call-void \"rt_w1d_p256_op\" 1 t5 t4 1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t5 t5 t1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 qi t5 p2x hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 t5 t1 qi hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t5 t4 t5 hw tp)\n              (call-void \"rt_w1d_p256_op\" 3 qyi t5 t3 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 zacc zacc hi hw tp))\n            (set! i (+ i 1)))\n          (call-void \"rt_w1d_p256_inv\" zinv zacc hw tp)\n          (set! i 15)\n          (while (>= i 1)\n            (let* ((qi i64 (+ qti (shl i 6))) (qyi i64 (+ qi 32)))\n              (call-void \"rt_w1d_p256_op\" 1 t0 zinv 1 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 t1 t0 zinv hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 qi qi t0 hw tp)\n              (call-void \"rt_w1d_p256_op\" 0 qyi qyi t1 hw tp)\n              (if (> i 1) (call-void \"rt_w1d_p256_op\" 0 zinv zinv (+ hsi (shl (- i 1) 5)) hw tp)))\n            (set! i (- i 1)))\n          (let* ((k ptr (i64->ptr kp)) (u ptr (i64->ptr ui))\n                 (k0 i64 (load i64 k 0)) (k1 i64 (load i64 k 8)) (k2 i64 (load i64 k 16))\n                 (k3 i64 (load i64 k 24)) (k4 i64 (load i64 k 32))\n                 (w0 i64 (or k0 (shl k1 52))) (w1 i64 (or (shr k1 12) (shl k2 40)))\n                 (w2 i64 (or (shr k2 24) (shl k3 28))) (w3 i64 (or (shr k3 36) (shl k4 16))))\n            (store i64 u 0 (or (shr w0 1) (shl w1 63)))\n            (store i64 u 8 (or (shr w1 1) (shl w2 63)))\n            (store i64 u 16 (or (shr w2 1) (shl w3 63)))\n            (store i64 u 24 (shr w3 1))\n            (memset (i64->ptr z0i) (trunc i8 0) 32)\n            (memcpy (i64->ptr sb) buf 64)\n            (memcpy (i64->ptr (+ sb 64)) (i64->ptr c1) 32)\n            (let ((j i64 50))\n              (while (>= j 1)\n                (let* ((bit i64 (* j 5)) (wi i64 (shr bit 6)) (bo i64 (and bit 63))\n                       (lo i64 (load i64 u (shl wi 3)))\n                       (vj i64 (and (if (<= bo 59)\n                                      (shr lo bo)\n                                      (or (shr lo bo) (shl (load i64 u (shl (+ wi 1) 3)) (- 64 bo))))\n                                    31))\n                       (neg i64 (xor (shr vj 4) 1))\n                       (idx i64 (and (xor vj (- 0 neg)) 15)))\n                  (if (!= hw 0)\n                    (progn\n                      (call-void \"rt_p256_dbl_hw\" sb 5)\n                      (call-void \"rt_ecc_lookup_hw\" qpi qti 2 16 idx)\n                      (call-void \"rt_p256_madd_hw\" sb qpi neg stp))\n                    (progn\n                      (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 5)\n                      (call-void \"rt_w1d_ecc_lookup\" qpi qti 8 16 idx)\n                      (call-void \"rt_w1d_ecc_p256_madd_sw\" sb qpi neg stp))))\n                (set! j (- j 1))))\n            (let* ((v0 i64 (and (load i64 u 0) 31)) (neg0 i64 (xor (shr v0 4) 1))\n                   (idx0 i64 (and (xor v0 (- 0 neg0)) 15)))\n              (if (!= hw 0)\n                (progn\n                  (call-void \"rt_p256_dbl_hw\" sb 5)\n                  (call-void \"rt_ecc_lookup_hw\" (+ sb 192) qti 2 16 idx0)\n                  (call-void \"rt_p256_sub_hw\" nyi z0i (+ sb 224)))\n                (progn\n                  (call-void \"rt_w1d_ecc_p256_dbl_sw\" sb 5)\n                  (call-void \"rt_w1d_ecc_lookup\" (+ sb 192) qti 8 16 idx0)\n                  (call-void \"rt_w1d_ecc_sub\" nyi z0i (+ sb 224) 1)))\n              (call-void \"rt_w1d_ecc_cmov\" (+ sb 224) nyi 4 (- 0 neg0))\n              (memcpy (i64->ptr (+ sb 256)) (i64->ptr c1) 32)))\n          (call-void \"rt_w1d_aead_zero_buf\" buf 2144)))"
        ]
    ]
}

/// Target stubs for the AES ECB/CBC-MAC/CTR, fast cache-HIT GCM, and SIMD ChaCha20 leaves (`a64-p` selects `a64-aead-hw`).
pub fn xa_air_rt_w1d_aes_blk_stubs(a64_p: Val) -> Val {
    if al_truthy(&(a64_p)) {
        vec![
            vec![
                sym("routine"),
                "rt_aead_aes_ecb_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline"), sym("a64-aead-hw")],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_aead_aes256_ecb_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline"), sym("a64-aead-hw")],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_aead_aes128_gcm_fast_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc")],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_aead_aes256_gcm_fast_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc")],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_aead_aes128_cbcmac_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline"), sym("a64-aead-hw")],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_aead_aes128_ctr_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline"), sym("a64-aead-hw")],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_aead_chacha20_block_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline"), sym("a64-aead-hw")],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_aead_chacha20_xor_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline"), sym("a64-aead-hw")],
                vec![sym("ret"), 0]
            ]
        ]
    } else {
        vec![
            vec![
                sym("routine"),
                "rt_aead_aes_ecb_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc")],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_aead_aes256_ecb_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc")],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_aead_aes128_gcm_fast_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc")],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_aead_aes256_gcm_fast_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc")],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_aead_aes128_cbcmac_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc")],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_aead_aes128_ctr_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc")],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_aead_chacha20_block_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc")],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_aead_chacha20_xor_hw",
                vec![vec![sym("ctx"), sym("i64")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc")],
                vec![sym("ret"), 0]
            ]
        ]
    }
}

/// Unexpanded compact SHA-1, HMAC-SHA1, and AES block-mode routine list.
// local
fn xa_air_rt_w1d_sha1_raw() -> Val {
    cons(
        xa_air_rt_w1d_sha1_compress_routine(),
        xa_append_fast(
            xa_air_rt_w1d_sha1_hash_routines(),
            xa_append_fast(
                xa_air_rt_w1d_hmac_sha1_routines(),
                xa_append_fast(
                    xa_air_rt_w1d_aes_blk_sw(),
                    xa_append_fast(xa_air_rt_w1d_aes_mode_builtins(), xa_air_rt_w1d_aes_ccm_entries())
                )
            )
        )
    )
}

/// Complete SHA-1, HMAC-SHA1, AES block-mode/CCM*, and P-256 ECC routine list merged into `xa-air-rt-w1d-routines` (eagerly expanded).
pub fn xa_air_rt_w1d_sha1_routines() -> Val {
    xa_append_fast(
        xa_air_rt_w1n_expand_list(xa_air_rt_w1d_sha1_raw(), None, xa_air_rt_w1n_stmpl(), None),
        xa_append_fast(
            xa_air_rt_w1d_parse_one_loop(xa_air_rt_w1d_aes_ccm_core_specs(), None),
            xa_append_fast(
                xa_air_rt_w1d_parse_one_loop(xa_air_rt_w1d_aes_ccm_run_specs(), None),
                xa_append_fast(
                    xa_air_rt_w1d_parse_one_loop(xa_air_rt_w1d_ecc_vmul4_inv_specs(), None),
                    xa_air_rt_w1d_parse_one_loop(xa_air_rt_w1d_ecc_vmul5_specs(), None)
                )
            )
        )
    )
}

/// Lazy SHA-1, HMAC-SHA1, AES block-mode/CCM*, and P-256 ECC routine list merged into `xa-air-rt-w1d-routines-lazy` (expanded on demand).
pub fn xa_air_rt_w1d_sha1_routines_lazy() -> Val {
    xa_append_fast(
        xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_sha1_raw(), sym("w2p"), None, None),
        xa_append_fast(
            xa_air_rt_w1d_parse_one_lazy_loop(xa_air_rt_w1d_aes_ccm_core_specs(), None),
            xa_append_fast(
                xa_air_rt_w1d_parse_one_lazy_loop(xa_air_rt_w1d_aes_ccm_run_specs(), None),
                xa_append_fast(
                    xa_air_rt_w1d_parse_one_lazy_loop(xa_air_rt_w1d_ecc_vmul4_inv_specs(), None),
                    xa_air_rt_w1d_parse_one_lazy_loop(xa_air_rt_w1d_ecc_vmul5_specs(), None)
                )
            )
        )
    )
}

