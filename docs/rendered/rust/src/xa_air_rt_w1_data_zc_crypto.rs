// [Alien pure view (rust) | 39 fns, 0 structs | 3 effectful]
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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand

/// Build an Alien-S condition expression testing whether C env var `dlbl` equals single ASCII char `ch`.
// local
fn xa_air_rt_w1d_zc_env_ch(pv: Val, ch: Val) -> Val {
    vec![
        sym("and"),
        vec![sym("!="), pv, 0],
        vec![
            sym("=="),
            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), pv], 0]],
            ch
        ],
        vec![
            sym("=="),
            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), pv], 1]],
            0
        ]
    ]
}

/// Build an Alien-S `getenv` pointer expression for data label `dlbl` (string payload at +14).
// local
fn xa_air_rt_w1d_zc_getenv(dlbl: Val) -> Val {
    vec![
        sym("call-ext-raw"),
        "getenv",
        0,
        vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), dlbl]], 14]
    ]
}

/// Lazy thread-safe no-TC hardware capability probes for AEAD (`rt_w1d_aead_hw_flags`) and SHA (`rt_w1d_sha256_hw_flag`).
// local
fn xa_air_rt_w1d_zc_hw_probes() -> Val {
    let env_no_aead = xa_air_rt_w1d_zc_getenv("rt_d_aead_no_hw");
    let env_no_sha = xa_air_rt_w1d_zc_getenv("rt_d_pal_no_sha_ni");
    let env_a64_s2 = xa_air_rt_w1d_zc_getenv("rt_d_a64_sha2");
    let sha_off_binds = vec![
        vec![sym("p_ns"), sym("i64"), env_no_sha],
        vec![sym("p_s2"), sym("i64"), env_a64_s2],
        vec![sym("off1"), sym("i64"), vec![sym("if"), xa_air_rt_w1d_zc_env_ch(sym("p_ns"), 49), 1, 0]],
        vec![sym("off2"), sym("i64"), vec![sym("if"), xa_air_rt_w1d_zc_env_ch(sym("p_s2"), 48), 1, 0]]
    ];
    vec![
        vec![
            sym("routine"),
            "rt_w1d_aead_hw_flags",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("p"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_aead_hw_flags"]]]
                    ],
                    vec![sym("f"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("p"), 0]]
                ],
                vec![sym("if"), vec![sym("!="), sym("f"), 0], vec![sym("ret"), sym("f")]],
                vec![
                    sym("let"),
                    vec![vec![sym("v"), sym("i64"), 1]],
                    vec![
                        sym("impl"),
                        vec![sym("wasm32"), vec![sym("set!"), sym("v"), 1]],
                        vec![sym("windows"), vec![sym("set!"), sym("v"), 1]],
                        vec![sym("x86-64-none"), vec![sym("set!"), sym("v"), vec![sym("call"), "rt_aead_hw_probe", 0]]],
                        vec![sym("freestanding"), vec![sym("set!"), sym("v"), 1]],
                        vec![sym("static"), vec![sym("set!"), sym("v"), vec![sym("call"), "rt_aead_hw_probe", 0]]],
                        vec![
                            sym("apple"),
                            vec![
                                sym("let"),
                                vec![vec![sym("p_no"), sym("i64"), env_no_aead]],
                                vec![
                                    sym("if"),
                                    xa_air_rt_w1d_zc_env_ch(sym("p_no"), 49),
                                    vec![sym("set!"), sym("v"), 1],
                                    vec![sym("set!"), sym("v"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 67, 1]]
                                ]
                            ]
                        ],
                        vec![
                            sym("aarch64"),
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("envp"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_envp"]], 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("envp"), 0],
                                    vec![sym("set!"), sym("v"), vec![sym("call"), "rt_aead_hw_probe", 0]],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("p_no"), sym("i64"), env_no_aead]],
                                        vec![
                                            sym("if"),
                                            xa_air_rt_w1d_zc_env_ch(sym("p_no"), 49),
                                            vec![sym("set!"), sym("v"), 1],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("hw"), sym("i64"), vec![sym("call-ext-raw"), "getauxval", 0, 16]]],
                                                vec![
                                                    sym("set!"),
                                                    sym("v"),
                                                    vec![sym("call"), "rt_aead_hw_probe", vec![sym("or"), vec![sym("shl"), sym("hw"), 1], 1]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("x86-64"),
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("envp"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_envp"]], 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("envp"), 0],
                                    vec![sym("set!"), sym("v"), vec![sym("call"), "rt_aead_hw_probe", 0]],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("p_no"), sym("i64"), env_no_aead],
                                            vec![
                                                sym("c0"),
                                                sym("i64"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("p_no"), 0],
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p_no")], 0]],
                                                    0
                                                ]
                                            ],
                                            vec![
                                                sym("c1"),
                                                sym("i64"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("and"), vec![sym(">="), sym("c0"), 49], vec![sym("<="), sym("c0"), 52]],
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p_no")], 1]],
                                                    1
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym("=="), sym("c0"), 49], vec![sym("=="), sym("c1"), 0]],
                                            vec![sym("set!"), sym("v"), 1],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("hw"), sym("i64"), vec![sym("call"), "rt_aead_hw_probe", 0]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("and"), vec![sym("=="), sym("c0"), 50], vec![sym("=="), sym("c1"), 0]],
                                                    vec![sym("set!"), sym("v"), vec![sym("and"), sym("hw"), -217]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("and"), vec![sym("=="), sym("c0"), 51], vec![sym("=="), sym("c1"), 0]],
                                                        vec![sym("set!"), sym("v"), vec![sym("and"), sym("hw"), -193]],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("and"), vec![sym("=="), sym("c0"), 52], vec![sym("=="), sym("c1"), 0]],
                                                            vec![sym("set!"), sym("v"), vec![sym("and"), sym("hw"), -129]],
                                                            vec![sym("set!"), sym("v"), sym("hw")]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("portable"), vec![sym("set!"), sym("v"), vec![sym("call"), "rt_aead_hw_probe", 0]]]
                    ],
                    vec![sym("store-rel"), sym("i64"), sym("p"), 0, sym("v")],
                    vec![sym("ret"), sym("v")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_sha256_hw_flag",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![
                    sym("static"),
                    vec![
                        sym("ret"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sha_ni"]], 0]
                    ]
                ],
                vec![sym("wasm32"), vec![sym("ret"), 0]],
                vec![sym("windows"), vec![sym("ret"), 0]],
                vec![sym("freestanding"), vec![sym("ret"), 0]],
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("pp"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_sha_hw_probed"]]]
                            ],
                            vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sha_ni"]]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), sym("pp"), 0], 0],
                            vec![sym("ret"), vec![sym("load-acq"), sym("i64"), sym("sp"), 0]]
                        ],
                        vec![
                            sym("let*"),
                            xa_append_fast(
                                sha_off_binds,
                                vec![
                                    vec![
                                        sym("v"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("or"), vec![sym("!="), sym("off1"), 0], vec![sym("!="), sym("off2"), 0]],
                                            0,
                                            1
                                        ]
                                    ]
                                ]
                            ),
                            vec![sym("store-rel"), sym("i64"), sym("sp"), 0, sym("v")],
                            vec![sym("store-rel"), sym("i64"), sym("pp"), 0, 1],
                            vec![sym("ret"), sym("v")]
                        ]
                    ]
                ],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("pp"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_sha_hw_probed"]]]
                            ],
                            vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sha_ni"]]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), sym("pp"), 0], 0],
                            vec![sym("ret"), vec![sym("load-acq"), sym("i64"), sym("sp"), 0]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("envp"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_envp"]], 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("envp"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("cur"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("sp"), 0]]],
                                    vec![sym("store-rel"), sym("i64"), sym("pp"), 0, 1],
                                    vec![sym("ret"), sym("cur")]
                                ]
                            ],
                            vec![
                                sym("let*"),
                                xa_append_fast(sha_off_binds, vec![vec![sym("v"), sym("i64"), 0]]),
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("=="), sym("off1"), 0], vec![sym("=="), sym("off2"), 0]],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("hw"), sym("i64"), vec![sym("call-ext-raw"), "getauxval", 0, 16]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("hw"), 64], 0],
                                            vec![
                                                sym("set!"),
                                                sym("v"),
                                                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("hw"), 32], 0], 1, 2]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("store-rel"), sym("i64"), sym("sp"), 0, sym("v")],
                                vec![sym("store-rel"), sym("i64"), sym("pp"), 0, 1],
                                vec![sym("ret"), sym("v")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("ret"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sha_ni"]], 0]
                    ]
                ]
            ]
        ]
    ]
}

/// Apple arm64 AEAD HW leaf stubs: mandatory ARMv8.0-Crypto AES/PMULL/NEON leaves use `a64-aead-hw` replacement.
pub fn xa_air_rt_w1d_aead_apple_stubs() -> Val {
    xa_air_rt_w1d_aead_stubs_for(sym("apple"))
}

/// Build `rt_zc_aead_check_seal` (`open-p = nil`) or `rt_zc_aead_check_open` (`open-p = t`), reading `args[0..95]` once.
// local
fn xa_air_rt_w1d_zc_aead_check_one(open_p: Val) -> Val {
    let binds = xa_append_fast(
        vec![
            vec![sym("kp"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 0]],
            vec![sym("klen"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 8]],
            vec![sym("np"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 16]],
            vec![sym("nlen"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 24]],
            vec![sym("ap"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 32]],
            vec![sym("alen"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 40]],
            vec![sym("sp"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 48]],
            vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 56]]
        ],
        if al_truthy(&(open_p)) {
            vec![
                vec![sym("tp"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 64]],
                vec![sym("tlen"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 72]],
                vec![sym("dp"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 80]],
                vec![sym("dcap"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 88]]
            ]
        } else {
            vec![
                vec![sym("dp"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 64]],
                vec![sym("dcap"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 72]],
                vec![sym("tp"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 80]],
                vec![sym("tlen"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 88]]
            ]
        }
    );
    let ovls = xa_append_fast(
        vec![
            vec![
                sym("!="),
                vec![sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("kp"), sym("klen")],
                0
            ],
            vec![sym("!="), vec![sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("np"), 12], 0],
            vec![
                sym("!="),
                vec![sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("ap"), sym("alen")],
                0
            ],
            vec![sym("!="), vec![sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("tp"), 16], 0]
        ],
        if al_truthy(&(open_p)) {
            None
        } else {
            vec![
                vec![sym("!="), vec![sym("call"), "rt_zc_overlaps", sym("tp"), 16, sym("sp"), sym("slen")], 0],
                vec![sym("!="), vec![sym("call"), "rt_zc_overlaps", sym("tp"), 16, sym("kp"), sym("klen")], 0],
                vec![sym("!="), vec![sym("call"), "rt_zc_overlaps", sym("tp"), 16, sym("np"), 12], 0],
                vec![sym("!="), vec![sym("call"), "rt_zc_overlaps", sym("tp"), 16, sym("ap"), sym("alen")], 0]
            ]
        }
    );
    vec![
        sym("routine"),
        (if al_truthy(&(open_p)) { "rt_zc_aead_check_open" } else { "rt_zc_aead_check_seal" }),
        vec![vec![sym("args"), sym("ptr")], vec![sym("req_klen"), sym("i64")], vec![sym("ctx"), sym("ptr")]],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("no-tc")],
        vec![sym("if"), vec![sym("=="), vec![sym("ptr->i64"), sym("args")], 0], vec![sym("ret"), -1]],
        vec![
            sym("let*"),
            binds,
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("!="), sym("klen"), sym("req_klen")],
                    vec![sym("!="), sym("nlen"), 12],
                    vec![sym("!="), sym("tlen"), 16]
                ],
                vec![sym("ret"), -1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 32, 1], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("np"), sym("nlen"), 12, 1], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("ap"), sym("alen"), 1073741824, 0], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("sp"), sym("slen"), 1073741824, 0], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("dp"), sym("dcap"), 1073741824, 0], 0],
                    vec![sym("<"), sym("dcap"), sym("slen")],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("tp"), sym("tlen"), 16, 1], 0]
                ],
                vec![sym("ret"), -1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("call"), "rt_zc_partial_overlaps", sym("dp"), sym("slen"), sym("sp"), sym("slen")],
                    0
                ],
                vec![sym("ret"), -1]
            ],
            vec![sym("if"), cons(sym("or"), ovls), vec![sym("ret"), -1]],
            vec![sym("store"), sym("i64"), sym("ctx"), 0, sym("kp")],
            vec![sym("store"), sym("i64"), sym("ctx"), 8, sym("np")],
            vec![sym("store"), sym("i64"), sym("ctx"), 16, sym("ap")],
            vec![sym("store"), sym("i64"), sym("ctx"), 24, sym("alen")],
            vec![sym("store"), sym("i64"), sym("ctx"), 32, sym("sp")],
            vec![sym("store"), sym("i64"), sym("ctx"), 40, sym("slen")],
            vec![sym("store"), sym("i64"), sym("ctx"), 48, sym("dp")],
            vec![sym("store"), sym("i64"), sym("ctx"), 56, sym("tp")],
            vec![sym("ret"), 0]
        ]
    ]
}

/// Validation, TBI-normalized overlap, and DSE-immune zeroing helpers for borrowed-buffer zero-copy crypto kernels.
// local
fn xa_air_rt_w1d_zc_helpers() -> Val {
    xa_append_fast(
        vec![
            vec![
                sym("routine"),
                "rt_zc_span_bad",
                vec![vec![sym("$x7"), sym("p"), sym("n"), sym("max_n"), sym("req_nonnull")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc")],
                vec![
                    sym("$x14"),
                    vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym(">"), sym("n"), sym("max_n")]],
                    1
                ],
                vec![
                    sym("impl"),
                    vec![
                        sym("aarch64"),
                        vec![
                            sym("$x9"),
                            vec![sym("pn"), vec![sym("and"), sym("p"), 72057594037927935]],
                            vec![
                                sym("$x14"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("pn"), 0],
                                    vec![sym("or"), vec![sym("!="), sym("req_nonnull"), 0], vec![sym(">"), sym("n"), 0]]
                                ],
                                1
                            ],
                            vec![
                                sym("$x14"),
                                vec![
                                    sym("and"),
                                    vec![sym(">"), sym("n"), 0],
                                    vec![
                                        sym("or"),
                                        vec![sym("u<"), vec![sym("+"), sym("pn"), sym("n")], sym("pn")],
                                        vec![sym("u>"), vec![sym("+"), sym("pn"), sym("n")], 72057594037927935]
                                    ]
                                ],
                                1
                            ]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("$x14"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("p"), 0],
                                vec![sym("or"), vec![sym("!="), sym("req_nonnull"), 0], vec![sym(">"), sym("n"), 0]]
                            ],
                            1
                        ],
                        vec![
                            sym("$x14"),
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("n"), 0],
                                vec![sym("u<"), vec![sym("+"), sym("p"), sym("n")], sym("p")]
                            ],
                            1
                        ]
                    ]
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_zc_overlaps",
                vec![vec![sym("$x7"), sym("a"), sym("alen"), sym("b"), sym("blen")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc")],
                vec![
                    sym("impl"),
                    vec![
                        sym("aarch64"),
                        vec![
                            sym("$x9"),
                            vec![
                                sym("an"),
                                vec![sym("and"), sym("a"), 72057594037927935],
                                sym("bn"),
                                vec![sym("and"), sym("b"), 72057594037927935]
                            ],
                            vec![
                                sym("$x14"),
                                vec![
                                    sym("and"),
                                    vec![sym(">"), sym("alen"), 0],
                                    vec![sym(">"), sym("blen"), 0],
                                    vec![sym("u<"), sym("an"), vec![sym("+"), sym("bn"), sym("blen")]],
                                    vec![sym("u<"), sym("bn"), vec![sym("+"), sym("an"), sym("alen")]]
                                ],
                                1
                            ]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("$x14"),
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("alen"), 0],
                                vec![sym(">"), sym("blen"), 0],
                                vec![sym("u<"), sym("a"), vec![sym("+"), sym("b"), sym("blen")]],
                                vec![sym("u<"), sym("b"), vec![sym("+"), sym("a"), sym("alen")]]
                            ],
                            1
                        ]
                    ]
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_zc_partial_overlaps",
                vec![vec![sym("$x7"), sym("a"), sym("alen"), sym("b"), sym("blen")]],
                sym("->"),
                vec![sym("i64")],
                vec![sym("attrs"), sym("noguard"), sym("no-tc")],
                vec![
                    sym("impl"),
                    vec![
                        sym("aarch64"),
                        vec![
                            sym("$x9"),
                            vec![
                                sym("an"),
                                vec![sym("and"), sym("a"), 72057594037927935],
                                sym("bn"),
                                vec![sym("and"), sym("b"), 72057594037927935]
                            ],
                            vec![
                                sym("$x14"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("an"), sym("bn")],
                                    vec![sym(">"), sym("alen"), 0],
                                    vec![sym(">"), sym("blen"), 0],
                                    vec![sym("u<"), sym("an"), vec![sym("+"), sym("bn"), sym("blen")]],
                                    vec![sym("u<"), sym("bn"), vec![sym("+"), sym("an"), sym("alen")]]
                                ],
                                1
                            ]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("$x14"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("a"), sym("b")],
                                vec![sym(">"), sym("alen"), 0],
                                vec![sym(">"), sym("blen"), 0],
                                vec![sym("u<"), sym("a"), vec![sym("+"), sym("b"), sym("blen")]],
                                vec![sym("u<"), sym("b"), vec![sym("+"), sym("a"), sym("alen")]]
                            ],
                            1
                        ]
                    ]
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("routine"),
                "rt_zc_zero_bytes",
                vec![vec![sym("$x7"), sym("p"), sym("n")]],
                sym("->"),
                None,
                vec![sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline")],
                vec![sym("if"), vec![sym("<="), sym("n"), 0], vec![sym("ret")]],
                vec![
                    sym("impl"),
                    vec![
                        sym("aarch64"),
                        vec![sym("$x13"), vec![sym("and"), sym("p"), 72057594037927935], vec![sym("ret")]]
                    ],
                    vec![sym("portable"), vec![sym("$x13"), sym("p"), vec![sym("ret")]]]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("i"), 0],
                    vec![
                        sym("while"),
                        vec![
                            sym("and"),
                            vec![sym("<"), sym("i"), sym("n")],
                            vec![sym("!="), vec![sym("and"), vec![sym("+"), sym("p"), sym("i")], 7], 0]
                        ],
                        vec![
                            sym("store-rel"),
                            sym("i8"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("p"), sym("i")]],
                            0,
                            vec![sym("trunc"), sym("i8"), 0]
                        ],
                        vec![sym("$x23"), sym("i"), 1]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<="), vec![sym("+"), sym("i"), 8], sym("n")],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), sym("i")]], 0, 0],
                        vec![sym("$x23"), sym("i"), 8]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("n")],
                        vec![
                            sym("store-rel"),
                            sym("i8"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("p"), sym("i")]],
                            0,
                            vec![sym("trunc"), sym("i8"), 0]
                        ],
                        vec![sym("$x23"), sym("i"), 1]
                    ]
                ],
                vec![sym("fence")]
            ]
        ],
        vec![xa_air_rt_w1d_zc_aead_check_one(None), xa_air_rt_w1d_zc_aead_check_one(true)]
    )
}

/// Build `rt_zc_aes_gcm_open_k` (`nc = nil`) or `rt_zc_aes_gcm_open_noclobb_k` (`nc = t`) from one AST template.
// local
fn xa_air_rt_w1d_zc_gcm_open_k_one(nm: Val, nc: Val) -> Val {
    vec![
        sym("routine"),
        nm,
        vec![vec![sym("args"), sym("ptr")], vec![sym("klen"), sym("i64")], vec![sym("nr"), sym("i64")]],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("no-tc")],
        vec![
            sym("let"),
            vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 112]]],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("call"), "rt_zc_aead_check_open", sym("args"), sym("klen"), sym("ctx")], 0],
                vec![sym("ret"), -1]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 40]],
                    vec![sym("dp"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 48]],
                    vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1d_aead_hw_flags"]]
                ],
                vec![sym("store"), sym("i64"), sym("ctx"), 64, (if al_truthy(&(nc)) { 2 } else { 1 })],
                vec![sym("store"), sym("i64"), sym("ctx"), 72, sym("fl")],
                vec![sym("store"), sym("i64"), sym("ctx"), 80, 12],
                vec![sym("store"), sym("i64"), sym("ctx"), 88, 0],
                vec![sym("store"), sym("i64"), sym("ctx"), 96, 0],
                vec![sym("store"), sym("i64"), sym("ctx"), 104, 0],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("fl"), 2], 0],
                    if al_truthy(&(nc)) {
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("ok"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("nr"), 14],
                                        vec![sym("call"), "rt_aead_aes256_gcm_hw", vec![sym("ptr->i64"), sym("ctx")]],
                                        vec![sym("call"), "rt_aead_aes128_gcm_hw", vec![sym("ptr->i64"), sym("ctx")]]
                                    ]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("select"), vec![sym("=="), sym("ok"), 1], sym("slen"), -2]]
                        ]
                    } else {
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("ok"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("nr"), 14],
                                        vec![sym("call"), "rt_aead_aes256_gcm_hw", vec![sym("ptr->i64"), sym("ctx")]],
                                        vec![sym("call"), "rt_aead_aes128_gcm_hw", vec![sym("ptr->i64"), sym("ctx")]]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("=="), sym("ok"), 1], vec![sym("ret"), sym("slen")]],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("slen"), 0],
                                vec![sym("call-void"), "rt_zc_zero_bytes", sym("dp"), sym("slen")]
                            ],
                            vec![sym("ret"), -2]
                        ]
                    },
                    vec![
                        sym("ret"),
                        vec![
                            sym("select"),
                            vec![sym("=="), vec![sym("call"), "rt_w1d_aes_gcm_sw", sym("ctx"), sym("nr")], 1],
                            sym("slen"),
                            -2
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Build `rt_zc_chacha20_poly1305_open_ctx` (`nc = nil`) or `rt_zc_chacha20_poly1305_open_noclobb_ctx` (`nc = t`).
// local
fn xa_air_rt_w1d_zc_cc_open_one(nm: Val, nc: Val) -> Val {
    vec![
        sym("routine"),
        nm,
        vec![vec![sym("args"), sym("ptr")]],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("no-tc")],
        vec![
            sym("let"),
            vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 88]]],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("call"), "rt_zc_aead_check_open", sym("args"), 32, sym("ctx")], 0],
                vec![sym("ret"), -1]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 40]],
                    vec![sym("dp"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 48]],
                    vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1d_aead_hw_flags"]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("fl"), 68], 0],
                    if al_truthy(&(nc)) {
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), sym("ctx"), 80, sym("fl")],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("select"),
                                    vec![sym("=="), vec![sym("call"), "rt_zc_cc_aead_hw", sym("ctx"), 1], 1],
                                    sym("slen"),
                                    -2
                                ]
                            ]
                        ]
                    } else {
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), sym("ctx"), 80, sym("fl")],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("call"), "rt_zc_cc_aead_hw", sym("ctx"), 1], 1],
                                vec![sym("ret"), sym("slen")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("slen"), 0],
                                vec![sym("call-void"), "rt_zc_zero_bytes", sym("dp"), sym("slen")]
                            ],
                            vec![sym("ret"), -2]
                        ]
                    }
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("rc"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_zc_cc_open_sw_inner",
                                sym("ctx"),
                                sym("slen"),
                                sym("dp"),
                                (if al_truthy(&(nc)) { 1 } else { 0 })
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_w1d_aes_scrub_stack"],
                    vec![sym("ret"), sym("rc")]
                ]
            ]
        ]
    ]
}

/// Build a 1-arg `((args ptr)) -> (i64)` tailcall wrapper `(tailcall tgt args a b)`.
// local
fn xa_air_rt_w1d_zc_tc_args(nm: Val, tgt: Val, a: Val, b: Val) -> Val {
    vec![
        sym("routine"),
        nm,
        vec![vec![sym("args"), sym("ptr")]],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("no-tc")],
        vec![sym("tailcall"), tgt, sym("args"), a, b]
    ]
}

/// Build a 1-arg `((ctxp i64)) -> (i64)` wipe wrapper `(tailcall "rt_zc_ctx_wipe_k" ctxp csz)`.
// local
fn xa_air_rt_w1d_zc_tc_wipe(nm: Val, csz: Val) -> Val {
    vec![
        sym("routine"),
        nm,
        vec![vec![sym("ctxp"), sym("i64")]],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("no-tc")],
        vec![sym("tailcall"), "rt_zc_ctx_wipe_k", sym("ctxp"), csz]
    ]
}

/// Build a 6-arg one-shot AES-128/256-ECB block wrapper enforcing `klen == want_klen` with zero TC arg spills.
// local
fn xa_air_rt_w1d_zc_ecb_blk_one(nm: Val, want_klen: Val) -> Val {
    vec![
        sym("routine"),
        nm,
        vec![
            vec![sym("kp"), sym("i64")],
            vec![sym("klen"), sym("i64")],
            vec![sym("ip"), sym("i64")],
            vec![sym("ilen"), sym("i64")],
            vec![sym("op"), sym("i64")],
            vec![sym("ocap"), sym("i64")]
        ],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("no-tc")],
        vec![sym("if"), vec![sym("!="), sym("klen"), want_klen], vec![sym("ret"), -1]],
        vec![
            sym("tailcall"),
            "rt_zc_aes_ecb_block_k",
            sym("kp"),
            want_klen,
            sym("ip"),
            sym("ilen"),
            sym("op"),
            sym("ocap")
        ]
    ]
}

/// Borrowed-buffer zero-copy AES-128/256-GCM, ChaCha20-Poly1305, SHA-256, HMAC-SHA256, and one-shot AES-ECB kernels.
// local
fn xa_air_rt_w1d_zc_kernels() -> Val {
    xa_append_fast(vec![
        vec![
            sym("routine"),
            "rt_zc_aes_gcm_seal_k",
            vec![vec![sym("args"), sym("ptr")], vec![sym("$x7"), sym("klen"), sym("nr")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let"),
                vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 112]]],
                vec![
                    sym("$x14"),
                    vec![sym("!="), vec![sym("call"), "rt_zc_aead_check_seal", sym("args"), sym("klen"), sym("ctx")], 0],
                    -1
                ],
                vec![
                    sym("$x9"),
                    vec![sym("slen"), vec![sym("load"), sym("i64"), sym("ctx"), 40]],
                    vec![sym("$x3"), sym("ctx"), 64, 0, 80, 12, 88, 0, 96, 0, 104, 0],
                    vec![
                        sym("ret"),
                        vec![
                            sym("select"),
                            vec![sym("=="), vec![sym("call"), "rt_w1d_aes_gcm_dispatch", sym("ctx"), sym("nr")], 1],
                            sym("slen"),
                            -1
                        ]
                    ]
                ]
            ]
        ],
        xa_air_rt_w1d_zc_gcm_open_k_one("rt_zc_aes_gcm_open_k", None),
        xa_air_rt_w1d_zc_gcm_open_k_one("rt_zc_aes_gcm_open_noclobb_k", true),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_seal_ctx", "rt_zc_aes_gcm_seal_k", 16, 10),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_open_ctx", "rt_zc_aes_gcm_open_k", 16, 10),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_open_noclobb_ctx", "rt_zc_aes_gcm_open_noclobb_k", 16, 10),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_seal_ctx", "rt_zc_aes_gcm_seal_k", 32, 14),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_open_ctx", "rt_zc_aes_gcm_open_k", 32, 14),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_open_noclobb_ctx", "rt_zc_aes_gcm_open_noclobb_k", 32, 14),
        vec![
            sym("routine"),
            "rt_zc_cc_aead_hw",
            vec![vec![sym("ctx"), sym("ptr")], vec![sym("isdec"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("$x3"), sym("ctx"), 64, sym("isdec"), 72, 0],
            vec![
                sym("$x9"),
                vec![
                    sym("fl"),
                    vec![sym("load"), sym("i64"), sym("ctx"), 80],
                    sym("ilen"),
                    vec![sym("load"), sym("i64"), sym("ctx"), 40],
                    sym("rc"),
                    -1
                ],
                vec![
                    sym("$x15"),
                    vec![
                        sym("and"),
                        vec![sym("!="), vec![sym("and"), sym("fl"), 16], 0],
                        vec![sym(">"), sym("ilen"), 512]
                    ],
                    sym("rc"),
                    vec![sym("call"), "rt_aead_chacha20_avx512", vec![sym("ptr->i64"), sym("ctx")]]
                ],
                vec![
                    sym("$x15"),
                    vec![sym("<"), sym("rc"), 0],
                    sym("rc"),
                    vec![sym("call"), "rt_aead_chacha20_avx2", vec![sym("ptr->i64"), sym("ctx")]]
                ],
                vec![sym("ret"), sym("rc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_zc_cc_seal_sw_inner",
            vec![vec![sym("ctx"), sym("ptr")], vec![sym("slen"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline")],
            vec![
                sym("let"),
                vec![
                    vec![sym("otk"), sym("ptr"), vec![sym("alloca"), 64]],
                    vec![
                        sym("$x2"),
                        sym("kp"),
                        vec![sym("load"), sym("i64"), sym("ctx"), 0],
                        sym("np"),
                        vec![sym("load"), sym("i64"), sym("ctx"), 8],
                        sym("dp"),
                        vec![sym("load"), sym("i64"), sym("ctx"), 48]
                    ]
                ],
                vec![sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0, sym("otk")],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("slen"), 0],
                    vec![
                        sym("call-void"),
                        "rt_w1d_chacha20_xor_sw",
                        sym("kp"),
                        sym("np"),
                        1,
                        vec![sym("load"), sym("i64"), sym("ctx"), 32],
                        sym("slen"),
                        sym("dp")
                    ]
                ],
                vec![
                    sym("call-void"),
                    "rt_w1d_poly1305_aead",
                    sym("otk"),
                    vec![sym("load"), sym("i64"), sym("ctx"), 16],
                    vec![sym("load"), sym("i64"), sym("ctx"), 24],
                    sym("dp"),
                    sym("slen"),
                    vec![sym("load"), sym("i64"), sym("ctx"), 56]
                ],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("otk"), 64],
                vec![sym("ret"), sym("slen")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_zc_cc_open_sw_inner",
            vec![vec![sym("ctx"), sym("ptr")], vec![sym("$x7"), sym("slen"), sym("dp"), sym("nc")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline")],
            vec![
                sym("let"),
                vec![
                    vec![sym("otk"), sym("ptr"), vec![sym("alloca"), 64]],
                    vec![sym("ctag"), sym("ptr"), vec![sym("alloca"), 16]],
                    vec![
                        sym("$x2"),
                        sym("kp"),
                        vec![sym("load"), sym("i64"), sym("ctx"), 0],
                        sym("np"),
                        vec![sym("load"), sym("i64"), sym("ctx"), 8],
                        sym("sp"),
                        vec![sym("load"), sym("i64"), sym("ctx"), 32]
                    ]
                ],
                vec![sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0, sym("otk")],
                vec![
                    sym("call-void"),
                    "rt_w1d_poly1305_aead",
                    sym("otk"),
                    vec![sym("load"), sym("i64"), sym("ctx"), 16],
                    vec![sym("load"), sym("i64"), sym("ctx"), 24],
                    sym("sp"),
                    sym("slen"),
                    vec![sym("ptr->i64"), sym("ctag")]
                ],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("otk"), 64],
                vec![
                    sym("$x8"),
                    vec![
                        sym("ok"),
                        vec![
                            sym("call"),
                            "rt_w1d_aead_tag_eq",
                            vec![sym("ptr->i64"), sym("ctag")],
                            vec![sym("load"), sym("i64"), sym("ctx"), 56]
                        ],
                        sym("mode"),
                        vec![
                            sym("$x12"),
                            sym("nc"),
                            vec![sym("-"), 1, vec![sym("shl"), sym("ok"), 1]],
                            vec![sym("-"), 0, sym("ok")]
                        ]
                    ],
                    vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("ctag"), 16],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("slen"), 0],
                        vec![
                            sym("call-void"),
                            "rt_w1d_chacha20_xor_open_sw",
                            sym("kp"),
                            sym("np"),
                            sym("sp"),
                            sym("slen"),
                            sym("dp"),
                            sym("mode")
                        ]
                    ],
                    vec![sym("ret"), vec![sym("select"), vec![sym("=="), sym("ok"), 1], sym("slen"), -2]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_zc_chacha20_poly1305_seal_ctx",
            vec![vec![sym("args"), sym("ptr")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let"),
                vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 88]]],
                vec![
                    sym("$x14"),
                    vec![sym("!="), vec![sym("call"), "rt_zc_aead_check_seal", sym("args"), 32, sym("ctx")], 0],
                    -1
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("slen"),
                        vec![sym("load"), sym("i64"), sym("ctx"), 40],
                        sym("fl"),
                        vec![sym("call"), "rt_w1d_aead_hw_flags"]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("!="), vec![sym("and"), sym("fl"), 68], 0],
                        vec![sym("store"), sym("i64"), sym("ctx"), 80, sym("fl")],
                        vec![
                            sym("ret"),
                            vec![
                                sym("select"),
                                vec![sym("=="), vec![sym("call"), "rt_zc_cc_aead_hw", sym("ctx"), 0], 1],
                                sym("slen"),
                                -1
                            ]
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("rc"), vec![sym("call"), "rt_zc_cc_seal_sw_inner", sym("ctx"), sym("slen")]],
                        vec![sym("call-void"), "rt_w1d_aes_scrub_stack"],
                        vec![sym("ret"), sym("rc")]
                    ]
                ]
            ]
        ],
        xa_air_rt_w1d_zc_cc_open_one("rt_zc_chacha20_poly1305_open_ctx", None),
        xa_air_rt_w1d_zc_cc_open_one("rt_zc_chacha20_poly1305_open_noclobb_ctx", true),
        vec![
            sym("routine"),
            "rt_zc_sha256_raw",
            vec![vec![sym("$x7"), sym("mp"), sym("mlen"), sym("op"), sym("ocap")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("$x14"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("mp"), sym("mlen"), 1073741824, 0], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("op"), sym("ocap"), 1073741824, 1], 0],
                    vec![sym("<"), sym("ocap"), 32],
                    vec![
                        sym("!="),
                        vec![sym("call"), "rt_zc_partial_overlaps", sym("op"), 32, sym("mp"), sym("mlen")],
                        0
                    ]
                ],
                -1
            ],
            vec![sym("call-void"), "rt_sha256_raw", sym("mp"), sym("mlen"), sym("op")],
            vec![sym("ret"), 32]
        ],
        vec![
            sym("routine"),
            "rt_zc_hmac_sha256_raw",
            vec![vec![sym("$x7"), sym("kp"), sym("klen"), sym("mp"), sym("mlen"), sym("op"), sym("ocap")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("$x14"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 1073741824, 0], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("mp"), sym("mlen"), 1073741824, 0], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("op"), sym("ocap"), 1073741824, 1], 0],
                    vec![sym("<"), sym("ocap"), 32],
                    vec![
                        sym("!="),
                        vec![sym("call"), "rt_zc_partial_overlaps", sym("op"), 32, sym("mp"), sym("mlen")],
                        0
                    ],
                    vec![sym("!="), vec![sym("call"), "rt_zc_overlaps", sym("op"), 32, sym("kp"), sym("klen")], 0]
                ],
                -1
            ],
            vec![
                sym("call-void"),
                "rt_hmac_sha256_raw",
                sym("kp"),
                sym("klen"),
                sym("mp"),
                sym("mlen"),
                sym("op")
            ],
            vec![sym("ret"), 32]
        ],
        vec![
            sym("routine"),
            "rt_zc_hmac_sha256_trunc_raw",
            vec![vec![sym("$x7"), sym("kp"), sym("klen"), sym("mp"), sym("mlen"), sym("op"), sym("olen")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("$x14"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 1073741824, 0], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("mp"), sym("mlen"), 1073741824, 0], 0],
                    vec![sym("<"), sym("olen"), 1],
                    vec![sym(">"), sym("olen"), 32],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("op"), sym("olen"), 32, 1], 0],
                    vec![
                        sym("!="),
                        vec![sym("call"), "rt_zc_partial_overlaps", sym("op"), sym("olen"), sym("mp"), sym("mlen")],
                        0
                    ],
                    vec![
                        sym("!="),
                        vec![sym("call"), "rt_zc_overlaps", sym("op"), sym("olen"), sym("kp"), sym("klen")],
                        0
                    ]
                ],
                -1
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("olen"), 32],
                vec![
                    sym("call-void"),
                    "rt_hmac_sha256_raw",
                    sym("kp"),
                    sym("klen"),
                    sym("mp"),
                    sym("mlen"),
                    sym("op")
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("tmp"), sym("ptr"), vec![sym("alloca"), 32]], vec![sym("i"), sym("i64"), 0]],
                    vec![
                        sym("call-void"),
                        "rt_hmac_sha256_raw",
                        sym("kp"),
                        sym("klen"),
                        sym("mp"),
                        sym("mlen"),
                        vec![sym("ptr->i64"), sym("tmp")]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("olen")],
                        vec![
                            sym("store"),
                            sym("i8"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("op"), sym("i")]],
                            0,
                            vec![sym("load"), sym("i8"), sym("tmp"), vec![sym("and"), sym("i"), 31]]
                        ],
                        vec![sym("$x23"), sym("i"), 1]
                    ],
                    vec![sym("store-rel"), sym("i64"), sym("tmp"), 0, 0],
                    vec![sym("store-rel"), sym("i64"), sym("tmp"), 8, 0],
                    vec![sym("store-rel"), sym("i64"), sym("tmp"), 16, 0],
                    vec![sym("store-rel"), sym("i64"), sym("tmp"), 24, 0],
                    vec![sym("fence")]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("call"), "rt_w1d_sha256_hw_flag"], 0],
                vec![sym("call-void"), "rt_w1d_aes_scrub_stack"]
            ],
            vec![sym("ret"), sym("olen")]
        ],
        vec![
            sym("routine"),
            "rt_zc_aes_ecb_block_k",
            vec![vec![sym("$x7"), sym("kp"), sym("klen"), sym("ip"), sym("ilen"), sym("op"), sym("ocap")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("$x14"),
                vec![
                    sym("or"),
                    vec![sym("!="), sym("ilen"), 16],
                    vec![sym("<"), sym("ocap"), 16],
                    vec![sym(">"), sym("ocap"), 1073741824],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 32, 1], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("ip"), 16, 16, 1], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("op"), sym("ocap"), 1073741824, 1], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_partial_overlaps", sym("op"), 16, sym("ip"), 16], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_overlaps", sym("op"), 16, sym("kp"), sym("klen")], 0]
                ],
                -1
            ],
            vec![
                sym("$x9"),
                vec![sym("fl"), vec![sym("call"), "rt_w1d_aead_hw_flags"]],
                vec![
                    sym("$x12"),
                    vec![sym("and"), sym("fl"), 2],
                    vec![
                        sym("let"),
                        vec![vec![sym("ectx"), sym("ptr"), vec![sym("alloca"), 40]]],
                        vec![sym("$x3"), sym("ectx"), 0, sym("kp"), 8, sym("ip"), 16, sym("op"), 24, 0, 32, 0],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("klen"), 16],
                            vec![sym("call"), "rt_aead_aes128_ecb_hw", vec![sym("ptr->i64"), sym("ectx")]],
                            vec![sym("call"), "rt_aead_aes256_ecb_hw", vec![sym("ptr->i64"), sym("ectx")]]
                        ],
                        vec![sym("ret"), 16]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("rk"), sym("ptr"), vec![sym("alloca"), 240]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("klen"), 16],
                        vec![sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), sym("rk")],
                        vec![sym("call-void"), "rt_w1d_aes256_expand_sw", sym("kp"), sym("rk")]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_w1d_aes_enc_sw",
                        sym("rk"),
                        vec![sym("if"), vec![sym("=="), sym("klen"), 16], 10, 14],
                        sym("ip"),
                        sym("op")
                    ],
                    vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("rk"), 240],
                    vec![sym("call-void"), "rt_w1d_aes_scrub_stack"],
                    vec![sym("ret"), 16]
                ]
            ]
        ]
    ], vec![
        xa_air_rt_w1d_zc_ecb_blk_one("rt_zc_aes128_ecb_block_raw", 16),
        xa_air_rt_w1d_zc_ecb_blk_one("rt_zc_aes256_ecb_block_raw", 32)
    ])
}

/// Build `rt_b_bytes_chacha20_block` (`xor-p = nil`) or `rt_b_bytes_chacha20_xor` (`xor-p = t`) onto header `hdr`.
// local
fn xa_air_rt_w1d_zc_cc_b_one(hdr: Val, xor_p: Val) -> Val {
    let body = if al_truthy(&(xor_p)) {
        vec![
            sym("let"),
            vec![
                vec![sym("ctr"), sym("i64"), vec![sym("sar"), sym("wc"), 3]],
                vec![
                    sym("dlen"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wd"), 2]], 8]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("ctr"), 0], vec![sym(">"), sym("ctr"), 4294967295]],
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_cc_bad_ctr"]],
                    vec![sym("ret"), vec![None]]
                ]
            ],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym(">"), sym("dlen"), 0],
                    vec![
                        sym(">"),
                        vec![sym("+"), sym("ctr"), vec![sym("+"), vec![sym("shr"), vec![sym("-"), sym("dlen"), 1], 6], 1]],
                        4294967296
                    ]
                ],
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_cc_ctr_ovf"]],
                    vec![sym("ret"), vec![None]]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("dlen"), 4]]]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("dlen"), 0],
                vec![sym("ret"), vec![sym("call"), "rt_str_alloc", 0]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc_any", sym("dlen")]],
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
                        sym("dp"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("data")], 2], 16]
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
                    vec![sym("!="), vec![sym("and"), sym("fl"), 102], 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 56]]],
                        vec![sym("store"), sym("i64"), sym("ctx"), 0, sym("kp")],
                        vec![sym("store"), sym("i64"), sym("ctx"), 8, sym("np")],
                        vec![sym("store"), sym("i64"), sym("ctx"), 16, sym("ctr")],
                        vec![sym("store"), sym("i64"), sym("ctx"), 24, sym("dp")],
                        vec![sym("store"), sym("i64"), sym("ctx"), 32, sym("dlen")],
                        vec![sym("store"), sym("i64"), sym("ctx"), 40, sym("op")],
                        vec![sym("store"), sym("i64"), sym("ctx"), 48, sym("fl")],
                        vec![sym("call"), "rt_aead_chacha20_xor_hw", vec![sym("ptr->i64"), sym("ctx")]]
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("call-void"),
                            "rt_w1d_chacha20_xor_sw",
                            sym("kp"),
                            sym("np"),
                            sym("ctr"),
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
    } else {
        vec![
            sym("let"),
            vec![vec![sym("ctr"), sym("i64"), vec![sym("sar"), sym("wc"), 3]]],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("ctr"), 0], vec![sym(">"), sym("ctr"), 4294967295]],
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_cc_bad_ctr"]],
                    vec![sym("ret"), vec![None]]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("call-void"), "rt_w1d_sb_charge", 4]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", 64]],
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
                        sym("op"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16]
                    ],
                    vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1d_aead_hw_flags"]]
                ],
                vec![
                    sym("call-void"),
                    "rt_w1d_chacha20_block_hw",
                    sym("kp"),
                    sym("np"),
                    sym("ctr"),
                    sym("op"),
                    sym("fl")
                ],
                vec![sym("ret"), sym("out")]
            ]
        ]
    };
    xa_append_fast(
        hdr,
        vec![
            if al_truthy(&(xor_p)) {
                vec![
                    vec![sym("key"), sym("val")],
                    vec![sym("ctrv"), sym("val")],
                    vec![sym("nonce"), sym("val")],
                    vec![sym("data"), sym("val")]
                ]
            } else {
                vec![vec![sym("key"), sym("val")], vec![sym("ctrv"), sym("val")], vec![sym("nonce"), sym("val")]]
            },
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                if al_truthy(&(xor_p)) {
                    vec![
                        vec![sym("wk"), sym("i64"), vec![sym("val->i64"), sym("key")]],
                        vec![sym("wc"), sym("i64"), vec![sym("val->i64"), sym("ctrv")]],
                        vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("nonce")]],
                        vec![sym("wd"), sym("i64"), vec![sym("val->i64"), sym("data")]]
                    ]
                } else {
                    vec![
                        vec![sym("wk"), sym("i64"), vec![sym("val->i64"), sym("key")]],
                        vec![sym("wc"), sym("i64"), vec![sym("val->i64"), sym("ctrv")]],
                        vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("nonce")]]
                    ]
                },
                if al_truthy(&(xor_p)) {
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wk"), 7], 2],
                            vec![
                                sym("or"),
                                vec![sym("!="), vec![sym("and"), sym("wn"), 7], 2],
                                vec![sym("!="), vec![sym("and"), sym("wd"), 7], 2]
                            ]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                    ]
                } else {
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("wk"), 7], 2],
                            vec![sym("!="), vec![sym("and"), sym("wn"), 7], 2]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                    ]
                },
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), sym("wc"), 7], 6],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_cc_bad_ctr"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wc"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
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
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_cc_bad_key"]],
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
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_cc_bad_nonce"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                body
            ]
        ]
    )
}

/// Standalone SIMD ChaCha20 1-block dispatcher and pure `bytes-chacha20-{block,xor}` builtins.
// local
fn xa_air_rt_w1d_zc_cc_builtins() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1d_chacha20_block_hw",
            vec![vec![sym("$x7"), sym("kp"), sym("np"), sym("ctr"), sym("outp"), sym("fl")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("$x12"),
                vec![sym("and"), sym("fl"), 102],
                vec![
                    sym("let"),
                    vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 40]]],
                    vec![
                        sym("$x3"),
                        sym("ctx"),
                        0,
                        sym("kp"),
                        8,
                        sym("np"),
                        16,
                        sym("ctr"),
                        24,
                        sym("outp"),
                        32,
                        sym("fl")
                    ],
                    vec![sym("call"), "rt_aead_chacha20_block_hw", vec![sym("ptr->i64"), sym("ctx")]],
                    vec![sym("ret")]
                ]
            ],
            vec![
                sym("call-void"),
                "rt_w1d_chacha20_block_sw",
                sym("kp"),
                sym("np"),
                sym("ctr"),
                vec![sym("i64->ptr"), sym("outp")]
            ],
            vec![sym("call-void"), "rt_w1d_aes_scrub_stack"]
        ],
        xa_air_rt_w1d_zc_cc_b_one(vec![sym("routine"), "rt_b_bytes_chacha20_block"], None),
        xa_air_rt_w1d_zc_cc_b_one(vec![sym("routine"), "rt_b_bytes_chacha20_xor"], true)
    ]
}

/// Zero-copy TC-free ChaCha20 block, QUIC HP mask, and multi-block XOR kernels (TBI/56-bit wrap & overlap safe).
// local
fn xa_air_rt_w1d_zc_cc_stream_kernels() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_zc_chacha20_block_raw",
            vec![vec![sym("args"), sym("ptr")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("$x14"), vec![sym("=="), vec![sym("ptr->i64"), sym("args")], 0], -1],
            vec![
                sym("$x8"),
                vec![
                    sym("kp"),
                    vec![sym("load"), sym("i64"), sym("args"), 0],
                    sym("klen"),
                    vec![sym("load"), sym("i64"), sym("args"), 8],
                    sym("ctr"),
                    vec![sym("load"), sym("i64"), sym("args"), 16],
                    sym("np"),
                    vec![sym("load"), sym("i64"), sym("args"), 24],
                    sym("nlen"),
                    vec![sym("load"), sym("i64"), sym("args"), 32],
                    sym("op"),
                    vec![sym("load"), sym("i64"), sym("args"), 40],
                    sym("ocap"),
                    vec![sym("load"), sym("i64"), sym("args"), 48]
                ],
                vec![
                    sym("$x14"),
                    vec![
                        sym("or"),
                        vec![sym("!="), sym("klen"), 32],
                        vec![sym("!="), sym("nlen"), 12],
                        vec![sym("<"), sym("ctr"), 0],
                        vec![sym(">"), sym("ctr"), 4294967295],
                        vec![sym("<"), sym("ocap"), 64],
                        vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("kp"), 32, 32, 1], 0],
                        vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("np"), 12, 12, 1], 0],
                        vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("op"), sym("ocap"), 1073741824, 1], 0],
                        vec![sym("!="), vec![sym("call"), "rt_zc_overlaps", sym("op"), 64, sym("kp"), 32], 0],
                        vec![sym("!="), vec![sym("call"), "rt_zc_overlaps", sym("op"), 64, sym("np"), 12], 0]
                    ],
                    -1
                ],
                vec![
                    sym("$x9"),
                    vec![sym("fl"), vec![sym("call"), "rt_w1d_aead_hw_flags"]],
                    vec![
                        sym("$x12"),
                        vec![sym("and"), sym("fl"), 102],
                        vec![
                            sym("let"),
                            vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 40]]],
                            vec![
                                sym("$x3"),
                                sym("ctx"),
                                0,
                                sym("kp"),
                                8,
                                sym("np"),
                                16,
                                sym("ctr"),
                                24,
                                sym("op"),
                                32,
                                sym("fl")
                            ],
                            vec![sym("call"), "rt_aead_chacha20_block_hw", vec![sym("ptr->i64"), sym("ctx")]]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_w1d_chacha20_block_sw",
                                sym("kp"),
                                sym("np"),
                                sym("ctr"),
                                vec![sym("i64->ptr"), sym("op")]
                            ],
                            vec![sym("call-void"), "rt_w1d_aes_scrub_stack"]
                        ]
                    ],
                    vec![sym("ret"), 64]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_zc_chacha20_hp_mask_raw",
            vec![vec![sym("$x7"), sym("kp"), sym("klen"), sym("sp"), sym("slen"), sym("mp"), sym("mcap")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("$x14"),
                vec![
                    sym("or"),
                    vec![sym("!="), sym("klen"), 32],
                    vec![sym("!="), sym("slen"), 16],
                    vec![sym("<"), sym("mcap"), 5],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("kp"), 32, 32, 1], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("sp"), 16, 16, 1], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("mp"), sym("mcap"), 1073741824, 1], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_overlaps", sym("mp"), 5, sym("kp"), 32], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_overlaps", sym("mp"), 5, sym("sp"), 16], 0]
                ],
                -1
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("ctr"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("sp")], 0]]
                    ],
                    vec![sym("blk"), sym("ptr"), vec![sym("alloca"), 64]],
                    vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1d_aead_hw_flags"]]
                ],
                vec![
                    sym("$x12"),
                    vec![sym("and"), sym("fl"), 102],
                    vec![
                        sym("let"),
                        vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 40]]],
                        vec![
                            sym("$x3"),
                            sym("ctx"),
                            0,
                            sym("kp"),
                            8,
                            vec![sym("+"), sym("sp"), 4],
                            16,
                            sym("ctr"),
                            24,
                            vec![sym("ptr->i64"), sym("blk")],
                            32,
                            sym("fl")
                        ],
                        vec![sym("call"), "rt_aead_chacha20_block_hw", vec![sym("ptr->i64"), sym("ctx")]]
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("call-void"),
                            "rt_w1d_chacha20_block_sw",
                            sym("kp"),
                            vec![sym("+"), sym("sp"), 4],
                            sym("ctr"),
                            sym("blk")
                        ],
                        vec![sym("call-void"), "rt_w1d_aes_scrub_stack"]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    vec![sym("i64->ptr"), sym("mp")],
                    0,
                    vec![sym("load"), sym("i32"), sym("blk"), 0]
                ],
                vec![
                    sym("store"),
                    sym("i8"),
                    vec![sym("i64->ptr"), sym("mp")],
                    4,
                    vec![sym("load"), sym("i8"), sym("blk"), 4]
                ],
                vec![sym("store-rel"), sym("i64"), sym("blk"), 0, 0],
                vec![sym("store-rel"), sym("i64"), sym("blk"), 8, 0],
                vec![sym("store-rel"), sym("i64"), sym("blk"), 16, 0],
                vec![sym("store-rel"), sym("i64"), sym("blk"), 24, 0],
                vec![sym("store-rel"), sym("i64"), sym("blk"), 32, 0],
                vec![sym("store-rel"), sym("i64"), sym("blk"), 40, 0],
                vec![sym("store-rel"), sym("i64"), sym("blk"), 48, 0],
                vec![sym("store-rel"), sym("i64"), sym("blk"), 56, 0],
                vec![sym("fence")],
                vec![sym("ret"), 5]
            ]
        ],
        vec![
            sym("routine"),
            "rt_zc_chacha20_xor_raw",
            vec![vec![sym("args"), sym("ptr")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("$x14"), vec![sym("=="), vec![sym("ptr->i64"), sym("args")], 0], -1],
            vec![
                sym("$x8"),
                vec![
                    sym("kp"),
                    vec![sym("load"), sym("i64"), sym("args"), 0],
                    sym("klen"),
                    vec![sym("load"), sym("i64"), sym("args"), 8],
                    sym("ctr"),
                    vec![sym("load"), sym("i64"), sym("args"), 16],
                    sym("np"),
                    vec![sym("load"), sym("i64"), sym("args"), 24],
                    sym("nlen"),
                    vec![sym("load"), sym("i64"), sym("args"), 32],
                    sym("sp"),
                    vec![sym("load"), sym("i64"), sym("args"), 40],
                    sym("slen"),
                    vec![sym("load"), sym("i64"), sym("args"), 48],
                    sym("dp"),
                    vec![sym("load"), sym("i64"), sym("args"), 56],
                    sym("dcap"),
                    vec![sym("load"), sym("i64"), sym("args"), 64]
                ],
                vec![
                    sym("$x14"),
                    vec![
                        sym("or"),
                        vec![sym("!="), sym("klen"), 32],
                        vec![sym("!="), sym("nlen"), 12],
                        vec![sym("<"), sym("ctr"), 0],
                        vec![sym(">"), sym("ctr"), 4294967295],
                        vec![sym("<"), sym("dcap"), sym("slen")],
                        vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("kp"), 32, 32, 1], 0],
                        vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("np"), 12, 12, 1], 0],
                        vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("sp"), sym("slen"), 1073741824, 0], 0],
                        vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("dp"), sym("dcap"), 1073741824, 0], 0]
                    ],
                    -1
                ],
                vec![sym("$x14"), vec![sym("=="), sym("slen"), 0], 0],
                vec![
                    sym("$x14"),
                    vec![
                        sym(">"),
                        vec![sym("+"), sym("ctr"), vec![sym("+"), vec![sym("shr"), vec![sym("-"), sym("slen"), 1], 6], 1]],
                        4294967296
                    ],
                    -1
                ],
                vec![
                    sym("$x14"),
                    vec![
                        sym("or"),
                        vec![
                            sym("!="),
                            vec![sym("call"), "rt_zc_partial_overlaps", sym("dp"), sym("slen"), sym("sp"), sym("slen")],
                            0
                        ],
                        vec![sym("!="), vec![sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("kp"), 32], 0],
                        vec![sym("!="), vec![sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("np"), 12], 0]
                    ],
                    -1
                ],
                vec![
                    sym("$x9"),
                    vec![sym("fl"), vec![sym("call"), "rt_w1d_aead_hw_flags"]],
                    vec![
                        sym("$x12"),
                        vec![sym("and"), sym("fl"), 102],
                        vec![
                            sym("let"),
                            vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 56]]],
                            vec![
                                sym("$x3"),
                                sym("ctx"),
                                0,
                                sym("kp"),
                                8,
                                sym("np"),
                                16,
                                sym("ctr"),
                                24,
                                sym("sp"),
                                32,
                                sym("slen"),
                                40,
                                sym("dp"),
                                48,
                                sym("fl")
                            ],
                            vec![sym("call"), "rt_aead_chacha20_xor_hw", vec![sym("ptr->i64"), sym("ctx")]]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_w1d_chacha20_xor_sw",
                                sym("kp"),
                                sym("np"),
                                sym("ctr"),
                                sym("sp"),
                                sym("slen"),
                                sym("dp")
                            ],
                            vec![sym("call-void"), "rt_w1d_aes_scrub_stack"]
                        ]
                    ],
                    vec![sym("ret"), sym("slen")]
                ]
            ]
        ]
    ]
}

/// Build one boxed `!ffi` 12-arg AEAD fallback wrapper by attaching body for `(ctx-nm, open-p)` onto header `hdr`.
// local
fn xa_air_rt_w1d_zc_ffi_aead_one(hdr: Val, ctx_nm: Val, open_p: Val) -> Val {
    let ps = if al_truthy(&(open_p)) {
        vec![
            vec![sym("kp"), sym("val")],
            vec![sym("kl"), sym("val")],
            vec![sym("np"), sym("val")],
            vec![sym("nl"), sym("val")],
            vec![sym("ap"), sym("val")],
            vec![sym("al"), sym("val")],
            vec![sym("sp"), sym("val")],
            vec![sym("sl"), sym("val")],
            vec![sym("tp"), sym("val")],
            vec![sym("tl"), sym("val")],
            vec![sym("dp"), sym("val")],
            vec![sym("dc"), sym("val")]
        ]
    } else {
        vec![
            vec![sym("kp"), sym("val")],
            vec![sym("kl"), sym("val")],
            vec![sym("np"), sym("val")],
            vec![sym("nl"), sym("val")],
            vec![sym("ap"), sym("val")],
            vec![sym("al"), sym("val")],
            vec![sym("sp"), sym("val")],
            vec![sym("sl"), sym("val")],
            vec![sym("dp"), sym("val")],
            vec![sym("dc"), sym("val")],
            vec![sym("tp"), sym("val")],
            vec![sym("tl"), sym("val")]
        ]
    };
    let p64 = if al_truthy(&(open_p)) {
        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 64, sym("tp"), sym("tl")], 0]
    } else {
        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 64, sym("dp"), sym("dc")], 0]
    };
    let p80 = if al_truthy(&(open_p)) {
        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 80, sym("dp"), sym("dc")], 0]
    } else {
        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 80, sym("tp"), sym("tl")], 0]
    };
    xa_append_fast(
        hdr,
        vec![
            ps,
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            vec![
                sym("let"),
                vec![vec![sym("args"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 96]]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 0, sym("kp"), sym("kl")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 16, sym("np"), sym("nl")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 32, sym("ap"), sym("al")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 48, sym("sp"), sym("sl")], 0],
                        p64,
                        p80
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -1, 3]]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("rc"), sym("i64"), vec![sym("call"), ctx_nm, vec![sym("i64->ptr"), sym("args")]]]],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("rc"), 3]]]
                ]
            ]
        ]
    )
}

/// Boxed `!ffi` fallback helpers and all 11 one-shot zero-copy wrappers (Tier-1 sandbox enforcement + Wasm32 [4096, top] bounds).
// local
fn xa_air_rt_w1d_zc_ffi_wrappers() -> Val {
    xa_append_fast(
        vec![
            vec![
                sym("routine"),
                "rt_ffi_zc_wasm_span_ok",
                vec![vec![sym("$x7"), sym("p"), sym("n")]],
                sym("i64"),
                vec![
                    sym("impl"),
                    vec![
                        sym("wasm32"),
                        vec![
                            sym("$x14"),
                            vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym(">"), sym("n"), 1073741824]],
                            0
                        ],
                        vec![
                            sym("$x9"),
                            vec![sym("top"), vec![sym("shl"), vec![sym("call"), "rt_wasm_memory_size"], 16]],
                            vec![
                                sym("$x14"),
                                vec![sym("=="), sym("n"), 0],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("=="), sym("p"), 0],
                                        vec![sym("and"), vec![sym("u>="), sym("p"), 4096], vec![sym("u<="), sym("p"), sym("top")]]
                                    ],
                                    1,
                                    0
                                ]
                            ],
                            vec![
                                sym("$x14"),
                                vec![
                                    sym("or"),
                                    vec![sym("u<"), sym("p"), 4096],
                                    vec![sym("u>"), sym("p"), sym("top")],
                                    vec![sym("u>"), sym("n"), vec![sym("-"), sym("top"), sym("p")]]
                                ],
                                0
                            ],
                            vec![sym("ret"), 1]
                        ]
                    ],
                    vec![sym("portable"), vec![sym("ret"), 1]]
                ]
            ],
            vec![
                sym("routine"),
                "rt_ffi_zc_pack2",
                vec![
                    vec![sym("$x7"), sym("args"), sym("off")],
                    vec![sym("pv"), sym("val")],
                    vec![sym("nv"), sym("val")]
                ],
                sym("i64"),
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("$x2"),
                            sym("p"),
                            vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")],
                            sym("n"),
                            vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]
                        ],
                        vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), sym("args")]]
                    ],
                    vec![sym("$x3"), sym("ap"), sym("off"), sym("p"), vec![sym("+"), sym("off"), 8], sym("n")],
                    vec![sym("tailcall"), "rt_ffi_zc_wasm_span_ok", sym("p"), sym("n")]
                ]
            ],
            vec![
                sym("routine"),
                "rt_ffi_zc_sha256",
                vec![
                    vec![sym("mp"), sym("val")],
                    vec![sym("ml"), sym("val")],
                    vec![sym("op"), sym("val")],
                    vec![sym("oc"), sym("val")]
                ],
                sym("val"),
                vec![sym("$x16"), vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2], "rt_ffi_sb_cap_val"],
                vec![
                    sym("$x8"),
                    vec![
                        sym("m"),
                        vec![sym("call"), "rt_ffi_val_to_u64", sym("mp")],
                        sym("mn"),
                        vec![sym("call"), "rt_ffi_val_to_i64", sym("ml")],
                        sym("o"),
                        vec![sym("call"), "rt_ffi_val_to_u64", sym("op")],
                        sym("on"),
                        vec![sym("call"), "rt_ffi_val_to_i64", sym("oc")]
                    ],
                    vec![
                        sym("impl"),
                        vec![
                            sym("wasm32"),
                            vec![
                                sym("$x14"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("m"), sym("mn")], 0],
                                    vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("o"), sym("on")], 0]
                                ],
                                vec![sym("fix-word"), vec![sym("shl"), -1, 3]]
                            ]
                        ],
                        vec![sym("portable"), vec![sym("progn")]]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("fix-word"),
                            vec![sym("shl"), vec![sym("call"), "rt_zc_sha256_raw", sym("m"), sym("mn"), sym("o"), sym("on")], 3]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_hmac_sha256", "rt_zc_hmac_sha256_raw"),
            xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_chacha20_hp_mask", "rt_zc_chacha20_hp_mask_raw"),
            vec![
                sym("routine"),
                "rt_ffi_zc_chacha20_block",
                vec![
                    vec![sym("kp"), sym("val")],
                    vec![sym("kl"), sym("val")],
                    vec![sym("ctrv"), sym("val")],
                    vec![sym("np"), sym("val")],
                    vec![sym("nl"), sym("val")],
                    vec![sym("op"), sym("val")],
                    vec![sym("oc"), sym("val")]
                ],
                sym("val"),
                vec![sym("$x16"), vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2], "rt_ffi_sb_cap_val"],
                vec![
                    sym("$x8"),
                    vec![
                        sym("args"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 56]],
                        sym("ctr"),
                        vec![sym("call"), "rt_ffi_val_to_i64", sym("ctrv")]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("args")], 16, sym("ctr")],
                    vec![
                        sym("$x14"),
                        vec![
                            sym("or"),
                            vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 0, sym("kp"), sym("kl")], 0],
                            vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 24, sym("np"), sym("nl")], 0],
                            vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 40, sym("op"), sym("oc")], 0]
                        ],
                        vec![sym("fix-word"), vec![sym("shl"), -1, 3]]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("fix-word"),
                            vec![
                                sym("shl"),
                                vec![sym("call"), "rt_zc_chacha20_block_raw", vec![sym("i64->ptr"), sym("args")]],
                                3
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("routine"),
                "rt_ffi_zc_chacha20_xor",
                vec![
                    vec![sym("kp"), sym("val")],
                    vec![sym("kl"), sym("val")],
                    vec![sym("ctrv"), sym("val")],
                    vec![sym("np"), sym("val")],
                    vec![sym("nl"), sym("val")],
                    vec![sym("sp"), sym("val")],
                    vec![sym("sl"), sym("val")],
                    vec![sym("dp"), sym("val")],
                    vec![sym("dc"), sym("val")]
                ],
                sym("val"),
                vec![sym("$x16"), vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2], "rt_ffi_sb_cap_val"],
                vec![
                    sym("$x8"),
                    vec![
                        sym("args"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 72]],
                        sym("ctr"),
                        vec![sym("call"), "rt_ffi_val_to_i64", sym("ctrv")]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("args")], 16, sym("ctr")],
                    vec![
                        sym("$x14"),
                        vec![
                            sym("or"),
                            vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 0, sym("kp"), sym("kl")], 0],
                            vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 24, sym("np"), sym("nl")], 0],
                            vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 40, sym("sp"), sym("sl")], 0],
                            vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 56, sym("dp"), sym("dc")], 0]
                        ],
                        vec![sym("fix-word"), vec![sym("shl"), -1, 3]]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("fix-word"),
                            vec![sym("shl"), vec![sym("call"), "rt_zc_chacha20_xor_raw", vec![sym("i64->ptr"), sym("args")]], 3]
                        ]
                    ]
                ]
            ],
            xa_air_rt_w1d_zc_ffi_aead_one(vec![sym("routine"), "rt_ffi_zc_aes128_gcm_seal"], "rt_zc_aes128_gcm_seal_ctx", None),
            xa_air_rt_w1d_zc_ffi_aead_one(vec![sym("routine"), "rt_ffi_zc_aes128_gcm_open"], "rt_zc_aes128_gcm_open_ctx", true),
            xa_air_rt_w1d_zc_ffi_aead_one(vec![sym("routine"), "rt_ffi_zc_aes128_gcm_open_noclobb"], "rt_zc_aes128_gcm_open_noclobb_ctx", true),
            xa_air_rt_w1d_zc_ffi_aead_one(vec![sym("routine"), "rt_ffi_zc_aes256_gcm_seal"], "rt_zc_aes256_gcm_seal_ctx", None),
            xa_air_rt_w1d_zc_ffi_aead_one(vec![sym("routine"), "rt_ffi_zc_aes256_gcm_open"], "rt_zc_aes256_gcm_open_ctx", true),
            xa_air_rt_w1d_zc_ffi_aead_one(vec![sym("routine"), "rt_ffi_zc_aes256_gcm_open_noclobb"], "rt_zc_aes256_gcm_open_noclobb_ctx", true),
            xa_air_rt_w1d_zc_ffi_aead_one(vec![sym("routine"), "rt_ffi_zc_chacha20_poly1305_seal"], "rt_zc_chacha20_poly1305_seal_ctx", None),
            xa_air_rt_w1d_zc_ffi_aead_one(vec![sym("routine"), "rt_ffi_zc_chacha20_poly1305_open"], "rt_zc_chacha20_poly1305_open_ctx", true),
            xa_air_rt_w1d_zc_ffi_aead_one(vec![sym("routine"), "rt_ffi_zc_chacha20_poly1305_open_noclobb"], "rt_zc_chacha20_poly1305_open_noclobb_ctx", true)
        ]
    )
}

/// Pre-expanded caller-owned AES-128 & AES-256 ECB context kernels (zero heap alloc, zero locks, zero TC).
/// Header layout [0..63]: magic=0x414C4E4354583130 (+0), alg_id (+8: 1=ECB128,2=ECB256,3=GCM128,4=GCM256),
/// hw_flags (+16), mode_tag (+24: 1=HW, 2=SW), reserved (+32..63); expanded schedule starts at +64.
// local
fn xa_air_rt_w1d_zc_ecb_ctx_kernels() -> Val {
    xa_std_parse_lisp("(routine \"rt_zc_aes_ecb_ctx_init_k\" (($x7 ctxp kp klen want_klen alg ctx_sz)) -> (i64) (attrs noguard no-tc) ($x14 (or (!= klen want_klen) (!= (and ctxp 7) 0) (!= (call \"rt_zc_span_bad\" ctxp ctx_sz ctx_sz 1) 0) (!= (call \"rt_zc_span_bad\" kp klen 32 1) 0) (!= (call \"rt_zc_overlaps\" ctxp ctx_sz kp klen) 0)) -1) (call-void \"rt_zc_zero_bytes\" ctxp ctx_sz) (let ((fl i64 (call \"rt_w1d_aead_hw_flags\")) (cp ptr (i64->ptr ctxp)) (mode_tag i64 2)) ($x12 (and fl 2) (let ((ectx ptr (alloca 40))) ($x3 ectx 0 kp 8 0 16 0 24 ctxp 32 3) (if (== alg 1) (call \"rt_aead_aes128_ecb_hw\" (ptr->i64 ectx)) (call \"rt_aead_aes256_ecb_hw\" (ptr->i64 ectx))) (set! mode_tag 1)) (progn (if (== alg 1) (call-void \"rt_w1d_aes128_expand_sw\" kp (ptr+ cp 64)) (call-void \"rt_w1d_aes256_expand_sw\" kp (ptr+ cp 64))) (call-void \"rt_w1d_aes_scrub_stack\"))) ($x3 cp 8 alg 16 fl 24 mode_tag) (store-rel i64 cp 0 4705288259029381424) (fence) (ret 0))) (routine \"rt_zc_aes_ecb_ctx_enc_k\" (($x7 ctxp ip ilen op ocap mode)) -> (i64) (attrs noguard no-tc) ($x8 (alg (shr mode 8) want_out (and mode 255) ctx_sz (if (== alg 1) 256 320) tbi -1) (impl (aarch64 (set! tbi 72057594037927935)) (portable (progn))) ($x9 (cn (and ctxp tbi) in (and ip tbi) on (and op tbi)) ($x14 (or (!= ilen 16) (< ocap want_out) (> ocap 1073741824) (== cn 0) (!= (and cn 7) 0) (== in 0) (== on 0) (u< (+ in 16) in) (u> (+ in 16) tbi) (u< (+ on ocap) on) (u> (+ on ocap) tbi) (u< (+ cn ctx_sz) cn) (u> (+ cn ctx_sz) tbi) (and (!= on in) (u< on (+ in 16)) (u< in (+ on want_out))) (and (u< on (+ cn ctx_sz)) (u< cn (+ on want_out)))) -1)) (let* (($x2 f0 (load-acq i64 (i64->ptr (val->i64 (data \"rt_d_aead_hw_flags\"))) 0) fl ($x12 f0 f0 (call \"rt_w1d_aead_hw_flags\"))) (cp ptr (i64->ptr ctxp)) (want_mode i64 ($x12 (and fl 2) 1 2))) ($x14 (or (!= (load i64 cp 0) 4705288259029381424) (!= (load i64 cp 8) alg) (!= (load i64 cp 16) fl) (!= (load i64 cp 24) want_mode)) -1) ($x12 (and fl 2) (let ((ectx ptr (alloca 40))) ($x3 ectx 0 0 8 ip 16 op 24 ctxp 32 (if (== want_out 5) 6 2)) (if (== alg 1) (call \"rt_aead_aes128_ecb_hw\" (ptr->i64 ectx)) (call \"rt_aead_aes256_ecb_hw\" (ptr->i64 ectx))) (ret want_out))) (if (== want_out 16) (progn (call-void \"rt_w1d_aes_enc_sw\" (ptr+ cp 64) (if (== alg 1) 10 14) ip op) (call-void \"rt_w1d_aes_scrub_stack\") (ret 16)) (let ((tmp ptr (alloca 16))) (call-void \"rt_w1d_aes_enc_sw\" (ptr+ cp 64) (if (== alg 1) 10 14) ip (ptr->i64 tmp)) (call-void \"rt_w1d_aes_scrub_stack\") (store i32 (i64->ptr op) 0 (load i32 tmp 0)) (store i8 (i64->ptr op) 4 (load i8 tmp 4)) (call-void \"rt_w1d_aead_zero_buf\" tmp 16) (ret 5)))))) (routine \"rt_zc_ctx_wipe_k\" (($x7 ctxp ctx_sz)) -> (i64) (attrs noguard no-tc) ($x14 (or (!= (and ctxp 7) 0) (!= (call \"rt_zc_span_bad\" ctxp ctx_sz ctx_sz 1) 0)) -1) (call-void \"rt_zc_zero_bytes\" ctxp ctx_sz) (ret 0)) (routine \"rt_zc_aes128_ecb_ctx_init\" (($x7 ctxp kp klen)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_init_k\" ctxp kp klen 16 1 256)) (routine \"rt_zc_aes128_ecb_ctx_encrypt_block\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 272)) (routine \"rt_zc_aes128_ecb_ctx_hp_mask\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 261)) (routine \"rt_zc_aes128_ecb_ctx_wipe\" ((ctxp i64)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_ctx_wipe_k\" ctxp 256)) (routine \"rt_zc_aes256_ecb_ctx_init\" (($x7 ctxp kp klen)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_init_k\" ctxp kp klen 32 2 320)) (routine \"rt_zc_aes256_ecb_ctx_encrypt_block\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 528)) (routine \"rt_zc_aes256_ecb_ctx_hp_mask\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 517)) (routine \"rt_zc_aes256_ecb_ctx_wipe\" ((ctxp i64)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_ctx_wipe_k\" ctxp 320))")
}

/// Pre-expanded caller-owned AES-128 & AES-256 GCM context SW executor and unified argument validator (zero TC).
// local
fn xa_air_rt_w1d_zc_gcm_ctx_helpers() -> Val {
    xa_std_parse_lisp("(routine \"rt_zc_aes_gcm_sw_pre\" ((ctxp i64) (gctx ptr) (nr i64)) -> (i64) (attrs noguard no-tc) (let* ((cp ptr (i64->ptr ctxp)) (ok i64 (call \"rt_w1d_aes_gcm_sw_core\" (ptr+ cp 384) (ptr+ cp 320) gctx nr))) (call-void \"rt_w1d_aes_scrub_stack\") (ret ok))) (routine \"rt_zc_gcm_ctx_check\" ((args ptr) ($x7 alg fl) (gctx ptr) (is_open i64)) -> (i64) (attrs noguard no-tc) ($x14 (== (ptr->i64 args) 0) -1) ($x8 (ctxp (load i64 args 0) np (load i64 args 8) nlen (load i64 args 16) ap (load i64 args 24) alen (load i64 args 32) sp (load i64 args 40) slen (load i64 args 48) w7 (load i64 args 56) w8 (load i64 args 64) w9 (load i64 args 72) w10 (load i64 args 80) dp ($x12 is_open w9 w7) dcap ($x12 is_open w10 w8) tp ($x12 is_open w7 w9) tcap ($x12 is_open w8 w10) tbi -1) ($x12 is_open ($x14 (!= tcap 16) -1) ($x14 (or (< tcap 16) (> tcap 1073741824)) -1)) (impl (aarch64 (set! tbi 72057594037927935)) (portable (progn))) ($x9 (cn (and ctxp tbi) nn (and np tbi) an (and ap tbi) sn (and sp tbi) dn (and dp tbi) tn (and tp tbi)) ($x14 (or (== cn 0) (!= (and cn 7) 0) (u< (+ cn 2048) cn) (u> (+ cn 2048) tbi) (!= nlen 12) (< alen 0) (> alen 1073741824) (< slen 0) (> slen 1073741824) (< dcap slen) (> dcap 1073741824) (== nn 0) (== tn 0) (and (== an 0) (> alen 0)) (and (== sn 0) (> slen 0)) (and (== dn 0) (> dcap 0)) (u< (+ nn 12) nn) (u> (+ nn 12) tbi) (u< (+ tn tcap) tn) (u> (+ tn tcap) tbi) (and (> alen 0) (or (u< (+ an alen) an) (u> (+ an alen) tbi))) (and (> slen 0) (or (u< (+ sn slen) sn) (u> (+ sn slen) tbi))) (and (> dcap 0) (or (u< (+ dn dcap) dn) (u> (+ dn dcap) tbi)))) -1) (let ((cp ptr (i64->ptr ctxp)) (want_mode i64 ($x12 (and fl 2) 1 2))) ($x14 (or (!= (load i64 cp 0) 4705288259029381424) (!= (load i64 cp 8) alg) (!= (load i64 cp 16) fl) (!= (load i64 cp 24) want_mode)) -1)) ($x14 (and (> slen 0) (or (and (!= dn sn) (u< dn (+ sn slen)) (u< sn (+ dn slen))) (and (u< dn (+ cn 2048)) (u< cn (+ dn slen))) (and (u< dn (+ nn 12)) (u< nn (+ dn slen))) (and (> alen 0) (u< dn (+ an alen)) (u< an (+ dn slen))) (and (u< dn (+ tn 16)) (u< tn (+ dn slen))))) -1) ($x14 (and (== is_open 0) (or (and (u< tn (+ cn 2048)) (u< cn (+ tn 16))) (and (> slen 0) (u< tn (+ sn slen)) (u< sn (+ tn 16))) (and (u< tn (+ nn 12)) (u< nn (+ tn 16))) (and (> alen 0) (u< tn (+ an alen)) (u< an (+ tn 16))))) -1)) ($x3 gctx 0 0 8 np 16 ap 24 alen 32 sp 40 slen 48 dp 56 tp 64 is_open 72 fl 80 12 88 ctxp 96 2 104 0) (ret 0)))")
}

/// Build `rt_zc_aes_gcm_ctx_open_k` (`nc = nil`) or `rt_zc_aes_gcm_ctx_open_noclobb_k` (`nc = t`) from one AST template.
// local
fn xa_air_rt_w1d_zc_gcm_ctx_open_k_one(nm: Val, nc: Val) -> Val {
    vec![
        sym("routine"),
        nm,
        vec![vec![sym("args"), sym("ptr")], vec![sym("alg"), sym("i64")], vec![sym("nr"), sym("i64")]],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("no-tc")],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("f0"),
                    sym("i64"),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_aead_hw_flags"]]],
                        0
                    ]
                ],
                vec![
                    sym("fl"),
                    sym("i64"),
                    vec![sym("if"), vec![sym("!="), sym("f0"), 0], sym("f0"), vec![sym("call"), "rt_w1d_aead_hw_flags"]]
                ],
                vec![sym("gctx"), sym("ptr"), vec![sym("alloca"), 112]]
            ],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![
                        sym("call"),
                        "rt_zc_gcm_ctx_check",
                        sym("args"),
                        sym("alg"),
                        sym("fl"),
                        sym("gctx"),
                        (if al_truthy(&(nc)) { 2 } else { 1 })
                    ],
                    0
                ],
                vec![sym("ret"), -1]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), sym("gctx"), 40]],
                    vec![sym("dp"), sym("i64"), vec![sym("load"), sym("i64"), sym("gctx"), 48]],
                    vec![sym("ok"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("fl"), 2], 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("impl"),
                            vec![
                                sym("x86-64"),
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("slen"), 256],
                                    vec![
                                        sym("set!"),
                                        sym("ok"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("nr"), 10],
                                            vec![sym("call"), "rt_aead_aes128_gcm_fast_hw", vec![sym("ptr->i64"), sym("gctx")]],
                                            vec![sym("call"), "rt_aead_aes256_gcm_fast_hw", vec![sym("ptr->i64"), sym("gctx")]]
                                        ]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("ok"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("nr"), 10],
                                            vec![sym("call"), "rt_aead_aes128_gcm_hw", vec![sym("ptr->i64"), sym("gctx")]],
                                            vec![sym("call"), "rt_aead_aes256_gcm_hw", vec![sym("ptr->i64"), sym("gctx")]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("portable"),
                                vec![
                                    sym("set!"),
                                    sym("ok"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("nr"), 10],
                                        vec![sym("call"), "rt_aead_aes128_gcm_hw", vec![sym("ptr->i64"), sym("gctx")]],
                                        vec![sym("call"), "rt_aead_aes256_gcm_hw", vec![sym("ptr->i64"), sym("gctx")]]
                                    ]
                                ]
                            ]
                        ],
                        if al_truthy(&(nc)) {
                            vec![sym("ret"), vec![sym("select"), vec![sym("=="), sym("ok"), 1], sym("slen"), -2]]
                        } else {
                            vec![
                                sym("progn"),
                                vec![sym("if"), vec![sym("=="), sym("ok"), 1], vec![sym("ret"), sym("slen")]],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("slen"), 0],
                                    vec![sym("call-void"), "rt_zc_zero_bytes", sym("dp"), sym("slen")]
                                ],
                                vec![sym("ret"), -2]
                            ]
                        }
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("set!"),
                            sym("ok"),
                            vec![
                                sym("call"),
                                "rt_zc_aes_gcm_sw_pre",
                                vec![sym("load"), sym("i64"), sym("gctx"), 88],
                                sym("gctx"),
                                sym("nr")
                            ]
                        ],
                        vec![sym("ret"), vec![sym("select"), vec![sym("=="), sym("ok"), 1], sym("slen"), -2]]
                    ]
                ]
            ]
        ]
    ]
}

/// Pre-expanded caller-owned AES-128 & AES-256 GCM context init/seal/open/wipe entry kernels.
// local
fn xa_air_rt_w1d_zc_gcm_ctx_kernels() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_zc_aes_gcm_ctx_init_k",
            vec![vec![sym("$x7"), sym("ctxp"), sym("kp"), sym("klen"), sym("want_klen"), sym("alg"), sym("nr")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("$x14"),
                vec![
                    sym("or"),
                    vec![sym("!="), sym("klen"), sym("want_klen")],
                    vec![sym("!="), vec![sym("and"), sym("ctxp"), 7], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("ctxp"), 2048, 2048, 1], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 32, 1], 0],
                    vec![sym("!="), vec![sym("call"), "rt_zc_overlaps", sym("ctxp"), 2048, sym("kp"), sym("klen")], 0]
                ],
                -1
            ],
            vec![sym("call-void"), "rt_zc_zero_bytes", sym("ctxp"), 2048],
            vec![
                sym("let"),
                vec![
                    vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1d_aead_hw_flags"]],
                    vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), sym("ctxp")]],
                    vec![sym("mode_tag"), sym("i64"), 2]
                ],
                vec![
                    sym("$x12"),
                    vec![sym("and"), sym("fl"), 2],
                    vec![
                        sym("let"),
                        vec![vec![sym("gctx"), sym("ptr"), vec![sym("alloca"), 112]]],
                        vec![
                            sym("$x3"),
                            sym("gctx"),
                            0,
                            sym("kp"),
                            8,
                            0,
                            16,
                            0,
                            24,
                            0,
                            32,
                            0,
                            40,
                            0,
                            48,
                            0,
                            56,
                            0,
                            64,
                            0,
                            72,
                            sym("fl"),
                            80,
                            12,
                            88,
                            sym("ctxp"),
                            96,
                            3,
                            104,
                            0
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("nr"), 14],
                            vec![sym("call"), "rt_aead_aes256_gcm_hw", vec![sym("ptr->i64"), sym("gctx")]],
                            vec![sym("call"), "rt_aead_aes128_gcm_hw", vec![sym("ptr->i64"), sym("gctx")]]
                        ],
                        vec![sym("set!"), sym("mode_tag"), 1]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("pl"), sym("ptr"), vec![sym("alloca"), 64]],
                            vec![sym("hraw"), sym("ptr"), vec![sym("alloca"), 16]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("nr"), 14],
                            vec![sym("call-void"), "rt_w1d_aes256_expand_sw", sym("kp"), vec![sym("ptr+"), sym("cp"), 64]],
                            vec![sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), vec![sym("ptr+"), sym("cp"), 64]]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1d_aes_pack_rk",
                            vec![sym("ptr+"), sym("cp"), 64],
                            sym("nr"),
                            vec![sym("ptr+"), sym("cp"), 384]
                        ],
                        vec![sym("$x3"), sym("hraw"), 0, 0, 8, 0],
                        vec![sym("call-void"), "rt_w1d_aes_pack1", vec![sym("ptr->i64"), sym("hraw")], sym("pl"), 0],
                        vec![
                            sym("call-void"),
                            "rt_w1d_aes_enc_planes",
                            vec![sym("ptr+"), sym("cp"), 384],
                            sym("nr"),
                            sym("pl")
                        ],
                        vec![sym("call-void"), "rt_w1d_aes_unpack1", sym("pl"), 0, vec![sym("ptr->i64"), sym("hraw")]],
                        vec![
                            sym("$x3"),
                            sym("cp"),
                            320,
                            vec![sym("bswap64"), vec![sym("load"), sym("i64"), sym("hraw"), 0]],
                            328,
                            vec![sym("bswap64"), vec![sym("load"), sym("i64"), sym("hraw"), 8]]
                        ],
                        vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("pl"), 64],
                        vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("hraw"), 16],
                        vec![sym("call-void"), "rt_w1d_aes_scrub_stack"]
                    ]
                ],
                vec![sym("$x3"), sym("cp"), 8, sym("alg"), 16, sym("fl"), 24, sym("mode_tag")],
                vec![sym("store-rel"), sym("i64"), sym("cp"), 0, 4705288259029381424],
                vec![sym("fence")],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_zc_aes_gcm_ctx_seal_k",
            vec![vec![sym("args"), sym("ptr")], vec![sym("$x7"), sym("alg"), sym("nr")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("f0"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_aead_hw_flags"]]],
                            0
                        ],
                        sym("fl"),
                        vec![sym("$x12"), sym("f0"), sym("f0"), vec![sym("call"), "rt_w1d_aead_hw_flags"]]
                    ],
                    vec![sym("gctx"), sym("ptr"), vec![sym("alloca"), 112]]
                ],
                vec![
                    sym("$x14"),
                    vec![
                        sym("!="),
                        vec![sym("call"), "rt_zc_gcm_ctx_check", sym("args"), sym("alg"), sym("fl"), sym("gctx"), 0],
                        0
                    ],
                    -1
                ],
                vec![
                    sym("$x9"),
                    vec![sym("slen"), vec![sym("load"), sym("i64"), sym("gctx"), 40], sym("ok"), 0],
                    vec![
                        sym("$x12"),
                        vec![sym("and"), sym("fl"), 2],
                        vec![
                            sym("impl"),
                            vec![
                                sym("x86-64"),
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("slen"), 256],
                                    vec![
                                        sym("set!"),
                                        sym("ok"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("nr"), 10],
                                            vec![sym("call"), "rt_aead_aes128_gcm_fast_hw", vec![sym("ptr->i64"), sym("gctx")]],
                                            vec![sym("call"), "rt_aead_aes256_gcm_fast_hw", vec![sym("ptr->i64"), sym("gctx")]]
                                        ]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("ok"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("nr"), 10],
                                            vec![sym("call"), "rt_aead_aes128_gcm_hw", vec![sym("ptr->i64"), sym("gctx")]],
                                            vec![sym("call"), "rt_aead_aes256_gcm_hw", vec![sym("ptr->i64"), sym("gctx")]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("portable"),
                                vec![
                                    sym("set!"),
                                    sym("ok"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("nr"), 10],
                                        vec![sym("call"), "rt_aead_aes128_gcm_hw", vec![sym("ptr->i64"), sym("gctx")]],
                                        vec![sym("call"), "rt_aead_aes256_gcm_hw", vec![sym("ptr->i64"), sym("gctx")]]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("ok"),
                            vec![
                                sym("call"),
                                "rt_zc_aes_gcm_sw_pre",
                                vec![sym("load"), sym("i64"), sym("gctx"), 88],
                                sym("gctx"),
                                sym("nr")
                            ]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("select"), vec![sym("=="), sym("ok"), 1], sym("slen"), -1]]
                ]
            ]
        ],
        xa_air_rt_w1d_zc_gcm_ctx_open_k_one("rt_zc_aes_gcm_ctx_open_k", None),
        xa_air_rt_w1d_zc_gcm_ctx_open_k_one("rt_zc_aes_gcm_ctx_open_noclobb_k", true),
        vec![
            sym("routine"),
            "rt_zc_aes128_gcm_ctx_init",
            vec![vec![sym("$x7"), sym("ctxp"), sym("kp"), sym("klen")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("tailcall"), "rt_zc_aes_gcm_ctx_init_k", sym("ctxp"), sym("kp"), sym("klen"), 16, 3, 10]
        ],
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_ctx_seal_ctx", "rt_zc_aes_gcm_ctx_seal_k", 3, 10),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_ctx_open_ctx", "rt_zc_aes_gcm_ctx_open_k", 3, 10),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_ctx_open_noclobb_ctx", "rt_zc_aes_gcm_ctx_open_noclobb_k", 3, 10),
        xa_air_rt_w1d_zc_tc_wipe("rt_zc_aes128_gcm_ctx_wipe", 2048),
        vec![
            sym("routine"),
            "rt_zc_aes256_gcm_ctx_init",
            vec![vec![sym("$x7"), sym("ctxp"), sym("kp"), sym("klen")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("tailcall"), "rt_zc_aes_gcm_ctx_init_k", sym("ctxp"), sym("kp"), sym("klen"), 32, 4, 14]
        ],
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_ctx_seal_ctx", "rt_zc_aes_gcm_ctx_seal_k", 4, 14),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_ctx_open_ctx", "rt_zc_aes_gcm_ctx_open_k", 4, 14),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_ctx_open_noclobb_ctx", "rt_zc_aes_gcm_ctx_open_noclobb_k", 4, 14),
        xa_air_rt_w1d_zc_tc_wipe("rt_zc_aes256_gcm_ctx_wipe", 2048)
    ]
}

/// Build `rt_zc_hmac_sha256_hkdf_step` (`buf-p = nil`, raw `infop i64`) or `rt_zc_hmac_sha256_hkdf_step_buf` (`buf-p = t`, stack `hbuf ptr`).
// local
fn xa_air_rt_w1d_zc_hkdf_step_one(nm: Val, buf_p: Val) -> Val {
    vec![
        sym("routine"),
        nm,
        if al_truthy(&(buf_p)) {
            vec![
                vec![sym("mid64"), sym("ptr")],
                vec![sym("prevp"), sym("i64")],
                vec![sym("hbuf"), sym("ptr")],
                vec![sym("ilen"), sym("i64")],
                vec![sym("ctr"), sym("i64")],
                vec![sym("out32"), sym("ptr")]
            ]
        } else {
            vec![
                vec![sym("mid64"), sym("ptr")],
                vec![sym("prevp"), sym("i64")],
                vec![sym("infop"), sym("i64")],
                vec![sym("ilen"), sym("i64")],
                vec![sym("ctr"), sym("i64")],
                vec![sym("out32"), sym("ptr")]
            ]
        },
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard"), sym("no-tc")],
        vec![
            sym("let*"),
            vec![
                vec![sym("st"), sym("ptr"), vec![sym("alloca"), 32]],
                vec![sym("blk"), sym("ptr"), vec![sym("alloca"), 64]],
                vec![sym("shani"), sym("i64"), vec![sym("call"), "rt_w1d_sha256_hw_flag"]],
                vec![
                    sym("tot"),
                    sym("i64"),
                    vec![
                        sym("+"),
                        vec![sym("+"), vec![sym("if"), vec![sym(">"), sym("ctr"), 1], 32, 0], sym("ilen")],
                        1
                    ]
                ],
                vec![sym("bfill"), sym("i64"), 0],
                vec![sym("pos"), sym("i64"), 0]
            ],
            vec![
                sym("vstore"),
                vec![sym("vec"), sym("i8"), 16],
                sym("st"),
                0,
                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("mid64"), 0]
            ],
            vec![
                sym("vstore"),
                vec![sym("vec"), sym("i8"), 16],
                sym("st"),
                16,
                vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("mid64"), 16]
            ],
            vec![
                sym("if"),
                vec![sym(">"), sym("ctr"), 1],
                vec![
                    sym("let"),
                    vec![vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("prevp")]]],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i8"), 16],
                        sym("blk"),
                        0,
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("pp"), 0]
                    ],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i8"), 16],
                        sym("blk"),
                        16,
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("pp"), 16]
                    ],
                    vec![sym("set!"), sym("bfill"), 32]
                ]
            ],
            if al_truthy(&(buf_p)) {
                vec![
                    sym("while"),
                    vec![sym("<"), sym("pos"), sym("ilen")],
                    vec![
                        sym("store"),
                        sym("i8"),
                        sym("blk"),
                        vec![sym("and"), sym("bfill"), 63],
                        vec![sym("load"), sym("i8"), sym("hbuf"), vec![sym("and"), sym("pos"), 1023]]
                    ],
                    vec![sym("set!"), sym("bfill"), vec![sym("+"), sym("bfill"), 1]],
                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("bfill"), 64],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("shani"), 0],
                                vec![sym("call-void"), "rt_sha256_blocks_shani", sym("st"), vec![sym("ptr->i64"), sym("blk")], 1],
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_sha256_blocks_scalar",
                                    sym("st"),
                                    vec![sym("ptr->i64"), sym("blk")],
                                    1
                                ]
                            ],
                            vec![sym("set!"), sym("bfill"), 0]
                        ]
                    ]
                ]
            } else {
                vec![
                    sym("progn"),
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym(">"), sym("bfill"), 0], vec![sym(">="), sym("ilen"), 32]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("ip"), sym("ptr"), vec![sym("i64->ptr"), sym("infop")]],
                                vec![sym("i"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), 32],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    sym("blk"),
                                    vec![sym("and"), vec![sym("+"), 32, sym("i")], 63],
                                    vec![sym("load"), sym("i8"), sym("ip"), sym("i")]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("shani"), 0],
                                vec![sym("call-void"), "rt_sha256_blocks_shani", sym("st"), vec![sym("ptr->i64"), sym("blk")], 1],
                                vec![
                                    sym("call-void"),
                                    "rt_w1d_sha256_blocks_scalar",
                                    sym("st"),
                                    vec![sym("ptr->i64"), sym("blk")],
                                    1
                                ]
                            ],
                            vec![sym("set!"), sym("pos"), 32],
                            vec![sym("set!"), sym("bfill"), 0]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("rem0"), sym("i64"), vec![sym("-"), sym("ilen"), sym("pos")]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("bfill"), 0],
                                vec![sym(">="), sym("rem0"), 64],
                                vec![sym("u<="), sym("rem0"), 1073741824]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("nblks"), sym("i64"), vec![sym("shr"), sym("rem0"), 6]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("shani"), 0],
                                    vec![
                                        sym("call-void"),
                                        "rt_sha256_blocks_shani",
                                        sym("st"),
                                        vec![sym("+"), sym("infop"), sym("pos")],
                                        sym("nblks")
                                    ],
                                    vec![
                                        sym("call-void"),
                                        "rt_w1d_sha256_blocks_scalar",
                                        sym("st"),
                                        vec![sym("+"), sym("infop"), sym("pos")],
                                        sym("nblks")
                                    ]
                                ],
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), vec![sym("shl"), sym("nblks"), 6]]]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("rem"), sym("i64"), vec![sym("-"), sym("ilen"), sym("pos")]],
                            vec![sym("ip"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("infop"), sym("pos")]]],
                            vec![sym("i"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("rem")],
                            vec![
                                sym("store"),
                                sym("i8"),
                                sym("blk"),
                                vec![sym("and"), vec![sym("+"), sym("bfill"), sym("i")], 63],
                                vec![sym("load"), sym("i8"), sym("ip"), sym("i")]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ],
                        vec![sym("set!"), sym("bfill"), vec![sym("+"), sym("bfill"), sym("rem")]]
                    ]
                ]
            },
            vec![
                sym("store"),
                sym("i8"),
                sym("blk"),
                vec![sym("and"), sym("bfill"), 63],
                vec![sym("trunc"), sym("i8"), sym("ctr")]
            ],
            vec![sym("set!"), sym("bfill"), vec![sym("+"), sym("bfill"), 1]],
            vec![
                sym("call-void"),
                "rt_zc_hmac_hkdf_fin",
                sym("st"),
                sym("blk"),
                sym("mid64"),
                sym("bfill"),
                sym("tot"),
                sym("out32")
            ],
            vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("st"), 32],
            vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("blk"), 64]
        ]
    ]
}

/// Shared HMAC-SHA256 ipad/opad, HKDF step finalizer, midstate, and step helpers.
// local
fn xa_air_rt_w1d_zc_hkdf_midstate() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_zc_hmac_hkdf_fin",
            vec![
                vec![sym("st"), sym("ptr")],
                vec![sym("blk"), sym("ptr")],
                vec![sym("mid64"), sym("ptr")],
                vec![sym("$x7"), sym("bfill"), sym("tot")],
                vec![sym("out32"), sym("ptr")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("$x9"),
                vec![sym("shani"), vec![sym("call"), "rt_w1d_sha256_hw_flag"]],
                vec![
                    sym("$x11"),
                    vec![sym("=="), sym("bfill"), 64],
                    vec![
                        sym("$x12"),
                        sym("shani"),
                        vec![sym("call-void"), "rt_sha256_blocks_shani", sym("st"), vec![sym("ptr->i64"), sym("blk")], 1],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sha256_blocks_scalar",
                            sym("st"),
                            vec![sym("ptr->i64"), sym("blk")],
                            1
                        ]
                    ],
                    vec![sym("set!"), sym("bfill"), 0]
                ],
                vec![sym("$x4"), sym("blk"), vec![sym("and"), sym("bfill"), 63], 128],
                vec![
                    sym("$x9"),
                    vec![sym("z"), vec![sym("+"), sym("bfill"), 1]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("z"), 64],
                        vec![sym("$x4"), sym("blk"), vec![sym("and"), sym("z"), 63], 0],
                        vec![sym("$x23"), sym("z"), 1]
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![sym(">="), sym("bfill"), 56],
                    vec![
                        sym("$x12"),
                        sym("shani"),
                        vec![sym("call-void"), "rt_sha256_blocks_shani", sym("st"), vec![sym("ptr->i64"), sym("blk")], 1],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sha256_blocks_scalar",
                            sym("st"),
                            vec![sym("ptr->i64"), sym("blk")],
                            1
                        ]
                    ],
                    vec![sym("$x3"), sym("blk"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("blk"),
                    56,
                    vec![sym("bswap64"), vec![sym("shl"), vec![sym("+"), 64, sym("tot")], 3]]
                ],
                vec![
                    sym("$x12"),
                    sym("shani"),
                    vec![sym("call-void"), "rt_sha256_blocks_shani", sym("st"), vec![sym("ptr->i64"), sym("blk")], 1],
                    vec![
                        sym("call-void"),
                        "rt_w1d_sha256_blocks_scalar",
                        sym("st"),
                        vec![sym("ptr->i64"), sym("blk")],
                        1
                    ]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("i"), 0],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), 32],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("blk"),
                            vec![sym("and"), sym("i"), 28],
                            vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), vec![sym("and"), sym("i"), 28]]]
                        ],
                        vec![sym("$x23"), sym("i"), 4]
                    ]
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
                        sym("blk"),
                        32,
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("hcp"), 32]
                    ],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i8"), 16],
                        sym("blk"),
                        48,
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("hcp"), 48]
                    ]
                ],
                vec![
                    sym("vstore"),
                    vec![sym("vec"), sym("i8"), 16],
                    sym("st"),
                    0,
                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("mid64"), 32]
                ],
                vec![
                    sym("vstore"),
                    vec![sym("vec"), sym("i8"), 16],
                    sym("st"),
                    16,
                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("mid64"), 48]
                ],
                vec![
                    sym("$x12"),
                    sym("shani"),
                    vec![sym("call-void"), "rt_sha256_blocks_shani", sym("st"), vec![sym("ptr->i64"), sym("blk")], 1],
                    vec![
                        sym("call-void"),
                        "rt_w1d_sha256_blocks_scalar",
                        sym("st"),
                        vec![sym("ptr->i64"), sym("blk")],
                        1
                    ]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("i"), 0],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), 32],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("out32"),
                            vec![sym("and"), sym("i"), 28],
                            vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("st"), vec![sym("and"), sym("i"), 28]]]
                        ],
                        vec![sym("$x23"), sym("i"), 4]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_hmac_init_pads",
            vec![
                vec![sym("$x7"), sym("kp"), sym("klen")],
                vec![sym("ipad"), sym("ptr")],
                vec![sym("opad"), sym("ptr")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("klen"), 32], vec![sym(">"), sym("klen"), 64]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("src"),
                            sym("ptr"),
                            vec![sym("if"), vec![sym("=="), sym("klen"), 32], vec![sym("i64->ptr"), sym("kp")], sym("ipad")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("klen"), 64],
                        vec![sym("call-void"), "rt_sha256_raw", sym("kp"), sym("klen"), vec![sym("ptr->i64"), sym("ipad")]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("$x2"),
                                sym("k0"),
                                vec![sym("load"), sym("i64"), sym("src"), 0],
                                sym("k1"),
                                vec![sym("load"), sym("i64"), sym("src"), 8],
                                sym("k2"),
                                vec![sym("load"), sym("i64"), sym("src"), 16],
                                sym("k3"),
                                vec![sym("load"), sym("i64"), sym("src"), 24]
                            ],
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
                        vec![
                            sym("$x3"),
                            sym("ipad"),
                            0,
                            vec![sym("xor"), sym("k0"), 3906369333256140342],
                            8,
                            vec![sym("xor"), sym("k1"), 3906369333256140342],
                            16,
                            vec![sym("xor"), sym("k2"), 3906369333256140342],
                            24,
                            vec![sym("xor"), sym("k3"), 3906369333256140342]
                        ],
                        vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("ipad"), 32, sym("ip16")],
                        vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("ipad"), 48, sym("ip16")],
                        vec![
                            sym("$x3"),
                            sym("opad"),
                            0,
                            vec![sym("xor"), sym("k0"), 6655295901103053916],
                            8,
                            vec![sym("xor"), sym("k1"), 6655295901103053916],
                            16,
                            vec![sym("xor"), sym("k2"), 6655295901103053916],
                            24,
                            vec![sym("xor"), sym("k3"), 6655295901103053916]
                        ],
                        vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("opad"), 32, sym("op16")],
                        vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("opad"), 48, sym("op16")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("kptr"), sym("ptr"), vec![sym("i64->ptr"), sym("kp")]],
                        vec![sym("$x2"), sym("k8"), vec![sym("and"), sym("klen"), -8], sym("i"), 0, sym("j"), 0]
                    ],
                    vec![sym("$x3"), sym("ipad"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0, 56, 0],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("k8")],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("ipad"),
                            vec![sym("and"), sym("i"), 56],
                            vec![sym("load"), sym("i64"), sym("kptr"), sym("i")]
                        ],
                        vec![sym("$x23"), sym("i"), 8]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("klen")],
                        vec![
                            sym("store"),
                            sym("i8"),
                            sym("ipad"),
                            vec![sym("and"), sym("i"), 63],
                            vec![sym("load"), sym("i8"), sym("kptr"), sym("i")]
                        ],
                        vec![sym("$x23"), sym("i"), 1]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("j"), 8],
                        vec![
                            sym("$x9"),
                            vec![sym("kw"), vec![sym("loadx"), sym("i64"), sym("ipad"), sym("j"), 8, 0]],
                            vec![
                                sym("storex"),
                                sym("i64"),
                                sym("ipad"),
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
                        vec![sym("$x23"), sym("j"), 1]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1d_hmac_sha256_midstate_raw",
            vec![vec![sym("$x7"), sym("kp"), sym("klen")], vec![sym("mid64"), sym("ptr")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("scratch"), sym("ptr"), vec![sym("alloca"), 128]],
                    vec![sym("opad"), sym("ptr"), vec![sym("ptr+"), sym("scratch"), 64]],
                    vec![sym("shani"), sym("i64"), vec![sym("call"), "rt_w1d_sha256_hw_flag"]]
                ],
                vec![sym("call-void"), "rt_w1d_hmac_init_pads", sym("kp"), sym("klen"), sym("scratch"), sym("opad")],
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
                        vec![sym("ost"), sym("ptr"), vec![sym("alloca"), 32]]
                    ],
                    vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("mid64"), 0, sym("h0a")],
                    vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("mid64"), 16, sym("h0b")],
                    vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("ost"), 0, sym("h0a")],
                    vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("ost"), 16, sym("h0b")],
                    vec![
                        sym("$x12"),
                        sym("shani"),
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_sha256_blocks_shani",
                                sym("mid64"),
                                vec![sym("ptr->i64"), sym("scratch")],
                                1
                            ],
                            vec![
                                sym("call-void"),
                                "rt_sha256_blocks_shani",
                                sym("ost"),
                                vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 64],
                                1
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_w1d_sha256_blocks_scalar",
                                sym("mid64"),
                                vec![sym("ptr->i64"), sym("scratch")],
                                1
                            ],
                            vec![
                                sym("call-void"),
                                "rt_w1d_sha256_blocks_scalar",
                                sym("ost"),
                                vec![sym("+"), vec![sym("ptr->i64"), sym("scratch")], 64],
                                1
                            ]
                        ]
                    ],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i8"), 16],
                        sym("mid64"),
                        32,
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("ost"), 0]
                    ],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i8"), 16],
                        sym("mid64"),
                        48,
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("ost"), 16]
                    ],
                    vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("ost"), 32]
                ],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("scratch"), 128]
            ]
        ],
        xa_air_rt_w1d_zc_hkdf_step_one("rt_zc_hmac_sha256_hkdf_step", None),
        xa_air_rt_w1d_zc_hkdf_step_one("rt_zc_hmac_sha256_hkdf_step_buf", true)
    ]
}

/// Fused short-message 1-block HMAC helper for zero-copy HKDF-SHA256 (`ilen <= 54`).
// local
fn xa_air_rt_w1d_zc_hkdf_1blk() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_zc_hmac_sha256_1blk_raw",
            vec![vec![sym("$x7"), sym("kp"), sym("klen"), sym("infop"), sym("ilen"), sym("out32")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("scratch"), sym("ptr"), vec![sym("alloca"), 288]],
                    vec![sym("ipad"), sym("ptr"), vec![sym("ptr+"), sym("scratch"), 32]],
                    vec![sym("mblk"), sym("ptr"), vec![sym("ptr+"), sym("scratch"), 96]],
                    vec![sym("opad"), sym("ptr"), vec![sym("ptr+"), sym("scratch"), 160]],
                    vec![sym("shani"), sym("i64"), vec![sym("call"), "rt_w1d_sha256_hw_flag"]]
                ],
                vec![sym("call-void"), "rt_w1d_hmac_init_pads", sym("kp"), sym("klen"), sym("ipad"), sym("opad")],
                vec![sym("$x3"), sym("mblk"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("ip"), sym("ptr"), vec![sym("i64->ptr"), sym("infop")]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("ilen")],
                        vec![
                            sym("store"),
                            sym("i8"),
                            sym("mblk"),
                            vec![sym("and"), sym("i"), 63],
                            vec![sym("load"), sym("i8"), sym("ip"), vec![sym("and"), sym("i"), 63]]
                        ],
                        vec![sym("$x23"), sym("i"), 1]
                    ]
                ],
                vec![sym("$x4"), sym("mblk"), vec![sym("and"), sym("ilen"), 63], 1],
                vec![sym("$x4"), sym("mblk"), vec![sym("and"), vec![sym("+"), sym("ilen"), 1], 63], 128],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("mblk"),
                    56,
                    vec![sym("bswap64"), vec![sym("shl"), vec![sym("+"), 65, sym("ilen")], 3]]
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
                        vec![
                            sym("hcp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "rt_d_hmac_consts"]]]
                        ]
                    ],
                    vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("scratch"), 0, sym("h0a")],
                    vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("scratch"), 16, sym("h0b")],
                    vec![
                        sym("$x12"),
                        sym("shani"),
                        vec![
                            sym("call-void"),
                            "rt_sha256_blocks_shani",
                            sym("scratch"),
                            vec![sym("ptr->i64"), sym("ipad")],
                            2
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sha256_blocks_scalar",
                            sym("scratch"),
                            vec![sym("ptr->i64"), sym("ipad")],
                            2
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![sym("i"), 0],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), 32],
                            vec![
                                sym("store"),
                                sym("i32"),
                                sym("scratch"),
                                vec![sym("+"), 224, vec![sym("and"), sym("i"), 28]],
                                vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), vec![sym("and"), sym("i"), 28]]]
                            ],
                            vec![sym("$x23"), sym("i"), 4]
                        ]
                    ],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i8"), 16],
                        sym("scratch"),
                        256,
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("hcp"), 32]
                    ],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i8"), 16],
                        sym("scratch"),
                        272,
                        vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("hcp"), 48]
                    ],
                    vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("scratch"), 0, sym("h0a")],
                    vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("scratch"), 16, sym("h0b")],
                    vec![
                        sym("$x12"),
                        sym("shani"),
                        vec![
                            sym("call-void"),
                            "rt_sha256_blocks_shani",
                            sym("scratch"),
                            vec![sym("ptr->i64"), sym("opad")],
                            2
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sha256_blocks_scalar",
                            sym("scratch"),
                            vec![sym("ptr->i64"), sym("opad")],
                            2
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), sym("out32")]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), 32],
                        vec![
                            sym("store"),
                            sym("i32"),
                            sym("dp"),
                            vec![sym("and"), sym("i"), 28],
                            vec![sym("bswap32"), vec![sym("load"), sym("i32"), sym("scratch"), vec![sym("and"), sym("i"), 28]]]
                        ],
                        vec![sym("$x23"), sym("i"), 4]
                    ]
                ],
                vec![sym("call-void"), "rt_w1d_aead_zero_buf", sym("scratch"), 288]
            ]
        ]
    ]
}

/// Public no-TC HKDF-SHA256 Extract, Expand, and RFC 8446 §7.1 TLS 1.3 HKDF-Expand-Label kernels.
// local
fn xa_air_rt_w1d_zc_hkdf_kernels() -> Val {
    xa_std_parse_lisp("(routine \"rt_zc_hkdf_copy_blk\" ((tprev ptr) ($x7 op pos olen)) -> (i64) (attrs noguard no-tc) ($x9 (rem (- olen pos)) (if (>= rem 32) (let ((dp ptr (i64->ptr (+ op pos)))) ($x3 dp 0 (load i64 tprev 0) 8 (load i64 tprev 8) 16 (load i64 tprev 16) 24 (load i64 tprev 24)) (ret (+ pos 32))) ($x9 (k 0) (while (< k rem) (store i8 (i64->ptr (+ op (+ pos k))) 0 (load i8 tprev (and k 31))) ($x23 k 1)) (ret olen))))) (routine \"rt_zc_hkdf_sha256_extract_raw\" (($x7 sp slen ip ilen op ocap)) -> (i64) (attrs noguard no-tc) ($x14 (or (!= (call \"rt_zc_span_bad\" sp slen 1073741824 0) 0) (!= (call \"rt_zc_span_bad\" ip ilen 1073741824 0) 0) (!= (call \"rt_zc_span_bad\" op ocap 1073741824 1) 0) (< ocap 32) (!= (call \"rt_zc_overlaps\" op 32 sp slen) 0) (!= (call \"rt_zc_overlaps\" op 32 ip ilen) 0)) -1) (if (== slen 0) (let ((z32 ptr (alloca 32))) ($x3 z32 0 0 8 0 16 0 24 0) (call-void \"rt_hmac_sha256_raw\" (ptr->i64 z32) 32 ip ilen op)) (call-void \"rt_hmac_sha256_raw\" sp slen ip ilen op)) (if (== (call \"rt_w1d_sha256_hw_flag\") 0) (call-void \"rt_w1d_aes_scrub_stack\")) (ret 32)) (routine \"rt_zc_hkdf_sha256_expand_raw\" (($x7 prkp plen infop ilen op olen)) -> (i64) (attrs noguard no-tc) ($x14 (or (< plen 32) (!= (call \"rt_zc_span_bad\" prkp plen 1073741824 1) 0) (!= (call \"rt_zc_span_bad\" infop ilen 1073741824 0) 0) (!= (call \"rt_zc_span_bad\" op olen 8160 0) 0) (!= (call \"rt_zc_overlaps\" op olen prkp plen) 0) (!= (call \"rt_zc_overlaps\" op olen infop ilen) 0)) -1) ($x14 (== olen 0) 0) (if (and (<= olen 32) (<= ilen 54)) (if (== olen 32) (call-void \"rt_zc_hmac_sha256_1blk_raw\" prkp plen infop ilen op) (let ((t1 ptr (alloca 32))) (call-void \"rt_zc_hmac_sha256_1blk_raw\" prkp plen infop ilen (ptr->i64 t1)) (call \"rt_zc_hkdf_copy_blk\" t1 op 0 olen) (call-void \"rt_w1d_aead_zero_buf\" t1 32))) (let ((mid64 ptr (alloca 64)) (tprev ptr (alloca 32)) ($x2 pos 0 ctr 1)) (call-void \"rt_w1d_hmac_sha256_midstate_raw\" prkp plen mid64) (while (< pos olen) (call-void \"rt_zc_hmac_sha256_hkdf_step\" mid64 (ptr->i64 tprev) infop ilen ctr tprev) (set! pos (call \"rt_zc_hkdf_copy_blk\" tprev op pos olen)) ($x23 ctr 1)) (call-void \"rt_w1d_aead_zero_buf\" tprev 32) (call-void \"rt_w1d_aead_zero_buf\" mid64 64))) (if (== (call \"rt_w1d_sha256_hw_flag\") 0) (call-void \"rt_w1d_aes_scrub_stack\")) (ret olen)) (routine \"rt_zc_hkdf_sha256_expand_label_raw\" ((args ptr)) -> (i64) (attrs noguard no-tc) ($x14 (== (ptr->i64 args) 0) -1) ($x8 (sp (load i64 args 0) slen (load i64 args 8) lp (load i64 args 16) llen (load i64 args 24) cp (load i64 args 32) clen (load i64 args 40) op (load i64 args 48) olen (load i64 args 56)) ($x14 (or (< slen 32) (< llen 1) (!= (call \"rt_zc_span_bad\" sp slen 1073741824 1) 0) (!= (call \"rt_zc_span_bad\" lp llen 249 1) 0) (!= (call \"rt_zc_span_bad\" cp clen 255 0) 0) (!= (call \"rt_zc_span_bad\" op olen 8160 0) 0) (!= (call \"rt_zc_overlaps\" op olen sp slen) 0) (!= (call \"rt_zc_overlaps\" op olen lp llen) 0) (!= (call \"rt_zc_overlaps\" op olen cp clen) 0)) -1) ($x14 (== olen 0) 0) (let ((info_len i64 (+ (+ 10 llen) clen)) (hbuf ptr (alloca 1024)) ($x2 i 0 j 0)) ($x4 hbuf 0 (and (shr olen 8) 255)) ($x4 hbuf 1 (and olen 255)) ($x4 hbuf 2 (+ 6 llen)) ($x4 hbuf 3 116) ($x4 hbuf 4 108) ($x4 hbuf 5 115) ($x4 hbuf 6 49) ($x4 hbuf 7 51) ($x4 hbuf 8 32) (while (< i llen) (store i8 hbuf (and (+ 9 i) 1023) (load i8 (i64->ptr lp) i)) ($x23 i 1)) ($x4 hbuf (and (+ 9 llen) 1023) clen) (while (< j clen) (store i8 hbuf (and (+ (+ 10 llen) j) 1023) (load i8 (i64->ptr cp) j)) ($x23 j 1)) (if (and (<= olen 32) (<= info_len 54)) (progn (if (== olen 32) (call-void \"rt_zc_hmac_sha256_1blk_raw\" sp slen (ptr->i64 hbuf) info_len op) (let ((t1 ptr (alloca 32))) (call-void \"rt_zc_hmac_sha256_1blk_raw\" sp slen (ptr->i64 hbuf) info_len (ptr->i64 t1)) (call \"rt_zc_hkdf_copy_blk\" t1 op 0 olen) (call-void \"rt_w1d_aead_zero_buf\" t1 32))) (call-void \"rt_w1d_aead_zero_buf\" hbuf 64)) (let ((mid64 ptr (alloca 64)) (tprev ptr (alloca 32)) ($x2 pos 0 ctr 1)) (call-void \"rt_w1d_hmac_sha256_midstate_raw\" sp slen mid64) (while (< pos olen) (call-void \"rt_zc_hmac_sha256_hkdf_step_buf\" mid64 (ptr->i64 tprev) hbuf info_len ctr tprev) (set! pos (call \"rt_zc_hkdf_copy_blk\" tprev op pos olen)) ($x23 ctr 1)) (call-void \"rt_w1d_aead_zero_buf\" tprev 32) (call-void \"rt_w1d_aead_zero_buf\" mid64 64) (call-void \"rt_w1d_aead_zero_buf\" hbuf (if (<= info_len 64) 64 528)))) (if (== (call \"rt_w1d_sha256_hw_flag\") 0) (call-void \"rt_w1d_aes_scrub_stack\")) (ret olen))))")
}

/// Compact AST builders for boxed `!ffi` zero-copy context and 6-arg wrappers (Wasm32-only span check saves x64 tmpl).
// local
fn xa_air_rt_w1d_zc_ffi_ctx_init_one(nm: Val, rnm: Val, csz: Val) -> Val {
    vec![
        sym("routine"),
        nm,
        vec![vec![sym("cv"), sym("val")], vec![sym("kv"), sym("val")], vec![sym("kl"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("if"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("c"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("cv")]],
                vec![sym("k"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("kv")]],
                vec![sym("kn"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("kl")]]
            ],
            vec![
                sym("impl"),
                vec![
                    sym("wasm32"),
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("c"), csz], 0],
                            vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("k"), sym("kn")], 0]
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -1, 3]]]
                    ]
                ],
                vec![sym("portable"), vec![sym("progn")]]
            ],
            vec![
                sym("ret"),
                vec![sym("fix-word"), vec![sym("shl"), vec![sym("call"), rnm, sym("c"), sym("k"), sym("kn")], 3]]
            ]
        ]
    ]
}

/// Build a 1-arg boxed `!ffi` context wipe wrapper (`csz` = 256/320/2048).
// local
fn xa_air_rt_w1d_zc_ffi_ctx_wipe_one(nm: Val, rnm: Val, csz: Val) -> Val {
    vec![
        sym("routine"),
        nm,
        vec![vec![sym("cv"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("if"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
        ],
        vec![
            sym("let"),
            vec![vec![sym("c"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("cv")]]],
            vec![
                sym("impl"),
                vec![
                    sym("wasm32"),
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("c"), csz], 0],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -1, 3]]]
                    ]
                ],
                vec![sym("portable"), vec![sym("progn")]]
            ],
            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), vec![sym("call"), rnm, sym("c")], 3]]]
        ]
    ]
}

/// Build a 5-arg boxed `!ffi` ECB context encrypt/hp-mask wrapper (`csz` = 256/320).
// local
fn xa_air_rt_w1d_zc_ffi_ctx_ecb_one(nm: Val, rnm: Val, csz: Val) -> Val {
    vec![
        sym("routine"),
        nm,
        vec![
            vec![sym("cv"), sym("val")],
            vec![sym("iv"), sym("val")],
            vec![sym("il"), sym("val")],
            vec![sym("ov"), sym("val")],
            vec![sym("oc"), sym("val")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("if"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("c"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("cv")]],
                vec![sym("ip"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("iv")]],
                vec![sym("in"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("il")]],
                vec![sym("op"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("ov")]],
                vec![sym("on"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("oc")]]
            ],
            vec![
                sym("impl"),
                vec![
                    sym("wasm32"),
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("c"), csz], 0],
                            vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("ip"), sym("in")], 0],
                            vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("op"), sym("on")], 0]
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -1, 3]]]
                    ]
                ],
                vec![sym("portable"), vec![sym("progn")]]
            ],
            vec![
                sym("ret"),
                vec![
                    sym("fix-word"),
                    vec![sym("shl"), vec![sym("call"), rnm, sym("c"), sym("ip"), sym("in"), sym("op"), sym("on")], 3]
                ]
            ]
        ]
    ]
}

/// Build an 11-arg boxed `!ffi` GCM context seal/open/open-noclobb wrapper.
// local
fn xa_air_rt_w1d_zc_ffi_ctx_gcm_one(nm: Val, rnm: Val, open_p: Val) -> Val {
    let ps = if al_truthy(&(open_p)) {
        vec![
            vec![sym("cv"), sym("val")],
            vec![sym("np"), sym("val")],
            vec![sym("nl"), sym("val")],
            vec![sym("ap"), sym("val")],
            vec![sym("al"), sym("val")],
            vec![sym("sp"), sym("val")],
            vec![sym("sl"), sym("val")],
            vec![sym("tp"), sym("val")],
            vec![sym("tl"), sym("val")],
            vec![sym("dp"), sym("val")],
            vec![sym("dc"), sym("val")]
        ]
    } else {
        vec![
            vec![sym("cv"), sym("val")],
            vec![sym("np"), sym("val")],
            vec![sym("nl"), sym("val")],
            vec![sym("ap"), sym("val")],
            vec![sym("al"), sym("val")],
            vec![sym("sp"), sym("val")],
            vec![sym("sl"), sym("val")],
            vec![sym("dp"), sym("val")],
            vec![sym("dc"), sym("val")],
            vec![sym("tp"), sym("val")],
            vec![sym("tc"), sym("val")]
        ]
    };
    let p56 = if al_truthy(&(open_p)) {
        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 56, sym("tp"), sym("tl")], 0]
    } else {
        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 56, sym("dp"), sym("dc")], 0]
    };
    let p72 = if al_truthy(&(open_p)) {
        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 72, sym("dp"), sym("dc")], 0]
    } else {
        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 72, sym("tp"), sym("tc")], 0]
    };
    vec![
        sym("routine"),
        nm,
        ps,
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("if"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("args"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 96]]],
                vec![sym("c"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("cv")]],
                vec![sym("p0"), sym("ptr"), vec![sym("i64->ptr"), sym("args")]]
            ],
            vec![sym("store"), sym("i64"), sym("p0"), 0, sym("c")],
            vec![sym("store"), sym("i64"), sym("p0"), 88, 0],
            vec![
                sym("impl"),
                vec![
                    sym("wasm32"),
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("c"), 2048], 0],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -1, 3]]]
                    ]
                ],
                vec![sym("portable"), vec![sym("progn")]]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 8, sym("np"), sym("nl")], 0],
                    vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 24, sym("ap"), sym("al")], 0],
                    vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 40, sym("sp"), sym("sl")], 0],
                    p56,
                    p72
                ],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -1, 3]]]
            ],
            vec![
                sym("ret"),
                vec![
                    sym("fix-word"),
                    vec![sym("shl"), vec![sym("call"), rnm, vec![sym("i64->ptr"), sym("args")]], 3]
                ]
            ]
        ]
    ]
}

/// Build a 6-arg `(ptr, len) x 3` boxed `!ffi` wrapper (HMAC, HMAC-trunc, ChaCha HP, AES-ECB block, HKDF extract/expand).
// local
fn xa_air_rt_w1d_zc_ffi_6arg_one(nm: Val, rnm: Val) -> Val {
    vec![
        sym("routine"),
        nm,
        vec![
            vec![sym("a0"), sym("val")],
            vec![sym("l0"), sym("val")],
            vec![sym("a1"), sym("val")],
            vec![sym("l1"), sym("val")],
            vec![sym("a2"), sym("val")],
            vec![sym("l2"), sym("val")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("if"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            vec![sym("tailcall"), "rt_ffi_sb_cap_val"]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("p0"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("a0")]],
                vec![sym("n0"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("l0")]],
                vec![sym("p1"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("a1")]],
                vec![sym("n1"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("l1")]],
                vec![sym("p2"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("a2")]],
                vec![sym("n2"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("l2")]]
            ],
            vec![
                sym("impl"),
                vec![
                    sym("wasm32"),
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("p0"), sym("n0")], 0],
                            vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("p1"), sym("n1")], 0],
                            vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("p2"), sym("n2")], 0]
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -1, 3]]]
                    ]
                ],
                vec![sym("portable"), vec![sym("progn")]]
            ],
            vec![
                sym("ret"),
                vec![
                    sym("fix-word"),
                    vec![
                        sym("shl"),
                        vec![sym("call"), rnm, sym("p0"), sym("n0"), sym("p1"), sym("n1"), sym("p2"), sym("n2")],
                        3
                    ]
                ]
            ]
        ]
    ]
}

/// Boxed !ffi fallback wrappers for pre-expanded AES-128/256 ECB & GCM ctx, HKDF-SHA256, HMAC-trunc, and one-shot ECB.
// local
fn xa_air_rt_w1d_zc_ffi_ctx_hkdf_wrappers() -> Val {
    vec![
        xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_hmac_sha256_trunc", "rt_zc_hmac_sha256_trunc_raw"),
        xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_aes128_ecb_block", "rt_zc_aes128_ecb_block_raw"),
        xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_aes256_ecb_block", "rt_zc_aes256_ecb_block_raw"),
        xa_air_rt_w1d_zc_ffi_ctx_init_one("rt_ffi_zc_aes128_ecb_ctx_init", "rt_zc_aes128_ecb_ctx_init", 256),
        xa_air_rt_w1d_zc_ffi_ctx_ecb_one("rt_ffi_zc_aes128_ecb_ctx_encrypt_block", "rt_zc_aes128_ecb_ctx_encrypt_block", 256),
        xa_air_rt_w1d_zc_ffi_ctx_ecb_one("rt_ffi_zc_aes128_ecb_ctx_hp_mask", "rt_zc_aes128_ecb_ctx_hp_mask", 256),
        xa_air_rt_w1d_zc_ffi_ctx_wipe_one("rt_ffi_zc_aes128_ecb_ctx_wipe", "rt_zc_aes128_ecb_ctx_wipe", 256),
        xa_air_rt_w1d_zc_ffi_ctx_init_one("rt_ffi_zc_aes256_ecb_ctx_init", "rt_zc_aes256_ecb_ctx_init", 320),
        xa_air_rt_w1d_zc_ffi_ctx_ecb_one("rt_ffi_zc_aes256_ecb_ctx_encrypt_block", "rt_zc_aes256_ecb_ctx_encrypt_block", 320),
        xa_air_rt_w1d_zc_ffi_ctx_ecb_one("rt_ffi_zc_aes256_ecb_ctx_hp_mask", "rt_zc_aes256_ecb_ctx_hp_mask", 320),
        xa_air_rt_w1d_zc_ffi_ctx_wipe_one("rt_ffi_zc_aes256_ecb_ctx_wipe", "rt_zc_aes256_ecb_ctx_wipe", 320),
        xa_air_rt_w1d_zc_ffi_ctx_init_one("rt_ffi_zc_aes128_gcm_ctx_init", "rt_zc_aes128_gcm_ctx_init", 2048),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one("rt_ffi_zc_aes128_gcm_ctx_seal", "rt_zc_aes128_gcm_ctx_seal_ctx", None),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one("rt_ffi_zc_aes128_gcm_ctx_open", "rt_zc_aes128_gcm_ctx_open_ctx", true),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one("rt_ffi_zc_aes128_gcm_ctx_open_noclobb", "rt_zc_aes128_gcm_ctx_open_noclobb_ctx", true),
        xa_air_rt_w1d_zc_ffi_ctx_wipe_one("rt_ffi_zc_aes128_gcm_ctx_wipe", "rt_zc_aes128_gcm_ctx_wipe", 2048),
        xa_air_rt_w1d_zc_ffi_ctx_init_one("rt_ffi_zc_aes256_gcm_ctx_init", "rt_zc_aes256_gcm_ctx_init", 2048),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one("rt_ffi_zc_aes256_gcm_ctx_seal", "rt_zc_aes256_gcm_ctx_seal_ctx", None),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one("rt_ffi_zc_aes256_gcm_ctx_open", "rt_zc_aes256_gcm_ctx_open_ctx", true),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one("rt_ffi_zc_aes256_gcm_ctx_open_noclobb", "rt_zc_aes256_gcm_ctx_open_noclobb_ctx", true),
        xa_air_rt_w1d_zc_ffi_ctx_wipe_one("rt_ffi_zc_aes256_gcm_ctx_wipe", "rt_zc_aes256_gcm_ctx_wipe", 2048),
        xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_hkdf_sha256_extract", "rt_zc_hkdf_sha256_extract_raw"),
        xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_hkdf_sha256_expand", "rt_zc_hkdf_sha256_expand_raw"),
        vec![
            sym("routine"),
            "rt_ffi_zc_hkdf_sha256_expand_label",
            vec![
                vec![sym("sp"), sym("val")],
                vec![sym("sl"), sym("val")],
                vec![sym("lp"), sym("val")],
                vec![sym("ll"), sym("val")],
                vec![sym("cp"), sym("val")],
                vec![sym("cl"), sym("val")],
                vec![sym("op"), sym("val")],
                vec![sym("ol"), sym("val")]
            ],
            sym("val"),
            vec![sym("$x16"), vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2], "rt_ffi_sb_cap_val"],
            vec![
                sym("$x9"),
                vec![sym("args"), vec![sym("ptr->i64"), vec![sym("alloca"), 64]]],
                vec![
                    sym("$x14"),
                    vec![
                        sym("or"),
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 0, sym("sp"), sym("sl")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 16, sym("lp"), sym("ll")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 32, sym("cp"), sym("cl")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 48, sym("op"), sym("ol")], 0]
                    ],
                    vec![sym("fix-word"), vec![sym("shl"), -1, 3]]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("fix-word"),
                        vec![
                            sym("shl"),
                            vec![sym("call"), "rt_zc_hkdf_sha256_expand_label_raw", vec![sym("i64->ptr"), sym("args")]],
                            3
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Unexpanded compact Wave 1 Data zero-copy borrowed-buffer crypto and lazy HW probe routines.
// local
fn xa_air_rt_w1d_zc_crypto_raw() -> Val {
    xa_air_rt_w1d_concat(
        vec![
            xa_air_rt_w1d_zc_hw_probes(),
            xa_air_rt_w1d_zc_helpers(),
            xa_air_rt_w1d_zc_kernels(),
            xa_air_rt_w1d_zc_cc_builtins(),
            xa_air_rt_w1d_zc_cc_stream_kernels(),
            xa_air_rt_w1d_zc_ecb_ctx_kernels(),
            xa_air_rt_w1d_zc_gcm_ctx_helpers(),
            xa_air_rt_w1d_zc_gcm_ctx_kernels(),
            xa_air_rt_w1d_zc_hkdf_midstate(),
            xa_air_rt_w1d_zc_hkdf_1blk(),
            xa_air_rt_w1d_zc_hkdf_kernels(),
            xa_air_rt_w1d_zc_ffi_wrappers(),
            xa_air_rt_w1d_zc_ffi_ctx_hkdf_wrappers()
        ]
    )
}

/// Exported Wave 1 Data zero-copy borrowed-buffer crypto and lazy HW probe routines (eagerly expanded).
pub fn xa_air_rt_w1d_zc_crypto_routines() -> Val {
    xa_air_rt_w1n_expand_list(xa_air_rt_w1d_zc_crypto_raw(), None, xa_air_rt_w1n_stmpl(), None)
}

/// Lazy Wave 1 Data zero-copy borrowed-buffer crypto routines (expanded on demand when reachable).
pub fn xa_air_rt_w1d_zc_crypto_routines_lazy() -> Val {
    xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_zc_crypto_raw(), sym("w2p"), None, None)
}

/// Runtime symbols rooted and exported by the zero-copy crypto verification `.o` / MIR dump CLIs.
// local
fn xa_air_rt_w1d_zc_test_roots() -> Val {
    vec![
        "rt_zc_aes128_gcm_seal_ctx",
        "rt_zc_aes128_gcm_open_ctx",
        "rt_zc_aes128_gcm_open_noclobb_ctx",
        "rt_zc_aes256_gcm_seal_ctx",
        "rt_zc_aes256_gcm_open_ctx",
        "rt_zc_aes256_gcm_open_noclobb_ctx",
        "rt_zc_chacha20_poly1305_seal_ctx",
        "rt_zc_chacha20_poly1305_open_ctx",
        "rt_zc_chacha20_poly1305_open_noclobb_ctx",
        "rt_zc_sha256_raw",
        "rt_zc_hmac_sha256_raw",
        "rt_zc_hmac_sha256_trunc_raw",
        "rt_zc_aes128_ecb_block_raw",
        "rt_zc_aes256_ecb_block_raw",
        "rt_zc_chacha20_block_raw",
        "rt_zc_chacha20_hp_mask_raw",
        "rt_zc_chacha20_xor_raw",
        "rt_zc_aes128_ecb_ctx_init",
        "rt_zc_aes128_ecb_ctx_encrypt_block",
        "rt_zc_aes128_ecb_ctx_hp_mask",
        "rt_zc_aes128_ecb_ctx_wipe",
        "rt_zc_aes256_ecb_ctx_init",
        "rt_zc_aes256_ecb_ctx_encrypt_block",
        "rt_zc_aes256_ecb_ctx_hp_mask",
        "rt_zc_aes256_ecb_ctx_wipe",
        "rt_zc_aes128_gcm_ctx_init",
        "rt_zc_aes128_gcm_ctx_seal_ctx",
        "rt_zc_aes128_gcm_ctx_open_ctx",
        "rt_zc_aes128_gcm_ctx_open_noclobb_ctx",
        "rt_zc_aes128_gcm_ctx_wipe",
        "rt_zc_aes256_gcm_ctx_init",
        "rt_zc_aes256_gcm_ctx_seal_ctx",
        "rt_zc_aes256_gcm_ctx_open_ctx",
        "rt_zc_aes256_gcm_ctx_open_noclobb_ctx",
        "rt_zc_aes256_gcm_ctx_wipe",
        "rt_zc_hkdf_sha256_extract_raw",
        "rt_zc_hkdf_sha256_expand_raw",
        "rt_zc_hkdf_sha256_expand_label_raw",
        "rt_zc_zero_bytes",
        "rt_w1d_aead_hw_flags",
        "rt_w1d_sha256_hw_flag",
        "rt_w1d_aead_tag_eq"
    ]
}

/// Filter out HW leaf stub functions from `fns` so CT dumps keep HW leaves external for audited leaf summaries.
// local
fn xa_air_rt_w1d_zc_filter_stubs(fns: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        let afn = head(fns);
        let nm = xa_air_fn_name(afn).to_string();
        let stub = al_or(
            xa_air_v_has_attr_p(xa_air_fn_attrs(afn), "a64-aead-hw"),
            || (!((member(
                nm,
                vec![
                    "rt_aead_hw_probe",
                    "rt_aead_aes128_ecb_hw",
                    "rt_aead_aes256_ecb_hw",
                    "rt_aead_aes128_gcm_hw",
                    "rt_aead_aes256_gcm_hw",
                    "rt_aead_aes128_gcm_fast_hw",
                    "rt_aead_aes256_gcm_fast_hw",
                    "rt_aead_chacha20_avx2",
                    "rt_aead_chacha20_avx512",
                    "rt_aead_chacha20_block_hw",
                    "rt_aead_chacha20_xor_hw",
                    "rt_sha256_blocks_shani"
                ]
            )).is_none()))
        );
        xa_air_rt_w1d_zc_filter_stubs(tail(fns), (if al_truthy(&(stub)) { acc } else { cons(afn, acc) }))
    }
}

/// Parse CLI args, shake `rt_zc_*` call tree (optionally filtering HW stubs), optimize, and preintern data.
// local
// !caps: (!io !fs-rw)
fn xa_air_rt_w1d_zc_prep(drop_stubs_p: Val) -> Val {
    let args = xa_obj_cli_after_dd(sys_argv());
    let tname = head(args);
    let o2_p = (head(tail(args)) == "-O2");
    let out_path = nth(2, args);
    let td = xa_tgt_lookup(tname);
    let _tchk = (if td.is_none() { panic!("{}", concat("zc-cli: unknown target ", tname)) } else { true });
    let forms = xa_air_rt_full_merged_forms_for(td);
    let maps = xa_air_rt_raw_build_maps_and_lbls(
        forms,
        HashMap::new(),
        HashMap::new(),
        xa_air_rt_default_sigs(),
        None,
        HashMap::new()
    );
    let lmap = xa_air_rt_add_tramp_lbls(nth(4, maps));
    let vis = xa_air_rt_raw_worklist_indexed(
        xa_air_rt_w1d_zc_test_roots(),
        HashMap::new(),
        nth(1, maps),
        nth(0, maps),
        td,
        xa_air_rt_bclo_table(),
        None
    );
    let dr = xa_air_rt_split_mod_items(xa_air_rt_raw_filter_forms(forms, vis, None), None, None);
    let fns0 = xa_air_l_fix_effects_opts(xa_air_rt_lower_routines(tail(dr), td, nth(2, maps)), true);
    let fns1 = (if al_truthy(&(drop_stubs_p)) { xa_air_rt_w1d_zc_filter_stubs(fns0, None) } else { fns0 });
    let lmod0 = xa_air_mk_mod(
        "xa_rt_zc_test",
        xa_air_rt_raw_live_data(head(dr), vis, None),
        fns1,
        vec!["privileged"]
    );
    let lmodr = (if al_truthy(&(o2_p)) { xa_air_opt_l_mod(lmod0) } else { xa_air_ok(lmod0) });
    let lmod = if al_truthy(&(xa_air_err_p(lmodr))) {
        panic!("{}", concat("zc-cli opt: ", tail(lmodr).to_string()))
    } else {
        tail(lmodr)
    };
    let cmod0 = if al_truthy(&(o2_p)) {
        xa_cmod_set_o2(xa_cmod_new(), vec![true, None, None, None])
    } else {
        xa_cmod_new()
    };
    vec![td, o2_p, out_path, lmod, lmap, xa_air_preintern_data_loop(xa_air_mod_data(lmod), cmod0)]
}

/// Compiler CLI entry (`--call xa-air-rt-w1d-zc-emit-test-obj-cli -- <target> <-O1|-O2> <out.o>`) for runtime tests.
// !caps: (!io !fs-rw)
pub fn xa_air_rt_w1d_zc_emit_test_obj_cli() -> Val {
    let pr = xa_air_rt_w1d_zc_prep(None);
    let td = nth(0, pr);
    let o2_p = nth(1, pr);
    let out_path = nth(2, pr);
    let lmod = nth(3, pr);
    let lmap = nth(4, pr);
    let cmod1 = nth(5, pr);
    if al_truthy(&(xa_tgt_x64_p(td))) {
        let cr = xa_be_x64_compile_mod_full_opts(lmod, lmap, cmod1, (!al_truthy(&(o2_p))), true, true, true);
        let _chk = if al_truthy(&(xa_air_err_p(cr))) {
            panic!("{}", concat("zc-emit-x64: ", tail(cr).to_string()))
        } else {
            true
        };
        let hw = xa_append_fast(
            xa_rt_aead_x64_ir(),
            xa_append_fast(
                reverse(xa_air_m4b_tramp_shani_only_ir(None)),
                reverse(xa_rt_x64_detect_sse41_onto(None))
            )
        );
        let code = xa_norm_insts(xa_append_fast(hw, xa_obj_flatten_irs_rev(head(tail(cr)), None)));
        let rtd = reverse(
            xa_asm(
                xa_rt_data_q(
                    "rt_has_sse41",
                    0,
                    xa_rt_data_q("rt_has_sha_ni", 0, xa_rt_data_q("rt_cli_envp", 0, None))
                ),
                align16(),
                label("m4b_shani_shuf"),
                xa_rt_act_emit_u32s_onto(vec![66051, 67438087, 134810123, 202182159]),
                align16(),
                label("m4b_shani_k32"),
                xa_rt_act_emit_u32s_onto(xa_rt_act_sha_k_list()),
                align8()
            )
        );
        let dat = xa_norm_insts(xa_append_fast(rtd, xa_build_user_data(head(tail(tail(cr))))));
        let gdefs = cons("rt_x64_detect_sha_ni", cons("rt_has_sha_ni", xa_air_rt_w1d_zc_test_roots()));
        let defs = xa_obj_x64_collect_defs(dat, xa_obj_x64_collect_defs(code, HashMap::new()));
        xa_obj_write_file(
            out_path,
            xa_obj_elf_emit(
                xa_emit_x64_obj_bundle(
                    code,
                    dat,
                    0,
                    gdefs,
                    xa_obj_x64_collect_exts(code, defs, HashMap::new(), None),
                    vec![cons(sym("target"), td)]
                )
            )
        );
    } else {
        let cr = xa_be_a64_compile_mod_full_opts(lmod, lmap, cmod1, (!al_truthy(&(o2_p))), true, true, true);
        let _chk = if al_truthy(&(xa_air_err_p(cr))) {
            panic!("{}", concat("zc-emit-a64: ", tail(cr).to_string()))
        } else {
            true
        };
        let code = xa_append_fast(
            xa_be_a64_tramp_sb_raw_ir(None, true, None, None),
            xa_obj_flatten_irs_rev(head(tail(cr)), None)
        );
        let udata = xa_be_a64_x86data_to_a64_loop(xa_build_user_data(head(tail(tail(cr)))), None);
        let refs = xa_obj_a64_collect_ref_lbls(udata, xa_obj_a64_collect_ref_lbls(code, HashMap::new()));
        let dat = xa_append_fast(
            xa_obj_a64_shake_rt_data_loop(
                xa_be_a64_rt_data_globals_base_tgt(td, None),
                refs,
                None,
                None,
                None,
                None
            ),
            udata
        );
        let bundle = xa_be_a64_emit_obj_bundle(
            code,
            dat,
            0,
            cons("rt_has_sha_ni", xa_air_rt_w1d_zc_test_roots()),
            None,
            td,
            vec![cons(sym("lib-p"), true)]
        );
        xa_obj_write_file(
            out_path,
            if al_truthy(&(xa_tgt_apple_p(td))) {
                xa_obj_macho_emit(bundle)
            } else {
                xa_obj_elf_emit(bundle)
            }
        );
    }
    0
}

/// Compiler CLI entry (`--call xa-air-rt-w1d-zc-dump-mir-cli -- <target> <-O1|-O2> <out.airdump>`) for `--ct-rt`.
// !caps: (!io !fs-rw !try)
pub fn xa_air_rt_w1d_zc_dump_mir_cli() -> Val {
    let pr = xa_air_rt_w1d_zc_prep(true);
    let td = nth(0, pr);
    let o2_p = nth(1, pr);
    let out_path = nth(2, pr);
    let lmod = nth(3, pr);
    let lmap = nth(4, pr);
    let cmod1 = nth(5, pr);
    let vres = xa_air_verify_mod_opts(lmod, true);
    let _vchk = if (nth(0, vres)).is_none() {
        panic!("{}", concat("zc-dump verify: ", (nth(1, vres)).to_string()))
    } else {
        true
    };
    let dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(lmod), HashMap::new());
    let lfuncs = xa_air_mod_funcs(lmod);
    let x64_p = xa_tgt_x64_p(td);
    let root = (if al_truthy(&(x64_p)) { xa_be_x64_mir_dump_root() } else { xa_be_a64_mir_dump_root() });
    let mstr = (if al_truthy(&(x64_p)) { (if al_truthy(&(o2_p)) { "\"rt-zc-o2\"" } else { "\"rt-zc-o1\"" }) } else { (if al_truthy(&(o2_p)) { "\"rt-zc-a64-o2\"" } else { "\"rt-zc-a64-o1\"" }) });
    let smir = if al_truthy(&(x64_p)) {
        xa_dump_air_mir_fns_loop(lfuncs, lmap, dm, cmod1, None, None, cons("(\n", None))
    } else {
        xa_dump_air_a64_fns_loop(
            lfuncs,
            lmap,
            dm,
            cmod1,
            xa_air_ra_target_a64(),
            HashMap::new(),
            None,
            cons("(\n", None)
        )
    };
    xa_dump_air_a64_write(
        out_path,
        vec![xa_cat5("(", root, " ", mstr, "\nnil\n"), xa_air_print_mod(lmod), "\n", smir, ")\n"]
    );
    0
}

