// [Alien pure view (rust) | 12 fns, 0 structs | 0 effectful]

/// Provide the C ABI version, lifecycle lock, error buffer, and slab cleanup.
// local
fn xa_air_rt_pal_lib_lifecycle_state() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_lib_abi_version",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("ret"), 1]
        ],
        vec![
            sym("routine"),
            "rt_lib_lock_acquire",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_lifecycle_lock"]]]],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![
                                sym("let-mv"),
                                vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                vec![sym("cas"), sym("i64"), sym("lp"), 0, 0, 1],
                                vec![sym("if"), sym("ok"), vec![sym("break")]]
                            ],
                            vec![sym("spin-hint")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_lock_release",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_lifecycle_lock"]],
                        0,
                        0
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_set_init_err",
            vec![vec![sym("src_i"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("dst"), sym("i64"), vec![sym("sym-addr"), "rt_lib_init_errbuf"]],
                            vec![sym("i"), sym("i64"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("src_i"), 0],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), 255],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("b"),
                                            sym("i8"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("src_i"), sym("i")]], 0]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("=="), vec![sym("zext"), sym("i64"), sym("b")], 0], vec![sym("break")]],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("i")]],
                                        0,
                                        sym("b")
                                    ],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i8"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("i")]],
                            0,
                            vec![sym("trunc"), sym("i8"), 0]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_free_perm_slabs",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("cur"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_chunk_head"]], 0]
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), sym("cur"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                                    vec![sym("sz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                vec![sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("sz")],
                                vec![sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_chunk_head"]],
                            0,
                            0
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_ptr"]], 0, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_perm_end"]], 0, 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_free_scratch",
            vec![vec![sym("sc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("if"), vec![sym("=="), sym("sc"), 0], vec![sym("ret")]],
            vec![
                sym("let"),
                vec![
                    vec![sym("ns"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 0]],
                    vec![sym("nsz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 16]],
                    vec![sym("os"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 24]],
                    vec![sym("oe"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 32]],
                    vec![sym("rb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 48]],
                    vec![sym("rcap"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 56]],
                    vec![
                        sym("nc"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 2152]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("ns"), 0], vec![sym(">"), sym("nsz"), 0]],
                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("ns"), sym("nsz")]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("oe"), sym("os")]],
                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("os"), vec![sym("-"), sym("oe"), sym("os")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("rb"), 0], vec![sym(">"), sym("rcap"), 0]],
                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("rb"), vec![sym("shl"), sym("rcap"), 3]]
                ],
                vec![sym("call-void"), "rt_w2p_poa_drop", vec![sym("+"), sym("sc"), 2672]],
                vec![sym("if"), vec![sym("u>"), sym("nc"), 64], vec![sym("set!"), sym("nc"), 64]],
                vec![
                    sym("let"),
                    vec![vec![sym("ci"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("ci"), sym("nc")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("slot"),
                                    sym("i64"),
                                    vec![sym("+"), vec![sym("+"), sym("sc"), 2160], vec![sym("shl"), sym("ci"), 3]]
                                ],
                                vec![sym("ch"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("ch"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0, 0],
                                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("ch"), 16384]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("ci"), vec![sym("+"), sym("ci"), 1]]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 8, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 24, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 32, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 48, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sc")], 56, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 2136]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 2144]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 2152]], 0, 0]
            ]
        ]
    ]
}

/// Release orphan messages and detach actors during lifecycle transitions.
// local
fn xa_air_rt_pal_lib_messages_and_actors() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_lib_release_msgs",
            vec![vec![sym("head"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("cur"), sym("i64"), sym("head")],
                            vec![sym("oh"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_orphan_msgs"]]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("and"), vec![sym("!="), sym("cur"), 0], vec![sym("!="), sym("cur"), 1]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                                    vec![sym("fl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16]],
                                    vec![sym("ab"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("fl"), 3746994889972252672], 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("done"), sym("i64"), 0]],
                                        vec![
                                            sym("while"),
                                            vec![sym("=="), sym("done"), 0],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("old"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("oh"), 0]]],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, sym("old")],
                                                vec![
                                                    sym("let-mv"),
                                                    vec![vec![sym("o2"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                                    vec![sym("cas"), sym("i64"), sym("oh"), 0, sym("old"), sym("cur")],
                                                    vec![sym("if"), sym("ok"), vec![sym("set!"), sym("done"), 1]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("ab"), 0],
                                        vec![sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("ab")]
                                    ]
                                ],
                                vec![sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_drain_orphans",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![vec![sym("oh"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_orphan_msgs"]]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load-acq"), sym("i64"), sym("oh"), 0], 0],
                            vec![sym("ret")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("cur"), sym("i64"), vec![sym("xchg"), sym("i64"), sym("oh"), 0, 0]]],
                            vec![
                                sym("while"),
                                vec![sym("!="), sym("cur"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                                    vec![sym("call-void"), "rt_w2p_msg_free", sym("cur")],
                                    vec![sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_free_orphans_raw",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("cur"),
                                sym("i64"),
                                vec![
                                    sym("xchg"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_orphan_msgs"]],
                                    0,
                                    0
                                ]
                            ],
                            vec![sym("nsz"), sym("i64"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 16384, 4096]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), sym("cur"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                                    vec![sym("ab"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("ab"), sym("nsz")],
                                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("ab")]
                                ],
                                vec![sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_actor_detach",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![sym("if"), vec![sym("=="), sym("act"), 0], vec![sym("ret")]],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ap"), sym("ptr"), vec![sym("i64->ptr"), sym("act")]],
                            vec![
                                sym("lid"),
                                sym("i64"),
                                vec![sym("and"), vec![sym("load"), sym("i64"), sym("ap"), 0], 4294967295]
                            ],
                            vec![sym("alp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_actor_lock"]]],
                            vec![
                                sym("slot"),
                                sym("ptr"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![
                                        sym("+"),
                                        vec![sym("sym-addr"), "rt_actor_buckets"],
                                        vec![sym("shl"), vec![sym("and"), sym("lid"), 1023], 3]
                                    ]
                                ]
                            ],
                            vec![sym("mlp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("act"), 48]]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), sym("alp"), 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), sym("slot"), 0]],
                                vec![sym("prev"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("!="), sym("cur"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("cur"), sym("act")],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("prev"), 0],
                                                vec![sym("store-rel"), sym("i64"), sym("slot"), 0, sym("nxt")],
                                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 8, sym("nxt")]
                                            ],
                                            vec![sym("break")]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("prev"), sym("cur")],
                                    vec![sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ],
                        vec![sym("store-rel"), sym("i64"), sym("alp"), 0, 0],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), sym("mlp"), 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
                        vec![sym("store-rel"), sym("i64"), sym("ap"), 40, 0],
                        vec![sym("store-rel"), sym("i64"), sym("mlp"), 0, 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("stash"), sym("i64"), vec![sym("load"), sym("i64"), sym("ap"), 24]]],
                            vec![sym("store"), sym("i64"), sym("ap"), 24, 0],
                            vec![sym("call-void"), "rt_lib_release_msgs", sym("stash")]
                        ],
                        vec![sym("call-void"), "rt_lib_release_msgs", vec![sym("xchg"), sym("i64"), sym("ap"), 16, 1]]
                    ],
                    vec![sym("ret")]
                ]
            ]
        ]
    ]
}

/// Allocate, initialize, and destroy library thread contexts.
// local
fn xa_air_rt_pal_lib_thread_contexts() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_lib_tc_free",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("if"), vec![sym("=="), sym("tc"), 0], vec![sym("ret")]],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70048]], 0],
                    0
                ],
                vec![
                    sym("progn"),
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70048]], 0, 0],
                    vec![sym("call-void"), "rt_lib_err_active_add", -1]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("act"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 264]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("act"), 0],
                        vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 40], 0]
                    ],
                    vec![sym("call-void"), "rt_lib_actor_detach", sym("act")]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 264]], 0, 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("cur"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70064]], 0]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70064]], 0, 0],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                            vec![sym("sz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("sz"), 0],
                            vec![sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("sz")]
                        ],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ]
            ],
            vec![sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
            vec![sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 1],
            vec![
                sym("call-void"),
                "rt_lib_free_scratch",
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69640]], 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("rb"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 120]], 0]
                    ],
                    vec![
                        sym("rcap"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 136]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("rb"), 0], vec![sym(">"), sym("rcap"), 0]],
                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("rb"), vec![sym("shl"), sym("rcap"), 3]]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("os"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 40]], 0]
                    ],
                    vec![
                        sym("oe"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 48]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("oe"), sym("os")]],
                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("os"), vec![sym("-"), sym("oe"), sym("os")]]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("as"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 64]], 0]
                    ],
                    vec![
                        sym("ae"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 72]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("as"), 0], vec![sym("u>"), sym("ae"), sym("as")]],
                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("as"), vec![sym("-"), sym("ae"), sym("as")]]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("ns"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 16]], 0]
                    ],
                    vec![
                        sym("ne"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 24]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("ns"), 0], vec![sym("u>"), sym("ne"), sym("ns")]],
                    vec![sym("call-void"), "rt_pal_munmap_raw", sym("ns"), vec![sym("-"), sym("ne"), sym("ns")]]
                ]
            ],
            vec![sym("call-void"), "rt_pal_munmap_raw", sym("tc"), 131072]
        ],
        vec![
            sym("routine"),
            "rt_lib_tc_destroy",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![sym("if"), vec![sym("=="), sym("tc"), 0], vec![sym("ret")]],
                    vec![sym("call-void"), "rt_lib_tc_free", sym("tc")],
                    vec![sym("call-void"), "rt_lib_lock_acquire"],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_count"]]],
                            vec![sym("c"), sym("i64"), vec![sym("load"), sym("i64"), sym("cp"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("c"), 0],
                            vec![sym("store"), sym("i64"), sym("cp"), 0, vec![sym("-"), sym("c"), 1]]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_lock_release"]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_alloc_tc_raw",
            vec![vec![sym("non_main"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let"),
                vec![vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_pal_mmap_anon_raw", 131072]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("tc"), 0], vec![sym("u>"), sym("tc"), -4096]],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("nur"), sym("i64"), vec![sym("call"), "rt_pal_mmap_anon_raw", 4194304]]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<="), sym("nur"), 0], vec![sym("u>"), sym("nur"), -4096]],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_pal_munmap_raw", sym("tc"), 131072],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 0, sym("tc")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 16]], 0, sym("nur")],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 24]],
                        0,
                        vec![sym("+"), sym("nur"), 4194304]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 32]], 0, 4194304],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 80]], 0, 4194304],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 272]],
                        0,
                        sym("non_main")
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 320]], 0, 3],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70016]],
                        0,
                        sym("nur")
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70024]],
                        0,
                        vec![sym("+"), sym("nur"), 4194304]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("slim"), sym("i64"), vec![sym("call"), "rt_pal_stack_limit_raw"]]],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 504]],
                            0,
                            sym("slim")
                        ]
                    ],
                    vec![sym("ret"), sym("tc")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_init_main_tc",
            vec![
                vec![sym("argc"), sym("i64")],
                vec![sym("argv"), sym("i64")],
                vec![sym("nursery_bytes"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("nur"), sym("i64"), vec![sym("call"), "rt_pal_mmap_anon_raw", sym("nursery_bytes")]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("nur"), 0], vec![sym("u>"), sym("nur"), -4096]],
                    vec![sym("call-void"), "rt_pal_exit", 1]
                ],
                vec![
                    sym("store-rel"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_semi_size"]],
                    0,
                    sym("nursery_bytes")
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("end"), sym("i64"), vec![sym("+"), sym("nur"), sym("nursery_bytes")]]],
                    vec![sym("tc-store"), sym("nursery-start"), sym("nur")],
                    vec![sym("tc-store"), sym("nursery-end"), sym("end")],
                    vec![sym("tc-store"), sym("nursery-size"), sym("nursery_bytes")],
                    vec![sym("tc-store"), sym("semi-size"), sym("nursery_bytes")],
                    vec![sym("tc-store"), sym("ffi-saved-hp"), sym("nur")],
                    vec![sym("tc-store"), sym("ffi-saved-hl"), sym("end")],
                    vec![sym("hp-set"), sym("nur")],
                    vec![sym("hl-set"), sym("end")]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argc"]],
                    0,
                    sym("argc")
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_argv"]],
                    0,
                    sym("argv")
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_hash_seed"]],
                    0,
                    -7046029254386353131
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("tab"), sym("i64"), vec![sym("call"), "rt_pal_mmap_anon_raw", 135168]]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<="), sym("tab"), 0], vec![sym("u>"), sym("tab"), -4096]],
                        vec![sym("call-void"), "rt_pal_exit", 1]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]],
                        0,
                        sym("tab")
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_val_empty_str"]],
                    0,
                    vec![sym("+"), vec![sym("sym-addr"), "rt_str_empty"], 2]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("tv"),
                            sym("val"),
                            vec![
                                sym("call"),
                                "rt_intern_buf",
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_sym_t"]], 2], 16],
                                1
                            ]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("val"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_val_t"]],
                        0,
                        sym("tv")
                    ]
                ],
                vec![sym("tc-store"), sym("ffi-saved-hp"), vec![sym("hp-get")]],
                vec![sym("tc-store"), sym("ffi-saved-hl"), vec![sym("hl-get")]],
                vec![sym("tc-store"), sym("ffi-tramp-prev"), 1]
            ]
        ]
    ]
}

/// Initialize shared globals and roll back partial library initialization.
// local
fn xa_air_rt_pal_lib_init_and_rollback() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_lib_init_globals_on_tc",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_hash_seed"]],
                0,
                -7046029254386353131
            ],
            vec![
                sym("let"),
                vec![vec![sym("tab"), sym("i64"), vec![sym("call"), "rt_pal_mmap_anon_raw", 135168]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("tab"), 0], vec![sym("u>"), sym("tab"), -4096]],
                    vec![sym("progn"), vec![sym("call-void"), "rt_gc_oom"], vec![sym("ret")]]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]],
                    0,
                    sym("tab")
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_val_empty_str"]],
                0,
                vec![sym("+"), vec![sym("sym-addr"), "rt_str_empty"], 2]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tv"),
                        sym("val"),
                        vec![
                            sym("call"),
                            "rt_intern_buf",
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_sym_t"]], 2], 16],
                            1
                        ]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("val"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_val_t"]],
                    0,
                    sym("tv")
                ]
            ],
            vec![sym("call-void"), "xa_init_program"],
            vec![sym("call-void"), "rt_freeze_const_globals"]
        ],
        vec![
            sym("routine"),
            "rt_lib_release_globals",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sb"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("sb"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0, 0],
                                vec![sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 135168]
                            ]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_ffi_state_root"]],
                        0,
                        7
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_const_frozen"]],
                        0,
                        0
                    ],
                    vec![sym("call-void"), "rt_lib_free_orphans_raw"],
                    vec![sym("call-void"), "rt_lib_free_perm_slabs"],
                    vec![sym("call-void"), "rt_pal_futex_table_destroy"],
                    vec![sym("ret")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_init_rollback",
            vec![vec![sym("itc"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), -1]],
                vec![sym("acr-lib"), vec![sym("tailcall"), "rt_acr_lib_init_rollback", sym("itc")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![vec![sym("src"), sym("i64"), vec![sym("call"), "rt_lib_stop_threads"]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("itc"), 0],
                            vec![sym("call-void"), "rt_lib_tc_free", sym("itc")]
                        ],
                        vec![sym("if"), vec![sym("!="), sym("src"), 0], vec![sym("ret"), -3]],
                        vec![sym("call-void"), "rt_lib_release_globals"],
                        vec![sym("ret"), -1]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_do_init",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), -1]],
                vec![
                    sym("portable"),
                    vec![sym("call-void"), "rt_pal_init_fsgsbase"],
                    vec![
                        sym("let"),
                        vec![vec![sym("frc"), sym("i64"), vec![sym("call"), "rt_pal_futex_table_init"]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("frc"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("call-void"),
                                    "rt_lib_set_init_err",
                                    vec![
                                        sym("+"),
                                        vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_init_fail"]], 2],
                                        16
                                    ]
                                ],
                                vec![sym("ret"), -1]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("itc"), sym("i64"), vec![sym("call"), "rt_lib_alloc_tc_raw", 1]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("itc"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_pal_futex_table_destroy"],
                                vec![
                                    sym("call-void"),
                                    "rt_lib_set_init_err",
                                    vec![
                                        sym("+"),
                                        vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_init_fail"]], 2],
                                        16
                                    ]
                                ],
                                vec![sym("ret"), -1]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("irc"), sym("i64"), vec![sym("call"), "rt_lib_run_init_on_tc", sym("itc")]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("irc"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("itc"), 65536]], 0]
                                            ],
                                            0
                                        ],
                                        vec![sym("call-void"), "rt_lib_set_init_err", vec![sym("+"), sym("itc"), 65536]],
                                        vec![
                                            sym("call-void"),
                                            "rt_lib_set_init_err",
                                            vec![
                                                sym("+"),
                                                vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_init_fail"]], 2],
                                                16
                                            ]
                                        ]
                                    ],
                                    vec![sym("ret"), vec![sym("call"), "rt_lib_init_rollback", sym("itc")]]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_tc_free", sym("itc")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("krc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![
                                            sym("call-ext-raw"),
                                            "pthread_key_create",
                                            0,
                                            vec![sym("sym-addr"), "rt_lib_tc_key"],
                                            vec![sym("sym-addr"), "rt_lib_tc_destroy"]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("krc"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("call-void"),
                                    "rt_lib_set_init_err",
                                    vec![
                                        sym("+"),
                                        vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_init_fail"]], 2],
                                        16
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("call"), "rt_lib_init_rollback", 0]]
                            ]
                        ]
                    ],
                    vec![sym("ret"), 0]
                ]
            ]
        ]
    ]
}

/// Serialize initialization and attach caller threads to the library runtime.
// local
fn xa_air_rt_pal_lib_init_and_attach() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_lib_ensure_init",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), -1]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![vec![sym("spins"), sym("i64"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![sym("call-void"), "rt_lib_lock_acquire"],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("st"),
                                        sym("i64"),
                                        vec![
                                            sym("load-acq"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                            0
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("st"), 1],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("st"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_owner"]],
                                            0,
                                            vec![sym("call-ext-raw"), "pthread_self", 0]
                                        ],
                                        vec![
                                            sym("store-rel"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                            0,
                                            2
                                        ],
                                        vec![sym("call-void"), "rt_lib_lock_release"],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("rc"), sym("i64"), vec![sym("call"), "rt_lib_do_init"]]],
                                            vec![sym("call-void"), "rt_lib_lock_acquire"],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_owner"]],
                                                0,
                                                0
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("rc"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_const_frozen"]],
                                                        0,
                                                        1
                                                    ],
                                                    vec![
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
                                                        0,
                                                        1
                                                    ],
                                                    vec![
                                                        sym("store"),
                                                        sym("i8"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_errbuf"]],
                                                        0,
                                                        vec![sym("trunc"), sym("i8"), 0]
                                                    ],
                                                    vec![
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                                        0,
                                                        1
                                                    ]
                                                ],
                                                vec![
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                                    0,
                                                    sym("rc")
                                                ]
                                            ],
                                            vec![sym("call-void"), "rt_lib_lock_release"],
                                            vec![sym("ret"), vec![sym("if"), vec![sym("=="), sym("rc"), 0], 0, -1]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("st"), 2],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("=="),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_owner"]], 0],
                                                vec![sym("call-ext-raw"), "pthread_self", 0]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("call-void"),
                                                    "rt_lib_set_init_err",
                                                    vec![
                                                        sym("+"),
                                                        vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_init_reent"]], 2],
                                                        16
                                                    ]
                                                ],
                                                vec![sym("call-void"), "rt_lib_lock_release"],
                                                vec![sym("ret"), -1]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_lib_lock_release"],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("spins"), 64],
                                            vec![sym("spin-hint")],
                                            vec![sym("call-void"), "rt_pal_sched_yield_raw"]
                                        ],
                                        vec![sym("set!"), sym("spins"), vec![sym("+"), sym("spins"), 1]],
                                        vec![sym("continue")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("=="), sym("st"), -2], vec![sym("=="), sym("st"), 3]],
                                    vec![
                                        sym("call-void"),
                                        "rt_lib_set_init_err",
                                        vec![
                                            sym("+"),
                                            vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_shutdown_msg"]], 2],
                                            16
                                        ]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_lib_lock_release"],
                                vec![sym("ret"), -1]
                            ]
                        ],
                        vec![sym("ret"), -1]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_init",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("tailcall"), "rt_lib_ensure_init"]
        ],
        vec![
            sym("routine"),
            "rt_lib_attach_tc",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), 0]],
                vec![
                    sym("portable"),
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                0
                            ],
                            1
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("key"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                ],
                                vec![sym("tc"), sym("i64"), vec![sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
                            ],
                            vec![sym("if"), vec![sym("!="), sym("tc"), 0], vec![sym("ret"), sym("tc")]]
                        ]
                    ],
                    vec![sym("if"), vec![sym("!="), vec![sym("call"), "rt_lib_ensure_init"], 0], vec![sym("ret"), 0]],
                    vec![sym("call-void"), "rt_lib_lock_acquire"],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                0
                            ],
                            1
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_lib_set_init_err",
                                vec![
                                    sym("+"),
                                    vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_stopping_msg"]], 2],
                                    16
                                ]
                            ],
                            vec![sym("call-void"), "rt_lib_lock_release"],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("key"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                            ],
                            vec![sym("tc0"), sym("i64"), vec![sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("tc0"), 0],
                            vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), sym("tc0")]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_lib_alloc_tc_raw", 1]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("tc"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("call-void"),
                                        "rt_lib_set_init_err",
                                        vec![
                                            sym("+"),
                                            vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_attach_fail"]], 2],
                                            16
                                        ]
                                    ],
                                    vec![sym("call-void"), "rt_lib_lock_release"],
                                    vec![sym("ret"), 0]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("src"),
                                        sym("i64"),
                                        vec![
                                            sym("sext"),
                                            sym("i64"),
                                            vec![
                                                sym("trunc"),
                                                sym("i32"),
                                                vec![sym("call-ext-raw"), "pthread_setspecific", 0, sym("key"), sym("tc")]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("src"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                        vec![
                                            sym("call-void"),
                                            "rt_lib_set_init_err",
                                            vec![
                                                sym("+"),
                                                vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_attach_fail"]], 2],
                                                16
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_lib_lock_release"],
                                        vec![sym("ret"), 0]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_count"]]]],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("cp"),
                                    0,
                                    vec![sym("+"), vec![sym("load"), sym("i64"), sym("cp"), 0], 1]
                                ]
                            ],
                            vec![sym("call-void"), "rt_lib_lock_release"],
                            vec![sym("ret"), sym("tc")]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Detach thread contexts and maintain thread stop bookkeeping.
// local
fn xa_air_rt_pal_lib_detach_and_stop_check() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_lib_thread_detach",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), 0]],
                vec![
                    sym("portable"),
                    vec![sym("call-void"), "rt_lib_lock_acquire"],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                0
                            ],
                            1
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), 0]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("key"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                            ],
                            vec![sym("tc"), sym("i64"), vec![sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("tc"), 0],
                            vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![
                                    sym("!="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70040]], 0],
                                    0
                                ],
                                vec![
                                    sym("!="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70072]], 0],
                                    0
                                ]
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), -1]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "pthread_setspecific", 0, sym("key"), 0]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("rc"), 0],
                                vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), -1]]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_lock_release"],
                        vec![sym("call-void"), "rt_lib_tc_free", sym("tc")],
                        vec![sym("call-void"), "rt_lib_lock_acquire"],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_count"]]],
                                vec![sym("c"), sym("i64"), vec![sym("load"), sym("i64"), sym("cp"), 0]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("c"), 0],
                                vec![sym("store"), sym("i64"), sym("cp"), 0, vec![sym("-"), sym("c"), 1]]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_lock_release"],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sched_yield_raw",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("apple"), vec![sym("call-ext-raw-void"), "sched_yield", 0]],
                vec![sym("portable"), vec![sym("sys-void"), sym("sched_yield")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_thr_key_set",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("linux"),
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70072]], 0, 1],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                0
                            ],
                            1
                        ],
                        vec![
                            sym("call-ext-raw-void"),
                            "pthread_setspecific",
                            0,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0],
                            sym("tc")
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_thr_key_clear",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("linux"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("st"),
                                sym("i64"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("=="), sym("st"), 1], vec![sym("=="), sym("st"), 3]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("key"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")], sym("tc")],
                                    vec![sym("call-ext-raw-void"), "pthread_setspecific", 0, sym("key"), 0]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_stop_check",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("linux"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                                0
                            ],
                            0
                        ],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_lib_stopping_msg"]]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                                0
                            ],
                            0
                        ],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_lib_stopping_msg"]]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                                0
                            ],
                            0
                        ],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_lib_stopping_msg"]]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ]
    ]
}

/// Wake actors and evict pending handshakes during shutdown.
// local
fn xa_air_rt_pal_lib_wake_and_evict() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_lib_wake_actors",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("linux"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("alp"), sym("i64"), vec![sym("sym-addr"), "rt_actor_lock"]],
                            vec![sym("bkts"), sym("i64"), vec![sym("sym-addr"), "rt_actor_buckets"]],
                            vec![sym("b"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("alp")], 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("b"), 1024],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("cur"),
                                        sym("i64"),
                                        vec![
                                            sym("load-acq"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("bkts"), vec![sym("shl"), sym("b"), 3]]],
                                            0
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("!="), sym("cur"), 0],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32, 2],
                                    vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("cur"), 32], 129, 2147483647, 0, 0, 0],
                                    vec![
                                        sym("set!"),
                                        sym("cur"),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), 1]]
                        ],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("alp")], 0, 0]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("alp"), sym("i64"), vec![sym("sym-addr"), "rt_actor_lock"]],
                            vec![sym("bkts"), sym("i64"), vec![sym("sym-addr"), "rt_actor_buckets"]],
                            vec![sym("b"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("alp")], 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("b"), 1024],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("cur"),
                                        sym("i64"),
                                        vec![
                                            sym("load-acq"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("bkts"), vec![sym("shl"), sym("b"), 3]]],
                                            0
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("!="), sym("cur"), 0],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32, 2],
                                    vec![sym("sys-void"), sym("futex"), vec![sym("+"), sym("cur"), 32], 129, 2147483647, 0, 0, 0],
                                    vec![
                                        sym("set!"),
                                        sym("cur"),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), 1]]
                        ],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("alp")], 0, 0]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("alp"), sym("i64"), vec![sym("sym-addr"), "rt_actor_lock"]],
                            vec![sym("bkts"), sym("i64"), vec![sym("sym-addr"), "rt_actor_buckets"]],
                            vec![sym("b"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("alp")], 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("b"), 1024],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("cur"),
                                        sym("i64"),
                                        vec![
                                            sym("load-acq"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("bkts"), vec![sym("shl"), sym("b"), 3]]],
                                            0
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("!="), sym("cur"), 0],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32, 2],
                                    vec![sym("call-void"), "rt_pal_futex_wake", vec![sym("+"), sym("cur"), 32], 2147483647],
                                    vec![
                                        sym("set!"),
                                        sym("cur"),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), 1]]
                        ],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("alp")], 0, 0]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_evict_handshakes",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("linux"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("slots"), sym("i64"), vec![sym("sym-addr"), "rt_hs_slots"]],
                            vec![sym("e_bit"), sym("i64"), vec![sym("shl"), 1, 40]],
                            vec![sym("i"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), 32],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("sp"), sym("i64"), vec![sym("+"), sym("slots"), vec![sym("shl"), sym("i"), 3]]],
                                    vec![sym("cur"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("cur"), 0], vec![sym("u<"), sym("cur"), sym("e_bit")]],
                                    vec![
                                        sym("let-mv"),
                                        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                        vec![
                                            sym("cas"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("sp")],
                                            0,
                                            sym("cur"),
                                            vec![sym("or"), sym("cur"), sym("e_bit")]
                                        ],
                                        vec![
                                            sym("if"),
                                            sym("ok"),
                                            vec![
                                                sym("progn"),
                                                vec![sym("sys-void"), sym("shutdown"), vec![sym("-"), sym("cur"), 1], 2],
                                                vec![
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("sp")],
                                                    0,
                                                    vec![sym("or"), sym("cur"), vec![sym("shl"), 1, 41]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("slots"), sym("i64"), vec![sym("sym-addr"), "rt_hs_slots"]],
                            vec![sym("e_bit"), sym("i64"), vec![sym("shl"), 1, 40]],
                            vec![sym("i"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), 32],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("sp"), sym("i64"), vec![sym("+"), sym("slots"), vec![sym("shl"), sym("i"), 3]]],
                                    vec![sym("cur"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("cur"), 0], vec![sym("u<"), sym("cur"), sym("e_bit")]],
                                    vec![
                                        sym("let-mv"),
                                        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                        vec![
                                            sym("cas"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("sp")],
                                            0,
                                            sym("cur"),
                                            vec![sym("or"), sym("cur"), sym("e_bit")]
                                        ],
                                        vec![
                                            sym("if"),
                                            sym("ok"),
                                            vec![
                                                sym("progn"),
                                                vec![sym("sys-void"), sym("shutdown"), vec![sym("-"), sym("cur"), 1], 2],
                                                vec![
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("sp")],
                                                    0,
                                                    vec![sym("or"), sym("cur"), vec![sym("shl"), 1, 41]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("slots"), sym("i64"), vec![sym("sym-addr"), "rt_hs_slots"]],
                            vec![sym("e_bit"), sym("i64"), vec![sym("shl"), 1, 40]],
                            vec![sym("i"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), 32],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("sp"), sym("i64"), vec![sym("+"), sym("slots"), vec![sym("shl"), sym("i"), 3]]],
                                    vec![sym("cur"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("cur"), 0], vec![sym("u<"), sym("cur"), sym("e_bit")]],
                                    vec![
                                        sym("let-mv"),
                                        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                        vec![
                                            sym("cas"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("sp")],
                                            0,
                                            sym("cur"),
                                            vec![sym("or"), sym("cur"), sym("e_bit")]
                                        ],
                                        vec![
                                            sym("if"),
                                            sym("ok"),
                                            vec![
                                                sym("progn"),
                                                vec![sym("sys-void"), sym("shutdown"), vec![sym("-"), sym("cur"), 1], 2],
                                                vec![
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("sp")],
                                                    0,
                                                    vec![sym("or"), sym("cur"), vec![sym("shl"), 1, 41]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ]
    ]
}

/// Reap actors and release message slab and transfer block storage.
// local
fn xa_air_rt_pal_lib_reap_and_free() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_lib_reap_all",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("linux"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("lk"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_dead_thr_lock"]]],
                            vec![sym("hd"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_dead_thr_head"]]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), sym("lk"), 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), sym("hd"), 0]]],
                            vec![sym("store"), sym("i64"), sym("hd"), 0, 0],
                            vec![sym("store-rel"), sym("i64"), sym("lk"), 0, 0],
                            vec![
                                sym("while"),
                                vec![sym("!="), sym("cur"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32]],
                                        vec![sym("sb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                                        vec![sym("ssz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]],
                                        vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16]],
                                        vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]]
                                    ],
                                    vec![sym("call-void"), "rt_pal_thread_join", sym("h")],
                                    vec![sym("if"), vec![sym("!="), sym("tc"), 0], vec![sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("sb"), 0], vec![sym(">"), sym("ssz"), 0]],
                                        vec![sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                                    ],
                                    vec![sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("lk"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_dead_thr_lock"]]],
                            vec![sym("hd"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_dead_thr_head"]]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), sym("lk"), 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), sym("hd"), 0]]],
                            vec![sym("store"), sym("i64"), sym("hd"), 0, 0],
                            vec![sym("store-rel"), sym("i64"), sym("lk"), 0, 0],
                            vec![
                                sym("while"),
                                vec![sym("!="), sym("cur"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32]],
                                        vec![sym("sb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                                        vec![sym("ssz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]],
                                        vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16]],
                                        vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]]
                                    ],
                                    vec![sym("call-void"), "rt_pal_thread_join", sym("h")],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym(">="), sym("h"), 0], vec![sym("!="), sym("tc"), 0]],
                                        vec![
                                            sym("while"),
                                            vec![
                                                sym("=="),
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 192]], 0],
                                                0
                                            ],
                                            vec![sym("call-void"), "rt_pal_sched_yield_raw"]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("!="), sym("tc"), 0], vec![sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("sb"), 0], vec![sym(">"), sym("ssz"), 0]],
                                        vec![sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                                    ],
                                    vec![sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("lk"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_dead_thr_lock"]]],
                            vec![sym("hd"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_dead_thr_head"]]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), vec![sym("xchg"), sym("i64"), sym("lk"), 0, 1], 0],
                            vec![sym("spin-hint")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), sym("hd"), 0]]],
                            vec![sym("store"), sym("i64"), sym("hd"), 0, 0],
                            vec![sym("store-rel"), sym("i64"), sym("lk"), 0, 0],
                            vec![
                                sym("while"),
                                vec![sym("!="), sym("cur"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32]],
                                        vec![sym("sb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                                        vec![sym("ssz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]],
                                        vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16]],
                                        vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]]
                                    ],
                                    vec![sym("call-void"), "rt_pal_thread_join", sym("h")],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym(">="), sym("h"), 0], vec![sym("!="), sym("tc"), 0]],
                                        vec![
                                            sym("while"),
                                            vec![
                                                sym("=="),
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 192]], 0],
                                                0
                                            ],
                                            vec![sym("call-void"), "rt_pal_sched_yield_raw"]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("!="), sym("tc"), 0], vec![sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("sb"), 0], vec![sym(">"), sym("ssz"), 0]],
                                        vec![sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                                    ],
                                    vec![sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_free_msg_slabs",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let"),
                vec![
                    vec![sym("hd"), sym("i64"), vec![sym("sym-addr"), "rt_msg_slab_head"]],
                    vec![sym("nsz"), sym("i64"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 16384, 4096]],
                    vec![sym("cur"), sym("i64"), 0]
                ],
                vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0, 0],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_msg_slab_cnt"]],
                    0,
                    0
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                        vec![sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("nsz")],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_free_xf_blks",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let"),
                vec![vec![sym("cls"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("cls"), 5],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("hd"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("sym-addr"), "rt_xf_blk_head"], vec![sym("shl"), sym("cls"), 3]]
                            ],
                            vec![sym("bytes"), sym("i64"), vec![sym("shl"), 65536, vec![sym("shl"), sym("cls"), 1]]],
                            vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0, 0],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), vec![sym("sym-addr"), "rt_xf_blk_cnt"], vec![sym("shl"), sym("cls"), 3]]
                            ],
                            0,
                            0
                        ],
                        vec![
                            sym("while"),
                            vec![sym("!="), sym("cur"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                                vec![sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("bytes")],
                                vec![sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("cls"), vec![sym("+"), sym("cls"), 1]]
                ],
                vec![sym("ret")]
            ]
        ]
    ]
}

/// Stop and drain library pool workers before teardown.
// local
fn xa_air_rt_pal_lib_stop_pool() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_lib_stop_pool",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret")]],
                vec![
                    sym("linux"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]], 0],
                            0
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("nw"),
                                    sym("i64"),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                                        0
                                    ]
                                ],
                                vec![sym("tab"), sym("i64"), vec![sym("sym-addr"), "rt_lib_pool_thr"]],
                                vec![sym("i"), sym("i64"), 0]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]],
                                0,
                                1
                            ],
                            vec![
                                sym("xadd"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_wake_seq"]],
                                0,
                                1
                            ],
                            vec![
                                sym("sys-void"),
                                sym("futex"),
                                vec![sym("sym-addr"), "rt_pool_wake_seq"],
                                129,
                                2147483647,
                                0,
                                0,
                                0
                            ],
                            vec![sym("if"), vec![sym(">"), sym("nw"), 8], vec![sym("set!"), sym("nw"), 8]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("nw")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("ep"), sym("i64"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("i"), 4]]],
                                        vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0]],
                                        vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("h"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_pal_thread_join", sym("h")],
                                            vec![sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                            vec![sym("call-void"), "rt_pal_munmap_raw", vec![sym("-"), sym("tc"), 2097152], 2097152]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8, 0]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                                0,
                                0
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]],
                                0,
                                0
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]],
                                0,
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sc"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]], 0]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_free_scratch", sym("sc")],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]],
                            0,
                            0
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_free_msg_slabs"],
                    vec![sym("call-void"), "rt_lib_free_xf_blks"],
                    vec![sym("ret")]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]], 0],
                            0
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("nw"),
                                    sym("i64"),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                                        0
                                    ]
                                ],
                                vec![sym("tab"), sym("i64"), vec![sym("sym-addr"), "rt_lib_pool_thr"]],
                                vec![sym("i"), sym("i64"), 0]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]],
                                0,
                                1
                            ],
                            vec![
                                sym("xadd"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_wake_seq"]],
                                0,
                                1
                            ],
                            vec![sym("call-void"), "rt_pal_futex_wake", vec![sym("sym-addr"), "rt_pool_wake_seq"], 2147483647],
                            vec![sym("if"), vec![sym(">"), sym("nw"), 8], vec![sym("set!"), sym("nw"), 8]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("nw")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("ep"), sym("i64"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("i"), 4]]],
                                        vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0]],
                                        vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("h"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_pal_thread_join", sym("h")],
                                            vec![sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                            vec![sym("call-void"), "rt_pal_munmap_raw", vec![sym("-"), sym("tc"), 2097152], 2097152]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8, 0]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                                0,
                                0
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]],
                                0,
                                0
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]],
                                0,
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sc"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]], 0]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_free_scratch", sym("sc")],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]],
                            0,
                            0
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_free_msg_slabs"],
                    vec![sym("call-void"), "rt_lib_free_xf_blks"],
                    vec![sym("ret")]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]], 0],
                            0
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("nw"),
                                    sym("i64"),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                                        0
                                    ]
                                ],
                                vec![sym("tab"), sym("i64"), vec![sym("sym-addr"), "rt_lib_pool_thr"]],
                                vec![sym("i"), sym("i64"), 0]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]],
                                0,
                                1
                            ],
                            vec![
                                sym("xadd"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_wake_seq"]],
                                0,
                                1
                            ],
                            vec![
                                sym("sys-void"),
                                sym("futex"),
                                vec![sym("sym-addr"), "rt_pool_wake_seq"],
                                129,
                                2147483647,
                                0,
                                0,
                                0
                            ],
                            vec![sym("if"), vec![sym(">"), sym("nw"), 8], vec![sym("set!"), sym("nw"), 8]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("nw")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("ep"), sym("i64"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("i"), 4]]],
                                        vec![sym("h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0]],
                                        vec![sym("tc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("h"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_pal_thread_join", sym("h")],
                                            vec![sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                            vec![sym("call-void"), "rt_pal_munmap_raw", vec![sym("-"), sym("tc"), 2097152], 2097152]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8, 0]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                                0,
                                0
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]],
                                0,
                                0
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]],
                                0,
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sc"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]], 0]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_free_scratch", sym("sc")],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]],
                            0,
                            0
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_free_msg_slabs"],
                    vec![sym("call-void"), "rt_lib_free_xf_blks"],
                    vec![sym("ret")]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ]
    ]
}

/// Stop and join library actor threads before teardown.
// local
fn xa_air_rt_pal_lib_stop_threads() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_lib_stop_threads",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), 0]],
                vec![
                    sym("linux"),
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                        0,
                        1
                    ],
                    vec![sym("call-void"), "rt_lib_wake_actors"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("lfd"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("lfd"), 0],
                            vec![sym("sys-void"), sym("shutdown"), sym("lfd"), 2]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_evict_handshakes"],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("waited"), sym("i64"), 0],
                            vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 0, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 8, 1000000],
                        vec![
                            sym("while"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]],
                                    0
                                ],
                                0
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("waited"), 5000],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("store-rel"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                                        0,
                                        0
                                    ],
                                    vec![sym("ret"), -1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("waited"), 63], 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_lib_wake_actors"],
                                    vec![sym("call-void"), "rt_lib_evict_handshakes"]
                                ]
                            ],
                            vec![sym("sys-void"), sym("nanosleep"), sym("ts"), 0],
                            vec![sym("set!"), sym("waited"), vec![sym("+"), sym("waited"), 1]]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_reap_all"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("lfd2"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("lfd2"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]],
                                    0,
                                    -1
                                ],
                                vec![sym("sys-void"), sym("close"), sym("lfd2")]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_stop_pool"],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                        0,
                        0
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                        0,
                        1
                    ],
                    vec![sym("call-void"), "rt_lib_wake_actors"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("lfd"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("lfd"), 0],
                            vec![sym("sys-void"), sym("shutdown"), sym("lfd"), 2]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_evict_handshakes"],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("waited"), sym("i64"), 0],
                            vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 0, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 8, 1000000],
                        vec![
                            sym("while"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]],
                                    0
                                ],
                                0
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("waited"), 5000],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("store-rel"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                                        0,
                                        0
                                    ],
                                    vec![sym("ret"), -1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("waited"), 63], 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_lib_wake_actors"],
                                    vec![sym("call-void"), "rt_lib_evict_handshakes"]
                                ]
                            ],
                            vec![sym("sys-void"), sym("nanosleep"), sym("ts"), 0],
                            vec![sym("set!"), sym("waited"), vec![sym("+"), sym("waited"), 1]]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_reap_all"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("lfd2"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("lfd2"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]],
                                    0,
                                    -1
                                ],
                                vec![sym("sys-void"), sym("close"), sym("lfd2")]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_stop_pool"],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                        0,
                        0
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                        0,
                        1
                    ],
                    vec![sym("call-void"), "rt_lib_wake_actors"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("lfd"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("lfd"), 0],
                            vec![sym("sys-void"), sym("shutdown"), sym("lfd"), 2]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_evict_handshakes"],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("waited"), sym("i64"), 0],
                            vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 0, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 8, 1000000],
                        vec![
                            sym("while"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]],
                                    0
                                ],
                                0
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("waited"), 5000],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("store-rel"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                                        0,
                                        0
                                    ],
                                    vec![sym("ret"), -1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("waited"), 63], 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_lib_wake_actors"],
                                    vec![sym("call-void"), "rt_lib_evict_handshakes"]
                                ]
                            ],
                            vec![sym("sys-void"), sym("nanosleep"), sym("ts"), 0],
                            vec![sym("set!"), sym("waited"), vec![sym("+"), sym("waited"), 1]]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_reap_all"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("lfd2"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("lfd2"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]],
                                    0,
                                    -1
                                ],
                                vec![sym("sys-void"), sym("close"), sym("lfd2")]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_stop_pool"],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_stopping"]],
                        0,
                        0
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![sym("portable"), vec![sym("ret"), 0]]
            ]
        ]
    ]
}

/// Finish library shutdown and retrieve the current error string.
// local
fn xa_air_rt_pal_lib_shutdown_and_error() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_lib_shutdown",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), 0]],
                vec![
                    sym("portable"),
                    vec![sym("call-void"), "rt_lib_lock_acquire"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("st"),
                                sym("i64"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("st"), -2],
                            vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("st"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0,
                                    -2
                                ],
                                vec![sym("call-void"), "rt_lib_lock_release"],
                                vec![sym("ret"), 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("st"), -1],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("load-acq"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_thr_live"]],
                                                0
                                            ],
                                            0
                                        ],
                                        vec![
                                            sym("!="),
                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]], 0],
                                            0
                                        ]
                                    ],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), -1]]
                                ],
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0,
                                    -2
                                ],
                                vec![sym("call-void"), "rt_lib_lock_release"],
                                vec![sym("ret"), 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("st"), -3],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0,
                                    4
                                ],
                                vec![sym("call-void"), "rt_lib_lock_release"],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("frc"), sym("i64"), vec![sym("call"), "rt_lib_stop_threads"]]],
                                    vec![sym("call-void"), "rt_lib_lock_acquire"],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("frc"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("store-rel"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                                0,
                                                -3
                                            ],
                                            vec![sym("call-void"), "rt_lib_lock_release"],
                                            vec![sym("ret"), -1]
                                        ]
                                    ],
                                    vec![
                                        sym("store-rel"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                        0,
                                        -2
                                    ],
                                    vec![sym("call-void"), "rt_lib_release_globals"],
                                    vec![sym("call-void"), "rt_lib_lock_release"],
                                    vec![sym("ret"), 0]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("st"), 1],
                            vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), -1]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_count"]], 0],
                                0
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), -1]]
                        ],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                            0,
                            3
                        ],
                        vec![sym("call-void"), "rt_lib_lock_release"]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("src"), sym("i64"), vec![sym("call"), "rt_lib_stop_threads"]]],
                        vec![sym("call-void"), "rt_lib_lock_acquire"],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("!="), sym("src"), 0],
                                vec![
                                    sym("!="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_count"]], 0],
                                    0
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0,
                                    1
                                ],
                                vec![sym("call-void"), "rt_lib_lock_release"],
                                vec![sym("ret"), -1]
                            ]
                        ]
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                        0,
                        -2
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("key"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                            ]
                        ],
                        vec![sym("call-ext-raw-void"), "pthread_key_delete", 0, sym("key")]
                    ],
                    vec![sym("call-void"), "rt_lib_release_globals"],
                    vec![sym("call-void"), "rt_lib_lock_release"],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_last_error",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("static"), vec![sym("ret"), 0]],
                vec![
                    sym("portable"),
                    vec![sym("call-void"), "rt_lib_lock_acquire"],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("st"),
                                sym("i64"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                    0
                                ]
                            ],
                            vec![sym("res"), sym("i64"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("st"), 0],
                            vec![sym("set!"), sym("res"), 0],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("st"), 1],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("eb"), sym("i64"), vec![sym("sym-addr"), "rt_lib_init_errbuf"]]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("!="),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("eb")], 0]],
                                            0
                                        ],
                                        vec![sym("set!"), sym("res"), sym("eb")]
                                    ]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("key"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                        ],
                                        vec![sym("tc"), sym("i64"), vec![sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("tc"), 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("eb"), sym("i64"), vec![sym("sym-addr"), "rt_lib_init_errbuf"]]],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("!="),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("eb")], 0]],
                                                    0
                                                ],
                                                vec![sym("set!"), sym("res"), sym("eb")]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("!="),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70048]], 0],
                                                0
                                            ],
                                            vec![sym("set!"), sym("res"), vec![sym("+"), sym("tc"), 65536]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_lock_release"],
                        vec![sym("ret"), sym("res")]
                    ]
                ]
            ]
        ]
    ]
}

/// Return linearizable --lib lifecycle routines (rt_lib_lifecycle_lock, init, attach, detach, shutdown, last_error).
pub fn xa_air_rt_pal_lib_routines() -> Val {
    let __th_1 = xa_air_rt_pal_lib_shutdown_and_error();
    let __th_2 = xa_append_fast(xa_air_rt_pal_lib_stop_threads(), __th_1);
    let __th_3 = xa_append_fast(xa_air_rt_pal_lib_stop_pool(), __th_2);
    let __th_4 = xa_append_fast(xa_air_rt_pal_lib_reap_and_free(), __th_3);
    let __th_5 = xa_append_fast(xa_air_rt_pal_lib_wake_and_evict(), __th_4);
    let __th_6 = xa_append_fast(xa_air_rt_pal_lib_detach_and_stop_check(), __th_5);
    let __th_7 = xa_append_fast(xa_air_rt_pal_lib_init_and_attach(), __th_6);
    let __th_8 = xa_append_fast(xa_air_rt_pal_lib_init_and_rollback(), __th_7);
    let __th_9 = xa_append_fast(xa_air_rt_pal_lib_thread_contexts(), __th_8);
    let __th_10 = xa_append_fast(xa_air_rt_pal_lib_messages_and_actors(), __th_9);
    xa_append_fast(xa_air_rt_pal_lib_lifecycle_state(), __th_10)
}

