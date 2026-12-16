// [Alien pure view (rust) | 26 fns, 0 structs | 0 effectful]

/// Compact Wave 2 parallel work-stealing pool routines (part 1).
// local
fn xa_air_rt_w2p_pool_g_1() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_in_jit_call_p",
            None,
            sym("i64"),
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("node"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 400]],
                            0
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("node"), 0],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("node"), 33554352]], 0],
                            2
                        ],
                        vec![sym("ret"), 1]
                    ],
                    vec![
                        sym("set!"),
                        sym("node"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("node"), 33554424]], 0]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_run_fresh_arena",
            vec![vec![sym("th"), sym("val")], vec![sym("direct"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("$x9"),
                vec![sym("d"), vec![sym("tc-load"), sym("arena-depth")]],
                vec![
                    sym("$x13"),
                    sym("d"),
                    vec![
                        sym("ret"),
                        vec![
                            sym("$x12"),
                            sym("direct"),
                            vec![sym("call"), "rt_w2p_call_clo_barrier", sym("th"), 0, 0],
                            vec![sym("call-rt"), "rt_b_xa_try", sym("th")]
                        ]
                    ]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("tc"),
                        vec![sym("tc-load"), sym("base")],
                        sym("cd"),
                        vec![sym("if"), vec![sym("u>"), sym("d"), 64], 64, sym("d")],
                        sym("nb"),
                        vec![sym("shl"), sym("cd"), 5],
                        sym("sbuf"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 2560]],
                        sym("abase"),
                        vec![sym("tc-load"), sym("arena-base")],
                        sym("aep"),
                        vec![sym("tc-load"), sym("arena-epoch")],
                        sym("ep0"),
                        vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], vec![sym("tc-load"), sym("gc-major-cnt")]]
                    ],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), sym("sbuf")],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 63424]],
                        sym("nb")
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("cd"), 1],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("sbuf"), 2048]],
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 72192]],
                            vec![sym("shl"), sym("cd"), 3]
                        ]
                    ],
                    vec![sym("tc-store"), sym("arena-depth"), 0],
                    vec![sym("tc-store"), sym("arena-base"), 0],
                    vec![sym("tc-store"), sym("arena-epoch"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("res"),
                                sym("val"),
                                vec![
                                    sym("$x12"),
                                    sym("direct"),
                                    vec![sym("call"), "rt_w2p_call_clo_barrier", sym("th"), 0, 0],
                                    vec![sym("call-rt"), "rt_b_xa_try", sym("th")]
                                ]
                            ]
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 63424]],
                            vec![sym("i64->ptr"), sym("sbuf")],
                            sym("nb")
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("cd"), 1],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 72192]],
                                vec![sym("i64->ptr"), vec![sym("+"), sym("sbuf"), 2048]],
                                vec![sym("shl"), sym("cd"), 3]
                            ]
                        ],
                        vec![sym("tc-store"), sym("arena-depth"), sym("cd")],
                        vec![sym("tc-store"), sym("arena-epoch"), sym("aep")],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], vec![sym("tc-load"), sym("gc-major-cnt")]],
                                sym("ep0")
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("ns"), vec![sym("tc-load"), sym("nursery-start")], sym("i"), 0],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("i"), sym("cd")],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![
                                            sym("i64->ptr"),
                                            vec![sym("+"), vec![sym("+"), sym("tc"), 63424], vec![sym("shl"), sym("i"), 5]]
                                        ],
                                        0,
                                        sym("ns")
                                    ],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ],
                                vec![sym("tc-store"), sym("arena-base"), sym("ns")]
                            ],
                            vec![sym("tc-store"), sym("arena-base"), sym("abase")]
                        ],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("top"),
                                vec![sym("+"), vec![sym("+"), sym("tc"), 63424], vec![sym("shl"), vec![sym("-"), sym("cd"), 1], 5]]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("top")],
                                16,
                                vec![sym("or"), vec![sym("$x6"), sym("top"), 16], 1]
                            ]
                        ],
                        vec![sym("ret"), sym("res")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_try_fresh_arena",
            vec![vec![sym("th"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_w2p_run_fresh_arena", sym("th"), 0]
        ],
        vec![
            sym("routine"),
            "rt_w2p_task_fresh_arena",
            vec![vec![sym("th"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("$x16"),
                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 0],
                "rt_w2p_run_fresh_arena",
                sym("th"),
                1
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("res"), sym("val"), vec![sym("call"), "rt_w2p_run_fresh_arena", sym("th"), 0]],
                    vec![
                        sym("rp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("res")], 5]]
                    ],
                    vec![sym("tag"), sym("val"), vec![sym("load"), sym("val"), sym("rp"), 16]],
                    vec![sym("payload"), sym("val"), vec![sym("load"), sym("val"), sym("rp"), 24]]
                ],
                vec![
                    sym("$x14"),
                    vec![sym("!="), vec![sym("call"), "rt_w2p_is_ok_sym", sym("tag")], 0],
                    sym("payload")
                ],
                vec![sym("call-void"), "rt_fatal_str", sym("payload")],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_task_vec_entry",
            None,
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("self"), sym("val"), vec![sym("clo-self")]],
                    vec![
                        sym("sp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("self")], 4]]
                    ],
                    vec![sym("fn"), sym("val"), vec![sym("load"), sym("val"), sym("sp"), 40]],
                    vec![sym("av"), sym("val"), vec![sym("load"), sym("val"), sym("sp"), 48]]
                ],
                vec![sym("ret"), vec![sym("call-rt"), "rt_call_clo_vec", sym("fn"), sym("av")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_task_fresh_p",
            None,
            sym("i64"),
            vec![sym("if"), vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0], vec![sym("ret"), 0]],
            vec![
                sym("let"),
                vec![vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]],
                vec![
                    sym("ret"),
                    vec![sym("if"), vec![sym("or"), vec![sym("=="), sym("sb"), 0], vec![sym("=="), sym("sb"), 3]], 1, 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_call_clo_task",
            vec![vec![sym("clo"), sym("val")], vec![sym("$x7"), sym("argc"), sym("argv_i")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("$x16"),
                vec![
                    sym("and"),
                    vec![sym("=="), sym("argc"), 0],
                    vec![sym("!="), vec![sym("call"), "rt_w2p_task_fresh_p"], 0]
                ],
                "rt_w2p_task_fresh_arena",
                sym("clo")
            ],
            vec![sym("tailcall"), "rt_w2p_call_clo_barrier", sym("clo"), sym("argc"), sym("argv_i")]
        ],
        vec![
            sym("routine"),
            "rt_w2p_call_clo_barrier",
            vec![vec![sym("clo"), sym("val")], vec![sym("$x7"), sym("argc"), sym("argv_i")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("saved_ct"), sym("i64"), vec![sym("tc-load"), sym("catch-top")]]],
                vec![
                    sym("$x13"),
                    sym("saved_ct"),
                    vec![sym("ret"), vec![sym("call-rt"), "rt_call_clo", sym("clo"), sym("argc"), sym("argv_i")]]
                ],
                vec![
                    sym("$x8"),
                    vec![sym("tc"), vec![sym("tc-load"), sym("base")], sym("rec"), vec![sym("+"), sym("saved_ct"), 32]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("rec"), vec![sym("+"), sym("tc"), 63392]],
                        vec![sym("set!"), sym("rec"), vec![sym("+"), sym("tc"), 66624]],
                        vec![
                            sym("$x11"),
                            vec![sym("u>="), sym("rec"), vec![sym("+"), sym("tc"), 69632]],
                            vec![sym("call-void"), "rt_err_catch_depth"],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("rp"), sym("ptr"), vec![sym("i64->ptr"), sym("rec")]]],
                        vec![
                            sym("$x3"),
                            sym("rp"),
                            0,
                            sym("saved_ct"),
                            8,
                            vec![sym("fp-get")],
                            16,
                            vec![sym("ptr->i64"), vec![sym("alloca"), 8]],
                            24,
                            vec![sym("sym-addr"), "rt_bad_ret"]
                        ],
                        vec![sym("tc-store"), sym("catch-top"), sym("rec")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("res"),
                                    sym("val"),
                                    vec![sym("call-rt"), "rt_call_clo", sym("clo"), sym("argc"), sym("argv_i")]
                                ]
                            ],
                            vec![sym("tc-store"), sym("catch-top"), sym("saved_ct")],
                            vec![sym("ret"), sym("res")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_call_clo_task_vec",
            vec![vec![sym("clo"), sym("val")], vec![sym("args_vec"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("call"), "rt_w2p_task_fresh_p"], 0],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("th"),
                            sym("val"),
                            vec![sym("call"), "rt_alloc_clo", vec![sym("sym-addr"), "rt_w2p_task_vec_entry"], 0, 2, vec![None]]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("val"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("th")], 4]],
                        40,
                        sym("clo")
                    ],
                    vec![
                        sym("store"),
                        sym("val"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("th")], 4]],
                        48,
                        sym("args_vec")
                    ],
                    vec![sym("tailcall"), "rt_w2p_task_fresh_arena", sym("th")]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("saved_ct"), sym("i64"), vec![sym("tc-load"), sym("catch-top")]]],
                vec![
                    sym("$x13"),
                    sym("saved_ct"),
                    vec![sym("ret"), vec![sym("call-rt"), "rt_call_clo_vec", sym("clo"), sym("args_vec")]]
                ],
                vec![
                    sym("$x8"),
                    vec![sym("tc"), vec![sym("tc-load"), sym("base")], sym("rec"), vec![sym("+"), sym("saved_ct"), 32]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("rec"), vec![sym("+"), sym("tc"), 63392]],
                        vec![sym("set!"), sym("rec"), vec![sym("+"), sym("tc"), 66624]],
                        vec![
                            sym("$x11"),
                            vec![sym("u>="), sym("rec"), vec![sym("+"), sym("tc"), 69632]],
                            vec![sym("call-void"), "rt_err_catch_depth"],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("rp"), sym("ptr"), vec![sym("i64->ptr"), sym("rec")]]],
                        vec![
                            sym("$x3"),
                            sym("rp"),
                            0,
                            sym("saved_ct"),
                            8,
                            vec![sym("fp-get")],
                            16,
                            vec![sym("ptr->i64"), vec![sym("alloca"), 8]],
                            24,
                            vec![sym("sym-addr"), "rt_bad_ret"]
                        ],
                        vec![sym("tc-store"), sym("catch-top"), sym("rec")],
                        vec![
                            sym("let"),
                            vec![vec![sym("res"), sym("val"), vec![sym("call-rt"), "rt_call_clo_vec", sym("clo"), sym("args_vec")]]],
                            vec![sym("tc-store"), sym("catch-top"), sym("saved_ct")],
                            vec![sym("ret"), sym("res")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_apply1_entry",
            None,
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("self"), sym("val"), vec![sym("clo-self")]],
                    vec![
                        sym("sp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("self")], 4]]
                    ],
                    vec![sym("fn"), sym("val"), vec![sym("load"), sym("val"), sym("sp"), 40]],
                    vec![sym("arg"), sym("val"), vec![sym("load"), sym("val"), sym("sp"), 48]]
                ],
                vec![sym("ret"), vec![sym("call-clo"), sym("fn"), sym("arg")]]
            ]
        ]
    ]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 2).
// local
fn xa_air_rt_w2p_pool_g_2() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_actor_reclaim_heap",
            vec![vec![sym("tc"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-void"), "rt_w2p_pool_reset_scratch"],
            vec![sym("tc-store"), sym("is-major"), 0],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("$x6"), vec![sym("+"), sym("tc"), 69632], 0], 0],
                vec![
                    sym("$x9"),
                    vec![
                        sym("os"),
                        vec![sym("tc-load"), sym("old-start")],
                        sym("oe"),
                        vec![sym("tc-load"), sym("old-end")],
                        sym("alt_s"),
                        vec![sym("tc-load"), sym("old-alt-start")],
                        sym("alt_e"),
                        vec![sym("tc-load"), sym("old-alt-end")],
                        sym("rb"),
                        vec![sym("tc-load"), sym("remset-buf")],
                        sym("rc"),
                        vec![sym("tc-load"), sym("remset-cap")],
                        sym("ns"),
                        vec![sym("tc-load"), sym("nursery-start")],
                        sym("ne"),
                        vec![sym("tc-load"), sym("nursery-end")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("os"), 0], vec![sym("u>"), sym("oe"), sym("os")]],
                        vec![sym("sys-void"), sym("munmap"), sym("os"), vec![sym("-"), sym("oe"), sym("os")]]
                    ],
                    vec![sym("tc-store"), sym("old-start"), 0],
                    vec![sym("tc-store"), sym("old-end"), 0],
                    vec![sym("tc-store"), sym("old-bump"), 0],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("alt_s"), 0],
                            vec![sym("!="), sym("alt_s"), sym("os")],
                            vec![sym("!="), sym("alt_s"), sym("ns")],
                            vec![sym("u>"), sym("alt_e"), sym("alt_s")]
                        ],
                        vec![sym("sys-void"), sym("munmap"), sym("alt_s"), vec![sym("-"), sym("alt_e"), sym("alt_s")]]
                    ],
                    vec![sym("tc-store"), sym("old-alt-start"), 0],
                    vec![sym("tc-store"), sym("old-alt-end"), 0],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("rb"), 0], vec![sym(">"), sym("rc"), 0]],
                        vec![sym("sys-void"), sym("munmap"), sym("rb"), vec![sym("shl"), sym("rc"), 3]]
                    ],
                    vec![sym("tc-store"), sym("remset-buf"), 0],
                    vec![sym("tc-store"), sym("remset-count"), 0],
                    vec![sym("tc-store"), sym("remset-cap"), 0],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("ns"), 0],
                            vec![sym("u>"), sym("ne"), sym("ns")],
                            vec![sym("u>"), vec![sym("-"), sym("ne"), sym("ns")], 65536]
                        ],
                        vec![
                            sym("$x9"),
                            vec![sym("nend"), vec![sym("+"), sym("ns"), 65536]],
                            vec![sym("sys-void"), sym("munmap"), sym("nend"), vec![sym("-"), sym("ne"), sym("nend")]],
                            vec![sym("tc-store"), sym("nursery-end"), sym("nend")],
                            vec![sym("tc-store"), sym("nursery-size"), 65536],
                            vec![sym("hl-set"), sym("nend")]
                        ]
                    ],
                    vec![sym("tc-store"), sym("semi-size"), 65536]
                ]
            ]
        ]
    ]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 3).
// local
fn xa_air_rt_w2p_pool_g_3() -> Val {
    vec![vec![sym("routine"), "rt_w2p_actor_catch", vec![vec![sym("msg"), sym("val")]], sym("->"), None, vec![sym("attrs"), sym("noguard"), sym("noreturn")], vec![sym("let*"), vec![
        vec![
            sym("$x2"),
            sym("tc"),
            vec![sym("tc-load"), sym("base")],
            sym("act"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 264]], 0],
            sym("sv"),
            vec![sym("$x12"), sym("act"), vec![sym("$x6"), sym("act"), 96], 0]
        ],
        vec![sym("cur_msg"), sym("val"), sym("msg")]
    ], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 63392]], 0, 0], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 504]], 0, 0], vec![
        sym("$x11"),
        vec![sym("=="), sym("sv"), 0],
        vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_err_pfx"]],
        vec![sym("call-void"), "rt_write_cstr", 2, sym("cur_msg")],
        vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "rt_d_nl"]],
        vec![sym("sys-void"), sym("exit_group"), 1],
        vec![sym("ret")]
    ], vec![
        sym("store"),
        sym("i64"),
        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 344]],
        0,
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 0]
    ], vec![
        sym("store"),
        sym("i64"),
        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 352]],
        0,
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 8]
    ], vec![
        sym("store"),
        sym("i64"),
        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 360]],
        0,
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 16]
    ], vec![
        sym("store"),
        sym("i64"),
        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 376]],
        0,
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 24]
    ], vec![
        sym("store"),
        sym("i64"),
        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 384]],
        0,
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 32]
    ], vec![
        sym("store"),
        sym("i64"),
        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 392]],
        0,
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sv")], 40]
    ], vec![sym("while"), vec![sym("!="), vec![sym("$x6"), vec![sym("+"), sym("tc"), 69632], 0], 0], vec![sym("call-void"), "rt_sb_unlock_locks", sym("cur_msg")], vec![
        sym("$x8"),
        vec![
            sym("sb_ptr"),
            vec![sym("$x6"), vec![sym("+"), sym("tc"), 69632], 0],
            sym("is_n"),
            vec![sym("$x6"), sym("sb_ptr"), 2376],
            sym("in_sblim"),
            vec![sym("tc-load"), sym("sb-stack-limit")],
            sym("out_sblim"),
            vec![sym("$x6"), sym("sb_ptr"), 216],
            sym("mw"),
            vec![sym("val->i64"), sym("cur_msg")],
            sym("mobj"),
            vec![sym("and"), sym("mw"), -8],
            sym("ns0"),
            vec![sym("tc-load"), sym("nursery-start")],
            sym("ne0"),
            vec![sym("tc-load"), sym("nursery-end")],
            sym("os0"),
            vec![sym("tc-load"), sym("old-start")],
            sym("oe0"),
            vec![sym("tc-load"), sym("old-end")]
        ],
        vec![
            sym("$x11"),
            vec![
                sym("and"),
                vec![sym("!="), sym("in_sblim"), 0],
                vec![sym("!="), sym("in_sblim"), sym("out_sblim")]
            ],
            vec![sym("tc-store"), sym("sb-stack-limit"), 0],
            vec![sym("sys-void"), sym("munmap"), vec![sym("-"), sym("in_sblim"), 131072], 16777216]
        ],
        vec![
            sym("$x15"),
            vec![
                sym("or"),
                vec![
                    sym("and"),
                    vec![sym("!="), sym("ns0"), 0],
                    vec![sym("u>="), sym("mobj"), sym("ns0")],
                    vec![sym("u<"), sym("mobj"), sym("ne0")]
                ],
                vec![
                    sym("and"),
                    vec![sym("!="), sym("os0"), 0],
                    vec![sym("u>="), sym("mobj"), sym("os0")],
                    vec![sym("u<"), sym("mobj"), sym("oe0")]
                ]
            ],
            sym("cur_msg"),
            vec![sym("data"), "rt_d_msg_user"]
        ],
        vec![
            sym("$x13"),
            sym("is_n"),
            vec![
                sym("$x9"),
                vec![
                    sym("j0"),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_job"]], 0]
                ],
                vec![
                    sym("$x12"),
                    sym("j0"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("$x2"),
                                sym("jn"),
                                vec![sym("$x6"), sym("j0"), 8],
                                sym("nw"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                                    0
                                ]
                            ],
                            vec![sym("done_p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_done"]]]
                        ],
                        vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("j0")], 16, sym("jn")],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![
                                sym("$x9"),
                                vec![sym("d"), vec![sym("load-acq"), sym("i64"), sym("done_p"), 0]],
                                vec![sym("if"), vec![sym("u>="), sym("d"), sym("nw")], vec![sym("break")]],
                                vec![
                                    sym("sys-void"),
                                    sym("futex"),
                                    vec![sym("sym-addr"), "rt_pool_l0_done"],
                                    128,
                                    sym("d"),
                                    0,
                                    0,
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_job"]],
                            0,
                            0
                        ],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("out_a"),
                                vec![sym("$x6"), sym("j0"), 40],
                                sym("mbytes"),
                                vec![sym("$x6"), sym("j0"), 48],
                                sym("k"),
                                0
                            ],
                            vec![
                                sym("$x12"),
                                sym("out_a"),
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("k"), sym("jn")],
                                    vec![
                                        sym("$x9"),
                                        vec![sym("e"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("out_a")], sym("k"), 8, 0]],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![sym("=="), vec![sym("and"), sym("e"), 7], 1],
                                                vec![sym("=="), vec![sym("and"), sym("e"), 7], 3]
                                            ],
                                            vec![sym("call-void"), "rt_w2p_msg_free", vec![sym("and"), sym("e"), -8]]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                                ]
                            ],
                            vec![sym("$x12"), sym("mbytes"), vec![sym("sys-void"), sym("munmap"), sym("j0"), sym("mbytes")]]
                        ]
                    ]
                ]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("j1"),
                    vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_job"]], 0, 0]
                ],
                vec![
                    sym("$x12"),
                    sym("j1"),
                    vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("j1")], 16, vec![sym("$x6"), sym("j1"), 8]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("h"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_helpers"]],
                                0
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("h"), 0], vec![sym("break")]],
                        vec![
                            sym("sys-void"),
                            sym("futex"),
                            vec![sym("sym-addr"), "rt_pool_l1_helpers"],
                            128,
                            sym("h"),
                            0,
                            0,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("$x12"),
                    sym("j1"),
                    vec![
                        sym("$x9"),
                        vec![
                            sym("jn1"),
                            vec![sym("$x6"), sym("j1"), 8],
                            sym("out_a"),
                            vec![sym("$x6"), sym("j1"), 40],
                            sym("k"),
                            0
                        ],
                        vec![
                            sym("$x12"),
                            sym("out_a"),
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("k"), sym("jn1")],
                                vec![
                                    sym("$x9"),
                                    vec![sym("e"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("out_a")], sym("k"), 8, 0]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("=="), vec![sym("and"), sym("e"), 7], 1],
                                            vec![sym("=="), vec![sym("and"), sym("e"), 7], 3]
                                        ],
                                        vec![sym("call-void"), "rt_w2p_msg_free", vec![sym("and"), sym("e"), -8]]
                                    ]
                                ],
                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![sym("call-void"), "rt_w2p_pool_exit_steal", sym("sb_ptr")]
    ]], vec![sym("call-void"), "rt_sb_unlock_locks", sym("cur_msg")], vec![
        sym("while"),
        vec![sym("=="), 1, 1],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("node"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 400]], 0]
                ]
            ],
            vec![sym("if"), vec![sym("=="), sym("node"), 0], vec![sym("break")]],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 400]],
                0,
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("node"), 33554424]], 0]
            ],
            vec![sym("sys-void"), sym("munmap"), sym("node"), 33554432]
        ]
    ], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 280]], 0, 0], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 288]], 0, 0], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 296]], 0, 0], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 304]], 0, 0], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 480]], 0, 0], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 488]], 0, 0], vec![
        sym("let"),
        vec![vec![sym("sblim"), sym("i64"), vec![sym("tc-load"), sym("sb-stack-limit")]]],
        vec![
            sym("if"),
            vec![sym("!="), sym("sblim"), 0],
            vec![
                sym("progn"),
                vec![sym("tc-store"), sym("sb-stack-limit"), 0],
                vec![sym("sys-void"), sym("munmap"), vec![sym("-"), sym("sblim"), 131072], 16777216]
            ]
        ]
    ], vec![sym("call-void"), "rt_w2p_actor_reclaim_heap", sym("tc")], vec![sym("call-void"), "rt_sb_longjmp", vec![None]], vec![sym("ret")]]]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 4).
// local
fn xa_air_rt_w2p_pool_g_4() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w2p_apply_list_entry",
        None,
        sym("->"),
        vec![sym("val")],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("$x2"),
                    sym("tc0"),
                    vec![sym("tc-load"), sym("base")],
                    sym("act"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 264]], 0]
                ],
                vec![sym("sv"), sym("ptr"), vec![sym("alloca"), 48]]
            ],
            vec![
                sym("$x3"),
                sym("sv"),
                0,
                vec![sym("$x6"), vec![sym("+"), sym("tc0"), 344], 0],
                8,
                vec![sym("$x6"), vec![sym("+"), sym("tc0"), 352], 0],
                16,
                vec![sym("$x6"), vec![sym("+"), sym("tc0"), 360], 0],
                24,
                vec![sym("$x6"), vec![sym("+"), sym("tc0"), 376], 0],
                32,
                vec![sym("$x6"), vec![sym("+"), sym("tc0"), 384], 0],
                40,
                vec![sym("$x6"), vec![sym("+"), sym("tc0"), 392], 0]
            ],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), sym("act")],
                96,
                vec![sym("ptr->i64"), sym("sv")]
            ],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 63392]],
                0,
                vec![sym("sym-addr"), "rt_w2p_actor_catch"]
            ],
            vec![sym("tc-store"), sym("sandbox"), 0],
            vec![
                sym("let*"),
                vec![
                    vec![sym("fn"), sym("val"), vec![sym("load"), sym("val"), vec![sym("i64->ptr"), sym("act")], 80]],
                    vec![sym("amsg"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 88]]
                ],
                vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("act")], 80, vec![None]],
                vec![
                    sym("let"),
                    vec![vec![sym("args"), sym("val"), vec![None]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("amsg"), 0],
                        vec![
                            sym("let-mv"),
                            vec![vec![sym("dec"), sym("val")], vec![sym("ok"), sym("i64")]],
                            vec![sym("call"), "rt_wire_decode", sym("amsg")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 88, 0],
                            vec![sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                            vec![sym("if"), vec![sym("!="), sym("ok"), 0], vec![sym("set!"), sym("args"), sym("dec")]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("_ign"), sym("val"), vec![sym("call-rt"), "rt_apply_list", sym("fn"), sym("args")]]],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("tc1"),
                                vec![sym("tc-load"), sym("base")],
                                sym("act1"),
                                vec![sym("$x6"), vec![sym("+"), sym("tc1"), 264], 0]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 63392]], 0, 0],
                            vec![
                                sym("$x12"),
                                sym("act1"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act1")], 96, 0]
                            ],
                            vec![sym("call-void"), "rt_w2p_actor_reclaim_heap", sym("tc1")]
                        ],
                        vec![sym("ret"), vec![None]]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w2p_pmap_chunk_entry",
        None,
        sym("->"),
        vec![sym("val")],
        vec![
            sym("let*"),
            vec![
                vec![sym("self"), sym("val"), vec![sym("clo-self")]],
                vec![
                    sym("sp"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("self")], 4]]
                ],
                vec![sym("fn"), sym("val"), vec![sym("load"), sym("val"), sym("sp"), 40]],
                vec![sym("v"), sym("val"), vec![sym("load"), sym("val"), sym("sp"), 48]],
                vec![
                    sym("$x2"),
                    sym("lo"),
                    vec![sym("sar"), vec![sym("val->i64"), vec![sym("load"), sym("val"), sym("sp"), 56]], 3],
                    sym("hi"),
                    vec![sym("sar"), vec![sym("val->i64"), vec![sym("load"), sym("val"), sym("sp"), 64]], 3],
                    sym("cnt"),
                    vec![sym("-"), sym("hi"), sym("lo")]
                ],
                vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("cnt")]],
                vec![sym("i"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("cnt")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("el"),
                            sym("val"),
                            vec![
                                sym("loadx"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                                vec![sym("+"), sym("lo"), sym("i")],
                                8,
                                16
                            ]
                        ],
                        vec![sym("res"), sym("val"), vec![sym("call-clo"), sym("fn"), sym("el")]],
                        vec![
                            sym("$x2"),
                            sym("oobj"),
                            vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                            sym("ns"),
                            vec![sym("tc-load"), sym("nursery-start")],
                            sym("ne"),
                            vec![sym("tc-load"), sym("nursery-end")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("u>="), sym("oobj"), sym("ns")], vec![sym("u<"), sym("oobj"), sym("ne")]],
                        vec![sym("storex"), sym("val"), vec![sym("i64->ptr"), sym("oobj")], sym("i"), 8, 16, sym("res")],
                        vec![
                            sym("call-void"),
                            "rt_rem_slot",
                            vec![sym("+"), sym("oobj"), vec![sym("+"), 16, vec![sym("shl"), sym("i"), 3]]],
                            vec![sym("val->i64"), sym("res")]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ],
            vec![sym("ret"), sym("out")]
        ]
    ], vec![
        sym("routine"),
        "rt_w2p_coll_elem",
        vec![vec![sym("coll"), sym("val")], vec![sym("idx"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("$x2"),
                    sym("w"),
                    vec![sym("val->i64"), sym("coll")],
                    sym("sub"),
                    vec![
                        sym("and"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                        248
                    ]
                ],
                vec![sym("iv"), sym("val"), vec![sym("fix-word"), vec![sym("shl"), sym("idx"), 3]]]
            ],
            vec![
                sym("$x14"),
                vec![sym("=="), sym("sub"), 104],
                vec![
                    sym("loadx"),
                    sym("val"),
                    vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]],
                    sym("idx"),
                    8,
                    16
                ]
            ],
            vec![
                sym("$x14"),
                vec![sym("=="), sym("sub"), 136],
                vec![sym("call"), "rt_b_i64_vec_ref", sym("coll"), sym("iv")]
            ],
            vec![
                sym("$x14"),
                vec![sym("=="), sym("sub"), 56],
                vec![sym("call"), "rt_b_f64_vec_ref", sym("coll"), sym("iv")]
            ],
            vec![
                sym("$x14"),
                vec![sym("=="), sym("sub"), 88],
                vec![sym("call"), "rt_b_f32_vec_ref", sym("coll"), sym("iv")]
            ],
            vec![
                sym("$x14"),
                vec![sym("=="), sym("sub"), 184],
                vec![sym("call"), "rt_b_i32_vec_ref", sym("coll"), sym("iv")]
            ],
            vec![sym("ret"), vec![sym("call"), "rt_b_u8_vec_ref", sym("coll"), sym("iv")]]
        ]
    ], vec![sym("routine"), "rt_w2p_pfold_chunk_entry", None, sym("->"), vec![sym("val")], vec![
        sym("let*"),
        vec![
            vec![sym("self"), sym("val"), vec![sym("clo-self")]],
            vec![
                sym("sp"),
                sym("ptr"),
                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("self")], 4]]
            ],
            vec![sym("map_fn"), sym("val"), vec![sym("load"), sym("val"), sym("sp"), 40]],
            vec![sym("comb"), sym("val"), vec![sym("load"), sym("val"), sym("sp"), 48]],
            vec![sym("acc"), sym("val"), vec![sym("load"), sym("val"), sym("sp"), 56]],
            vec![sym("xs"), sym("val"), vec![sym("load"), sym("val"), sym("sp"), 64]],
            vec![
                sym("$x2"),
                sym("lo"),
                vec![sym("sar"), vec![sym("val->i64"), vec![sym("load"), sym("val"), sym("sp"), 72]], 3],
                sym("hi"),
                vec![sym("sar"), vec![sym("val->i64"), vec![sym("load"), sym("val"), sym("sp"), 80]], 3],
                sym("sub"),
                vec![sym("$x42"), vec![sym("val->i64"), sym("xs")]],
                sym("i"),
                sym("lo")
            ]
        ],
        vec![
            sym("$x11"),
            vec![
                sym("and"),
                vec![sym("=="), sym("sub"), 104],
                vec![
                    sym("=="),
                    vec![sym("$x6"), vec![sym("-"), vec![sym("val->i64"), sym("comb")], 4], 8],
                    vec![sym("sym-addr"), "rt_b_add"]
                ]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("hi")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("el"),
                            sym("val"),
                            vec![
                                sym("loadx"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("xs")], 5]],
                                sym("i"),
                                8,
                                16
                            ]
                        ],
                        vec![sym("mv"), sym("val"), vec![sym("call-clo"), sym("map_fn"), sym("el")]],
                        vec![
                            sym("$x2"),
                            sym("aw"),
                            vec![sym("val->i64"), sym("acc")],
                            sym("mw"),
                            vec![sym("val->i64"), sym("mv")]
                        ]
                    ],
                    vec![
                        sym("$x13"),
                        vec![sym("and"), vec![sym("or"), sym("aw"), sym("mw")], 7],
                        vec![
                            sym("let-mv"),
                            vec![vec![sym("sw"), sym("i64")], vec![sym("ov"), sym("b1")]],
                            vec![sym("add-ovf"), sym("aw"), sym("mw")],
                            vec![
                                sym("if"),
                                sym("ov"),
                                vec![
                                    sym("$x10"),
                                    sym("acc"),
                                    vec![sym("call-clo"), sym("comb"), sym("acc"), sym("mv")],
                                    sym("acc"),
                                    vec![sym("i64->val"), sym("sw")]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("acc"), vec![sym("call-clo"), sym("comb"), sym("acc"), sym("mv")]]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ],
            vec![sym("ret"), sym("acc")]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("sub"), 104],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("hi")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("el"),
                            sym("val"),
                            vec![
                                sym("loadx"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("xs")], 5]],
                                sym("i"),
                                8,
                                16
                            ]
                        ],
                        vec![sym("mv"), sym("val"), vec![sym("call-clo"), sym("map_fn"), sym("el")]]
                    ],
                    vec![sym("set!"), sym("acc"), vec![sym("call-clo"), sym("comb"), sym("acc"), sym("mv")]]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("sub"), 136],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("hi")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("raw"),
                                sym("i64"),
                                vec![
                                    sym("loadx"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("xs")], 5]],
                                    sym("i"),
                                    8,
                                    16
                                ]
                            ],
                            vec![
                                sym("el"),
                                sym("val"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("sar"), vec![sym("shl"), sym("raw"), 3], 3], sym("raw")],
                                    vec![sym("fix-word"), vec![sym("shl"), sym("raw"), 3]],
                                    vec![sym("call"), "rt_i64_to_val", sym("raw")]
                                ]
                            ],
                            vec![sym("mv"), sym("val"), vec![sym("call-clo"), sym("map_fn"), sym("el")]]
                        ],
                        vec![sym("set!"), sym("acc"), vec![sym("call-clo"), sym("comb"), sym("acc"), sym("mv")]]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sub"), 248],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("hi")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("el"),
                                    sym("val"),
                                    vec![
                                        sym("fix-word"),
                                        vec![
                                            sym("shl"),
                                            vec![
                                                sym("$x5"),
                                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("xs")], 5], 16]],
                                                sym("i")
                                            ],
                                            3
                                        ]
                                    ]
                                ],
                                vec![sym("mv"), sym("val"), vec![sym("call-clo"), sym("map_fn"), sym("el")]]
                            ],
                            vec![sym("set!"), sym("acc"), vec![sym("call-clo"), sym("comb"), sym("acc"), sym("mv")]]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sub"), 184],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("hi")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("el"),
                                        sym("val"),
                                        vec![
                                            sym("fix-word"),
                                            vec![
                                                sym("shl"),
                                                vec![
                                                    sym("sext"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("loadx"),
                                                        sym("i32"),
                                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("xs")], 5]],
                                                        sym("i"),
                                                        4,
                                                        16
                                                    ]
                                                ],
                                                3
                                            ]
                                        ]
                                    ],
                                    vec![sym("mv"), sym("val"), vec![sym("call-clo"), sym("map_fn"), sym("el")]]
                                ],
                                vec![sym("set!"), sym("acc"), vec![sym("call-clo"), sym("comb"), sym("acc"), sym("mv")]]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("hi")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("el"), sym("val"), vec![sym("call"), "rt_w2p_coll_elem", sym("xs"), sym("i")]],
                                    vec![sym("mv"), sym("val"), vec![sym("call-clo"), sym("map_fn"), sym("el")]]
                                ],
                                vec![sym("set!"), sym("acc"), vec![sym("call-clo"), sym("comb"), sym("acc"), sym("mv")]]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ]
                    ]
                ]
            ]
        ],
        vec![sym("ret"), sym("acc")]
    ]], vec![
        sym("routine"),
        "rt_w2p_alloc_vec_nil",
        vec![vec![sym("n"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("if"),
            vec![sym("or"), vec![sym("<"), sym("n"), 0], vec![sym(">"), sym("n"), 33554432]],
            vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("totb"), sym("i64"), vec![sym("+"), 16, vec![sym("*"), sym("n"), 8]]],
                vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]],
                vec![sym("i"), sym("i64"), 0]
            ],
            vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 104]],
            vec![sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("n")],
                vec![sym("storex"), sym("val"), sym("pp"), sym("i"), 8, 16, vec![None]],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
        ]
    ]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 5).
// local
fn xa_air_rt_w2p_pool_g_5() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_count_allowed_cpus",
            None,
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("fd"),
                    vec![
                        sym("sys"),
                        sym("openat"),
                        -100,
                        vec![sym("val->i64"), vec![sym("data"), "rt_d_w2p_thread_status"]],
                        0,
                        0
                    ]
                ],
                vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 4096]],
                        vec![
                            sym("$x2"),
                            sym("nr"),
                            vec![sym("sys"), sym("read"), sym("fd"), vec![sym("ptr->i64"), sym("buf")], 4096],
                            sym("i"),
                            0
                        ]
                    ],
                    vec![sym("sys-void"), sym("close"), sym("fd")],
                    vec![
                        sym("while"),
                        vec![sym("<="), vec![sym("+"), sym("i"), 13], sym("nr")],
                        vec![
                            sym("let"),
                            vec![vec![sym("p"), sym("ptr"), vec![sym("ptr+"), sym("buf"), sym("i")]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("p"), 0], 7812726516167831619],
                                    vec![
                                        sym("=="),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("p"), 8]],
                                        1684371311
                                    ],
                                    vec![sym("=="), vec![sym("$x5"), sym("p"), 12], 58]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("cnt"), sym("i64"), 0]],
                                    vec![sym("$x23"), sym("i"), 13],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("i"), sym("nr")],
                                        vec![
                                            sym("$x8"),
                                            vec![sym("c"), vec![sym("$x5"), sym("buf"), sym("i")], sym("lc"), vec![sym("or"), sym("c"), 32]],
                                            vec![sym("if"), vec![sym("=="), sym("c"), 10], vec![sym("ret"), sym("cnt")]],
                                            vec![
                                                sym("if"),
                                                vec![sym("and"), vec![sym(">="), sym("c"), 48], vec![sym("<="), sym("c"), 57]],
                                                vec![sym("$x23"), sym("cnt"), vec![sym("popcnt"), vec![sym("-"), sym("c"), 48]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("and"), vec![sym(">="), sym("lc"), 97], vec![sym("<="), sym("lc"), 102]],
                                                    vec![sym("$x23"), sym("cnt"), vec![sym("popcnt"), vec![sym("-"), sym("lc"), 87]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("!="), sym("c"), 44],
                                                            vec![sym("!="), sym("c"), 9],
                                                            vec![sym("!="), sym("c"), 32]
                                                        ],
                                                        vec![sym("ret"), 0]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                        ]
                                    ],
                                    vec![sym("ret"), 0]
                                ]
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![
                                sym("and"),
                                vec![sym("<"), sym("i"), sym("nr")],
                                vec![sym("!="), vec![sym("$x5"), sym("buf"), sym("i")], 10]
                            ],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_count_online_cpus",
            None,
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("fd"),
                    vec![
                        sym("sys"),
                        sym("openat"),
                        -100,
                        vec![sym("val->i64"), vec![sym("data"), "rt_d_w2p_cpu_online"]],
                        0,
                        0
                    ]
                ],
                vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), 4]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 128]],
                        vec![
                            sym("nr"),
                            sym("i64"),
                            vec![sym("sys"), sym("read"), sym("fd"), vec![sym("ptr->i64"), sym("buf")], 127]
                        ]
                    ],
                    vec![sym("sys-void"), sym("close"), sym("fd")],
                    vec![sym("if"), vec![sym("<="), sym("nr"), 0], vec![sym("ret"), 4]],
                    vec![
                        sym("$x9"),
                        vec![sym("cnt"), 0, sym("i"), 0],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), sym("nr")],
                            vec![
                                sym("$x9"),
                                vec![sym("c"), vec![sym("$x5"), sym("buf"), sym("i")]],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym(">="), sym("c"), 48], vec![sym("<="), sym("c"), 57]],
                                    vec![
                                        sym("$x9"),
                                        vec![sym("a"), 0],
                                        vec![
                                            sym("while"),
                                            vec![
                                                sym("and"),
                                                vec![sym("<"), sym("i"), sym("nr")],
                                                vec![sym(">="), vec![sym("$x5"), sym("buf"), sym("i")], 48],
                                                vec![sym("<="), vec![sym("$x5"), sym("buf"), sym("i")], 57]
                                            ],
                                            vec![
                                                sym("set!"),
                                                sym("a"),
                                                vec![sym("$x22"), sym("a"), 10, vec![sym("-"), vec![sym("$x5"), sym("buf"), sym("i")], 48]]
                                            ],
                                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("<"), sym("i"), sym("nr")],
                                                vec![sym("=="), vec![sym("$x5"), sym("buf"), sym("i")], 45]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("b"), sym("i64"), 0]],
                                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]],
                                                vec![
                                                    sym("while"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("<"), sym("i"), sym("nr")],
                                                        vec![sym(">="), vec![sym("$x5"), sym("buf"), sym("i")], 48],
                                                        vec![sym("<="), vec![sym("$x5"), sym("buf"), sym("i")], 57]
                                                    ],
                                                    vec![
                                                        sym("set!"),
                                                        sym("b"),
                                                        vec![sym("$x22"), sym("b"), 10, vec![sym("-"), vec![sym("$x5"), sym("buf"), sym("i")], 48]]
                                                    ],
                                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                                ],
                                                vec![
                                                    sym("$x15"),
                                                    vec![sym(">="), sym("b"), sym("a")],
                                                    sym("cnt"),
                                                    vec![sym("+"), sym("cnt"), vec![sym("+"), vec![sym("-"), sym("b"), sym("a")], 1]]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("if"), vec![sym(">"), sym("cnt"), 0], sym("cnt"), 4]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_env_max_workers",
            None,
            sym("i64"),
            vec![
                sym("let-mv"),
                vec![vec![sym("vp"), sym("i64")], vec![sym("vl"), sym("i64")]],
                vec![
                    sym("call"),
                    "rt_w2p_env_get",
                    vec![sym("val->i64"), vec![sym("data"), "rt_d_w2p_env_max_workers"]],
                    23
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("vp"), 0], vec![sym("=="), sym("vl"), 0]],
                    vec![sym("ret"), -1]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("acc"), 0, sym("i"), 0],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("vl")],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("ch"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("vp")], sym("i")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<"), sym("ch"), 48], vec![sym(">"), sym("ch"), 57]],
                                vec![sym("ret"), 1]
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("d"), vec![sym("-"), sym("ch"), 48]],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("u>"), sym("acc"), 922337203685477580],
                                        vec![sym("and"), vec![sym("=="), sym("acc"), 922337203685477580], vec![sym(">"), sym("d"), 7]]
                                    ],
                                    vec![sym("ret"), 1]
                                ],
                                vec![sym("set!"), sym("acc"), vec![sym("+"), vec![sym("*"), sym("acc"), 10], sym("d")]]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("acc"), 0], vec![sym("ret"), 1]],
                    vec![sym("ret"), vec![sym("if"), vec![sym(">"), sym("acc"), 1024], 1024, sym("acc")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_worker_count",
            None,
            sym("i64"),
            vec![
                sym("$x8"),
                vec![
                    sym("ncpu0"),
                    vec![sym("call"), "rt_w2p_count_allowed_cpus"],
                    sym("ncpu"),
                    vec![
                        sym("if"),
                        vec![sym("<="), sym("ncpu0"), 0],
                        vec![sym("call"), "rt_w2p_count_online_cpus"],
                        sym("ncpu0")
                    ],
                    sym("base"),
                    vec![sym("call"), "rt_w2p_pool_cap_of", sym("ncpu")],
                    sym("env_tot"),
                    vec![sym("call"), "rt_w2p_env_max_workers"]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("env_tot"), 1],
                    vec![
                        sym("$x9"),
                        vec![sym("ecap"), vec![sym("-"), sym("env_tot"), 1]],
                        vec![
                            sym("ret"),
                            vec![sym("if"), vec![sym("<"), sym("ecap"), sym("base")], sym("ecap"), sym("base")]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("base")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_nursery_sz",
            None,
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("$x8"),
                vec![
                    sym("semi"),
                    vec![sym("call"), "rt_w2p_semi_sz"],
                    sym("wsz"),
                    vec![sym("if"), vec![sym("u>"), sym("semi"), 16777216], 16777216, sym("semi")]
                ],
                vec![sym("if"), vec![sym("u<"), sym("semi"), 16777216], vec![sym("ret"), sym("wsz"), 34]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_opt_sbworker"]], 0],
                            0
                        ],
                        vec![sym("!="), vec![sym("call"), "rt_w1s_rlim_ge2", -1], 0]
                    ],
                    vec![sym("ret"), sym("wsz"), 16418]
                ],
                vec![sym("ret"), sym("wsz"), 34]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_alloc_scratch",
            None,
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("sc"), vec![sym("call"), "rt_perm_alloc", 2688]],
                vec![sym("if"), vec![sym("=="), sym("sc"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("ssz0"), sym("i64")], vec![sym("mfl0"), sym("i64")]],
                    vec![sym("call"), "rt_w2p_pool_nursery_sz"],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("ssz"),
                            sym("ssz0"),
                            sym("mfl"),
                            sym("mfl0"),
                            sym("ns"),
                            vec![sym("sys"), sym("mmap"), 0, sym("ssz"), 3, sym("mfl"), -1, 0]
                        ],
                        vec![
                            sym("$x11"),
                            vec![
                                sym("and"),
                                vec![sym("or"), vec![sym("<="), sym("ns"), 0], vec![sym("u>"), sym("ns"), -4096]],
                                vec![sym("!="), sym("mfl"), 34]
                            ],
                            vec![
                                sym("$x10"),
                                sym("ssz"),
                                16777216,
                                sym("mfl"),
                                34,
                                sym("ns"),
                                vec![sym("sys"), sym("mmap"), 0, sym("ssz"), 3, 34, -1, 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("ns"), 0], vec![sym("u>"), sym("ns"), -4096]],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("mfl"), 16418],
                            vec![sym("call-void"), "rt_w1s_thp_hint", sym("ns"), sym("ssz"), 0]
                        ],
                        vec![
                            sym("$x9"),
                            vec![sym("os"), 0, sym("oe"), 0],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("mfl"), 16418],
                                vec![
                                    sym("$x8"),
                                    vec![
                                        sym("osz"),
                                        vec![sym("shl"), sym("ssz"), 1],
                                        sym("om"),
                                        vec![sym("sys"), sym("mmap"), 0, sym("osz"), 3, 16418, -1, 0]
                                    ],
                                    vec![
                                        sym("$x11"),
                                        vec![sym("and"), vec![sym(">"), sym("om"), 0], vec![sym("u<="), sym("om"), -4096]],
                                        vec![sym("$x10"), sym("os"), sym("om"), sym("oe"), vec![sym("+"), sym("om"), sym("osz")]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("sc")]]],
                                vec![
                                    sym("$x3"),
                                    sym("sp"),
                                    0,
                                    sym("ns"),
                                    8,
                                    vec![sym("+"), sym("ns"), sym("ssz")],
                                    16,
                                    sym("ssz"),
                                    24,
                                    sym("os"),
                                    32,
                                    sym("oe"),
                                    40,
                                    sym("os"),
                                    48,
                                    0,
                                    56,
                                    0,
                                    64,
                                    sym("ssz"),
                                    72,
                                    vec![sym("+"), sym("sc"), 80]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 2128]], 0, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 2136]], 0, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 2144]], 0, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 2152]], 0, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 2672]], 0, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("sc"), 2680]], 0, 0],
                                vec![sym("ret"), sym("sc")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 6).
// local
fn xa_air_rt_w2p_pool_g_6() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_pool_reset_scratch",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![sym("sc"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69648]]]
                ],
                vec![
                    sym("$x12"),
                    vec![sym("load"), sym("i64"), sym("sc"), 0],
                    vec![sym("call-void"), "rt_w2p_sbin_release_all", 0],
                    vec![
                        sym("progn"),
                        vec![sym("$x3"), sym("sc"), 56, 0, 64, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69992]], 0, 0]
                    ]
                ],
                vec![
                    sym("$x12"),
                    vec![sym("load"), sym("i64"), sym("sc"), 72],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
                        vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")]
                    ]
                ],
                vec![sym("$x3"), sym("sc"), 104, 0, 112, 0, 120, 0, 128, 0, 136, 0, 144, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73768]], 0, 0]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("ns"),
                    vec![sym("tc-load"), sym("nursery-start")],
                    sym("ne"),
                    vec![sym("tc-load"), sym("nursery-end")],
                    sym("os"),
                    vec![sym("tc-load"), sym("old-start")]
                ],
                vec![sym("hp-set"), sym("ns")],
                vec![sym("hl-set"), sym("ne")],
                vec![sym("tc-store"), sym("old-bump"), sym("os")],
                vec![sym("tc-store"), sym("gc-bytes-live"), 0],
                vec![sym("tc-store"), sym("remset-count"), 0],
                vec![sym("tc-store"), sym("arena-depth"), 0],
                vec![sym("tc-store"), sym("arena-base"), 0],
                vec![sym("tc-store"), sym("mv-count"), 0],
                vec![sym("tc-store"), sym("mv-marker"), 0],
                vec![sym("tc-store"), sym("catch-top"), 0],
                vec![sym("tc-store"), sym("mv-roots"), 0, vec![None]],
                vec![sym("tc-store"), sym("mv-roots"), 1, vec![None]],
                vec![sym("tc-store"), sym("mv-roots"), 2, vec![None]],
                vec![sym("tc-store"), sym("mv-roots"), 3, vec![None]],
                vec![sym("tc-store"), sym("root-stash"), vec![None]]
            ]
        ]
    ]
}

/// Compact Wave 2 parallel work-stealing pool routines (sub-part 7.1).
// local
fn xa_air_rt_w2p_pool_g_7_s1() -> Val {
    vec![
        sym("let"),
        vec![vec![sym("sb"), sym("ptr"), vec![sym("i64->ptr"), sym("save_buf")]]],
        vec![
            sym("$x3"),
            sym("sb"),
            0,
            vec![sym("hp-get")],
            8,
            vec![sym("hl-get")],
            16,
            vec![sym("tc-load"), sym("nursery-start")],
            24,
            vec![sym("tc-load"), sym("nursery-end")],
            32,
            vec![sym("tc-load"), sym("nursery-size")],
            40,
            vec![sym("tc-load"), sym("old-start")],
            48,
            vec![sym("tc-load"), sym("old-end")],
            56,
            vec![sym("tc-load"), sym("old-bump")],
            64,
            vec![sym("tc-load"), sym("old-alt-start")],
            72,
            vec![sym("tc-load"), sym("old-alt-end")],
            80,
            vec![sym("tc-load"), sym("semi-size")],
            88,
            vec![sym("tc-load"), sym("remset-buf")],
            96,
            vec![sym("tc-load"), sym("remset-count")],
            104,
            vec![sym("tc-load"), sym("remset-cap")],
            112,
            vec![sym("tc-load"), sym("arena-base")],
            120,
            vec![sym("tc-load"), sym("arena-depth")],
            128,
            vec![sym("tc-load"), sym("non-main")]
        ],
        vec![sym("store"), sym("val"), sym("sb"), 136, vec![sym("tc-load"), sym("mv-roots"), 0]],
        vec![sym("store"), sym("val"), sym("sb"), 144, vec![sym("tc-load"), sym("mv-roots"), 1]],
        vec![sym("store"), sym("val"), sym("sb"), 152, vec![sym("tc-load"), sym("mv-roots"), 2]],
        vec![sym("store"), sym("val"), sym("sb"), 160, vec![sym("tc-load"), sym("mv-roots"), 3]],
        vec![sym("store"), sym("val"), sym("sb"), 168, vec![sym("tc-load"), sym("root-stash")]],
        vec![
            sym("$x3"),
            sym("sb"),
            176,
            vec![sym("tc-load"), sym("catch-top")],
            184,
            vec![sym("tc-load"), sym("mv-count")],
            192,
            vec![sym("tc-load"), sym("mv-marker")],
            200,
            sym("sc"),
            208,
            vec![sym("tc-load"), sym("sandbox")],
            216,
            vec![sym("tc-load"), sym("sb-stack-limit")],
            224,
            vec![sym("$x6"), vec![sym("+"), sym("tc"), 69632], 0],
            232,
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 432]], 0],
            240,
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69648]], 0],
            248,
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69696]], 0],
            2304,
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69704]], 0],
            2312,
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69712]], 0],
            2320,
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]], 0],
            2328,
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69752]], 0],
            2336,
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69760]], 0],
            2344,
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69768]], 0],
            2352,
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69776]], 0],
            2360,
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69784]], 0],
            2368,
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69792]], 0],
            2376,
            sym("is_nest"),
            2384,
            vec![sym("tc-load"), sym("arena-epoch")],
            2904,
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73768]], 0]
        ],
        vec![
            sym("progn"),
            vec![
                sym("$x3"),
                sym("sb"),
                2936,
                vec![sym("tc-load"), sym("gc-bytes-live")],
                2944,
                vec![sym("$x6"), vec![sym("+"), sym("tc"), 69992], 0]
            ]
        ],
        vec![
            sym("impl"),
            vec![
                sym("apple"),
                vec![
                    sym("$x3"),
                    sym("sb"),
                    2912,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73776]], 0],
                    2920,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73784]], 0],
                    2928,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73792]], 0]
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![vec![sym("ad"), sym("i64"), vec![sym("tc-load"), sym("arena-depth")]]],
            vec![
                sym("if"),
                vec![sym(">"), sym("ad"), 0],
                vec![
                    sym("$x9"),
                    vec![sym("cad"), vec![sym("if"), vec![sym(">"), sym("ad"), 64], 64, sym("ad")]],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("save_buf"), 256]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 63424]],
                        vec![sym("shl"), sym("cad"), 5]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("cad"), 1],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("save_buf"), 2392]],
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 72192]],
                            vec![sym("shl"), sym("cad"), 3]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![vec![sym("scp"), sym("ptr"), vec![sym("i64->ptr"), sym("sc")]]],
            vec![sym("hp-set"), vec![sym("load"), sym("i64"), sym("scp"), 0]],
            vec![sym("hl-set"), vec![sym("load"), sym("i64"), sym("scp"), 8]],
            vec![sym("tc-store"), sym("nursery-start"), vec![sym("load"), sym("i64"), sym("scp"), 0]],
            vec![sym("tc-store"), sym("nursery-end"), vec![sym("load"), sym("i64"), sym("scp"), 8]],
            vec![sym("tc-store"), sym("nursery-size"), vec![sym("load"), sym("i64"), sym("scp"), 16]],
            vec![sym("tc-store"), sym("old-start"), vec![sym("load"), sym("i64"), sym("scp"), 24]],
            vec![sym("tc-store"), sym("old-end"), vec![sym("load"), sym("i64"), sym("scp"), 32]],
            vec![sym("tc-store"), sym("old-bump"), vec![sym("load"), sym("i64"), sym("scp"), 40]],
            vec![sym("tc-store"), sym("old-alt-start"), 0],
            vec![sym("tc-store"), sym("old-alt-end"), 0],
            vec![sym("tc-store"), sym("remset-buf"), vec![sym("load"), sym("i64"), sym("scp"), 48]],
            vec![sym("tc-store"), sym("remset-count"), 0],
            vec![sym("tc-store"), sym("remset-cap"), vec![sym("load"), sym("i64"), sym("scp"), 56]],
            vec![sym("tc-store"), sym("semi-size"), vec![sym("load"), sym("i64"), sym("scp"), 64]],
            vec![sym("tc-store"), sym("arena-base"), 0],
            vec![sym("tc-store"), sym("arena-depth"), 0],
            vec![sym("tc-store"), sym("arena-epoch"), 0],
            vec![sym("tc-store"), sym("non-main"), 2],
            vec![sym("tc-store"), sym("sandbox"), 0],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69632]],
                0,
                sym("save_buf")
            ],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 432]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69648]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69696]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69704]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69712]], 0, 0],
            vec![
                sym("progn"),
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69992]], 0, 0],
                vec![sym("tc-store"), sym("gc-bytes-live"), 0]
            ],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69752]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69760]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69768]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69776]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69784]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69792]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73768]], 0, 0],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73776]], 0, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73784]], 0, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73792]], 0, 0]
                ]
            ],
            vec![sym("tc-store"), sym("catch-top"), 0],
            vec![sym("tc-store"), sym("mv-count"), 0],
            vec![sym("tc-store"), sym("mv-marker"), 0],
            vec![sym("tc-store"), sym("mv-roots"), 0, vec![None]],
            vec![sym("tc-store"), sym("mv-roots"), 1, vec![None]],
            vec![sym("tc-store"), sym("mv-roots"), 2, vec![None]],
            vec![sym("tc-store"), sym("mv-roots"), 3, vec![None]],
            vec![sym("tc-store"), sym("root-stash"), vec![None]]
        ]
    ]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 7).
// local
fn xa_air_rt_w2p_pool_g_7() -> Val {
    vec![
        append(
            vec![
                sym("routine"),
                "rt_w2p_pool_enter_steal",
                vec![vec![sym("$x7"), sym("save_buf"), sym("is_nest")]],
                sym("->"),
                None
            ],
            vec![
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("$x9"),
                    vec![sym("sc"), 0, sym("tc"), vec![sym("tc-load"), sym("base")]],
                    vec![
                        sym("$x13"),
                        sym("is_nest"),
                        vec![
                            sym("$x9"),
                            vec![
                                sym("sc0"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]],
                                    0
                                ]
                            ],
                            vec![sym("set!"), sym("sc"), sym("sc0")],
                            vec![
                                sym("$x11"),
                                vec![sym("=="), sym("sc"), 0],
                                vec![sym("set!"), sym("sc"), vec![sym("call"), "rt_w2p_pool_alloc_scratch"]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sc"), 0],
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_clone_err"]]
                                ],
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_scratch"]],
                                    0,
                                    sym("sc")
                                ]
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("set!"),
                                sym("sc"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69640]], 0]
                            ],
                            vec![
                                sym("$x11"),
                                vec![sym("=="), sym("sc"), 0],
                                vec![sym("set!"), sym("sc"), vec![sym("call"), "rt_w2p_pool_alloc_scratch"]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sc"), 0],
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_clone_err"]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69640]],
                                    0,
                                    sym("sc")
                                ]
                            ]
                        ]
                    ],
                    xa_air_rt_w2p_pool_g_7_s1()
                ]
            ]
        )
    ]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 8).
// local
fn xa_air_rt_w2p_pool_g_8() -> Val {
    vec![vec![sym("routine"), "rt_w2p_pool_exit_steal", vec![vec![sym("save_buf"), sym("i64")]], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![
        sym("let*"),
        vec![
            vec![sym("sb"), sym("ptr"), vec![sym("i64->ptr"), sym("save_buf")]],
            vec![sym("sc"), sym("i64"), vec![sym("load"), sym("i64"), sym("sb"), 200]],
            vec![sym("scp"), sym("ptr"), vec![sym("i64->ptr"), sym("sc")]],
            vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]
        ],
        vec![
            sym("if"),
            vec![
                sym("!="),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69648]], 0],
                0
            ],
            vec![sym("call-void"), "rt_w2p_sbin_release_all", 1],
            vec![
                sym("progn"),
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69704]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69712]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69992]], 0, 0]
            ]
        ],
        vec![
            sym("$x11"),
            vec![
                sym("!="),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]], 0],
                0
            ],
            vec![sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
            vec![sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
            vec![sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")]
        ],
        vec![
            sym("$x3"),
            sym("scp"),
            0,
            vec![sym("tc-load"), sym("nursery-start")],
            8,
            vec![sym("tc-load"), sym("nursery-end")],
            16,
            vec![sym("tc-load"), sym("nursery-size")],
            24,
            vec![sym("tc-load"), sym("old-start")],
            32,
            vec![sym("tc-load"), sym("old-end")],
            40,
            vec![sym("tc-load"), sym("old-start")],
            48,
            vec![sym("tc-load"), sym("remset-buf")],
            56,
            vec![sym("tc-load"), sym("remset-cap")],
            64,
            vec![sym("tc-load"), sym("semi-size")]
        ],
        vec![
            sym("$x9"),
            vec![
                sym("sa"),
                vec![sym("tc-load"), sym("old-alt-start")],
                sym("se"),
                vec![sym("tc-load"), sym("old-alt-end")]
            ],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), sym("sa"), 0],
                    vec![sym("u>"), sym("se"), sym("sa")],
                    vec![sym("!="), sym("sa"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("!="), sym("sa"), vec![sym("tc-load"), sym("old-start")]]
                ],
                vec![sym("sys-void"), sym("munmap"), sym("sa"), vec![sym("-"), sym("se"), sym("sa")]]
            ]
        ],
        vec![sym("hp-set"), vec![sym("load"), sym("i64"), sym("sb"), 0]],
        vec![sym("hl-set"), vec![sym("load"), sym("i64"), sym("sb"), 8]],
        vec![sym("tc-store"), sym("nursery-start"), vec![sym("load"), sym("i64"), sym("sb"), 16]],
        vec![sym("tc-store"), sym("nursery-end"), vec![sym("load"), sym("i64"), sym("sb"), 24]],
        vec![sym("tc-store"), sym("nursery-size"), vec![sym("load"), sym("i64"), sym("sb"), 32]],
        vec![sym("tc-store"), sym("old-start"), vec![sym("load"), sym("i64"), sym("sb"), 40]],
        vec![sym("tc-store"), sym("old-end"), vec![sym("load"), sym("i64"), sym("sb"), 48]],
        vec![sym("tc-store"), sym("old-bump"), vec![sym("load"), sym("i64"), sym("sb"), 56]],
        vec![sym("tc-store"), sym("old-alt-start"), vec![sym("load"), sym("i64"), sym("sb"), 64]],
        vec![sym("tc-store"), sym("old-alt-end"), vec![sym("load"), sym("i64"), sym("sb"), 72]],
        vec![sym("tc-store"), sym("semi-size"), vec![sym("load"), sym("i64"), sym("sb"), 80]],
        vec![sym("tc-store"), sym("remset-buf"), vec![sym("load"), sym("i64"), sym("sb"), 88]],
        vec![sym("tc-store"), sym("remset-count"), vec![sym("load"), sym("i64"), sym("sb"), 96]],
        vec![sym("tc-store"), sym("remset-cap"), vec![sym("load"), sym("i64"), sym("sb"), 104]],
        vec![sym("tc-store"), sym("arena-base"), vec![sym("load"), sym("i64"), sym("sb"), 112]],
        vec![sym("tc-store"), sym("arena-epoch"), vec![sym("load"), sym("i64"), sym("sb"), 2384]],
        vec![
            sym("$x9"),
            vec![sym("ad"), vec![sym("load"), sym("i64"), sym("sb"), 120]],
            vec![sym("tc-store"), sym("arena-depth"), sym("ad")],
            vec![
                sym("if"),
                vec![sym(">"), sym("ad"), 0],
                vec![
                    sym("$x9"),
                    vec![sym("cad"), vec![sym("if"), vec![sym(">"), sym("ad"), 64], 64, sym("ad")]],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 63424]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("save_buf"), 256]],
                        vec![sym("shl"), sym("cad"), 5]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("cad"), 1],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 72192]],
                            vec![sym("i64->ptr"), vec![sym("+"), sym("save_buf"), 2392]],
                            vec![sym("shl"), sym("cad"), 3]
                        ]
                    ]
                ]
            ]
        ],
        vec![sym("tc-store"), sym("non-main"), vec![sym("load"), sym("i64"), sym("sb"), 128]],
        vec![sym("tc-store"), sym("mv-roots"), 0, vec![sym("load"), sym("val"), sym("sb"), 136]],
        vec![sym("tc-store"), sym("mv-roots"), 1, vec![sym("load"), sym("val"), sym("sb"), 144]],
        vec![sym("tc-store"), sym("mv-roots"), 2, vec![sym("load"), sym("val"), sym("sb"), 152]],
        vec![sym("tc-store"), sym("mv-roots"), 3, vec![sym("load"), sym("val"), sym("sb"), 160]],
        vec![sym("tc-store"), sym("root-stash"), vec![sym("load"), sym("val"), sym("sb"), 168]],
        vec![sym("tc-store"), sym("catch-top"), vec![sym("load"), sym("i64"), sym("sb"), 176]],
        vec![sym("tc-store"), sym("mv-count"), vec![sym("load"), sym("i64"), sym("sb"), 184]],
        vec![sym("tc-store"), sym("mv-marker"), vec![sym("load"), sym("i64"), sym("sb"), 192]],
        vec![sym("tc-store"), sym("sandbox"), vec![sym("load"), sym("i64"), sym("sb"), 208]],
        vec![sym("tc-store"), sym("sb-stack-limit"), vec![sym("load"), sym("i64"), sym("sb"), 216]],
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69632]],
            0,
            vec![sym("load"), sym("i64"), sym("sb"), 224]
        ],
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 432]],
            0,
            vec![sym("load"), sym("i64"), sym("sb"), 232]
        ],
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69648]],
            0,
            vec![sym("load"), sym("i64"), sym("sb"), 240]
        ],
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69696]],
            0,
            vec![sym("load"), sym("i64"), sym("sb"), 248]
        ],
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69704]],
            0,
            vec![sym("load"), sym("i64"), sym("sb"), 2304]
        ],
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69712]],
            0,
            vec![sym("load"), sym("i64"), sym("sb"), 2312]
        ],
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69720]],
            0,
            vec![sym("load"), sym("i64"), sym("sb"), 2320]
        ],
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69752]],
            0,
            vec![sym("load"), sym("i64"), sym("sb"), 2328]
        ],
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69760]],
            0,
            vec![sym("load"), sym("i64"), sym("sb"), 2336]
        ],
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69768]],
            0,
            vec![sym("load"), sym("i64"), sym("sb"), 2344]
        ],
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69776]],
            0,
            vec![sym("load"), sym("i64"), sym("sb"), 2352]
        ],
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69784]],
            0,
            vec![sym("load"), sym("i64"), sym("sb"), 2360]
        ],
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69792]],
            0,
            vec![sym("load"), sym("i64"), sym("sb"), 2368]
        ],
        vec![
            sym("store"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73768]],
            0,
            vec![sym("load"), sym("i64"), sym("sb"), 2904]
        ],
        vec![
            sym("progn"),
            vec![sym("tc-store"), sym("gc-bytes-live"), vec![sym("load"), sym("i64"), sym("sb"), 2936]],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69992]],
                0,
                vec![sym("load"), sym("i64"), sym("sb"), 2944]
            ]
        ],
        vec![
            sym("impl"),
            vec![
                sym("apple"),
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73776]],
                    0,
                    vec![sym("load"), sym("i64"), sym("sb"), 2912]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73784]],
                    0,
                    vec![sym("load"), sym("i64"), sym("sb"), 2920]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73792]],
                    0,
                    vec![sym("load"), sym("i64"), sym("sb"), 2928]
                ]
            ]
        ]
    ]], vec![
        sym("routine"),
        "rt_w2p_pool_enc_out",
        vec![vec![sym("v"), sym("val")]],
        sym("->"),
        vec![sym("i64")],
        vec![
            sym("let"),
            vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), vec![sym("and"), sym("w"), 7], 0], vec![sym("=="), sym("w"), 7]],
                vec![sym("ret"), sym("w")]
            ],
            vec![
                sym("let-mv"),
                vec![vec![sym("m"), sym("i64")], vec![sym("st"), sym("i64")]],
                vec![sym("call"), "rt_w2p_xfer_pack", sym("v")],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("m"), 0],
                    vec![sym("call-void"), "rt_w2p_xfer_raise", sym("st")]
                ],
                vec![sym("ret"), vec![sym("or"), sym("m"), 1]]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w2p_pool_dec_out",
        vec![vec![sym("$x7"), sym("enc"), sym("keep")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("$x14"),
            vec![sym("or"), vec![sym("=="), vec![sym("and"), sym("enc"), 7], 0], vec![sym("=="), sym("enc"), 7]],
            vec![sym("i64->val"), sym("enc")]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("msg"), sym("i64"), vec![sym("and"), sym("enc"), -8]],
                vec![sym("v"), sym("val"), vec![sym("call"), "rt_w2p_xfer_unpack", sym("msg")]]
            ],
            vec![sym("$x13"), sym("keep"), vec![sym("call-void"), "rt_w2p_msg_free", sym("msg")]],
            vec![sym("ret"), sym("v")]
        ]
    ]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 9).
// local
fn xa_air_rt_w2p_pool_g_9() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_pool_check_traps",
            vec![vec![sym("$x7"), sym("out_arr"), sym("n"), sym("free_job"), sym("job"), sym("lock_addr")]],
            sym("->"),
            None,
            vec![
                sym("$x9"),
                vec![sym("i"), 0, sym("found"), -1],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("e"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("out_arr"), vec![sym("shl"), sym("i"), 3]]],
                                0
                            ]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("=="), vec![sym("and"), sym("e"), 7], 3],
                            vec![sym("set!"), sym("found"), sym("i")],
                            vec![sym("break")]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("if"), vec![sym("<"), sym("found"), 0], vec![sym("ret")]],
                vec![
                    sym("$x9"),
                    vec![
                        sym("err_enc"),
                        vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("out_arr")], sym("found"), 8, 0],
                        sym("j"),
                        0
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("j"), sym("n")],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("j"), sym("found")],
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("e"),
                                    vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("out_arr")], sym("j"), 8, 0]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("=="), vec![sym("and"), sym("e"), 7], 1],
                                        vec![sym("=="), vec![sym("and"), sym("e"), 7], 3]
                                    ],
                                    vec![sym("call-void"), "rt_w2p_msg_free", vec![sym("and"), sym("e"), -8]]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                    ],
                    vec![
                        sym("$x12"),
                        sym("free_job"),
                        vec![
                            sym("sys-void"),
                            sym("munmap"),
                            sym("job"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48]
                        ]
                    ],
                    vec![
                        sym("$x12"),
                        sym("lock_addr"),
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_w2p_tc_lock_clr", 12],
                            vec![sym("call-void"), "rt_spin_unlock", sym("lock_addr")]
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("one"),
                            vec![sym("ptr->i64"), vec![sym("alloca"), 8]],
                            sym("tcr"),
                            vec![sym("tc-load"), sym("base")]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("one")], 0, sym("err_enc")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69656]], 0, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69664]], 0, 0],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69672]],
                            0,
                            sym("one")
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69680]], 0, 1],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69688]], 0, 0]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("err_msg"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", sym("err_enc"), 0]],
                            vec![sym("_clr"), sym("i64"), vec![sym("call"), "rt_w2p_pool_rec_clear"]],
                            vec![
                                sym("emsg"),
                                sym("val"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("err_msg")], 7], 2],
                                    sym("err_msg"),
                                    vec![sym("call"), "rt_b_format_sexp", sym("err_msg")]
                                ]
                            ],
                            vec![sym("av"), sym("ptr"), vec![sym("alloca"), 8]]
                        ],
                        vec![sym("store"), sym("val"), sym("av"), 0, sym("emsg")],
                        vec![sym("call-void"), "rt_b_error", 1, sym("av")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pfold_take_err",
            vec![vec![sym("$x7"), sym("res_arr"), sym("errj"), sym("nchunks"), sym("mbytes"), sym("job")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("$x9"),
                vec![
                    sym("err_enc"),
                    vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("res_arr")], sym("errj"), 8, 0],
                    sym("j"),
                    vec![sym("+"), sym("errj"), 1]
                ],
                vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("res_arr")], sym("errj"), 8, 0, 0],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("j"), sym("nchunks")],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("e"),
                            vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("res_arr")], sym("j"), 8, 0]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), vec![sym("and"), sym("e"), 7], 1],
                                vec![sym("=="), vec![sym("and"), sym("e"), 7], 3]
                            ],
                            vec![sym("call-void"), "rt_w2p_msg_free", vec![sym("and"), sym("e"), -8]]
                        ],
                        vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("res_arr")], sym("j"), 8, 0, 0]
                    ],
                    vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                ],
                vec![sym("$x12"), sym("mbytes"), vec![sym("sys-void"), sym("munmap"), sym("job"), sym("mbytes")]],
                vec![
                    sym("$x9"),
                    vec![
                        sym("one"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 8]],
                        sym("tcr"),
                        vec![sym("tc-load"), sym("base")]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("one")], 0, sym("err_enc")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69656]], 0, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69664]], 0, 0],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69672]],
                        0,
                        sym("one")
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69680]], 0, 1],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tcr"), 69688]], 0, 0]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("err_msg"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", sym("err_enc"), 0]],
                        vec![sym("_clr"), sym("i64"), vec![sym("call"), "rt_w2p_pool_rec_clear"]]
                    ],
                    vec![sym("ret"), sym("err_msg")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_rec_clear",
            None,
            sym("i64"),
            vec![
                sym("let"),
                vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69656]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69664]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69672]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69680]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69688]], 0, 0],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_prep_job",
            vec![vec![sym("$x7"), sym("kind"), sym("n"), sym("lock_to_unlk")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("j"), 0, sym("in_a"), 0, sym("out_a"), 0, sym("mbytes"), 0],
                vec![
                    sym("if"),
                    vec![sym("<="), sym("n"), 126],
                    vec![
                        sym("progn"),
                        vec![
                            sym("$x10"),
                            sym("j"),
                            vec![sym("sym-addr"), "rt_pool_l0_inline_job"],
                            sym("in_a"),
                            vec![sym("+"), sym("j"), 64],
                            sym("out_a"),
                            vec![sym("+"), sym("j"), 1088]
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("$x11"),
                            vec![sym("u>"), sym("n"), 1048576],
                            vec![
                                sym("$x12"),
                                sym("lock_to_unlk"),
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                                    vec![sym("call-void"), "rt_spin_unlock", sym("lock_to_unlk")]
                                ]
                            ],
                            vec![sym("call-void"), "rt_prim_oob"],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("$x10"),
                            sym("mbytes"),
                            vec![sym("and"), vec![sym("+"), vec![sym("shl"), sym("n"), 4], 4159], -4096],
                            sym("j"),
                            vec![sym("sys"), sym("mmap"), 0, sym("mbytes"), 3, 34, -1, 0]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("or"), vec![sym("<="), sym("j"), 0], vec![sym("u>"), sym("j"), -4096]],
                            vec![
                                sym("$x12"),
                                sym("lock_to_unlk"),
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                                    vec![sym("call-void"), "rt_spin_unlock", sym("lock_to_unlk")]
                                ]
                            ],
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_clone_err"]],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("$x10"),
                            sym("in_a"),
                            vec![sym("+"), sym("j"), 64],
                            sym("out_a"),
                            vec![sym("+"), sym("in_a"), vec![sym("shl"), sym("n"), 3]]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("jp"), sym("ptr"), vec![sym("i64->ptr"), sym("j")]]],
                    vec![
                        sym("$x3"),
                        sym("jp"),
                        0,
                        sym("kind"),
                        8,
                        sym("n"),
                        16,
                        0,
                        24,
                        0,
                        32,
                        sym("in_a"),
                        40,
                        sym("out_a"),
                        48,
                        sym("mbytes")
                    ],
                    vec![sym("store"), sym("val"), sym("jp"), 56, vec![None]],
                    vec![
                        sym("memset"),
                        vec![sym("i64->ptr"), sym("out_a")],
                        vec![sym("trunc"), sym("i8"), 0],
                        vec![sym("shl"), sym("n"), 3]
                    ],
                    vec![sym("ret"), sym("j")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_enc_entry",
            None,
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("self"), sym("val"), vec![sym("clo-self")]],
                    vec![
                        sym("sp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("self")], 4]]
                    ],
                    vec![sym("payload"), sym("val"), vec![sym("load"), sym("val"), sym("sp"), 40]],
                    vec![
                        sym("is_err"),
                        sym("i64"),
                        vec![sym("sar"), vec![sym("val->i64"), vec![sym("load"), sym("val"), sym("sp"), 48]], 3]
                    ],
                    vec![sym("enc_box"), sym("val"), vec![sym("load"), sym("val"), sym("sp"), 56]],
                    vec![sym("enc"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("is_err"), 0],
                    vec![sym("set!"), sym("enc"), vec![sym("call"), "rt_w2p_pool_enc_out", sym("payload")]],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("e"), sym("i64")], vec![sym("eok"), sym("i64")]],
                        vec![sym("call"), "rt_w2p_pool_try_enc", sym("payload"), 1],
                        vec![sym("set!"), sym("enc"), sym("e")]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("enc_box")], 5]],
                    16,
                    sym("enc")
                ],
                vec![sym("ret"), vec![sym("true")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_is_ok_sym",
            vec![vec![sym("x"), sym("val")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 3], vec![sym("ret"), 0]],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("sn"),
                            sym("val"),
                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 3]], 8]
                        ],
                        vec![sym("sw"), sym("i64"), vec![sym("val->i64"), sym("sn")]]
                    ],
                    vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("sw"), 7], 2], vec![sym("ret"), 0]],
                    vec![
                        sym("let"),
                        vec![vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("sw"), 2]]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("sp"), 8], 2],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("ret"),
                            vec![
                                sym("select"),
                                vec![sym("=="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("sp"), 16]], 27503],
                                1,
                                0
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_try_enc_opt",
            vec![vec![sym("payload"), sym("val")], vec![sym("$x7"), sym("is_err"), sym("allow_small")]],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![
                sym("$x13"),
                sym("is_err"),
                vec![
                    sym("$x9"),
                    vec![sym("pw"), vec![sym("val->i64"), sym("payload")]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), vec![sym("and"), sym("pw"), 7], 0], vec![sym("=="), sym("pw"), 7]],
                        vec![sym("ret"), sym("pw"), 1]
                    ]
                ]
            ],
            vec![
                sym("let-mv"),
                vec![vec![sym("msg"), sym("i64")], vec![sym("st"), sym("i64")]],
                vec![sym("call"), "rt_w2p_xfer_pack_opt", sym("payload"), sym("allow_small")],
                vec![
                    sym("$x12"),
                    sym("msg"),
                    vec![
                        sym("ret"),
                        vec![sym("or"), sym("msg"), vec![sym("if"), vec![sym("=="), sym("is_err"), 0], 1, 3]],
                        1
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("st"), 2], vec![sym("ret"), 3, 0]],
                vec![
                    sym("let"),
                    vec![vec![sym("why"), sym("val"), vec![sym("call"), "rt_w2p_xfer_fail_msg", sym("st")]]],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("fmsg"), sym("i64")], vec![sym("fst"), sym("i64")]],
                        vec![sym("call"), "rt_w2p_xfer_pack_opt", sym("why"), sym("allow_small")],
                        vec![sym("ret"), vec![sym("or"), sym("fmsg"), 3], 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_try_enc",
            vec![vec![sym("payload"), sym("val")], vec![sym("is_err"), sym("i64")]],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("tailcall"), "rt_w2p_pool_try_enc_opt", sym("payload"), sym("is_err"), 0]
        ]
    ]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 10).
// local
fn xa_air_rt_w2p_pool_g_10() -> Val {
    vec![vec![sym("routine"), "rt_pool_exec_task", vec![vec![sym("$x7"), sym("job"), sym("idx")]], sym("->"), None, vec![
        sym("let*"),
        vec![
            vec![sym("jp"), sym("ptr"), vec![sym("i64->ptr"), sym("job")]],
            vec![
                sym("$x2"),
                sym("kind"),
                vec![sym("load"), sym("i64"), sym("jp"), 0],
                sym("in_a"),
                vec![sym("load"), sym("i64"), sym("jp"), 32]
            ],
            vec![sym("wclo"), sym("val"), vec![None]]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("kind"), 5],
            vec![
                sym("$x9"),
                vec![
                    sym("msg"),
                    vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("in_a")], sym("idx"), 8, 0]
                ],
                vec![
                    sym("$x12"),
                    sym("msg"),
                    vec![
                        sym("$x9"),
                        vec![
                            sym("dst"),
                            vec![
                                sym("loadx"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("load"), sym("i64"), sym("jp"), 40]],
                                sym("idx"),
                                8,
                                0
                            ],
                            sym("n"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("msg")], 32]
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), sym("dst")],
                            vec![sym("i64->ptr"), vec![sym("+"), sym("msg"), 48]],
                            sym("n")
                        ],
                        vec![sym("call"), "rt_w2p_xf_reloc_range", sym("dst"), sym("n")]
                    ]
                ],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("$x13"),
            sym("kind"),
            vec![
                sym("let"),
                vec![
                    vec![sym("fn"), sym("val"), vec![sym("load"), sym("val"), sym("jp"), 56]],
                    vec![
                        sym("el"),
                        sym("val"),
                        vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("in_a")], sym("idx"), 8, 0]
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("wclo"),
                    vec![sym("call"), "rt_alloc_clo", vec![sym("sym-addr"), "rt_w2p_apply1_entry"], 0, 2, vec![None]]
                ],
                vec![
                    sym("store"),
                    sym("val"),
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("wclo")], 4]],
                    40,
                    sym("fn")
                ],
                vec![
                    sym("store"),
                    sym("val"),
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("wclo")], 4]],
                    48,
                    sym("el")
                ]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("kind"), 1],
                vec![
                    sym("set!"),
                    sym("wclo"),
                    vec![sym("loadx"), sym("val"), vec![sym("i64->ptr"), sym("in_a")], sym("idx"), 8, 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("kind"), 3],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("$x2"),
                                sym("bounds"),
                                vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("in_a")], sym("idx"), 8, 0],
                                sym("lo"),
                                vec![sym("shr"), sym("bounds"), 32],
                                sym("hi"),
                                vec![sym("and"), sym("bounds"), 4294967295]
                            ],
                            vec![sym("fn"), sym("val"), vec![sym("load"), sym("val"), sym("jp"), 56]],
                            vec![sym("vv"), sym("val"), vec![sym("load"), sym("val"), sym("jp"), 24]]
                        ],
                        vec![
                            sym("set!"),
                            sym("wclo"),
                            vec![
                                sym("call"),
                                "rt_alloc_clo",
                                vec![sym("sym-addr"), "rt_w2p_pmap_chunk_entry"],
                                0,
                                4,
                                vec![None]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("wclo")], 4]],
                            40,
                            sym("fn")
                        ],
                        vec![
                            sym("store"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("wclo")], 4]],
                            48,
                            sym("vv")
                        ],
                        vec![
                            sym("store"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("wclo")], 4]],
                            56,
                            vec![sym("fix-word"), vec![sym("shl"), sym("lo"), 3]]
                        ],
                        vec![
                            sym("store"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("wclo")], 4]],
                            64,
                            vec![sym("fix-word"), vec![sym("shl"), sym("hi"), 3]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("$x2"),
                                sym("bounds"),
                                vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("in_a")], sym("idx"), 8, 0],
                                sym("lo"),
                                vec![sym("shr"), sym("bounds"), 32],
                                sym("hi"),
                                vec![sym("and"), sym("bounds"), 4294967295]
                            ],
                            vec![sym("mfn"), sym("val"), vec![sym("load"), sym("val"), sym("jp"), 56]],
                            vec![sym("ctxp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("load"), sym("i64"), sym("jp"), 24]]],
                            vec![sym("xs"), sym("val"), vec![sym("load"), sym("val"), sym("ctxp"), 0]],
                            vec![sym("comb"), sym("val"), vec![sym("load"), sym("val"), sym("ctxp"), 8]],
                            vec![sym("init_v"), sym("val"), vec![sym("load"), sym("val"), sym("ctxp"), 16]]
                        ],
                        vec![
                            sym("set!"),
                            sym("wclo"),
                            vec![
                                sym("call"),
                                "rt_alloc_clo",
                                vec![sym("sym-addr"), "rt_w2p_pfold_chunk_entry"],
                                0,
                                6,
                                vec![None]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("wclo")], 4]],
                            40,
                            sym("mfn")
                        ],
                        vec![
                            sym("store"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("wclo")], 4]],
                            48,
                            sym("comb")
                        ],
                        vec![
                            sym("store"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("wclo")], 4]],
                            56,
                            sym("init_v")
                        ],
                        vec![
                            sym("store"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("wclo")], 4]],
                            64,
                            sym("xs")
                        ],
                        vec![
                            sym("store"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("wclo")], 4]],
                            72,
                            vec![sym("fix-word"), vec![sym("shl"), sym("lo"), 3]]
                        ],
                        vec![
                            sym("store"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("wclo")], 4]],
                            80,
                            vec![sym("fix-word"), vec![sym("shl"), sym("hi"), 3]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("res"), sym("val"), vec![sym("call-rt"), "rt_b_xa_try", sym("wclo")]],
                vec![
                    sym("rp"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("res")], 5]]
                ],
                vec![sym("tag"), sym("val"), vec![sym("load"), sym("val"), sym("rp"), 16]],
                vec![sym("payload"), sym("val"), vec![sym("load"), sym("val"), sym("rp"), 24]],
                vec![
                    sym("$x2"),
                    sym("is_err"),
                    vec![sym("if"), vec![sym("!="), vec![sym("call"), "rt_w2p_is_ok_sym", sym("tag")], 0], 0, 1],
                    sym("pw"),
                    vec![sym("val->i64"), sym("payload")]
                ]
            ],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("=="), sym("is_err"), 0],
                    vec![sym("or"), vec![sym("=="), vec![sym("and"), sym("pw"), 7], 0], vec![sym("=="), sym("pw"), 7]]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("out_a"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40]],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("out_a"), vec![sym("shl"), sym("idx"), 3]]],
                        0,
                        sym("pw")
                    ],
                    vec![sym("call-void"), "rt_w2p_pool_reset_scratch"]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("enc"), sym("i64")], vec![sym("eok"), sym("i64")]],
                    vec![sym("call"), "rt_w2p_pool_try_enc_opt", sym("payload"), sym("is_err"), 1],
                    vec![
                        sym("$x9"),
                        vec![sym("out_a"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40]],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("out_a"), vec![sym("shl"), sym("idx"), 3]]],
                            0,
                            sym("enc")
                        ]
                    ],
                    vec![sym("call-void"), "rt_w2p_pool_reset_scratch"]
                ]
            ]
        ]
    ]], vec![
        sym("routine"),
        "rt_w2p_fut_release_blk",
        vec![vec![sym("blk"), sym("i64")]],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![sym("if"), vec![sym("<="), sym("blk"), 2], vec![sym("ret")]],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("old"),
                    sym("i64"),
                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("blk"), 56]], 0, -1]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("old"), 1],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("enc"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("blk"), 40]], 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), vec![sym("and"), sym("enc"), 7], 0],
                            vec![sym("!="), sym("enc"), 7]
                        ],
                        vec![sym("call-void"), "rt_w2p_msg_free", vec![sym("and"), sym("enc"), -8]]
                    ],
                    vec![
                        sym("$x3"),
                        vec![sym("i64->ptr"), sym("blk")],
                        8,
                        vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 16384, 4096],
                        16,
                        0
                    ],
                    vec![sym("call-void"), "rt_w2p_msg_free", sym("blk")]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w2p_fut_build_clo",
        vec![vec![sym("$x7"), sym("blk"), sym("clear_env_first")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("let*"),
            vec![
                vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("blk")]],
                vec![
                    sym("env_msg"),
                    sym("i64"),
                    vec![
                        sym("$x12"),
                        sym("clear_env_first"),
                        vec![sym("xchg"), sym("i64"), sym("bp"), 32, 0],
                        vec![sym("load"), sym("i64"), sym("bp"), 32]
                    ]
                ],
                vec![sym("env_lst"), sym("val"), vec![None]]
            ],
            vec![
                sym("$x12"),
                sym("env_msg"),
                vec![
                    sym("let"),
                    vec![vec![sym("ev"), sym("val"), vec![sym("call"), "rt_w2p_xfer_unpack", sym("env_msg")]]],
                    vec![
                        sym("$x13"),
                        sym("clear_env_first"),
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 32, 0]
                    ],
                    vec![sym("call-void"), "rt_w2p_msg_free", sym("env_msg")],
                    vec![sym("set!"), sym("env_lst"), sym("ev")]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("bp2"), sym("ptr"), vec![sym("i64->ptr"), sym("blk")]],
                    vec![
                        sym("$x2"),
                        sym("fn_p"),
                        vec![sym("load"), sym("i64"), sym("bp2"), 8],
                        sym("ar"),
                        vec![sym("load"), sym("i64"), sym("bp2"), 16],
                        sym("nenv"),
                        vec![sym("load"), sym("i64"), sym("bp2"), 24]
                    ],
                    vec![
                        sym("sv"),
                        sym("val"),
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("env_lst")], 7], 1],
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("env_lst")], 1]],
                                8
                            ],
                            vec![None]
                        ]
                    ],
                    vec![
                        sym("clo"),
                        sym("val"),
                        vec![sym("call"), "rt_alloc_clo", sym("fn_p"), sym("ar"), sym("nenv"), sym("sv")]
                    ],
                    vec![
                        sym("cur"),
                        sym("val"),
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("env_lst")], 7], 1],
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("env_lst")], 1]],
                                16
                            ],
                            vec![None]
                        ]
                    ],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("nenv")],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("ev"),
                                    sym("val"),
                                    vec![
                                        sym("load"),
                                        sym("val"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                        8
                                    ]
                                ],
                                vec![
                                    sym("nx"),
                                    sym("val"),
                                    vec![
                                        sym("load"),
                                        sym("val"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                        16
                                    ]
                                ]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_rem_slot",
                                vec![
                                    sym("+"),
                                    vec![sym("-"), vec![sym("val->i64"), sym("clo")], 4],
                                    vec![sym("+"), 40, vec![sym("*"), sym("i"), 8]]
                                ],
                                vec![sym("val->i64"), sym("ev")]
                            ],
                            vec![sym("set!"), sym("cur"), sym("nx")]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), sym("clo")]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w2p_fut_run_entry",
        None,
        sym("->"),
        vec![sym("val")],
        vec![
            sym("let*"),
            vec![
                vec![sym("self"), sym("val"), vec![sym("clo-self")]],
                vec![
                    sym("blk"),
                    sym("i64"),
                    vec![
                        sym("val->i64"),
                        vec![
                            sym("load"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("self")], 4]],
                            40
                        ]
                    ]
                ],
                vec![sym("clo"), sym("val"), vec![sym("call"), "rt_w2p_fut_build_clo", sym("blk"), 0]]
            ],
            vec![sym("ret"), vec![sym("call-rt"), "rt_call_clo", sym("clo"), 0, 0]]
        ]
    ], vec![
        sym("routine"),
        "rt_pool_exec_future",
        vec![vec![sym("blk"), sym("i64")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("wclo"),
                    sym("val"),
                    vec![sym("call"), "rt_alloc_clo", vec![sym("sym-addr"), "rt_w2p_fut_run_entry"], 0, 1, vec![None]]
                ]
            ],
            vec![
                sym("store"),
                sym("val"),
                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("wclo")], 4]],
                40,
                vec![sym("i64->val"), sym("blk")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("res"), sym("val"), vec![sym("call"), "rt_w2p_try_fresh_arena", sym("wclo")]],
                    vec![
                        sym("left"),
                        sym("i64"),
                        vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 32, 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("left"), 0],
                    vec![sym("call-void"), "rt_w2p_msg_free", sym("left")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("rp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("res")], 5]]
                        ],
                        vec![sym("tag"), sym("val"), vec![sym("load"), sym("val"), sym("rp"), 16]],
                        vec![sym("payload"), sym("val"), vec![sym("load"), sym("val"), sym("rp"), 24]],
                        vec![
                            sym("is_err"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("!="), vec![sym("call"), "rt_w2p_is_ok_sym", sym("tag")], 0], 0, 1]
                        ]
                    ],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("enc"), sym("i64")], vec![sym("eok"), sym("i64")]],
                        vec![sym("call"), "rt_w2p_pool_try_enc", sym("payload"), sym("is_err")],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("=="), sym("is_err"), 0], vec![sym("!="), sym("eok"), 0]],
                            vec![
                                sym("progn"),
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 40, sym("enc")],
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 0, 2],
                                vec![sym("sys-void"), sym("futex"), sym("blk"), 129, 2147483647, 0, 0, 0],
                                vec![sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")],
                                vec![sym("ret"), sym("payload")]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 40, sym("enc")],
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 0, 3],
                                vec![sym("sys-void"), sym("futex"), sym("blk"), 129, 2147483647, 0, 0, 0],
                                vec![sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")],
                                vec![sym("ret"), sym("payload")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 11).
// local
fn xa_air_rt_w2p_pool_g_11() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w2p_exec_future_inline_try",
        vec![vec![sym("$x7"), sym("blk"), sym("prev_blk")]],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("let*"),
            vec![
                vec![sym("clo"), sym("val"), vec![sym("call"), "rt_w2p_fut_build_clo", sym("blk"), 0]],
                vec![sym("payload"), sym("val"), vec![sym("call"), "rt_call_clo_task", sym("clo"), 0, 0]]
            ],
            vec![
                sym("let-mv"),
                vec![vec![sym("enc"), sym("i64")], vec![sym("eok"), sym("i64")]],
                vec![sym("call"), "rt_w2p_pool_try_enc", sym("payload"), 0],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69696]],
                    0,
                    sym("prev_blk")
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 72, 0],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("eok"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 40, sym("enc")],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 0, 2],
                        vec![sym("sys-void"), sym("futex"), sym("blk"), 129, 2147483647, 0, 0, 0],
                        vec![sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")],
                        vec![sym("ret"), sym("payload")]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 40, sym("enc")],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 0, 3],
                        vec![sym("sys-void"), sym("futex"), sym("blk"), 129, 2147483647, 0, 0, 0],
                        vec![sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")],
                        vec![sym("ret"), sym("payload")]
                    ]
                ]
            ]
        ]
    ], vec![sym("routine"), "rt_pool_worker_entry", vec![vec![sym("arg"), sym("i64")]], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![sym("$x9"), vec![
        sym("l0_gen_seen"),
        0,
        sym("trim_gen"),
        vec![sym("if"), vec![sym("!="), vec![sym("tc-load"), sym("old-start")], 0], 0, -1]
    ], vec![sym("while"), vec![sym("=="), 1, 1], vec![
        sym("impl"),
        vec![sym("static"), vec![sym("progn")]],
        vec![
            sym("linux"),
            vec![
                sym("$x12"),
                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]], 0],
                vec![sym("break")]
            ]
        ],
        vec![
            sym("android"),
            vec![
                sym("$x12"),
                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]], 0],
                vec![sym("break")]
            ]
        ],
        vec![
            sym("apple"),
            vec![
                sym("$x12"),
                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]], 0],
                vec![sym("break")]
            ]
        ]
    ], vec![
        sym("$x9"),
        vec![
            sym("l0_gen"),
            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_gen"]], 0],
            sym("did_work"),
            0
        ],
        vec![
            sym("if"),
            vec![sym("!="), sym("l0_gen"), sym("l0_gen_seen")],
            vec![
                sym("$x9"),
                vec![
                    sym("j0"),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_job"]], 0]
                ],
                vec![sym("set!"), sym("l0_gen_seen"), sym("l0_gen")],
                vec![
                    sym("$x12"),
                    sym("j0"),
                    vec![
                        sym("$x9"),
                        vec![sym("jn"), vec![sym("$x6"), sym("j0"), 8]],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![
                                sym("$x9"),
                                vec![sym("idx"), vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("j0")], 16, 1]],
                                vec![sym("if"), vec![sym("u>="), sym("idx"), sym("jn")], vec![sym("break")]],
                                vec![sym("call-void"), "rt_pool_exec_task", sym("j0"), sym("idx")],
                                vec![sym("set!"), sym("did_work"), 1]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("done_p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_done"]]],
                                vec![sym("prev"), sym("i64"), vec![sym("xadd"), sym("i64"), sym("done_p"), 0, 1]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("u>="),
                                    vec![sym("+"), sym("prev"), 1],
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                                        0
                                    ]
                                ],
                                vec![
                                    sym("sys-void"),
                                    sym("futex"),
                                    vec![sym("sym-addr"), "rt_pool_l0_done"],
                                    129,
                                    2147483647,
                                    0,
                                    0,
                                    0
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x9"),
            vec![
                sym("j1"),
                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_job"]], 0]
            ],
            vec![
                sym("$x12"),
                sym("j1"),
                vec![
                    sym("progn"),
                    vec![
                        sym("xadd"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_helpers"]],
                        0,
                        1
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("j1b"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_job"]], 0]
                        ],
                        vec![
                            sym("$x12"),
                            sym("j1b"),
                            vec![
                                sym("$x9"),
                                vec![sym("jn1"), vec![sym("$x6"), sym("j1b"), 8]],
                                vec![
                                    sym("while"),
                                    vec![sym("=="), 1, 1],
                                    vec![
                                        sym("$x9"),
                                        vec![sym("idx"), vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("j1b")], 16, 1]],
                                        vec![sym("if"), vec![sym("u>="), sym("idx"), sym("jn1")], vec![sym("break")]],
                                        vec![sym("call-void"), "rt_pool_exec_task", sym("j1b"), sym("idx")],
                                        vec![sym("set!"), sym("did_work"), 1],
                                        vec![
                                            sym("$x9"),
                                            vec![
                                                sym("p1"),
                                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_done"]], 0, 1]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("u>="), vec![sym("+"), sym("p1"), 1], sym("jn1")],
                                                vec![
                                                    sym("sys-void"),
                                                    sym("futex"),
                                                    vec![sym("sym-addr"), "rt_pool_l1_done"],
                                                    129,
                                                    2147483647,
                                                    0,
                                                    0,
                                                    0
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("hp"),
                            vec![
                                sym("xadd"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_helpers"]],
                                0,
                                -1
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("hp"), 1],
                            vec![
                                sym("sys-void"),
                                sym("futex"),
                                vec![sym("sym-addr"), "rt_pool_l1_helpers"],
                                129,
                                2147483647,
                                0,
                                0,
                                0
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x9"),
            vec![
                sym("ring"),
                vec![
                    sym("load-acq"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_fut_ring"]],
                    0
                ]
            ],
            vec![
                sym("$x12"),
                sym("ring"),
                vec![
                    sym("$x9"),
                    vec![
                        sym("hd"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_fut_head"]],
                            0
                        ],
                        sym("tl"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_fut_tail"]],
                            0
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("hd"), sym("tl")],
                        vec![
                            sym("$x9"),
                            vec![sym("flk"), vec![sym("sym-addr"), "rt_pool_fut_lock"], sym("blk"), 0],
                            vec![sym("call-void"), "rt_spin_lock", sym("flk")],
                            vec![sym("call-void"), "rt_w2p_tc_lock_set", 32],
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("hd2"),
                                    vec![sym("$x6"), vec![sym("sym-addr"), "rt_pool_fut_head"], 0],
                                    sym("tl2"),
                                    vec![sym("$x6"), vec![sym("sym-addr"), "rt_pool_fut_tail"], 0]
                                ],
                                vec![
                                    sym("$x11"),
                                    vec![sym("!="), sym("hd2"), sym("tl2")],
                                    vec![
                                        sym("set!"),
                                        sym("blk"),
                                        vec![
                                            sym("loadx"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("ring")],
                                            vec![sym("and"), sym("hd2"), 255],
                                            8,
                                            0
                                        ]
                                    ],
                                    vec![
                                        sym("store-rel"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_fut_head"]],
                                        0,
                                        vec![sym("+"), sym("hd2"), 1]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_w2p_tc_lock_clr", 32],
                            vec![sym("call-void"), "rt_spin_unlock", sym("flk")],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("blk"), 0],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                    vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 0, 0, 1],
                                    vec![
                                        sym("if"),
                                        sym("ok"),
                                        vec![
                                            sym("progn"),
                                            vec![sym("call"), "rt_pool_exec_future", sym("blk")],
                                            vec![sym("call-void"), "rt_w2p_pool_reset_scratch"],
                                            vec![sym("set!"), sym("did_work"), 1]
                                        ],
                                        vec![sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x13"),
            sym("did_work"),
            vec![
                sym("$x9"),
                vec![sym("sp"), 0, sym("got_w"), 0],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("sp"), 256],
                    vec![
                        sym("$x11"),
                        vec![
                            sym("!="),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_gen"]], 0],
                            sym("l0_gen_seen")
                        ],
                        vec![sym("set!"), sym("got_w"), 1],
                        vec![sym("break")]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_job"]], 0],
                        vec![sym("progn"), vec![sym("set!"), sym("got_w"), 1], vec![sym("break")]]
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("r2"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_fut_ring"]],
                                0
                            ]
                        ],
                        vec![
                            sym("$x11"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("r2"), 0],
                                vec![
                                    sym("!="),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_fut_head"]],
                                        0
                                    ],
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_fut_tail"]],
                                        0
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("got_w"), 1],
                            vec![sym("break")]
                        ]
                    ],
                    vec![sym("spin-hint")],
                    vec![sym("set!"), sym("sp"), vec![sym("+"), sym("sp"), 1]]
                ],
                vec![
                    sym("$x13"),
                    sym("got_w"),
                    vec![
                        sym("$x9"),
                        vec![
                            sym("ws2"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_wake_seq"]],
                                0
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![
                                    sym("=="),
                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_gen"]], 0],
                                    sym("l0_gen_seen")
                                ],
                                vec![
                                    sym("=="),
                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_job"]], 0],
                                    0
                                ]
                            ],
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("r3"),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_fut_ring"]],
                                        0
                                    ]
                                ],
                                vec![
                                    sym("$x15"),
                                    vec![
                                        sym("or"),
                                        vec![sym("=="), sym("r3"), 0],
                                        vec![
                                            sym("=="),
                                            vec![
                                                sym("load-acq"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_fut_head"]],
                                                0
                                            ],
                                            vec![
                                                sym("load-acq"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_fut_tail"]],
                                                0
                                            ]
                                        ]
                                    ],
                                    sym("trim_gen"),
                                    vec![sym("call"), "rt_w2p_pool_park", sym("ws2"), sym("trim_gen"), sym("l0_gen_seen")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]], vec![sym("call-void"), "rt_w2p_poa_drop", vec![sym("+"), vec![sym("tc-load"), sym("base")], 69952]]]]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 12).
// local
fn xa_air_rt_w2p_pool_g_12() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_pool_park",
            vec![vec![sym("$x7"), sym("ws2"), sym("trim_gen"), sym("gen")]],
            sym("i64"),
            vec![
                sym("$x11"),
                vec![sym("and"), vec![sym(">="), sym("trim_gen"), 0], vec![sym("!="), sym("trim_gen"), sym("gen")]],
                vec![
                    sym("$x12"),
                    vec![sym("call"), "rt_w2p_pool_park_grace", sym("ws2")],
                    vec![sym("ret"), vec![sym("call"), "rt_w2p_pool_park_trim", sym("trim_gen"), sym("gen")]]
                ],
                vec![sym("ret"), sym("trim_gen")]
            ],
            vec![
                sym("impl"),
                vec![
                    sym("static"),
                    vec![
                        sym("sys-void"),
                        sym("futex"),
                        vec![sym("sym-addr"), "rt_pool_wake_seq"],
                        128,
                        sym("ws2"),
                        0,
                        0,
                        0
                    ]
                ],
                vec![
                    sym("linux"),
                    vec![
                        sym("$x13"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]], 0],
                        vec![
                            sym("sys-void"),
                            sym("futex"),
                            vec![sym("sym-addr"), "rt_pool_wake_seq"],
                            128,
                            sym("ws2"),
                            0,
                            0,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("$x13"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]], 0],
                        vec![
                            sym("sys-void"),
                            sym("futex"),
                            vec![sym("sym-addr"), "rt_pool_wake_seq"],
                            128,
                            sym("ws2"),
                            0,
                            0,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("$x13"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_stop"]], 0],
                        vec![
                            sym("sys-void"),
                            sym("futex"),
                            vec![sym("sym-addr"), "rt_pool_wake_seq"],
                            128,
                            sym("ws2"),
                            0,
                            0,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("sys-void"),
                        sym("futex"),
                        vec![sym("sym-addr"), "rt_pool_wake_seq"],
                        128,
                        sym("ws2"),
                        0,
                        0,
                        0
                    ]
                ]
            ],
            vec![sym("ret"), sym("trim_gen")]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_park_grace",
            vec![vec![sym("ws"), sym("i64")]],
            sym("i64"),
            vec![
                sym("impl"),
                vec![
                    sym("static"),
                    vec![
                        sym("let"),
                        vec![vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]]],
                        vec![sym("$x3"), sym("ts"), 0, 0, 8, 50000000],
                        vec![
                            sym("ret"),
                            vec![
                                sym("select"),
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("sys"),
                                        sym("futex"),
                                        vec![sym("sym-addr"), "rt_pool_wake_seq"],
                                        128,
                                        sym("ws"),
                                        vec![sym("ptr->i64"), sym("ts")],
                                        0,
                                        0
                                    ],
                                    -110
                                ],
                                1,
                                0
                            ]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), 1]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_init_abort",
            vec![vec![sym("$x7"), sym("spawned"), sym("plk")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("noreturn")],
            vec![
                sym("store-rel"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                0,
                sym("spawned")
            ],
            vec![
                sym("if"),
                vec![sym(">"), sym("spawned"), 0],
                vec![
                    sym("store-rel"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]],
                    0,
                    vec![sym("$x20"), 1, sym("spawned"), 8]
                ]
            ],
            vec![sym("call-void"), "rt_spin_unlock", sym("plk")],
            vec![sym("tailcall"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_clone_err"]]
        ]
    ]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 13).
// local
fn xa_air_rt_w2p_pool_g_13() -> Val {
    vec![vec![sym("routine"), "rt_pool_ensure_init", None, sym("->"), None, vec![
        sym("if"),
        vec![
            sym("!="),
            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]], 0],
            0
        ],
        vec![sym("ret")]
    ], vec![sym("$x9"), vec![sym("plk"), vec![sym("sym-addr"), "rt_pool_lock"]], vec![sym("call-void"), "rt_spin_lock", sym("plk")], vec![
        sym("$x11"),
        vec![
            sym("!="),
            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]], 0],
            0
        ],
        vec![sym("call-void"), "rt_spin_unlock", sym("plk")],
        vec![sym("ret")]
    ], vec![sym("let-mv"), vec![vec![sym("wsz0"), sym("i64")], vec![sym("mfl0"), sym("i64")]], vec![sym("call"), "rt_w2p_pool_nursery_sz"], vec![sym("$x8"), vec![
        sym("cap"),
        vec![sym("call"), "rt_w2p_pool_worker_count"],
        sym("nw"),
        vec![sym("if"), vec![sym(">"), sym("cap"), 7], 7, sym("cap")],
        sym("nid"),
        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0],
        sym("descs"),
        vec![sym("ptr->i64"), vec![sym("alloca"), 280]],
        sym("i"),
        0
    ], vec![
        sym("$x11"),
        vec![sym("<="), sym("cap"), 0],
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
            1
        ],
        vec![sym("call-void"), "rt_spin_unlock", sym("plk")],
        vec![sym("ret")]
    ], vec![
        sym("store-rel"),
        sym("i64"),
        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
        0,
        sym("nw")
    ], vec![sym("while"), vec![sym("<"), sym("i"), sym("nw")], vec![
        sym("$x9"),
        vec![sym("blk"), vec![sym("sys"), sym("mmap"), 0, 2228224, 3, 34, -1, 0]],
        vec![
            sym("if"),
            vec![sym("or"), vec![sym("<="), sym("blk"), 0], vec![sym("u>"), sym("blk"), -4096]],
            vec![
                sym("let"),
                vec![vec![sym("k"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("i")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("dp"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("k"), 40]]]
                            ],
                            vec![
                                sym("$x2"),
                                sym("kb"),
                                vec![sym("load"), sym("i64"), sym("dp"), 0],
                                sym("kn"),
                                vec![sym("load"), sym("i64"), sym("dp"), 8],
                                sym("kw"),
                                vec![sym("load"), sym("i64"), sym("dp"), 16],
                                sym("ko"),
                                vec![sym("load"), sym("i64"), sym("dp"), 24],
                                sym("ke"),
                                vec![sym("load"), sym("i64"), sym("dp"), 32]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("ko"), 0], vec![sym("u>"), sym("ke"), sym("ko")]],
                            vec![sym("sys-void"), sym("munmap"), sym("ko"), vec![sym("-"), sym("ke"), sym("ko")]]
                        ],
                        vec![sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                        vec![sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ],
                vec![sym("call-void"), "rt_w2p_pool_init_abort", 0, sym("plk")]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("<"), vec![sym("sys"), sym("mprotect"), sym("blk"), 4096, 0], 0],
            vec![
                sym("let"),
                vec![vec![sym("k"), sym("i64"), 0]],
                vec![sym("sys-void"), sym("munmap"), sym("blk"), 2228224],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("i")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("dp"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("k"), 40]]]
                            ],
                            vec![
                                sym("$x2"),
                                sym("kb"),
                                vec![sym("load"), sym("i64"), sym("dp"), 0],
                                sym("kn"),
                                vec![sym("load"), sym("i64"), sym("dp"), 8],
                                sym("kw"),
                                vec![sym("load"), sym("i64"), sym("dp"), 16],
                                sym("ko"),
                                vec![sym("load"), sym("i64"), sym("dp"), 24],
                                sym("ke"),
                                vec![sym("load"), sym("i64"), sym("dp"), 32]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("ko"), 0], vec![sym("u>"), sym("ke"), sym("ko")]],
                            vec![sym("sys-void"), sym("munmap"), sym("ko"), vec![sym("-"), sym("ke"), sym("ko")]]
                        ],
                        vec![sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                        vec![sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ],
                vec![sym("call-void"), "rt_w2p_pool_init_abort", 0, sym("plk")]
            ]
        ],
        vec![
            sym("$x8"),
            vec![
                sym("wsz"),
                sym("wsz0"),
                sym("mfl"),
                sym("mfl0"),
                sym("ns"),
                vec![sym("sys"), sym("mmap"), 0, sym("wsz"), 3, sym("mfl"), -1, 0]
            ],
            vec![
                sym("$x11"),
                vec![
                    sym("and"),
                    vec![sym("or"), vec![sym("<="), sym("ns"), 0], vec![sym("u>"), sym("ns"), -4096]],
                    vec![sym("!="), sym("mfl"), 34]
                ],
                vec![
                    sym("$x10"),
                    sym("wsz"),
                    16777216,
                    sym("mfl"),
                    34,
                    sym("ns"),
                    vec![sym("sys"), sym("mmap"), 0, sym("wsz"), 3, 34, -1, 0]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<="), sym("ns"), 0], vec![sym("u>"), sym("ns"), -4096]],
                vec![
                    sym("let"),
                    vec![vec![sym("k"), sym("i64"), 0]],
                    vec![sym("sys-void"), sym("munmap"), sym("blk"), 2228224],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("i")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("dp"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("k"), 40]]]
                                ],
                                vec![
                                    sym("$x2"),
                                    sym("kb"),
                                    vec![sym("load"), sym("i64"), sym("dp"), 0],
                                    sym("kn"),
                                    vec![sym("load"), sym("i64"), sym("dp"), 8],
                                    sym("kw"),
                                    vec![sym("load"), sym("i64"), sym("dp"), 16],
                                    sym("ko"),
                                    vec![sym("load"), sym("i64"), sym("dp"), 24],
                                    sym("ke"),
                                    vec![sym("load"), sym("i64"), sym("dp"), 32]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("ko"), 0], vec![sym("u>"), sym("ke"), sym("ko")]],
                                vec![sym("sys-void"), sym("munmap"), sym("ko"), vec![sym("-"), sym("ke"), sym("ko")]]
                            ],
                            vec![sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                            vec![sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ],
                    vec![sym("call-void"), "rt_w2p_pool_init_abort", 0, sym("plk")]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("mfl"), 16418],
                vec![sym("call-void"), "rt_w1s_thp_hint", sym("ns"), sym("wsz"), 0]
            ],
            vec![
                sym("$x9"),
                vec![sym("os"), 0, sym("oe"), 0],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("mfl"), 16418],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("osz"),
                            vec![sym("shl"), sym("wsz"), 1],
                            sym("om"),
                            vec![sym("sys"), sym("mmap"), 0, sym("osz"), 3, 16418, -1, 0]
                        ],
                        vec![
                            sym("$x11"),
                            vec![sym("and"), vec![sym(">"), sym("om"), 0], vec![sym("u<="), sym("om"), -4096]],
                            vec![sym("$x10"), sym("os"), sym("om"), sym("oe"), vec![sym("+"), sym("om"), sym("osz")]]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("$x2"),
                            sym("lid"),
                            vec![sym("call"), "rt_w2p_alloc_local_id"],
                            sym("tc"),
                            vec![sym("+"), sym("blk"), 2097152]
                        ],
                        vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("tc")]],
                        vec![
                            sym("dp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("i"), 40]]]
                        ]
                    ],
                    vec![
                        sym("$x3"),
                        sym("tp"),
                        0,
                        sym("tc"),
                        8,
                        vec![sym("or"), vec![sym("shl"), sym("nid"), 32], vec![sym("and"), sym("lid"), 4294967295]],
                        16,
                        sym("ns"),
                        24,
                        vec![sym("+"), sym("ns"), sym("wsz")],
                        32,
                        sym("wsz"),
                        40,
                        sym("os"),
                        48,
                        sym("oe"),
                        56,
                        sym("os"),
                        64,
                        0,
                        72,
                        0,
                        80,
                        sym("wsz"),
                        120,
                        0,
                        136,
                        0
                    ],
                    vec![sym("store"), sym("val"), sym("tp"), 232, vec![None]],
                    vec![sym("store"), sym("val"), sym("tp"), 240, vec![None]],
                    vec![sym("store"), sym("val"), sym("tp"), 248, vec![None]],
                    vec![sym("store"), sym("val"), sym("tp"), 256, vec![None]],
                    vec![sym("$x3"), sym("tp"), 272, 2, 504, vec![sym("+"), sym("blk"), 131072]],
                    vec![sym("store"), sym("val"), sym("tp"), 65480, vec![None]],
                    vec![sym("store"), sym("i64"), sym("tp"), 69648, 0],
                    vec![
                        sym("$x3"),
                        sym("dp"),
                        0,
                        sym("blk"),
                        8,
                        sym("ns"),
                        16,
                        sym("wsz"),
                        24,
                        sym("os"),
                        32,
                        sym("oe")
                    ]
                ]
            ]
        ]
    ], vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]], vec![sym("set!"), sym("i"), 0], vec![sym("while"), vec![sym("<"), sym("i"), sym("nw")], vec![
        sym("impl"),
        vec![
            sym("apple"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("dp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("i"), 40]]]
                    ],
                    vec![
                        sym("$x2"),
                        sym("blk"),
                        vec![sym("load"), sym("i64"), sym("dp"), 0],
                        sym("tc"),
                        vec![sym("+"), sym("blk"), 2097152],
                        sym("hout"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 8]],
                        sym("tid"),
                        vec![
                            sym("call"),
                            "rt_pal_thread_spawn_tc_lib",
                            vec![sym("sym-addr"), "rt_pool_worker_entry"],
                            0,
                            sym("tc"),
                            sym("hout"),
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym(">="), sym("tid"), 0],
                        vec![
                            sym("!="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                0
                            ],
                            0
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("ep"),
                                sym("ptr"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("+"), vec![sym("sym-addr"), "rt_lib_pool_thr"], vec![sym("shl"), sym("i"), 4]]
                                ]
                            ]
                        ],
                        vec![
                            sym("$x3"),
                            sym("ep"),
                            0,
                            vec![sym("$x20"), vec![sym("$x6"), sym("hout"), 0], 1, 63],
                            8,
                            sym("tc")
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("tid"), 0],
                    vec![
                        sym("$x9"),
                        vec![sym("k"), sym("i")],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("nw")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("dp2"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("k"), 40]]]
                                    ],
                                    vec![
                                        sym("$x2"),
                                        sym("kb"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 0],
                                        sym("kn"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 8],
                                        sym("kw"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 16],
                                        sym("ko"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 24],
                                        sym("ke"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 32]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("ko"), 0], vec![sym("u>"), sym("ke"), sym("ko")]],
                                    vec![sym("sys-void"), sym("munmap"), sym("ko"), vec![sym("-"), sym("ke"), sym("ko")]]
                                ],
                                vec![sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                                vec![sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ],
                        vec![sym("call-void"), "rt_w2p_pool_init_abort", sym("i"), sym("plk")]
                    ]
                ]
            ]
        ],
        vec![
            sym("android"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("dp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("i"), 40]]]
                    ],
                    vec![
                        sym("$x2"),
                        sym("blk"),
                        vec![sym("load"), sym("i64"), sym("dp"), 0],
                        sym("tc"),
                        vec![sym("+"), sym("blk"), 2097152],
                        sym("hout"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 8]],
                        sym("tid"),
                        vec![
                            sym("call"),
                            "rt_pal_thread_spawn_tc",
                            vec![sym("sym-addr"), "rt_pool_worker_entry"],
                            0,
                            sym("tc"),
                            sym("hout")
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("tid"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("ep"),
                                sym("ptr"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("+"), vec![sym("sym-addr"), "rt_lib_pool_thr"], vec![sym("shl"), sym("i"), 4]]
                                ]
                            ]
                        ],
                        vec![sym("$x3"), sym("ep"), 0, vec![sym("$x6"), sym("hout"), 0], 8, sym("tc")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("tid"), 0],
                    vec![
                        sym("$x9"),
                        vec![sym("k"), sym("i")],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("nw")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("dp2"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("k"), 40]]]
                                    ],
                                    vec![
                                        sym("$x2"),
                                        sym("kb"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 0],
                                        sym("kn"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 8],
                                        sym("kw"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 16],
                                        sym("ko"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 24],
                                        sym("ke"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 32]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("ko"), 0], vec![sym("u>"), sym("ke"), sym("ko")]],
                                    vec![sym("sys-void"), sym("munmap"), sym("ko"), vec![sym("-"), sym("ke"), sym("ko")]]
                                ],
                                vec![sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                                vec![sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                            0,
                            sym("i")
                        ],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]],
                            0,
                            vec![sym("$x20"), 1, sym("i"), 8]
                        ],
                        vec![sym("call-void"), "rt_spin_unlock", sym("plk")],
                        vec![sym("ret")]
                    ]
                ]
            ]
        ],
        vec![
            sym("portable"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("dp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("i"), 40]]]
                    ],
                    vec![
                        sym("$x2"),
                        sym("blk"),
                        vec![sym("load"), sym("i64"), sym("dp"), 0],
                        sym("tc"),
                        vec![sym("+"), sym("blk"), 2097152],
                        sym("tid"),
                        vec![
                            sym("call"),
                            "rt_pal_spawn_thread",
                            vec![sym("sym-addr"), "rt_pool_worker_entry"],
                            0,
                            sym("blk"),
                            2097152,
                            sym("tc"),
                            0
                        ]
                    ]
                ],
                vec![
                    sym("impl"),
                    vec![sym("static"), vec![sym("progn")]],
                    vec![
                        sym("linux"),
                        vec![
                            sym("if"),
                            vec![sym("u<="), sym("tid"), -4096],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("ep"),
                                        sym("ptr"),
                                        vec![
                                            sym("i64->ptr"),
                                            vec![sym("+"), vec![sym("sym-addr"), "rt_lib_pool_thr"], vec![sym("shl"), sym("i"), 4]]
                                        ]
                                    ]
                                ],
                                vec![sym("$x3"), sym("ep"), 0, sym("tid"), 8, sym("tc")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("tid"), -4096],
                    vec![
                        sym("$x9"),
                        vec![sym("k"), sym("i")],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("nw")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("dp2"),
                                        sym("ptr"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("descs"), vec![sym("*"), sym("k"), 40]]]
                                    ],
                                    vec![
                                        sym("$x2"),
                                        sym("kb"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 0],
                                        sym("kn"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 8],
                                        sym("kw"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 16],
                                        sym("ko"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 24],
                                        sym("ke"),
                                        vec![sym("load"), sym("i64"), sym("dp2"), 32]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("ko"), 0], vec![sym("u>"), sym("ke"), sym("ko")]],
                                    vec![sym("sys-void"), sym("munmap"), sym("ko"), vec![sym("-"), sym("ke"), sym("ko")]]
                                ],
                                vec![sym("sys-void"), sym("munmap"), sym("kn"), sym("kw")],
                                vec![sym("sys-void"), sym("munmap"), sym("kb"), 2228224]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ],
                        vec![sym("call-void"), "rt_w2p_pool_init_abort", sym("i"), sym("plk")]
                    ]
                ]
            ]
        ]
    ], vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]], vec![
        sym("store-rel"),
        sym("i64"),
        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_inited"]],
        0,
        vec![sym("$x20"), 1, vec![sym("if"), vec![sym("=="), sym("mfl0"), 16418], sym("cap"), sym("nw")], 8]
    ], vec![sym("call-void"), "rt_spin_unlock", sym("plk")]]]]]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 14).
// local
fn xa_air_rt_w2p_pool_g_14() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w2p_pool_run_l0",
        vec![vec![sym("job"), sym("i64")]],
        sym("->"),
        None,
        vec![
            sym("$x8"),
            vec![
                sym("save_buf"),
                vec![sym("ptr->i64"), vec![sym("alloca"), 3088]],
                sym("jn"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 8],
                sym("slim"),
                vec![sym("tc-load"), sym("stack-limit")],
                sym("can_steal"),
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("slim"), 0],
                        vec![
                            sym("and"),
                            vec![sym("u<="), sym("slim"), -8193],
                            vec![sym("u>"), vec![sym("fp-get")], vec![sym("+"), sym("slim"), 8192]]
                        ]
                    ],
                    1,
                    0
                ]
            ],
            vec![
                sym("$x12"),
                sym("can_steal"),
                vec![sym("call-void"), "rt_w2p_pool_enter_steal", sym("save_buf"), 0]
            ],
            vec![
                sym("store-rel"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_done"]],
                0,
                0
            ],
            vec![
                sym("store-rel"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_job"]],
                0,
                sym("job")
            ],
            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_gen"]], 0, 1],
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
                vec![
                    sym("load-acq"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                    0
                ],
                0,
                0,
                0
            ],
            vec![
                sym("$x12"),
                sym("can_steal"),
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_w2p_pool_grow", vec![sym("-"), sym("jn"), 1]],
                    vec![
                        sym("while"),
                        vec![sym("=="), 1, 1],
                        vec![
                            sym("$x9"),
                            vec![sym("idx"), vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 1]],
                            vec![sym("if"), vec![sym("u>="), sym("idx"), sym("jn")], vec![sym("break")]],
                            vec![sym("call-void"), "rt_pool_exec_task", sym("job"), sym("idx")]
                        ]
                    ]
                ]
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
                    vec![sym("done_p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_done"]]],
                    vec![sym("sp"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("sp"), 1024],
                    vec![
                        sym("if"),
                        vec![sym("u>="), vec![sym("load-acq"), sym("i64"), sym("done_p"), 0], sym("nw")],
                        vec![sym("break")]
                    ],
                    vec![sym("spin-hint")],
                    vec![sym("set!"), sym("sp"), vec![sym("+"), sym("sp"), 1]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("$x9"),
                        vec![sym("d"), vec![sym("load-acq"), sym("i64"), sym("done_p"), 0]],
                        vec![sym("if"), vec![sym("u>="), sym("d"), sym("nw")], vec![sym("break")]],
                        vec![
                            sym("sys-void"),
                            sym("futex"),
                            vec![sym("sym-addr"), "rt_pool_l0_done"],
                            128,
                            sym("d"),
                            0,
                            0,
                            0
                        ]
                    ]
                ]
            ],
            vec![
                sym("store-rel"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l0_job"]],
                0,
                0
            ],
            vec![
                sym("$x12"),
                sym("can_steal"),
                vec![sym("call-void"), "rt_w2p_pool_exit_steal", sym("save_buf")]
            ]
        ]
    ], vec![sym("routine"), "rt_b_pmap", vec![vec![sym("fn"), sym("val")], vec![sym("xs"), sym("val")]], sym("->"), vec![sym("val")], vec![
        sym("if"),
        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
        vec![sym("progn"), vec![sym("call-void"), "rt_sb_cap_err"], vec![sym("ret"), vec![None]]]
    ], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fn")], 7], 4],
        vec![sym("progn"), vec![sym("call-void"), "rt_err_notfn"], vec![sym("ret"), vec![None]]]
    ], vec![
        sym("impl"),
        vec![sym("wasm32"), vec![sym("progn")]],
        vec![
            sym("portable"),
            vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("fn")]],
            vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("xs")]]
        ]
    ], vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("xs")], 7], vec![sym("ret"), vec![None]]], vec![sym("let"), vec![vec![sym("cur"), sym("val"), sym("xs")], vec![sym("cnt"), sym("i64"), 0]], vec![
        sym("while"),
        vec![sym("!="), vec![sym("val->i64"), sym("cur")], 7],
        vec![
            sym("if"),
            vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
            vec![sym("progn"), vec![sym("call-void"), "rt_err_pair"], vec![sym("ret"), vec![None]]]
        ],
        vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]],
        vec![
            sym("set!"),
            sym("cur"),
            vec![
                sym("load"),
                sym("val"),
                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                16
            ]
        ]
    ], vec![sym("impl"), vec![
        sym("wasm32"),
        vec![
            sym("let"),
            vec![vec![sym("racc"), sym("val"), vec![None]], vec![sym("c3"), sym("val"), sym("xs")]],
            vec![
                sym("while"),
                vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("c3")], 7], 1],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("hd"),
                            sym("val"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c3")], 1]],
                                8
                            ]
                        ],
                        vec![
                            sym("tl"),
                            sym("val"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c3")], 1]],
                                16
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("c3"), sym("tl")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rv"),
                                sym("val"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                    vec![sym("call-clo"), sym("fn"), sym("hd")],
                                    vec![sym("call"), "rt_w2p_wasm_call1", sym("fn"), sym("hd")]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("racc"), vec![sym("call"), "rt_b_cons", sym("rv"), sym("racc")]]
                    ]
                ]
            ],
            vec![sym("ret"), vec![sym("call"), "rt_b_reverse", sym("racc")]]
        ]
    ], vec![sym("portable"), vec![
        sym("if"),
        vec![sym("=="), sym("cnt"), 1],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("el"),
                    sym("val"),
                    vec![
                        sym("load"),
                        sym("val"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("xs")], 1]],
                        8
                    ]
                ],
                vec![sym("av"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", 1]]
            ],
            vec![
                sym("call-void"),
                "rt_rem_slot",
                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("av")], 5], 16],
                vec![sym("val->i64"), sym("el")]
            ],
            vec![
                sym("let"),
                vec![vec![sym("r"), sym("val"), vec![sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                vec![sym("ret"), vec![sym("call"), "rt_b_cons", sym("r"), vec![None]]]
            ]
        ]
    ], vec![
        sym("$x9"),
        vec![sym("use_pool"), 0, sym("l0lk"), vec![sym("sym-addr"), "rt_pool_l0_lock"]],
        vec![
            sym("$x11"),
            vec![
                sym("and"),
                vec![sym("!="), vec![sym("tc-load"), sym("non-main")], 2],
                vec![sym("=="), vec![sym("call"), "rt_w2p_in_jit_call_p"], 0]
            ],
            vec![sym("call-void"), "rt_w2p_enter_multicore"],
            vec![sym("call-void"), "rt_pool_ensure_init"],
            vec![
                sym("if"),
                vec![
                    sym(">"),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                        0
                    ],
                    0
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                    vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                    vec![
                        sym("$x11"),
                        sym("ok"),
                        vec![sym("call-void"), "rt_w2p_tc_lock_set", 4],
                        vec![sym("set!"), sym("use_pool"), 1]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x12"),
            sym("use_pool"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("job"),
                        vec![sym("call"), "rt_w2p_pool_prep_job", 0, sym("cnt"), sym("l0lk")],
                        sym("in_a"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32]
                    ],
                    vec![sym("c2"), sym("val"), sym("xs")],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("job")], 56, sym("fn")],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("cnt")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("hd"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c2")], 1]],
                                    8
                                ]
                            ],
                            vec![
                                sym("tl"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c2")], 1]],
                                    16
                                ]
                            ]
                        ],
                        vec![sym("storex"), sym("val"), vec![sym("i64->ptr"), sym("in_a")], sym("i"), 8, 0, sym("hd")],
                        vec![sym("set!"), sym("c2"), sym("tl")],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                vec![
                    sym("$x8"),
                    vec![
                        sym("out_a"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40],
                        sym("mbytes"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48],
                        sym("local_out"),
                        vec![sym("ptr->i64"), vec![sym("alloca"), 1008]],
                        sym("res_arr"),
                        sym("out_a")
                    ],
                    vec![
                        sym("$x13"),
                        sym("mbytes"),
                        vec![
                            sym("progn"),
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), sym("local_out")],
                                vec![sym("i64->ptr"), sym("out_a")],
                                vec![sym("shl"), sym("cnt"), 3]
                            ],
                            vec![sym("set!"), sym("res_arr"), sym("local_out")]
                        ]
                    ],
                    vec![sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                    vec![sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                    vec![
                        sym("call-void"),
                        "rt_w2p_pool_check_traps",
                        sym("res_arr"),
                        sym("cnt"),
                        vec![sym("$x12"), sym("mbytes"), 1, 0],
                        sym("job"),
                        0
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("tc0"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69656]],
                            0,
                            vec![sym("$x12"), sym("mbytes"), sym("job"), 0]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69664]],
                            0,
                            sym("mbytes")
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69672]],
                            0,
                            sym("res_arr")
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69680]],
                            0,
                            sym("cnt")
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69688]], 0, 0]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("acc"), sym("val"), vec![None]],
                            vec![sym("k"), sym("i64"), vec![sym("-"), sym("cnt"), 1]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym(">="), sym("k"), 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("enc"),
                                        sym("i64"),
                                        vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("res_arr")], sym("k"), 8, 0]
                                    ],
                                    vec![sym("dv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 0]]
                                ],
                                vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("res_arr")], sym("k"), 8, 0, 0],
                                vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_b_cons", sym("dv"), sym("acc")]]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                        ],
                        vec![sym("$x12"), sym("mbytes"), vec![sym("sys-void"), sym("munmap"), sym("job"), sym("mbytes")]],
                        vec![
                            sym("let"),
                            vec![vec![sym("tc1"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69656]], 0, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69664]], 0, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69672]], 0, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69680]], 0, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69688]], 0, 0]
                        ],
                        vec![sym("ret"), sym("acc")]
                    ]
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("racc"), sym("val"), vec![None]],
                vec![sym("c3"), sym("val"), sym("xs")],
                vec![sym("av"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", 1]]
            ],
            vec![
                sym("while"),
                vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("c3")], 7], 1],
                vec![sym("call-void"), "rt_w1s_sb_tick"],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("hd"),
                            sym("val"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c3")], 1]],
                                8
                            ]
                        ],
                        vec![
                            sym("tl"),
                            sym("val"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c3")], 1]],
                                16
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("c3"), sym("tl")],
                    vec![
                        sym("call-void"),
                        "rt_rem_slot",
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("av")], 5], 16],
                        vec![sym("val->i64"), sym("hd")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("rv"), sym("val"), vec![sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                        vec![sym("set!"), sym("racc"), vec![sym("call"), "rt_b_cons", sym("rv"), sym("racc")]]
                    ]
                ]
            ],
            vec![sym("ret"), vec![sym("call"), "rt_b_reverse", sym("racc")]]
        ]
    ]]]]]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 15).
// local
fn xa_air_rt_w2p_pool_g_15() -> Val {
    vec![vec![sym("routine"), "rt_b_pmap_vec", vec![vec![sym("fn"), sym("val")], vec![sym("v"), sym("val")]], sym("->"), vec![sym("val")], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fn")], 7], 4],
        vec![sym("progn"), vec![sym("call-void"), "rt_err_notfn"], vec![sym("ret"), vec![None]]]
    ], vec![sym("let"), vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("v")]]], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wv"), 7], 5],
            vec![
                sym("!="),
                vec![
                    sym("and"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 0],
                    248
                ],
                104
            ]
        ],
        vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret"), vec![None]]]
    ], vec![
        sym("impl"),
        vec![sym("wasm32"), vec![sym("progn")]],
        vec![
            sym("portable"),
            vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("fn")]],
            vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", sym("wv")]
        ]
    ], vec![sym("let"), vec![
        vec![
            sym("n"),
            sym("i64"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wv"), 5]], 8]
        ]
    ], vec![
        sym("if"),
        vec![sym("=="), sym("n"), 0],
        vec![sym("ret"), vec![sym("call"), "rt_w2p_alloc_vec_nil", 0]]
    ], vec![sym("impl"), vec![
        sym("wasm32"),
        vec![
            sym("let"),
            vec![
                vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                vec![sym("i"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("n")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("el"),
                            sym("val"),
                            vec![
                                sym("loadx"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                                sym("i"),
                                8,
                                16
                            ]
                        ],
                        vec![
                            sym("rv"),
                            sym("val"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("call-clo"), sym("fn"), sym("el")],
                                vec![sym("call"), "rt_w2p_wasm_call1", sym("fn"), sym("el")]
                            ]
                        ]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_rem_slot",
                        vec![
                            sym("+"),
                            vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                            vec![sym("+"), 16, vec![sym("shl"), sym("i"), 3]]
                        ],
                        vec![sym("val->i64"), sym("rv")]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ],
            vec![sym("ret"), sym("out")]
        ]
    ], vec![sym("portable"), vec![
        sym("$x9"),
        vec![sym("use_pool"), 0, sym("l0lk"), vec![sym("sym-addr"), "rt_pool_l0_lock"]],
        vec![
            sym("$x11"),
            vec![
                sym("and"),
                vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
                vec![sym("!="), vec![sym("tc-load"), sym("non-main")], 2],
                vec![sym(">="), sym("n"), 4],
                vec![sym("=="), vec![sym("call"), "rt_w2p_in_jit_call_p"], 0]
            ],
            vec![sym("call-void"), "rt_w2p_enter_multicore"],
            vec![sym("call-void"), "rt_pool_ensure_init"],
            vec![
                sym("if"),
                vec![
                    sym(">"),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                        0
                    ],
                    0
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                    vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                    vec![
                        sym("$x11"),
                        sym("ok"),
                        vec![sym("call-void"), "rt_w2p_tc_lock_set", 4],
                        vec![sym("set!"), sym("use_pool"), 1]
                    ]
                ]
            ]
        ],
        vec![
            sym("$x12"),
            sym("use_pool"),
            vec![
                sym("if"),
                vec![sym("<="), sym("n"), 126],
                vec![
                    sym("$x8"),
                    vec![
                        sym("job"),
                        vec![sym("call"), "rt_w2p_pool_prep_job", 0, sym("n"), sym("l0lk")],
                        sym("in_a"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32],
                        sym("i"),
                        0
                    ],
                    vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("job")], 56, sym("fn")],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("n")],
                        vec![
                            sym("storex"),
                            sym("val"),
                            vec![sym("i64->ptr"), sym("in_a")],
                            sym("i"),
                            8,
                            0,
                            vec![
                                sym("loadx"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                                sym("i"),
                                8,
                                16
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("out_a"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40],
                            sym("local_out"),
                            vec![sym("ptr->i64"), vec![sym("alloca"), 1008]]
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), sym("local_out")],
                            vec![sym("i64->ptr"), sym("out_a")],
                            vec![sym("shl"), sym("n"), 3]
                        ],
                        vec![sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                        vec![sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                        vec![sym("call-void"), "rt_w2p_pool_check_traps", sym("local_out"), sym("n"), 0, 0, 0],
                        vec![sym("ret"), vec![sym("call"), "rt_w2p_pmap_vec_dec_direct", sym("local_out"), sym("n")]]
                    ]
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("nw"),
                        vec![sym("call"), "rt_w2p_pool_chunk_workers"],
                        sym("nchunks"),
                        vec![sym("shl"), vec![sym("+"), sym("nw"), 1], 1],
                        sym("job"),
                        vec![sym("call"), "rt_w2p_pool_prep_job", 3, sym("nchunks"), sym("l0lk")],
                        sym("in_a"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32],
                        sym("c"),
                        0,
                        sym("prev"),
                        0
                    ],
                    vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("job")], 56, sym("fn")],
                    vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("job")], 24, sym("v")],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("c"), sym("nchunks")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("hi"),
                                    sym("i64"),
                                    vec![sym("udiv"), vec![sym("*"), vec![sym("+"), sym("c"), 1], sym("n")], sym("nchunks")]
                                ]
                            ],
                            vec![
                                sym("storex"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("in_a")],
                                sym("c"),
                                8,
                                0,
                                vec![sym("$x28"), sym("prev"), 32, sym("hi")]
                            ],
                            vec![sym("set!"), sym("prev"), sym("hi")]
                        ],
                        vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 1]]
                    ],
                    vec![sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("out_a"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40],
                            sym("local_out"),
                            vec![sym("ptr->i64"), vec![sym("alloca"), 256]]
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), sym("local_out")],
                            vec![sym("i64->ptr"), sym("out_a")],
                            vec![sym("shl"), sym("nchunks"), 3]
                        ],
                        vec![sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                        vec![sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                        vec![sym("call-void"), "rt_w2p_pool_check_traps", sym("local_out"), sym("nchunks"), 0, 0, 0],
                        vec![
                            sym("ret"),
                            vec![sym("call"), "rt_w2p_pmap_vec_dec_chunks", sym("local_out"), sym("nchunks"), sym("n")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                vec![sym("i"), sym("i64"), 0],
                vec![sym("av"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", 1]]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("n")],
                vec![sym("call-void"), "rt_w1s_sb_tick"],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("el"),
                            sym("val"),
                            vec![
                                sym("loadx"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                                sym("i"),
                                8,
                                16
                            ]
                        ]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_rem_slot",
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("av")], 5], 16],
                        vec![sym("val->i64"), sym("el")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("rv"), sym("val"), vec![sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                        vec![
                            sym("call-void"),
                            "rt_rem_slot",
                            vec![
                                sym("+"),
                                vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                                vec![sym("+"), 16, vec![sym("*"), sym("i"), 8]]
                            ],
                            vec![sym("val->i64"), sym("rv")]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ],
            vec![sym("ret"), sym("out")]
        ]
    ]]]]]], vec![
        sym("routine"),
        "rt_w2p_pool_rec_set",
        vec![vec![sym("$x7"), sym("arr"), sym("m")]],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69656]], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69664]], 0, 0],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69672]],
                0,
                sym("arr")
            ],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69680]], 0, sym("m")],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69688]], 0, 0]
        ]
    ], vec![
        sym("routine"),
        "rt_w2p_pool_dec_par_p",
        vec![vec![sym("e"), sym("i64")]],
        sym("i64"),
        vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("e"), 7], 1], vec![sym("ret"), 0]],
        vec![
            sym("$x9"),
            vec![sym("msg"), vec![sym("and"), sym("e"), -8]],
            vec![sym("$x12"), vec![sym("$x6"), sym("msg"), 40], vec![sym("ret"), 0]],
            vec![
                sym("ret"),
                vec![
                    sym("select"),
                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("msg")], 32], 0],
                    1,
                    0
                ]
            ]
        ]
    ]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 16).
// local
fn xa_air_rt_w2p_pool_g_16() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_pool_decode_par",
            vec![vec![sym("$x7"), sym("arr"), sym("m")]],
            sym("->"),
            vec![sym("i64")],
            vec![
                sym("if"),
                vec![
                    sym("<"),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                        0
                    ],
                    2
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("$x9"),
                vec![sym("total"), 0, sym("k"), 0, sym("l0lk"), vec![sym("sym-addr"), "rt_pool_l0_lock"]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("m")],
                    vec![
                        sym("$x9"),
                        vec![sym("e"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("k"), 8, 0]],
                        vec![
                            sym("$x12"),
                            vec![sym("call"), "rt_w2p_pool_dec_par_p", sym("e")],
                            vec![sym("$x23"), sym("total"), vec![sym("$x6"), vec![sym("and"), sym("e"), -8], 32]]
                        ]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("u<"), sym("total"), 65536], vec![sym("u>"), sym("total"), 536870912]],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                    vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                    vec![sym("if"), vec![sym("not"), sym("ok")], vec![sym("ret"), 0]]
                ],
                vec![sym("call-void"), "rt_w2p_tc_lock_set", 4],
                vec![
                    sym("$x8"),
                    vec![
                        sym("base"),
                        vec![sym("call"), "rt_alloc", sym("total")],
                        sym("job"),
                        vec![sym("call"), "rt_w2p_pool_prep_job", 5, sym("m"), sym("l0lk")],
                        sym("in_a"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32],
                        sym("out_a"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40],
                        sym("off"),
                        sym("base")
                    ],
                    vec![sym("set!"), sym("k"), 0],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("m")],
                        vec![
                            sym("$x9"),
                            vec![sym("e"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("k"), 8, 0]],
                            vec![
                                sym("$x12"),
                                vec![sym("call"), "rt_w2p_pool_dec_par_p", sym("e")],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("storex"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("in_a")],
                                        sym("k"),
                                        8,
                                        0,
                                        vec![sym("and"), sym("e"), -8]
                                    ],
                                    vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("out_a")], sym("k"), 8, 0, sym("off")],
                                    vec![sym("$x23"), sym("off"), vec![sym("$x6"), vec![sym("and"), sym("e"), -8], 32]]
                                ],
                                vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("in_a")], sym("k"), 8, 0, 0]
                            ]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ],
                    vec![sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                    vec![sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                    vec![sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                    vec![sym("ret"), sym("base")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pool_dec_at",
            vec![vec![sym("$x7"), sym("e"), sym("dst")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("$x8"),
                vec![sym("msg"), vec![sym("and"), sym("e"), -8], sym("root"), vec![sym("$x6"), sym("msg"), 24]],
                vec![sym("call-void"), "rt_w2p_msg_free", sym("msg")],
                vec![
                    sym("$x14"),
                    vec![
                        sym("and"),
                        vec![sym("<"), sym("root"), 0],
                        vec![sym("!="), vec![sym("and"), sym("root"), 7], 0]
                    ],
                    vec![
                        sym("i64->val"),
                        vec![sym("+"), sym("root"), vec![sym("xor"), sym("dst"), -9223372036854775808]]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), sym("root")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pmap_vec_dec_direct",
            vec![vec![sym("$x7"), sym("arr"), sym("n")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w2p_pool_rec_set", sym("arr"), sym("n")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                    vec![
                        sym("$x2"),
                        sym("off"),
                        vec![sym("call"), "rt_w2p_pool_decode_par", sym("arr"), sym("n")],
                        sym("k"),
                        0
                    ]
                ],
                vec![
                    sym("$x12"),
                    sym("off"),
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("n")],
                        vec![
                            sym("$x9"),
                            vec![sym("e"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("k"), 8, 0]],
                            vec![
                                sym("$x12"),
                                vec![sym("call"), "rt_w2p_pool_dec_par_p", sym("e")],
                                vec![
                                    sym("$x9"),
                                    vec![sym("sz"), vec![sym("$x6"), vec![sym("and"), sym("e"), -8], 32]],
                                    vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("k"), 8, 0, 5],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("dv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_at", sym("e"), sym("off")]]],
                                        vec![
                                            sym("call-void"),
                                            "rt_rem_slot",
                                            vec![
                                                sym("+"),
                                                vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                                                vec![sym("+"), 16, vec![sym("shl"), sym("k"), 3]]
                                            ],
                                            vec![sym("val->i64"), sym("dv")]
                                        ]
                                    ],
                                    vec![sym("$x23"), sym("off"), sym("sz")]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ]
                ],
                vec![sym("set!"), sym("k"), 0],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("n")],
                    vec![
                        sym("$x9"),
                        vec![sym("e"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("k"), 8, 0]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("e"), 5],
                            vec![
                                sym("let"),
                                vec![vec![sym("dv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", sym("e"), 0]]],
                                vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("k"), 8, 0, 5],
                                vec![
                                    sym("call-void"),
                                    "rt_rem_slot",
                                    vec![
                                        sym("+"),
                                        vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                                        vec![sym("+"), 16, vec![sym("shl"), sym("k"), 3]]
                                    ],
                                    vec![sym("val->i64"), sym("dv")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ],
                vec![sym("call"), "rt_w2p_pool_rec_clear"],
                vec![sym("ret"), sym("out")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pmap_vec_put_chunk",
            vec![vec![sym("out"), sym("val")], vec![sym("subv"), sym("val")], vec![sym("lo"), sym("i64")]],
            sym("->"),
            None,
            vec![
                sym("$x9"),
                vec![
                    sym("sn"),
                    vec![
                        sym("load"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("subv")], 5]],
                        8
                    ],
                    sym("si"),
                    0
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("si"), sym("sn")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("el"),
                                sym("val"),
                                vec![
                                    sym("loadx"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("subv")], 5]],
                                    sym("si"),
                                    8,
                                    16
                                ]
                            ]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_rem_slot",
                            vec![
                                sym("+"),
                                vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                                vec![sym("+"), 16, vec![sym("shl"), vec![sym("+"), sym("lo"), sym("si")], 3]]
                            ],
                            vec![sym("val->i64"), sym("el")]
                        ]
                    ],
                    vec![sym("set!"), sym("si"), vec![sym("+"), sym("si"), 1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_pmap_vec_dec_chunks",
            vec![vec![sym("$x7"), sym("arr"), sym("nchunks"), sym("n")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w2p_pool_rec_set", sym("arr"), sym("nchunks")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                    vec![
                        sym("$x2"),
                        sym("off"),
                        vec![sym("call"), "rt_w2p_pool_decode_par", sym("arr"), sym("nchunks")],
                        sym("ci"),
                        0
                    ]
                ],
                vec![
                    sym("$x12"),
                    sym("off"),
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("ci"), sym("nchunks")],
                        vec![
                            sym("$x9"),
                            vec![sym("e"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("ci"), 8, 0]],
                            vec![
                                sym("$x12"),
                                vec![sym("call"), "rt_w2p_pool_dec_par_p", sym("e")],
                                vec![
                                    sym("$x9"),
                                    vec![sym("sz"), vec![sym("$x6"), vec![sym("and"), sym("e"), -8], 32]],
                                    vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("ci"), 8, 0, 5],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("subv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_at", sym("e"), sym("off")]]],
                                        vec![
                                            sym("call-void"),
                                            "rt_w2p_pmap_vec_put_chunk",
                                            sym("out"),
                                            sym("subv"),
                                            vec![sym("udiv"), vec![sym("*"), sym("ci"), sym("n")], sym("nchunks")]
                                        ]
                                    ],
                                    vec![sym("$x23"), sym("off"), sym("sz")]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("ci"), vec![sym("+"), sym("ci"), 1]]
                    ]
                ],
                vec![sym("set!"), sym("ci"), 0],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("ci"), sym("nchunks")],
                    vec![
                        sym("$x9"),
                        vec![sym("e"), vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("ci"), 8, 0]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("e"), 5],
                            vec![
                                sym("let"),
                                vec![vec![sym("subv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", sym("e"), 0]]],
                                vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("arr")], sym("ci"), 8, 0, 5],
                                vec![
                                    sym("call-void"),
                                    "rt_w2p_pmap_vec_put_chunk",
                                    sym("out"),
                                    sym("subv"),
                                    vec![sym("udiv"), vec![sym("*"), sym("ci"), sym("n")], sym("nchunks")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("ci"), vec![sym("+"), sym("ci"), 1]]
                ],
                vec![sym("call"), "rt_w2p_pool_rec_clear"],
                vec![sym("ret"), sym("out")]
            ]
        ]
    ]
}

/// Compact Wave 2 parallel work-stealing pool routines (sub-part 17.1).
// local
fn xa_air_rt_w2p_pool_g_17_s1() -> Val {
    vec![sym("$x9"), vec![sym("is_list"), 0, sym("n"), 0, sym("wx"), vec![sym("val->i64"), sym("xs")]], vec![
        sym("if"),
        vec![sym("=="), vec![sym("and"), sym("wx"), 7], 1],
        vec![
            sym("let"),
            vec![vec![sym("cur"), sym("val"), sym("xs")]],
            vec![sym("set!"), sym("is_list"), 1],
            vec![
                sym("while"),
                vec![sym("!="), vec![sym("val->i64"), sym("cur")], 7],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_pair"], vec![sym("ret"), vec![None]]]
                ],
                vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]],
                vec![
                    sym("set!"),
                    sym("cur"),
                    vec![
                        sym("load"),
                        sym("val"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                        16
                    ]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), vec![sym("and"), sym("wx"), 7], 5],
            vec![
                sym("$x9"),
                vec![
                    sym("sub"),
                    vec![
                        sym("and"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wx"), 5]], 0],
                        248
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("sub"), 104],
                        vec![sym("=="), sym("sub"), 136],
                        vec![sym("=="), sym("sub"), 56],
                        vec![sym("=="), sym("sub"), 88],
                        vec![sym("=="), sym("sub"), 184],
                        vec![sym("=="), sym("sub"), 248]
                    ],
                    vec![
                        sym("set!"),
                        sym("n"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wx"), 5]], 8]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret"), vec![None]]]
                ]
            ],
            vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret"), vec![None]]]
        ]
    ], vec![sym("if"), vec![sym("=="), sym("n"), 0], vec![sym("ret"), sym("init")]], vec![sym("impl"), vec![
        sym("wasm32"),
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("$x2"),
                    sym("k0"),
                    vec![sym("shr"), sym("n"), 5],
                    sym("nchunks"),
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("k0"), 1],
                        1,
                        vec![sym("if"), vec![sym(">"), sym("k0"), 4096], 4096, sym("k0")]
                    ],
                    sym("c"),
                    0,
                    sym("idx"),
                    0
                ],
                vec![sym("cur"), sym("val"), sym("xs")],
                vec![sym("total"), sym("val"), sym("init")]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("c"), sym("nchunks")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("hi"),
                            sym("i64"),
                            vec![sym("udiv"), vec![sym("*"), vec![sym("+"), sym("c"), 1], sym("n")], sym("nchunks")]
                        ],
                        vec![sym("cacc"), sym("val"), sym("init")]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("idx"), sym("hi")],
                        vec![
                            sym("let"),
                            vec![vec![sym("el"), sym("val"), vec![None]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("is_list"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("set!"),
                                        sym("el"),
                                        vec![
                                            sym("load"),
                                            sym("val"),
                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                            8
                                        ]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("cur"),
                                        vec![
                                            sym("load"),
                                            sym("val"),
                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                            16
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("el"), vec![sym("call"), "rt_w2p_coll_elem", sym("xs"), sym("idx")]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("mv"),
                                        sym("val"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                            vec![sym("call-clo"), sym("map_fn"), sym("el")],
                                            vec![sym("call"), "rt_w2p_wasm_call1", sym("map_fn"), sym("el")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("cacc"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                        vec![sym("call-clo"), sym("combine"), sym("cacc"), sym("mv")],
                                        vec![sym("call"), "rt_w2p_wasm_call2", sym("combine"), sym("cacc"), sym("mv")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("idx"), vec![sym("+"), sym("idx"), 1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("c"), 0],
                        vec![
                            sym("$x10"),
                            sym("total"),
                            sym("cacc"),
                            sym("total"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("call-clo"), sym("combine"), sym("total"), sym("cacc")],
                                vec![sym("call"), "rt_w2p_wasm_call2", sym("combine"), sym("total"), sym("cacc")]
                            ]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 1]]
            ],
            vec![sym("ret"), sym("total")]
        ]
    ], vec![sym("portable"), vec![sym("$x8"), vec![
        sym("k0"),
        vec![sym("shr"), sym("n"), 5],
        sym("nchunks"),
        vec![
            sym("if"),
            vec![sym("<"), sym("k0"), 1],
            1,
            vec![sym("if"), vec![sym(">"), sym("k0"), 4096], 4096, sym("k0")]
        ],
        sym("use_pool"),
        0,
        sym("l0lk"),
        vec![sym("sym-addr"), "rt_pool_l0_lock"]
    ], vec![
        sym("$x11"),
        vec![
            sym("and"),
            vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
            vec![sym("!="), vec![sym("tc-load"), sym("non-main")], 2],
            vec![sym(">="), sym("nchunks"), 2],
            vec![sym("=="), vec![sym("call"), "rt_w2p_in_jit_call_p"], 0]
        ],
        vec![sym("call-void"), "rt_w2p_enter_multicore"],
        vec![sym("call-void"), "rt_pool_ensure_init"],
        vec![
            sym("if"),
            vec![
                sym(">"),
                vec![
                    sym("load-acq"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                    0
                ],
                0
            ],
            vec![
                sym("let-mv"),
                vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                vec![
                    sym("$x11"),
                    sym("ok"),
                    vec![sym("call-void"), "rt_w2p_tc_lock_set", 4],
                    vec![sym("set!"), sym("use_pool"), 1]
                ]
            ]
        ]
    ], vec![sym("$x12"), sym("use_pool"), vec![sym("let"), vec![vec![sym("coll"), sym("val"), sym("xs")]], vec![
        sym("if"),
        vec![sym("!="), sym("is_list"), 0],
        vec![
            sym("let"),
            vec![
                vec![sym("v"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                vec![sym("c2"), sym("val"), sym("xs")],
                vec![sym("i"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("n")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("hd"),
                            sym("val"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c2")], 1]],
                                8
                            ]
                        ],
                        vec![
                            sym("tl"),
                            sym("val"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c2")], 1]],
                                16
                            ]
                        ]
                    ],
                    vec![
                        sym("storex"),
                        sym("val"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                        sym("i"),
                        8,
                        16,
                        sym("hd")
                    ],
                    vec![sym("set!"), sym("c2"), sym("tl")]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ],
            vec![sym("set!"), sym("coll"), sym("v")]
        ]
    ], vec![
        sym("$x8"),
        vec![
            sym("ctx"),
            vec![sym("ptr->i64"), vec![sym("alloca"), 24]],
            sym("job"),
            vec![sym("call"), "rt_w2p_pool_prep_job", 4, sym("nchunks"), sym("l0lk")],
            sym("in_a"),
            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32],
            sym("c"),
            0,
            sym("prev"),
            0
        ],
        vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("ctx")], 0, sym("coll")],
        vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("ctx")], 8, sym("combine")],
        vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("ctx")], 16, sym("init")],
        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("ctx")],
        vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("job")], 56, sym("map_fn")],
        vec![
            sym("while"),
            vec![sym("<"), sym("c"), sym("nchunks")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("hi"),
                        sym("i64"),
                        vec![sym("udiv"), vec![sym("*"), vec![sym("+"), sym("c"), 1], sym("n")], sym("nchunks")]
                    ]
                ],
                vec![
                    sym("storex"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("in_a")],
                    sym("c"),
                    8,
                    0,
                    vec![sym("$x28"), sym("prev"), 32, sym("hi")]
                ],
                vec![sym("set!"), sym("prev"), sym("hi")]
            ],
            vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 1]]
        ],
        vec![sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
        vec![
            sym("$x8"),
            vec![
                sym("out_a"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40],
                sym("mbytes"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48],
                sym("local_out"),
                vec![sym("ptr->i64"), vec![sym("alloca"), 1008]],
                sym("res_arr"),
                sym("out_a")
            ],
            vec![
                sym("$x13"),
                sym("mbytes"),
                vec![
                    sym("progn"),
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), sym("local_out")],
                        vec![sym("i64->ptr"), sym("out_a")],
                        vec![sym("shl"), sym("nchunks"), 3]
                    ],
                    vec![sym("set!"), sym("res_arr"), sym("local_out")]
                ]
            ],
            vec![sym("call-void"), "rt_w2p_tc_lock_clr", 4],
            vec![sym("call-void"), "rt_spin_unlock", sym("l0lk")],
            vec![
                sym("let"),
                vec![vec![sym("tc0"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69656]],
                    0,
                    vec![sym("$x12"), sym("mbytes"), sym("job"), 0]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69664]],
                    0,
                    sym("mbytes")
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69672]],
                    0,
                    sym("res_arr")
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69680]],
                    0,
                    sym("nchunks")
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69688]], 0, 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("cvec"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("nchunks")]],
                    vec![sym("$x2"), sym("ci"), 0, sym("errj"), -1],
                    vec![sym("err_msg"), sym("val"), vec![None]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("ci"), sym("nchunks")],
                    vec![
                        sym("$x11"),
                        vec![
                            sym("=="),
                            vec![
                                sym("and"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("res_arr"), vec![sym("shl"), sym("ci"), 3]]],
                                    0
                                ],
                                7
                            ],
                            3
                        ],
                        vec![sym("set!"), sym("errj"), sym("ci")],
                        vec![sym("break")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("dv"),
                                sym("val"),
                                vec![
                                    sym("call"),
                                    "rt_w2p_pool_dec_out",
                                    vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("res_arr")], sym("ci"), 8, 0],
                                    0
                                ]
                            ]
                        ],
                        vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("res_arr")], sym("ci"), 8, 0, 0],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69688]],
                            0,
                            vec![sym("+"), sym("ci"), 1]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_rem_slot",
                            vec![
                                sym("+"),
                                vec![sym("-"), vec![sym("val->i64"), sym("cvec")], 5],
                                vec![sym("+"), 16, vec![sym("*"), sym("ci"), 8]]
                            ],
                            vec![sym("val->i64"), sym("dv")]
                        ]
                    ],
                    vec![sym("set!"), sym("ci"), vec![sym("+"), sym("ci"), 1]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("errj"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("$x12"), sym("mbytes"), vec![sym("sys-void"), sym("munmap"), sym("job"), sym("mbytes")]],
                        vec![
                            sym("let"),
                            vec![vec![sym("_clr"), sym("i64"), vec![sym("call"), "rt_w2p_pool_rec_clear"]]],
                            vec![sym("set!"), sym("_clr"), 0]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("err_msg"),
                        vec![
                            sym("call"),
                            "rt_w2p_pfold_take_err",
                            sym("res_arr"),
                            sym("errj"),
                            sym("nchunks"),
                            sym("mbytes"),
                            sym("job")
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("acc"),
                            sym("val"),
                            vec![
                                sym("load"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cvec")], 5]],
                                16
                            ]
                        ],
                        vec![sym("av2"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", 2]],
                        vec![
                            sym("$x2"),
                            sym("k"),
                            1,
                            sym("kend"),
                            vec![sym("if"), vec![sym("<"), sym("errj"), 0], sym("nchunks"), sym("errj")]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), sym("kend")],
                        vec![
                            sym("call-void"),
                            "rt_rem_slot",
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("av2")], 5], 16],
                            vec![sym("val->i64"), sym("acc")]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_rem_slot",
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("av2")], 5], 24],
                            vec![
                                sym("val->i64"),
                                vec![
                                    sym("loadx"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cvec")], 5]],
                                    sym("k"),
                                    8,
                                    16
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_call_clo_task_vec", sym("combine"), sym("av2")]],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("errj"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("emsg"),
                                    sym("val"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("err_msg")], 7], 2],
                                        sym("err_msg"),
                                        vec![sym("call"), "rt_b_format_sexp", sym("err_msg")]
                                    ]
                                ],
                                vec![sym("av"), sym("ptr"), vec![sym("alloca"), 8]]
                            ],
                            vec![sym("store"), sym("val"), sym("av"), 0, sym("emsg")],
                            vec![sym("call-void"), "rt_b_error", 1, sym("av")]
                        ]
                    ],
                    vec![sym("ret"), sym("acc")]
                ]
            ]
        ]
    ]]], vec![
        sym("let"),
        vec![
            vec![sym("$x2"), sym("c"), 0, sym("idx"), 0],
            vec![sym("cur"), sym("val"), sym("xs")],
            vec![sym("total"), sym("val"), sym("init")],
            vec![sym("av1"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", 1]],
            vec![sym("av2"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", 2]]
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("c"), sym("nchunks")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("hi"),
                        sym("i64"),
                        vec![sym("udiv"), vec![sym("*"), vec![sym("+"), sym("c"), 1], sym("n")], sym("nchunks")]
                    ],
                    vec![sym("cacc"), sym("val"), sym("init")]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("idx"), sym("hi")],
                    vec![sym("call-void"), "rt_w1s_sb_tick"],
                    vec![
                        sym("let"),
                        vec![vec![sym("el"), sym("val"), vec![None]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("is_list"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("set!"),
                                    sym("el"),
                                    vec![
                                        sym("load"),
                                        sym("val"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                        8
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("cur"),
                                    vec![
                                        sym("load"),
                                        sym("val"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                        16
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("el"), vec![sym("call"), "rt_w2p_coll_elem", sym("xs"), sym("idx")]]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_rem_slot",
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("av1")], 5], 16],
                            vec![sym("val->i64"), sym("el")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("mv"), sym("val"), vec![sym("call"), "rt_call_clo_task_vec", sym("map_fn"), sym("av1")]]],
                            vec![
                                sym("call-void"),
                                "rt_rem_slot",
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("av2")], 5], 16],
                                vec![sym("val->i64"), sym("cacc")]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_rem_slot",
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("av2")], 5], 24],
                                vec![sym("val->i64"), sym("mv")]
                            ],
                            vec![
                                sym("set!"),
                                sym("cacc"),
                                vec![sym("call"), "rt_call_clo_task_vec", sym("combine"), sym("av2")]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("idx"), vec![sym("+"), sym("idx"), 1]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("c"), 0],
                    vec![sym("set!"), sym("total"), sym("cacc")],
                    vec![
                        sym("progn"),
                        vec![
                            sym("call-void"),
                            "rt_rem_slot",
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("av2")], 5], 16],
                            vec![sym("val->i64"), sym("total")]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_rem_slot",
                            vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("av2")], 5], 24],
                            vec![sym("val->i64"), sym("cacc")]
                        ],
                        vec![
                            sym("set!"),
                            sym("total"),
                            vec![sym("call"), "rt_call_clo_task_vec", sym("combine"), sym("av2")]
                        ]
                    ]
                ]
            ],
            vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 1]]
        ],
        vec![sym("ret"), sym("total")]
    ]]]]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 17).
// local
fn xa_air_rt_w2p_pool_g_17() -> Val {
    vec![
        append(
            vec![
                sym("routine"),
                "rt_b_pfold",
                vec![
                    vec![sym("map_fn"), sym("val")],
                    vec![sym("combine"), sym("val")],
                    vec![sym("init"), sym("val")],
                    vec![sym("xs"), sym("val")]
                ],
                sym("->"),
                vec![sym("val")]
            ],
            vec![
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("map_fn")], 7], 4],
                        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("combine")], 7], 4]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_notfn"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("impl"),
                    vec![sym("wasm32"), vec![sym("progn")]],
                    vec![
                        sym("portable"),
                        vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("map_fn")]],
                        vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("combine")]],
                        vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("init")]],
                        vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("xs")]]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("xs")], 7], vec![sym("ret"), sym("init")]],
                xa_air_rt_w2p_pool_g_17_s1()
            ]
        )
    ]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 18).
// local
fn xa_air_rt_w2p_pool_g_18() -> Val {
    vec![vec![sym("routine"), "rt_b_par_run", vec![vec![sym("thunks"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("let"), vec![vec![sym("wt"), sym("i64"), vec![sym("val->i64"), sym("thunks")]]], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("wt"), 7], 5],
            vec![
                sym("!="),
                vec![
                    sym("and"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wt"), 5]], 0],
                    248
                ],
                104
            ]
        ],
        vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret"), vec![None]]]
    ], vec![
        sym("impl"),
        vec![sym("wasm32"), vec![sym("progn")]],
        vec![sym("portable"), vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", sym("wt")]]
    ], vec![sym("$x9"), vec![
        sym("n"),
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wt"), 5]], 8],
        sym("i"),
        0
    ], vec![
        sym("while"),
        vec![sym("<"), sym("i"), sym("n")],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("th"),
                    sym("val"),
                    vec![
                        sym("loadx"),
                        sym("val"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("thunks")], 5]],
                        sym("i"),
                        8,
                        16
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("th")], 7], 4],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_notfn"], vec![sym("ret"), vec![None]]]
            ]
        ],
        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
    ], vec![
        sym("if"),
        vec![sym("=="), sym("n"), 0],
        vec![sym("ret"), vec![sym("call"), "rt_w2p_alloc_vec_nil", 0]]
    ], vec![sym("impl"), vec![
        sym("wasm32"),
        vec![
            sym("let"),
            vec![
                vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                vec![sym("k"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("k"), sym("n")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("th"),
                            sym("val"),
                            vec![
                                sym("loadx"),
                                sym("val"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("thunks")], 5]],
                                sym("k"),
                                8,
                                16
                            ]
                        ],
                        vec![
                            sym("rv"),
                            sym("val"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("call-clo"), sym("th")],
                                vec![sym("call"), "rt_w2p_wasm_call0", sym("th")]
                            ]
                        ]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_rem_slot",
                        vec![
                            sym("+"),
                            vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                            vec![sym("+"), 16, vec![sym("shl"), sym("k"), 3]]
                        ],
                        vec![sym("val->i64"), sym("rv")]
                    ]
                ],
                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
            ],
            vec![sym("ret"), sym("out")]
        ]
    ], vec![sym("portable"), vec![sym("if"), vec![
        sym("and"),
        vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2],
        vec![sym(">"), sym("n"), 1],
        vec![sym("=="), vec![sym("call"), "rt_w2p_in_jit_call_p"], 0]
    ], vec![sym("if"), vec![sym("!="), vec![sym("tc-load"), sym("non-main")], 2], vec![
        sym("$x9"),
        vec![sym("l0lk"), vec![sym("sym-addr"), "rt_pool_l0_lock"]],
        vec![sym("call-void"), "rt_w2p_enter_multicore"],
        vec![sym("call-void"), "rt_pool_ensure_init"],
        vec![
            sym("if"),
            vec![
                sym(">"),
                vec![
                    sym("load-acq"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                    0
                ],
                0
            ],
            vec![
                sym("let-mv"),
                vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                vec![
                    sym("$x11"),
                    sym("ok"),
                    vec![sym("call-void"), "rt_w2p_tc_lock_set", 4],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("job"),
                            vec![sym("call"), "rt_w2p_pool_prep_job", 1, sym("n"), sym("l0lk")],
                            sym("in_a"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32],
                            sym("k"),
                            0
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("n")],
                            vec![
                                sym("storex"),
                                sym("val"),
                                vec![sym("i64->ptr"), sym("in_a")],
                                sym("k"),
                                8,
                                0,
                                vec![
                                    sym("loadx"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("thunks")], 5]],
                                    sym("k"),
                                    8,
                                    16
                                ]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ],
                        vec![sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("out_a"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40],
                                sym("mbytes"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48],
                                sym("local_out"),
                                vec![sym("ptr->i64"), vec![sym("alloca"), 1008]],
                                sym("res_arr"),
                                sym("out_a")
                            ],
                            vec![
                                sym("$x13"),
                                sym("mbytes"),
                                vec![
                                    sym("progn"),
                                    vec![sym("memcpy"), vec![sym("i64->ptr"), sym("local_out")], vec![sym("i64->ptr"), sym("out_a")], vec![sym("shl"), sym("n"), 3]],
                                    vec![sym("set!"), sym("res_arr"), sym("local_out")]
                                ]
                            ],
                            vec![sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                            vec![sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                            vec![
                                sym("call-void"),
                                "rt_w2p_pool_check_traps",
                                sym("res_arr"),
                                sym("n"),
                                vec![sym("$x12"), sym("mbytes"), 1, 0],
                                sym("job"),
                                0
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("tc0"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69656]],
                                    0,
                                    vec![sym("$x12"), sym("mbytes"), sym("job"), 0]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69664]],
                                    0,
                                    sym("mbytes")
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69672]],
                                    0,
                                    sym("res_arr")
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69680]],
                                    0,
                                    sym("n")
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69688]], 0, 0]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                                    vec![sym("m"), sym("i64"), 0]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("m"), sym("n")],
                                    vec![sym("let"), vec![vec![sym("dv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("res_arr")], sym("m"), 8, 0], 0]]], vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("res_arr")], sym("m"), 8, 0, 0], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69688]], 0, vec![sym("+"), sym("m"), 1]], vec![sym("call-void"), "rt_rem_slot", vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 5], vec![sym("+"), 16, vec![sym("*"), sym("m"), 8]]], vec![sym("val->i64"), sym("dv")]]],
                                    vec![sym("set!"), sym("m"), vec![sym("+"), sym("m"), 1]]
                                ],
                                vec![sym("$x12"), sym("mbytes"), vec![sym("sys-void"), sym("munmap"), sym("job"), sym("mbytes")]],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("tc1"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69656]], 0, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69664]], 0, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69672]], 0, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69680]], 0, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69688]], 0, 0]
                                ],
                                vec![sym("ret"), sym("out")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], vec![sym("if"), vec![
        sym("and"),
        vec![sym("=="), vec![sym("$x6"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69632], 0], 0],
        vec![sym("<="), sym("n"), 16]
    ], vec![sym("$x9"), vec![sym("l1lk"), vec![sym("sym-addr"), "rt_pool_l1_lock"]], vec![sym("let-mv"), vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]], vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("l1lk")], 0, 0, 1], vec![
        sym("$x11"),
        sym("ok"),
        vec![sym("call-void"), "rt_w2p_tc_lock_set", 8],
        vec![
            sym("let*"),
            vec![
                vec![sym("j1"), sym("i64"), vec![sym("sym-addr"), "rt_pool_l1_inline_job"]],
                vec![sym("j1p"), sym("ptr"), vec![sym("i64->ptr"), sym("j1")]],
                vec![
                    sym("$x2"),
                    sym("in_a"),
                    vec![sym("+"), sym("j1"), 64],
                    sym("out_a"),
                    vec![sym("+"), sym("j1"), 192],
                    sym("save_buf"),
                    vec![sym("ptr->i64"), vec![sym("alloca"), 3088]],
                    sym("local_out"),
                    vec![sym("ptr->i64"), vec![sym("alloca"), 128]],
                    sym("k"),
                    0
                ]
            ],
            vec![
                sym("$x3"),
                sym("j1p"),
                0,
                1,
                8,
                sym("n"),
                16,
                0,
                24,
                0,
                32,
                sym("in_a"),
                40,
                sym("out_a"),
                48,
                0
            ],
            vec![sym("store"), sym("val"), sym("j1p"), 56, vec![None]],
            vec![
                sym("memset"),
                vec![sym("i64->ptr"), sym("out_a")],
                vec![sym("trunc"), sym("i8"), 0],
                vec![sym("shl"), sym("n"), 3]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("k"), sym("n")],
                vec![
                    sym("storex"),
                    sym("val"),
                    vec![sym("i64->ptr"), sym("in_a")],
                    sym("k"),
                    8,
                    0,
                    vec![
                        sym("loadx"),
                        sym("val"),
                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("thunks")], 5]],
                        sym("k"),
                        8,
                        16
                    ]
                ],
                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
            ],
            vec![sym("call-void"), "rt_w2p_pool_enter_steal", sym("save_buf"), 1],
            vec![
                sym("store-rel"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_done"]],
                0,
                0
            ],
            vec![
                sym("store-rel"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_job"]],
                0,
                sym("j1")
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
                vec![
                    sym("load-acq"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
                    0
                ],
                0,
                0,
                0
            ],
            vec![
                sym("while"),
                vec![sym("=="), 1, 1],
                vec![
                    sym("$x9"),
                    vec![sym("idx"), vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("j1")], 16, 1]],
                    vec![sym("if"), vec![sym("u>="), sym("idx"), sym("n")], vec![sym("break")]],
                    vec![sym("call-void"), "rt_pool_exec_task", sym("j1"), sym("idx")],
                    vec![
                        sym("$x9"),
                        vec![sym("p1"), vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_done"]], 0, 1]],
                        vec![sym("if"), vec![sym("u>="), vec![sym("+"), sym("p1"), 1], sym("n")], vec![sym("sys-void"), sym("futex"), vec![sym("sym-addr"), "rt_pool_l1_done"], 129, 2147483647, 0, 0, 0]]
                    ]
                ]
            ],
            vec![
                sym("while"),
                vec![sym("=="), 1, 1],
                vec![
                    sym("$x9"),
                    vec![
                        sym("d"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_done"]], 0]
                    ],
                    vec![sym("if"), vec![sym("u>="), sym("d"), sym("n")], vec![sym("break")]],
                    vec![
                        sym("sys-void"),
                        sym("futex"),
                        vec![sym("sym-addr"), "rt_pool_l1_done"],
                        128,
                        sym("d"),
                        0,
                        0,
                        0
                    ]
                ]
            ],
            vec![sym("xchg"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_job"]], 0, 0],
            vec![
                sym("while"),
                vec![sym("=="), 1, 1],
                vec![
                    sym("$x9"),
                    vec![
                        sym("h"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_l1_helpers"]], 0]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("h"), 0], vec![sym("break")]],
                    vec![
                        sym("sys-void"),
                        sym("futex"),
                        vec![sym("sym-addr"), "rt_pool_l1_helpers"],
                        128,
                        sym("h"),
                        0,
                        0,
                        0
                    ]
                ]
            ],
            vec![sym("call-void"), "rt_w2p_pool_exit_steal", sym("save_buf")],
            vec![
                sym("memcpy"),
                vec![sym("i64->ptr"), sym("local_out")],
                vec![sym("i64->ptr"), sym("out_a")],
                vec![sym("shl"), sym("n"), 3]
            ],
            vec![sym("call-void"), "rt_w2p_tc_lock_clr", 8],
            vec![sym("call-void"), "rt_spin_unlock", sym("l1lk")],
            vec![sym("call-void"), "rt_w2p_pool_check_traps", sym("local_out"), sym("n"), 0, 0, 0],
            vec![
                sym("let"),
                vec![vec![sym("tc0"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69656]], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69664]], 0, 0],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69672]],
                    0,
                    sym("local_out")
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69680]],
                    0,
                    sym("n")
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc0"), 69688]], 0, 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                    vec![sym("m"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("m"), sym("n")],
                    vec![
                        sym("let"),
                        vec![vec![sym("dv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("local_out")], sym("m"), 8, 0], 0]]],
                        vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("local_out")], sym("m"), 8, 0, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69688]], 0, vec![sym("+"), sym("m"), 1]],
                        vec![sym("call-void"), "rt_rem_slot", vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 5], vec![sym("+"), 16, vec![sym("*"), sym("m"), 8]]], vec![sym("val->i64"), sym("dv")]]
                    ],
                    vec![sym("set!"), sym("m"), vec![sym("+"), sym("m"), 1]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("tc1"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69672]], 0, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69680]], 0, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc1"), 69688]], 0, 0]
                ],
                vec![sym("ret"), sym("out")]
            ]
        ]
    ]]]]]], vec![
        sym("let"),
        vec![
            vec![sym("out"), sym("val"), vec![sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
            vec![sym("k"), sym("i64"), 0]
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("k"), sym("n")],
            vec![sym("call-void"), "rt_w1s_sb_tick"],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("th"),
                        sym("val"),
                        vec![
                            sym("loadx"),
                            sym("val"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("thunks")], 5]],
                            sym("k"),
                            8,
                            16
                        ]
                    ],
                    vec![sym("rv"), sym("val"), vec![sym("call"), "rt_call_clo_task", sym("th"), 0, 0]]
                ],
                vec![
                    sym("call-void"),
                    "rt_rem_slot",
                    vec![
                        sym("+"),
                        vec![sym("-"), vec![sym("val->i64"), sym("out")], 5],
                        vec![sym("+"), 16, vec![sym("*"), sym("k"), 8]]
                    ],
                    vec![sym("val->i64"), sym("rv")]
                ]
            ],
            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
        ],
        vec![sym("ret"), sym("out")]
    ]]]]]]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 19).
// local
fn xa_air_rt_w2p_pool_g_19() -> Val {
    vec![vec![sym("routine"), "rt_b_future", vec![vec![sym("thunk"), sym("val")]], sym("->"), vec![sym("val")], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("thunk")], 7], 4],
        vec![sym("progn"), vec![sym("call-void"), "rt_err_notfn"], vec![sym("ret"), vec![None]]]
    ], vec![sym("impl"), vec![
        sym("wasm32"),
        vec![
            sym("let"),
            vec![vec![sym("fp"), sym("i64"), vec![sym("call"), "rt_alloc", 24]]],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0, 6320],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 16, 1],
            vec![
                sym("call-void"),
                "rt_rem_slot",
                vec![sym("+"), sym("fp"), 8],
                vec![sym("val->i64"), sym("thunk")]
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("fp"), 5]]]
        ]
    ], vec![sym("portable"), vec![sym("call-void"), "rt_ext_bytes_prescan_no_host", vec![sym("val->i64"), sym("thunk")]], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
            vec![sym("!="), vec![sym("call"), "rt_w2p_in_jit_call_p"], 0]
        ],
        vec![
            sym("let"),
            vec![vec![sym("fp"), sym("i64"), vec![sym("call"), "rt_alloc", 24]]],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0, 6320],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 16, 1],
            vec![
                sym("call-void"),
                "rt_rem_slot",
                vec![sym("+"), sym("fp"), 8],
                vec![sym("val->i64"), sym("thunk")]
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("fp"), 5]]]
        ]
    ], vec![sym("call-void"), "rt_w2p_enter_multicore"], vec![sym("call-void"), "rt_pool_ensure_init"], vec![
        sym("$x13"),
        vec![
            sym("load-acq"),
            sym("i64"),
            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_nworkers"]],
            0
        ],
        vec![
            sym("let"),
            vec![vec![sym("fp"), sym("i64"), vec![sym("call"), "rt_alloc", 24]]],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 0, 6320],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 16, 1],
            vec![
                sym("call-void"),
                "rt_rem_slot",
                vec![sym("+"), sym("fp"), 8],
                vec![sym("val->i64"), sym("thunk")]
            ],
            vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("fp"), 5]]]
        ]
    ], vec![sym("call-void"), "rt_w2p_fut_gc_pressure"], vec![sym("let*"), vec![
        vec![sym("fp0"), sym("i64"), vec![sym("call"), "rt_alloc", 24]],
        vec![sym("fval"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("fp0"), 5]]]
    ], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp0")], 0, 6320], vec![sym("store"), sym("val"), vec![sym("i64->ptr"), sym("fp0")], 8, vec![None]], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp0")], 16, 1], vec![
        sym("let*"),
        vec![
            vec![
                sym("cp"),
                sym("ptr"),
                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("thunk")], 4]]
            ],
            vec![
                sym("$x2"),
                sym("fn_p"),
                vec![sym("load"), sym("i64"), sym("cp"), 8],
                sym("ar"),
                vec![sym("load"), sym("i64"), sym("cp"), 16],
                sym("nenv"),
                vec![sym("load"), sym("i64"), sym("cp"), 24]
            ],
            vec![sym("sv"), sym("val"), vec![sym("load"), sym("val"), sym("cp"), 32]],
            vec![sym("env_msg"), sym("i64"), 0]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym(">"), sym("nenv"), 0],
                vec![sym("!="), vec![sym("val->i64"), sym("sv")], 7]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("acc"), sym("val"), vec![None]],
                    vec![sym("i"), sym("i64"), vec![sym("-"), sym("nenv"), 1]]
                ],
                vec![
                    sym("while"),
                    vec![sym(">="), sym("i"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("ev"),
                                sym("val"),
                                vec![
                                    sym("loadx"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("thunk")], 4]],
                                    sym("i"),
                                    8,
                                    40
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_b_cons", sym("ev"), sym("acc")]]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("-"), sym("i"), 1]]
                ],
                vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_b_cons", sym("sv"), sym("acc")]],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("em"), sym("i64")], vec![sym("es"), sym("i64")]],
                    vec![sym("call"), "rt_w2p_xfer_pack", sym("acc")],
                    vec![sym("$x13"), sym("em"), vec![sym("call-void"), "rt_w2p_xfer_raise", sym("es")]],
                    vec![sym("set!"), sym("env_msg"), sym("em")]
                ]
            ]
        ],
        vec![
            sym("$x9"),
            vec![sym("blk"), vec![sym("call"), "rt_w2p_msg_alloc", 0]],
            vec![
                sym("$x13"),
                sym("blk"),
                vec![
                    sym("progn"),
                    vec![sym("$x12"), sym("env_msg"), vec![sym("call-void"), "rt_w2p_msg_free", sym("env_msg")]],
                    vec![sym("call-void"), "rt_gc_oom"],
                    vec![sym("ret"), vec![None]]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("blk")]]],
                vec![
                    sym("$x3"),
                    sym("bp"),
                    0,
                    0,
                    8,
                    sym("fn_p"),
                    16,
                    sym("ar"),
                    24,
                    sym("nenv"),
                    32,
                    sym("env_msg"),
                    40,
                    0,
                    48,
                    vec![sym("tc-load"), sym("base")],
                    56,
                    2,
                    64,
                    0,
                    72,
                    0
                ]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("wreg"),
                    vec![
                        sym("call"),
                        "rt_w1s_fut_weak_reg",
                        vec![sym("-"), vec![sym("val->i64"), sym("fval")], 5],
                        sym("blk"),
                        0
                    ],
                    sym("flk"),
                    vec![sym("sym-addr"), "rt_pool_fut_lock"],
                    sym("pushed"),
                    0
                ],
                vec![
                    sym("$x12"),
                    sym("wreg"),
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_spin_lock", sym("flk")],
                        vec![sym("call-void"), "rt_w2p_tc_lock_set", 32],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("ring"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_fut_ring"]], 0]
                            ],
                            vec![
                                sym("$x11"),
                                vec![sym("=="), sym("ring"), 0],
                                vec![sym("set!"), sym("ring"), vec![sym("call"), "rt_perm_alloc_try", 2048]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("ring"), 0],
                                    vec![
                                        sym("store-rel"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_fut_ring"]],
                                        0,
                                        sym("ring")
                                    ]
                                ]
                            ],
                            vec![
                                sym("$x12"),
                                sym("ring"),
                                vec![
                                    sym("$x8"),
                                    vec![
                                        sym("hd"),
                                        vec![sym("$x6"), vec![sym("sym-addr"), "rt_pool_fut_head"], 0],
                                        sym("tl"),
                                        vec![sym("$x6"), vec![sym("sym-addr"), "rt_pool_fut_tail"], 0]
                                    ],
                                    vec![
                                        sym("$x11"),
                                        vec![sym("<"), vec![sym("-"), sym("tl"), sym("hd")], 256],
                                        vec![
                                            sym("storex"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("ring")],
                                            vec![sym("and"), sym("tl"), 255],
                                            8,
                                            0,
                                            sym("blk")
                                        ],
                                        vec![
                                            sym("store-rel"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_fut_tail"]],
                                            0,
                                            vec![sym("+"), sym("tl"), 1]
                                        ],
                                        vec![sym("set!"), sym("pushed"), 1]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w2p_tc_lock_clr", 32],
                        vec![sym("call-void"), "rt_spin_unlock", sym("flk")]
                    ]
                ],
                vec![
                    sym("$x12"),
                    sym("pushed"),
                    vec![
                        sym("progn"),
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("fval")], 5]],
                            16,
                            sym("blk")
                        ],
                        vec![
                            sym("xadd"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_pool_wake_seq"]],
                            0,
                            1
                        ],
                        vec![sym("sys-void"), sym("futex"), vec![sym("sym-addr"), "rt_pool_wake_seq"], 129, 1, 0, 0, 0],
                        vec![sym("ret"), sym("fval")]
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("wreg"), 0],
                            vec![sym("call-void"), "rt_w1s_fut_weak_unreg", sym("blk")]
                        ],
                        vec![
                            sym("$x3"),
                            vec![sym("i64->ptr"), sym("blk")],
                            8,
                            vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 16384, 4096],
                            16,
                            0
                        ],
                        vec![sym("call-void"), "rt_w2p_msg_free", sym("blk")],
                        vec![sym("$x12"), sym("env_msg"), vec![sym("call-void"), "rt_w2p_msg_free", sym("env_msg")]],
                        vec![
                            sym("let"),
                            vec![vec![sym("fp"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("fval")], 5]]],
                            vec![
                                sym("call-void"),
                                "rt_rem_slot",
                                vec![sym("+"), sym("fp"), 8],
                                vec![sym("val->i64"), sym("thunk")]
                            ],
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 16, 1],
                            vec![sym("ret"), sym("fval")]
                        ]
                    ]
                ]
            ]
        ]
    ]]]]], vec![
        sym("routine"),
        "rt_b_futurep",
        vec![vec![sym("x"), sym("val")]],
        sym("val"),
        vec![
            sym("let"),
            vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("x")]]],
            vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("w"), 7], 5], vec![sym("ret"), vec![None]]],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("and"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                        248
                    ],
                    176
                ],
                vec![sym("ret"), vec![sym("true")]]
            ],
            vec![sym("ret"), vec![None]]
        ]
    ], vec![
        sym("routine"),
        "rt_w2p_fut_gc_pressure",
        None,
        sym("->"),
        None,
        vec![
            sym("$x9"),
            vec![
                sym("tab"),
                vec![sym("$x6"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69720], 0],
                sym("sb"),
                vec![sym("tc-load"), sym("sandbox")]
            ],
            vec![sym("if"), vec![sym("=="), sym("tab"), 0], vec![sym("ret")]],
            vec![
                sym("$x9"),
                vec![
                    sym("flen"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 8],
                    sym("fhd"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tab")], 24]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("sb"), 1],
                        vec![sym("!="), sym("sb"), 2],
                        vec![sym(">="), sym("flen"), 64],
                        vec![sym(">="), sym("flen"), vec![sym("shl"), vec![sym("shr"), sym("fhd"), 32], 1]]
                    ],
                    vec![sym("progn"), vec![sym("tc-store"), sym("is-major"), 1], vec![sym("call-void"), "rt_gc_entry"]]
                ]
            ]
        ],
        vec![sym("call-void"), "rt_w2p_fut_drain_dead", vec![sym("tc-load"), sym("base")]]
    ], vec![
        sym("routine"),
        "rt_w2p_hold_gc_pressure",
        None,
        sym("->"),
        None,
        vec![
            sym("let"),
            vec![vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym("!="), sym("sb"), 1], vec![sym("!="), sym("sb"), 2]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("stats"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 69704]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>="), vec![sym("load"), sym("i64"), sym("stats"), 0], 134217728],
                            vec![sym("u>="), vec![sym("load"), sym("i64"), sym("stats"), 8], 256]
                        ],
                        vec![sym("progn"), vec![sym("tc-store"), sym("is-major"), 1], vec![sym("call-void"), "rt_gc_entry"]]
                    ]
                ]
            ]
        ],
        vec![sym("tailcall"), "rt_w2p_fut_gc_pressure"]
    ], vec![
        sym("routine"),
        "rt_w2p_fut_can_cache",
        vec![vec![sym("$x7"), sym("fobj"), sym("blk")]],
        sym("i64"),
        vec![
            sym("let"),
            vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
            vec![sym("if"), vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0], vec![sym("ret"), 0]],
            vec![sym("$x12"), vec![sym("$x6"), vec![sym("+"), sym("tc"), 69632], 0], vec![sym("ret"), 0]],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), sym("blk"), 0],
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 48], sym("tc")],
                        vec![
                            sym("!="),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("blk"), 64]], 0],
                            0
                        ]
                    ]
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                    vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]],
                    vec![sym("os"), sym("i64"), vec![sym("tc-load"), sym("old-start")]],
                    vec![sym("oe"), sym("i64"), vec![sym("tc-load"), sym("old-end")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("ns"), 0],
                            vec![sym("u>="), sym("fobj"), sym("ns")],
                            vec![sym("u<"), sym("fobj"), sym("ne")]
                        ],
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("os"), 0],
                            vec![sym("u>="), sym("fobj"), sym("os")],
                            vec![sym("u<"), sym("fobj"), sym("oe")]
                        ]
                    ],
                    vec![sym("ret"), 1]
                ]
            ],
            vec![sym("ret"), 0]
        ]
    ]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 20).
// local
fn xa_air_rt_w2p_pool_g_20() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w2p_fut_cache_and_free",
        vec![
            vec![sym("fut"), sym("val")],
            vec![sym("res"), sym("val")],
            vec![sym("$x7"), sym("blk"), sym("is_err")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![
            sym("let"),
            vec![vec![sym("fobj0"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("fut")], 5]]],
            vec![
                sym("$x13"),
                vec![sym("call"), "rt_w2p_fut_can_cache", sym("fobj0"), sym("blk")],
                vec![sym("ret"), sym("res")]
            ],
            vec![
                sym("$x9"),
                vec![sym("flk"), vec![sym("sym-addr"), "rt_pool_fut_lock"], sym("freed"), 0],
                vec![sym("call-void"), "rt_spin_lock", sym("flk")],
                vec![sym("call-void"), "rt_w2p_tc_lock_set", 32],
                vec![
                    sym("let"),
                    vec![vec![sym("fobj"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("fut")], 5]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![
                                sym("=="),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("fobj")], 16],
                                sym("blk")
                            ],
                            vec![
                                sym("=="),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("blk"), 64]], 0],
                                0
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_rem_slot",
                                vec![sym("+"), sym("fobj"), 8],
                                vec![sym("val->i64"), sym("res")]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("fobj")],
                                16,
                                vec![sym("if"), vec![sym("=="), sym("is_err"), 0], 0, 2]
                            ],
                            vec![sym("set!"), sym("freed"), 1]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_w2p_tc_lock_clr", 32],
                vec![sym("call-void"), "rt_spin_unlock", sym("flk")],
                vec![
                    sym("$x11"),
                    vec![sym("!="), sym("freed"), 0],
                    vec![sym("call-void"), "rt_w1s_fut_weak_unreg", sym("blk")],
                    vec![sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")]
                ],
                vec![sym("ret"), sym("res")]
            ]
        ]
    ], vec![sym("routine"), "rt_b_force", vec![vec![sym("fut"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("impl"), vec![
        sym("wasm32"),
        vec![
            sym("let"),
            vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("fut")]]],
            vec![
                sym("$x11"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![
                        sym("!="),
                        vec![
                            sym("and"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                            248
                        ],
                        176
                    ]
                ],
                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_not_fut"]],
                vec![sym("ret"), vec![None]]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("st"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 16]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("st"), 0],
                    vec![
                        sym("ret"),
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("=="), sym("st"), 2],
                    vec![
                        sym("call-void"),
                        "rt_fatal_str",
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                    ],
                    vec![sym("ret"), vec![None]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("th"),
                            sym("val"),
                            vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                        ],
                        vec![
                            sym("rv"),
                            sym("val"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("tc-load"), sym("arena-depth")], 0],
                                vec![sym("call-clo"), sym("th")],
                                vec![sym("call"), "rt_w2p_wasm_call0", sym("th")]
                            ]
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("fobj"),
                            vec![sym("-"), vec![sym("val->i64"), sym("fut")], 5],
                            sym("ns"),
                            vec![sym("tc-load"), sym("nursery-start")],
                            sym("ne"),
                            vec![sym("tc-load"), sym("nursery-end")],
                            sym("os"),
                            vec![sym("tc-load"), sym("old-start")],
                            sym("oe"),
                            vec![sym("tc-load"), sym("old-end")]
                        ],
                        vec![
                            sym("$x11"),
                            vec![
                                sym("or"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("ns"), 0],
                                    vec![sym("u>="), sym("fobj"), sym("ns")],
                                    vec![sym("u<"), sym("fobj"), sym("ne")]
                                ],
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("os"), 0],
                                    vec![sym("u>="), sym("fobj"), sym("os")],
                                    vec![sym("u<"), sym("fobj"), sym("oe")]
                                ]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_rem_slot",
                                vec![sym("+"), sym("fobj"), 8],
                                vec![sym("val->i64"), sym("rv")]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fobj")], 16, 0]
                        ]
                    ],
                    vec![sym("ret"), sym("rv")]
                ]
            ]
        ]
    ], vec![sym("portable"), vec![sym("call-void"), "rt_w2p_fut_drain_dead", vec![sym("tc-load"), sym("base")]], vec![sym("let"), vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("fut")]]], vec![
        sym("$x11"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
            vec![
                sym("!="),
                vec![
                    sym("and"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 0],
                    248
                ],
                176
            ]
        ],
        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_not_fut"]],
        vec![sym("ret"), vec![None]]
    ], vec![
        sym("let"),
        vec![
            vec![
                sym("st"),
                sym("i64"),
                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 16]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("st"), 0],
            vec![
                sym("ret"),
                vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("st"), 2],
            vec![
                sym("let"),
                vec![vec![sym("av"), sym("ptr"), vec![sym("alloca"), 8]]],
                vec![
                    sym("store"),
                    sym("val"),
                    sym("av"),
                    0,
                    vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                ],
                vec![sym("call-void"), "rt_b_error", 1, sym("av")],
                vec![sym("ret"), vec![None]]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("st"), 1],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("th"),
                        sym("val"),
                        vec![sym("load"), sym("val"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 5]], 8]
                    ],
                    vec![sym("rv"), sym("val"), vec![sym("call"), "rt_call_clo_task", sym("th"), 0, 0]],
                    vec![sym("fobj0"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("fut")], 5]]
                ],
                vec![
                    sym("$x12"),
                    vec![sym("call"), "rt_w2p_fut_can_cache", sym("fobj0"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("flk"), sym("i64"), vec![sym("sym-addr"), "rt_pool_fut_lock"]]],
                        vec![sym("call-void"), "rt_spin_lock", sym("flk")],
                        vec![sym("call-void"), "rt_w2p_tc_lock_set", 32],
                        vec![
                            sym("let"),
                            vec![vec![sym("fobj"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("fut")], 5]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("fobj")], 16], 1],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("call-void"),
                                        "rt_rem_slot",
                                        vec![sym("+"), sym("fobj"), 8],
                                        vec![sym("val->i64"), sym("rv")]
                                    ],
                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("fobj")], 16, 0]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w2p_tc_lock_clr", 32],
                        vec![sym("call-void"), "rt_spin_unlock", sym("flk")]
                    ]
                ],
                vec![sym("ret"), sym("rv")]
            ]
        ],
        vec![
            sym("$x8"),
            vec![
                sym("blk"),
                sym("st"),
                sym("bst"),
                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 0]
            ],
            vec![
                sym("$x13"),
                sym("bst"),
                vec![
                    sym("progn"),
                    vec![
                        sym("$x11"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_sb_fut"]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                        vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 0, 0, 1],
                        vec![
                            sym("if"),
                            sym("ok"),
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("saved_sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]],
                                    vec![sym("rv"), sym("val"), vec![None]]
                                ],
                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("blk"), 56]], 0, 1],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("saved_sb"), 3],
                                    vec![
                                        sym("$x8"),
                                        vec![
                                            sym("tc"),
                                            vec![sym("tc-load"), sym("base")],
                                            sym("prev_blk"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69696]], 0]
                                        ],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 72, sym("prev_blk")],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69696]],
                                            0,
                                            sym("blk")
                                        ],
                                        vec![
                                            sym("set!"),
                                            sym("rv"),
                                            vec![sym("call"), "rt_w2p_exec_future_inline_try", sym("blk"), sym("prev_blk")]
                                        ]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("tc-store"), sym("sandbox"), 0],
                                        vec![sym("set!"), sym("rv"), vec![sym("call"), "rt_pool_exec_future", sym("blk")]],
                                        vec![sym("tc-store"), sym("sandbox"), sym("saved_sb")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 0], 3],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("err_v"),
                                                sym("val"),
                                                vec![sym("call"), "rt_w2p_pool_dec_out", vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 40], 1]
                                            ],
                                            vec![
                                                sym("emsg"),
                                                sym("val"),
                                                vec![sym("if"), vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("err_v")], 7], 2], sym("err_v"), vec![sym("call"), "rt_b_format_sexp", sym("err_v")]]
                                            ]
                                        ],
                                        vec![sym("call"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("emsg"), sym("blk"), 1],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("av"), sym("ptr"), vec![sym("alloca"), 8]]],
                                            vec![sym("store"), sym("val"), sym("av"), 0, sym("emsg")],
                                            vec![sym("call-void"), "rt_b_error", 1, sym("av")],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("dv"),
                                            sym("val"),
                                            vec![
                                                sym("call"),
                                                "rt_w2p_pool_dec_out",
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 40],
                                                1
                                            ]
                                        ]
                                    ],
                                    vec![sym("tailcall"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("dv"), sym("blk"), 0]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("while"),
                vec![sym("=="), 1, 1],
                vec![
                    sym("set!"),
                    sym("bst"),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("bst"), 2], vec![sym("=="), sym("bst"), 3]],
                    vec![sym("break")]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w2p_msg_sb_fut"]],
                    vec![sym("ret"), vec![None]]
                ],
                vec![sym("sys-void"), sym("futex"), sym("blk"), 128, sym("bst"), 0, 0, 0]
            ],
            vec![
                sym("$x9"),
                vec![sym("enc"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("blk")], 40]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("bst"), 2],
                    vec![
                        sym("let"),
                        vec![vec![sym("dv"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 1]]],
                        vec![sym("tailcall"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("dv"), sym("blk"), 0]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("err_msg"), sym("val"), vec![sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 1]],
                        vec![
                            sym("emsg"),
                            sym("val"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("err_msg")], 7], 2],
                                sym("err_msg"),
                                vec![sym("call"), "rt_b_format_sexp", sym("err_msg")]
                            ]
                        ]
                    ],
                    vec![sym("call"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("emsg"), sym("blk"), 1],
                    vec![
                        sym("let"),
                        vec![vec![sym("av"), sym("ptr"), vec![sym("alloca"), 8]]],
                        vec![sym("store"), sym("val"), sym("av"), 0, sym("emsg")],
                        vec![sym("call-void"), "rt_b_error", 1, sym("av")],
                        vec![sym("ret"), vec![None]]
                    ]
                ]
            ]
        ]
    ]]]]]]
}

/// Compact Wave 2 parallel work-stealing pool routines (part 21).
// local
fn xa_air_rt_w2p_pool_g_21() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w2p_wasm_arena_save",
            vec![vec![sym("sbuf"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("wasm32"),
                    vec![
                        sym("$x11"),
                        vec![sym("=="), sym("sbuf"), 0],
                        vec![sym("call-void"), "rt_w2p_wasm_arena_unwind", 0],
                        vec![sym("ret")]
                    ],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("tc"),
                            vec![sym("tc-load"), sym("base")],
                            sym("d"),
                            vec![sym("tc-load"), sym("arena-depth")],
                            sym("cd"),
                            vec![sym("if"), vec![sym("u>"), sym("d"), 64], 64, sym("d")]
                        ],
                        vec![
                            sym("$x3"),
                            vec![sym("i64->ptr"), sym("sbuf")],
                            0,
                            vec![sym("$x6"), vec![sym("+"), sym("tc"), 70088], 0],
                            8,
                            sym("cd"),
                            16,
                            vec![sym("tc-load"), sym("arena-base")],
                            24,
                            vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], vec![sym("tc-load"), sym("gc-major-cnt")]],
                            32,
                            vec![sym("tc-load"), sym("arena-epoch")]
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("sbuf"), 40]],
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 63424]],
                            vec![sym("shl"), sym("cd"), 5]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("cd"), 1],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("sbuf"), 2088]],
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 72192]],
                                vec![sym("shl"), sym("cd"), 3]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70088]],
                            0,
                            sym("sbuf")
                        ],
                        vec![sym("tc-store"), sym("arena-depth"), 0],
                        vec![sym("tc-store"), sym("arena-base"), 0],
                        vec![sym("tc-store"), sym("arena-epoch"), 0],
                        vec![sym("ret")]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_wasm_arena_restore",
            vec![vec![sym("sbuf"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("wasm32"),
                    vec![
                        sym("$x8"),
                        vec![
                            sym("tc"),
                            vec![sym("tc-load"), sym("base")],
                            sym("prev"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sbuf")], 0],
                            sym("cd"),
                            vec![sym("$x6"), sym("sbuf"), 8],
                            sym("abase"),
                            vec![sym("$x6"), sym("sbuf"), 16],
                            sym("ep0"),
                            vec![sym("$x6"), sym("sbuf"), 24],
                            sym("aep"),
                            vec![sym("$x6"), sym("sbuf"), 32]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70088]],
                            0,
                            sym("prev")
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 63424]],
                            vec![sym("i64->ptr"), vec![sym("+"), sym("sbuf"), 40]],
                            vec![sym("shl"), sym("cd"), 5]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("cd"), 1],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 72192]],
                                vec![sym("i64->ptr"), vec![sym("+"), sym("sbuf"), 2088]],
                                vec![sym("shl"), sym("cd"), 3]
                            ]
                        ],
                        vec![sym("tc-store"), sym("arena-depth"), sym("cd")],
                        vec![sym("tc-store"), sym("arena-epoch"), sym("aep")],
                        vec![
                            sym("$x13"),
                            sym("cd"),
                            vec![sym("progn"), vec![sym("tc-store"), sym("arena-base"), 0], vec![sym("ret")]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("+"), vec![sym("tc-load"), sym("gc-minor-cnt")], vec![sym("tc-load"), sym("gc-major-cnt")]],
                                sym("ep0")
                            ],
                            vec![
                                sym("$x9"),
                                vec![sym("ns"), vec![sym("tc-load"), sym("nursery-start")], sym("i"), 0],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("i"), sym("cd")],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![
                                            sym("i64->ptr"),
                                            vec![sym("+"), vec![sym("+"), sym("tc"), 63424], vec![sym("shl"), sym("i"), 5]]
                                        ],
                                        0,
                                        sym("ns")
                                    ],
                                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                                ],
                                vec![sym("tc-store"), sym("arena-base"), sym("ns")]
                            ],
                            vec![sym("tc-store"), sym("arena-base"), sym("abase")]
                        ],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("top"),
                                vec![sym("+"), vec![sym("+"), sym("tc"), 63424], vec![sym("shl"), vec![sym("-"), sym("cd"), 1], 5]]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("top")],
                                16,
                                vec![sym("or"), vec![sym("$x6"), sym("top"), 16], 1]
                            ]
                        ],
                        vec![sym("ret")]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_wasm_arena_unwind",
            vec![vec![sym("limit_ssp"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("wasm32"),
                    vec![
                        sym("$x8"),
                        vec![
                            sym("tc"),
                            vec![sym("tc-load"), sym("base")],
                            sym("node"),
                            vec![sym("$x6"), vec![sym("+"), sym("tc"), 70088], 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("and"), vec![sym("!="), sym("node"), 0], vec![sym("u<"), sym("node"), sym("limit_ssp")]],
                            vec![sym("call-void"), "rt_w2p_wasm_arena_restore", sym("node")],
                            vec![sym("set!"), sym("node"), vec![sym("$x6"), vec![sym("+"), sym("tc"), 70088], 0]]
                        ],
                        vec![sym("ret")]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_wasm_call0",
            vec![vec![sym("th"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("impl"),
                vec![
                    sym("wasm32"),
                    vec![
                        sym("$x9"),
                        vec![sym("sbuf"), vec![sym("ptr->i64"), vec![sym("alloca"), 2600]]],
                        vec![sym("call-void"), "rt_w2p_wasm_arena_save", sym("sbuf")],
                        vec![
                            sym("let"),
                            vec![vec![sym("res"), sym("val"), vec![sym("call-clo"), sym("th")]]],
                            vec![sym("call-void"), "rt_w2p_wasm_arena_restore", sym("sbuf")],
                            vec![sym("ret"), sym("res")]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![None]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_wasm_call1",
            vec![vec![sym("fn"), sym("val")], vec![sym("a"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("impl"),
                vec![
                    sym("wasm32"),
                    vec![
                        sym("$x9"),
                        vec![sym("sbuf"), vec![sym("ptr->i64"), vec![sym("alloca"), 2600]]],
                        vec![sym("call-void"), "rt_w2p_wasm_arena_save", sym("sbuf")],
                        vec![
                            sym("let"),
                            vec![vec![sym("res"), sym("val"), vec![sym("call-clo"), sym("fn"), sym("a")]]],
                            vec![sym("call-void"), "rt_w2p_wasm_arena_restore", sym("sbuf")],
                            vec![sym("ret"), sym("res")]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![None]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w2p_wasm_call2",
            vec![vec![sym("fn"), sym("val")], vec![sym("a"), sym("val")], vec![sym("b"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("impl"),
                vec![
                    sym("wasm32"),
                    vec![
                        sym("$x9"),
                        vec![sym("sbuf"), vec![sym("ptr->i64"), vec![sym("alloca"), 2600]]],
                        vec![sym("call-void"), "rt_w2p_wasm_arena_save", sym("sbuf")],
                        vec![
                            sym("let"),
                            vec![vec![sym("res"), sym("val"), vec![sym("call-clo"), sym("fn"), sym("a"), sym("b")]]],
                            vec![sym("call-void"), "rt_w2p_wasm_arena_restore", sym("sbuf")],
                            vec![sym("ret"), sym("res")]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), vec![None]]]
            ]
        ]
    ]
}

/// Raw compact work-stealing pool routine group for w2_par_pool.
// local
fn xa_air_rt_w2p_pool_raw() -> Val {
    append(
        xa_air_rt_w2p_pool_g_1(),
        append(
            xa_air_rt_w2p_pool_g_2(),
            append(
                xa_air_rt_w2p_pool_g_3(),
                append(
                    xa_air_rt_w2p_pool_g_4(),
                    append(
                        xa_air_rt_w2p_pool_g_5(),
                        append(
                            xa_air_rt_w2p_pool_g_6(),
                            append(
                                xa_air_rt_w2p_pool_g_7(),
                                append(
                                    xa_air_rt_w2p_pool_g_8(),
                                    append(
                                        xa_air_rt_w2p_pool_g_9(),
                                        append(
                                            xa_air_rt_w2p_pool_g_10(),
                                            append(
                                                xa_air_rt_w2p_pool_g_11(),
                                                append(
                                                    xa_air_rt_w2p_pool_g_12(),
                                                    append(
                                                        xa_air_rt_w2p_pool_g_13(),
                                                        append(
                                                            xa_air_rt_w2p_pool_g_14(),
                                                            append(
                                                                xa_air_rt_w2p_pool_g_15(),
                                                                append(
                                                                    xa_air_rt_w2p_pool_g_16(),
                                                                    append(
                                                                        xa_air_rt_w2p_pool_g_17(),
                                                                        append(
                                                                            xa_air_rt_w2p_pool_g_18(),
                                                                            append(xa_air_rt_w2p_pool_g_19(), append(xa_air_rt_w2p_pool_g_20(), xa_air_rt_w2p_pool_g_21()))
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Public export returning Wave 2 parallel work-stealing pool Alien-S v2 routines (eagerly expanded).
pub fn xa_air_rt_w2p_pool_routines() -> Val {
    xa_air_rt_w1n_expand_list(xa_air_rt_w2p_pool_raw(), None, xa_air_rt_w1n_stmpl(), None)
}

/// Lazy work-stealing pool routines expanded on demand only when reachable.
pub fn xa_air_rt_w2p_pool_routines_lazy() -> Val {
    xa_air_rt_w1n_lazy_list(xa_air_rt_w2p_pool_raw(), sym("w2p"), None, None)
}

