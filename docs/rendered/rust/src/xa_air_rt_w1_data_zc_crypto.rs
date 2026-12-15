// [Alien pure view (rust) | 18 fns, 0 structs | 3 effectful]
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
    xa_append_fast(vec![
        vec![
            sym("routine"),
            "rt_zc_span_bad",
            vec![
                vec![sym("p"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("max_n"), sym("i64")],
                vec![sym("req_nonnull"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym(">"), sym("n"), sym("max_n")]],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("impl"),
                vec![
                    sym("aarch64"),
                    vec![
                        sym("let"),
                        vec![vec![sym("pn"), sym("i64"), vec![sym("and"), sym("p"), 72057594037927935]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("pn"), 0],
                                vec![sym("or"), vec![sym("!="), sym("req_nonnull"), 0], vec![sym(">"), sym("n"), 0]]
                            ],
                            vec![sym("ret"), 1]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("n"), 0],
                                vec![
                                    sym("or"),
                                    vec![sym("u<"), vec![sym("+"), sym("pn"), sym("n")], sym("pn")],
                                    vec![sym("u>"), vec![sym("+"), sym("pn"), sym("n")], 72057594037927935]
                                ]
                            ],
                            vec![sym("ret"), 1]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("p"), 0],
                            vec![sym("or"), vec![sym("!="), sym("req_nonnull"), 0], vec![sym(">"), sym("n"), 0]]
                        ],
                        vec![sym("ret"), 1]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym(">"), sym("n"), 0],
                            vec![sym("u<"), vec![sym("+"), sym("p"), sym("n")], sym("p")]
                        ],
                        vec![sym("ret"), 1]
                    ]
                ]
            ],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_zc_overlaps",
            vec![
                vec![sym("a"), sym("i64")],
                vec![sym("alen"), sym("i64")],
                vec![sym("b"), sym("i64")],
                vec![sym("blen"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![
                    sym("aarch64"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("an"), sym("i64"), vec![sym("and"), sym("a"), 72057594037927935]],
                            vec![sym("bn"), sym("i64"), vec![sym("and"), sym("b"), 72057594037927935]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("alen"), 0],
                                vec![sym(">"), sym("blen"), 0],
                                vec![sym("u<"), sym("an"), vec![sym("+"), sym("bn"), sym("blen")]],
                                vec![sym("u<"), sym("bn"), vec![sym("+"), sym("an"), sym("alen")]]
                            ],
                            vec![sym("ret"), 1]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym(">"), sym("alen"), 0],
                            vec![sym(">"), sym("blen"), 0],
                            vec![sym("u<"), sym("a"), vec![sym("+"), sym("b"), sym("blen")]],
                            vec![sym("u<"), sym("b"), vec![sym("+"), sym("a"), sym("alen")]]
                        ],
                        vec![sym("ret"), 1]
                    ]
                ]
            ],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_zc_partial_overlaps",
            vec![
                vec![sym("a"), sym("i64")],
                vec![sym("alen"), sym("i64")],
                vec![sym("b"), sym("i64")],
                vec![sym("blen"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![
                    sym("aarch64"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("an"), sym("i64"), vec![sym("and"), sym("a"), 72057594037927935]],
                            vec![sym("bn"), sym("i64"), vec![sym("and"), sym("b"), 72057594037927935]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("an"), sym("bn")],
                                vec![sym(">"), sym("alen"), 0],
                                vec![sym(">"), sym("blen"), 0],
                                vec![sym("u<"), sym("an"), vec![sym("+"), sym("bn"), sym("blen")]],
                                vec![sym("u<"), sym("bn"), vec![sym("+"), sym("an"), sym("alen")]]
                            ],
                            vec![sym("ret"), 1]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("a"), sym("b")],
                            vec![sym(">"), sym("alen"), 0],
                            vec![sym(">"), sym("blen"), 0],
                            vec![sym("u<"), sym("a"), vec![sym("+"), sym("b"), sym("blen")]],
                            vec![sym("u<"), sym("b"), vec![sym("+"), sym("a"), sym("alen")]]
                        ],
                        vec![sym("ret"), 1]
                    ]
                ]
            ],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_zc_zero_bytes",
            vec![vec![sym("p"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline")],
            vec![sym("if"), vec![sym("<="), sym("n"), 0], vec![sym("ret")]],
            vec![
                sym("impl"),
                vec![
                    sym("aarch64"),
                    vec![sym("if"), vec![sym("=="), vec![sym("and"), sym("p"), 72057594037927935], 0], vec![sym("ret")]]
                ],
                vec![sym("portable"), vec![sym("if"), vec![sym("=="), sym("p"), 0], vec![sym("ret")]]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("i"), sym("i64"), 0]],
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
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<="), vec![sym("+"), sym("i"), 8], sym("n")],
                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("p"), sym("i")]], 0, 0],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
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
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ]
            ],
            vec![sym("fence")]
        ]
    ], vec![xa_air_rt_w1d_zc_aead_check_one(None), xa_air_rt_w1d_zc_aead_check_one(true)])
}

/// Borrowed-buffer zero-copy AES-128/256-GCM, ChaCha20-Poly1305, SHA-256, and HMAC-SHA256 kernels (zero GC/TC/alloc).
// local
fn xa_air_rt_w1d_zc_kernels() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_zc_aes_gcm_seal_k",
            vec![vec![sym("args"), sym("ptr")], vec![sym("klen"), sym("i64")], vec![sym("nr"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let"),
                vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 112]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("call"), "rt_zc_aead_check_seal", sym("args"), sym("klen"), sym("ctx")], 0],
                    vec![sym("ret"), -1]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 40]]],
                    vec![sym("store"), sym("i64"), sym("ctx"), 64, 0],
                    vec![sym("store"), sym("i64"), sym("ctx"), 80, 12],
                    vec![sym("store"), sym("i64"), sym("ctx"), 88, 0],
                    vec![sym("store"), sym("i64"), sym("ctx"), 96, 0],
                    vec![sym("store"), sym("i64"), sym("ctx"), 104, 0],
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
        vec![
            sym("routine"),
            "rt_zc_aes_gcm_open_k",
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
                    vec![sym("store"), sym("i64"), sym("ctx"), 64, 1],
                    vec![sym("store"), sym("i64"), sym("ctx"), 72, sym("fl")],
                    vec![sym("store"), sym("i64"), sym("ctx"), 80, 12],
                    vec![sym("store"), sym("i64"), sym("ctx"), 88, 0],
                    vec![sym("store"), sym("i64"), sym("ctx"), 96, 0],
                    vec![sym("store"), sym("i64"), sym("ctx"), 104, 0],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("fl"), 2], 0],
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
                        ],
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
        ],
        vec![
            sym("routine"),
            "rt_zc_aes128_gcm_seal_ctx",
            vec![vec![sym("args"), sym("ptr")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("tailcall"), "rt_zc_aes_gcm_seal_k", sym("args"), 16, 10]
        ],
        vec![
            sym("routine"),
            "rt_zc_aes128_gcm_open_ctx",
            vec![vec![sym("args"), sym("ptr")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("tailcall"), "rt_zc_aes_gcm_open_k", sym("args"), 16, 10]
        ],
        vec![
            sym("routine"),
            "rt_zc_aes256_gcm_seal_ctx",
            vec![vec![sym("args"), sym("ptr")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("tailcall"), "rt_zc_aes_gcm_seal_k", sym("args"), 32, 14]
        ],
        vec![
            sym("routine"),
            "rt_zc_aes256_gcm_open_ctx",
            vec![vec![sym("args"), sym("ptr")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("tailcall"), "rt_zc_aes_gcm_open_k", sym("args"), 32, 14]
        ],
        vec![
            sym("routine"),
            "rt_zc_cc_aead_hw",
            vec![vec![sym("ctx"), sym("ptr")], vec![sym("isdec"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("store"), sym("i64"), sym("ctx"), 64, sym("isdec")],
            vec![sym("store"), sym("i64"), sym("ctx"), 72, 0],
            vec![
                sym("let"),
                vec![
                    vec![sym("fl"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 80]],
                    vec![sym("ilen"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 40]],
                    vec![sym("rc"), sym("i64"), -1]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), vec![sym("and"), sym("fl"), 16], 0],
                        vec![sym(">"), sym("ilen"), 512]
                    ],
                    vec![
                        sym("set!"),
                        sym("rc"),
                        vec![sym("call"), "rt_aead_chacha20_avx512", vec![sym("ptr->i64"), sym("ctx")]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("rc"), 0],
                    vec![
                        sym("set!"),
                        sym("rc"),
                        vec![sym("call"), "rt_aead_chacha20_avx2", vec![sym("ptr->i64"), sym("ctx")]]
                    ]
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
                    vec![sym("kp"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 0]],
                    vec![sym("np"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 8]],
                    vec![sym("dp"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 48]]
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
            vec![vec![sym("ctx"), sym("ptr")], vec![sym("slen"), sym("i64")], vec![sym("dp"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline")],
            vec![
                sym("let"),
                vec![
                    vec![sym("otk"), sym("ptr"), vec![sym("alloca"), 64]],
                    vec![sym("ctag"), sym("ptr"), vec![sym("alloca"), 16]],
                    vec![sym("kp"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 0]],
                    vec![sym("np"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 8]],
                    vec![sym("sp"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 32]]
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
                    sym("let*"),
                    vec![
                        vec![
                            sym("ok"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_w1d_aead_tag_eq",
                                vec![sym("ptr->i64"), sym("ctag")],
                                vec![sym("load"), sym("i64"), sym("ctx"), 56]
                            ]
                        ],
                        vec![sym("mask"), sym("i64"), vec![sym("-"), 0, sym("ok")]]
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
                            sym("mask")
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
                    sym("if"),
                    vec![sym("!="), vec![sym("call"), "rt_zc_aead_check_seal", sym("args"), 32, sym("ctx")], 0],
                    vec![sym("ret"), -1]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), sym("ctx"), 40]],
                        vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1d_aead_hw_flags"]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("fl"), 68], 0],
                        vec![
                            sym("progn"),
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
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call"), "rt_zc_cc_seal_sw_inner", sym("ctx"), sym("slen")]]],
                        vec![sym("call-void"), "rt_w1d_aes_scrub_stack"],
                        vec![sym("ret"), sym("rc")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_zc_chacha20_poly1305_open_ctx",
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
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![sym("call"), "rt_zc_cc_open_sw_inner", sym("ctx"), sym("slen"), sym("dp")]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w1d_aes_scrub_stack"],
                        vec![sym("ret"), sym("rc")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_zc_sha256_raw",
            vec![
                vec![sym("mp"), sym("i64")],
                vec![sym("mlen"), sym("i64")],
                vec![sym("op"), sym("i64")],
                vec![sym("ocap"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("if"),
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
                vec![sym("ret"), -1]
            ],
            vec![sym("call-void"), "rt_sha256_raw", sym("mp"), sym("mlen"), sym("op")],
            vec![sym("ret"), 32]
        ],
        vec![
            sym("routine"),
            "rt_zc_hmac_sha256_raw",
            vec![
                vec![sym("kp"), sym("i64")],
                vec![sym("klen"), sym("i64")],
                vec![sym("mp"), sym("i64")],
                vec![sym("mlen"), sym("i64")],
                vec![sym("op"), sym("i64")],
                vec![sym("ocap"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("if"),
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
                vec![sym("ret"), -1]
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
        ]
    ]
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
            vec![
                vec![sym("kp"), sym("i64")],
                vec![sym("np"), sym("i64")],
                vec![sym("ctr"), sym("i64")],
                vec![sym("outp"), sym("i64")],
                vec![sym("fl"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("fl"), 102], 0],
                vec![
                    sym("let"),
                    vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 40]]],
                    vec![sym("store"), sym("i64"), sym("ctx"), 0, sym("kp")],
                    vec![sym("store"), sym("i64"), sym("ctx"), 8, sym("np")],
                    vec![sym("store"), sym("i64"), sym("ctx"), 16, sym("ctr")],
                    vec![sym("store"), sym("i64"), sym("ctx"), 24, sym("outp")],
                    vec![sym("store"), sym("i64"), sym("ctx"), 32, sym("fl")],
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
            vec![sym("if"), vec![sym("=="), vec![sym("ptr->i64"), sym("args")], 0], vec![sym("ret"), -1]],
            vec![
                sym("let*"),
                vec![
                    vec![sym("kp"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 0]],
                    vec![sym("klen"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 8]],
                    vec![sym("ctr"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 16]],
                    vec![sym("np"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 24]],
                    vec![sym("nlen"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 32]],
                    vec![sym("op"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 40]],
                    vec![sym("ocap"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 48]]
                ],
                vec![
                    sym("if"),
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
                    vec![sym("ret"), -1]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1d_aead_hw_flags"]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("fl"), 102], 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 40]]],
                            vec![sym("store"), sym("i64"), sym("ctx"), 0, sym("kp")],
                            vec![sym("store"), sym("i64"), sym("ctx"), 8, sym("np")],
                            vec![sym("store"), sym("i64"), sym("ctx"), 16, sym("ctr")],
                            vec![sym("store"), sym("i64"), sym("ctx"), 24, sym("op")],
                            vec![sym("store"), sym("i64"), sym("ctx"), 32, sym("fl")],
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
            vec![
                vec![sym("kp"), sym("i64")],
                vec![sym("klen"), sym("i64")],
                vec![sym("sp"), sym("i64")],
                vec![sym("slen"), sym("i64")],
                vec![sym("mp"), sym("i64")],
                vec![sym("mcap"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("if"),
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
                vec![sym("ret"), -1]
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
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("fl"), 102], 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 40]]],
                        vec![sym("store"), sym("i64"), sym("ctx"), 0, sym("kp")],
                        vec![sym("store"), sym("i64"), sym("ctx"), 8, vec![sym("+"), sym("sp"), 4]],
                        vec![sym("store"), sym("i64"), sym("ctx"), 16, sym("ctr")],
                        vec![sym("store"), sym("i64"), sym("ctx"), 24, vec![sym("ptr->i64"), sym("blk")]],
                        vec![sym("store"), sym("i64"), sym("ctx"), 32, sym("fl")],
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
            vec![sym("if"), vec![sym("=="), vec![sym("ptr->i64"), sym("args")], 0], vec![sym("ret"), -1]],
            vec![
                sym("let*"),
                vec![
                    vec![sym("kp"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 0]],
                    vec![sym("klen"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 8]],
                    vec![sym("ctr"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 16]],
                    vec![sym("np"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 24]],
                    vec![sym("nlen"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 32]],
                    vec![sym("sp"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 40]],
                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 48]],
                    vec![sym("dp"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 56]],
                    vec![sym("dcap"), sym("i64"), vec![sym("load"), sym("i64"), sym("args"), 64]]
                ],
                vec![
                    sym("if"),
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
                    vec![sym("ret"), -1]
                ],
                vec![sym("if"), vec![sym("=="), sym("slen"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("if"),
                    vec![
                        sym(">"),
                        vec![sym("+"), sym("ctr"), vec![sym("+"), vec![sym("shr"), vec![sym("-"), sym("slen"), 1], 6], 1]],
                        4294967296
                    ],
                    vec![sym("ret"), -1]
                ],
                vec![
                    sym("if"),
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
                    vec![sym("ret"), -1]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1d_aead_hw_flags"]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("fl"), 102], 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("ctx"), sym("ptr"), vec![sym("alloca"), 56]]],
                            vec![sym("store"), sym("i64"), sym("ctx"), 0, sym("kp")],
                            vec![sym("store"), sym("i64"), sym("ctx"), 8, sym("np")],
                            vec![sym("store"), sym("i64"), sym("ctx"), 16, sym("ctr")],
                            vec![sym("store"), sym("i64"), sym("ctx"), 24, sym("sp")],
                            vec![sym("store"), sym("i64"), sym("ctx"), 32, sym("slen")],
                            vec![sym("store"), sym("i64"), sym("ctx"), 40, sym("dp")],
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

/// Boxed `!ffi` fallback helpers and all 11 zero-copy wrappers (Tier-1 sandbox enforcement + Wasm32 [4096, top] bounds).
// local
fn xa_air_rt_w1d_zc_ffi_wrappers() -> Val {
    xa_append_fast(vec![
        vec![
            sym("routine"),
            "rt_ffi_zc_wasm_span_ok",
            vec![vec![sym("p"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("wasm32"),
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym(">"), sym("n"), 1073741824]],
                        vec![sym("ret"), 0]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("top"), sym("i64"), vec![sym("shl"), vec![sym("call"), "rt_wasm_memory_size"], 16]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("n"), 0],
                            vec![
                                sym("ret"),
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
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("u<"), sym("p"), 4096],
                                vec![sym("u>"), sym("p"), sym("top")],
                                vec![sym("u>"), sym("n"), vec![sym("-"), sym("top"), sym("p")]]
                            ],
                            vec![sym("ret"), 0]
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
                vec![sym("args"), sym("i64")],
                vec![sym("off"), sym("i64")],
                vec![sym("pv"), sym("val")],
                vec![sym("nv"), sym("val")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    vec![sym("n"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("args")], sym("off"), sym("p")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("args")],
                    vec![sym("+"), sym("off"), 8],
                    sym("n")
                ],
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
                    vec![sym("m"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("mp")]],
                    vec![sym("mn"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("ml")]],
                    vec![sym("o"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("op")]],
                    vec![sym("on"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("oc")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("m"), sym("mn")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("o"), sym("on")], 0]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -1, 3]]]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("fix-word"),
                        vec![sym("shl"), vec![sym("call"), "rt_zc_sha256_raw", sym("m"), sym("mn"), sym("o"), sym("on")], 3]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_zc_hmac_sha256",
            vec![
                vec![sym("kp"), sym("val")],
                vec![sym("kl"), sym("val")],
                vec![sym("mp"), sym("val")],
                vec![sym("ml"), sym("val")],
                vec![sym("op"), sym("val")],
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
                    vec![sym("k"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("kp")]],
                    vec![sym("kn"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("kl")]],
                    vec![sym("m"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("mp")]],
                    vec![sym("mn"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("ml")]],
                    vec![sym("o"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("op")]],
                    vec![sym("on"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("oc")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("k"), sym("kn")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("m"), sym("mn")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("o"), sym("on")], 0]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -1, 3]]]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("fix-word"),
                        vec![
                            sym("shl"),
                            vec![
                                sym("call"),
                                "rt_zc_hmac_sha256_raw",
                                sym("k"),
                                sym("kn"),
                                sym("m"),
                                sym("mn"),
                                sym("o"),
                                sym("on")
                            ],
                            3
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_ffi_zc_chacha20_hp_mask",
            vec![
                vec![sym("kp"), sym("val")],
                vec![sym("kl"), sym("val")],
                vec![sym("sp"), sym("val")],
                vec![sym("sl"), sym("val")],
                vec![sym("mp"), sym("val")],
                vec![sym("mc"), sym("val")]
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
                    vec![sym("k"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("kp")]],
                    vec![sym("kn"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("kl")]],
                    vec![sym("s"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("sp")]],
                    vec![sym("sn"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("sl")]],
                    vec![sym("m"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_u64", sym("mp")]],
                    vec![sym("mn"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("mc")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("k"), sym("kn")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("s"), sym("sn")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_wasm_span_ok", sym("m"), sym("mn")], 0]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -1, 3]]]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("fix-word"),
                        vec![
                            sym("shl"),
                            vec![
                                sym("call"),
                                "rt_zc_chacha20_hp_mask_raw",
                                sym("k"),
                                sym("kn"),
                                sym("s"),
                                sym("sn"),
                                sym("m"),
                                sym("mn")
                            ],
                            3
                        ]
                    ]
                ]
            ]
        ]
    ], vec![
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
                    vec![sym("args"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 56]]],
                    vec![sym("ctr"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("ctrv")]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("args")], 16, sym("ctr")],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 0, sym("kp"), sym("kl")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 24, sym("np"), sym("nl")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 40, sym("op"), sym("oc")], 0]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -1, 3]]]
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
                    vec![sym("args"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 72]]],
                    vec![sym("ctr"), sym("i64"), vec![sym("call"), "rt_ffi_val_to_i64", sym("ctrv")]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("args")], 16, sym("ctr")],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 0, sym("kp"), sym("kl")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 24, sym("np"), sym("nl")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 40, sym("sp"), sym("sl")], 0],
                        vec![sym("=="), vec![sym("call"), "rt_ffi_zc_pack2", sym("args"), 56, sym("dp"), sym("dc")], 0]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -1, 3]]]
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
        xa_air_rt_w1d_zc_ffi_aead_one(vec![sym("routine"), "rt_ffi_zc_aes256_gcm_seal"], "rt_zc_aes256_gcm_seal_ctx", None),
        xa_air_rt_w1d_zc_ffi_aead_one(vec![sym("routine"), "rt_ffi_zc_aes256_gcm_open"], "rt_zc_aes256_gcm_open_ctx", true),
        xa_air_rt_w1d_zc_ffi_aead_one(vec![sym("routine"), "rt_ffi_zc_chacha20_poly1305_seal"], "rt_zc_chacha20_poly1305_seal_ctx", None),
        xa_air_rt_w1d_zc_ffi_aead_one(vec![sym("routine"), "rt_ffi_zc_chacha20_poly1305_open"], "rt_zc_chacha20_poly1305_open_ctx", true)
    ])
}

/// Exported Wave 1 Data zero-copy borrowed-buffer crypto and lazy HW probe routines.
pub fn xa_air_rt_w1d_zc_crypto_routines() -> Val {
    xa_air_rt_w1d_concat(
        vec![
            xa_air_rt_w1d_zc_hw_probes(),
            xa_air_rt_w1d_zc_helpers(),
            xa_air_rt_w1d_zc_kernels(),
            xa_air_rt_w1d_zc_cc_builtins(),
            xa_air_rt_w1d_zc_cc_stream_kernels(),
            xa_air_rt_w1d_zc_ffi_wrappers()
        ]
    )
}

/// Runtime symbols rooted and exported by the zero-copy crypto verification `.o` / MIR dump CLIs.
// local
fn xa_air_rt_w1d_zc_test_roots() -> Val {
    vec![
        "rt_zc_aes128_gcm_seal_ctx",
        "rt_zc_aes128_gcm_open_ctx",
        "rt_zc_aes256_gcm_seal_ctx",
        "rt_zc_aes256_gcm_open_ctx",
        "rt_zc_chacha20_poly1305_seal_ctx",
        "rt_zc_chacha20_poly1305_open_ctx",
        "rt_zc_sha256_raw",
        "rt_zc_hmac_sha256_raw",
        "rt_zc_chacha20_block_raw",
        "rt_zc_chacha20_hp_mask_raw",
        "rt_zc_chacha20_xor_raw",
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
                    "rt_aead_aes128_gcm_hw",
                    "rt_aead_aes256_gcm_hw",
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

