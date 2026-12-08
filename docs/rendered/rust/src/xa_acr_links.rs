// [Alien pure view (rust) | 12 fns, 0 structs | 0 effectful]

/// Return static AIR (data ...) forms for supervision exit symbols and error diagnostics.
pub fn xa_acr_links_data_forms() -> Val {
    vec![
        vec![sym("data"), "acr_d_sym_exit", "string", "exit"],
        vec![sym("data"), "acr_d_sym_kill", "string", "kill"],
        vec![sym("data"), "acr_d_msg_noproc", "string", "link: target process does not exist\n"],
        vec![sym("data"), "acr_d_msg_killed", "string", "actor exited by signal\n"]
    ]
}

/// Collect the locked link-list operations that manage peer pins and in-flight nodes.
// local
fn xa_acr_links_link_nodes() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_otp_link_has_locked",
            vec![vec![sym("act"), sym("i64")], vec![sym("peer"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 176]]],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0], sym("peer")],
                        vec![sym("ret"), 1]
                    ],
                    vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_otp_link_remove_locked",
            vec![vec![sym("act"), sym("i64")], vec![sym("peer"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 176]],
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
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0], sym("peer")],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("prev"), 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 176, sym("nxt")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 8, sym("nxt")]
                                ],
                                vec![sym("call-void"), "rt_w2p_mon_free", sym("cur")],
                                vec![sym("call-void"), "rt_acr_desc_release", sym("peer")],
                                vec![sym("ret"), 1]
                            ]
                        ],
                        vec![sym("set!"), sym("prev"), sym("cur")],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_otp_link_remove_lid_locked",
            vec![vec![sym("act"), sym("i64")], vec![sym("lid"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 176]],
                    vec![sym("prev"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]],
                            vec![sym("praw"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                            vec![sym("peer"), sym("i64"), vec![sym("and"), sym("praw"), -2]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("peer"), 0],
                                vec![
                                    sym("=="),
                                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 0], 4294967295],
                                    sym("lid")
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("praw"), 1], 0], vec![sym("ret"), 2]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("prev"), 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 176, sym("nxt")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 8, sym("nxt")]
                                ],
                                vec![sym("call-void"), "rt_w2p_mon_free", sym("cur")],
                                vec![sym("call-void"), "rt_acr_desc_release", sym("peer")],
                                vec![sym("ret"), 1]
                            ]
                        ],
                        vec![sym("set!"), sym("prev"), sym("cur")],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_otp_link_mark_locked",
            vec![vec![sym("act"), sym("i64")], vec![sym("peer"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 176]]],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0], sym("peer")],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("cur")],
                                0,
                                vec![sym("or"), sym("peer"), 1]
                            ],
                            vec![sym("ret"), 1]
                        ]
                    ],
                    vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_otp_link_unmark_locked",
            vec![vec![sym("act"), sym("i64")], vec![sym("peer"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 176]],
                    vec![sym("prev"), sym("i64"), 0],
                    vec![sym("tag"), sym("i64"), vec![sym("or"), sym("peer"), 1]]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0], sym("tag")],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("prev"), 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 176, sym("nxt")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 8, sym("nxt")]
                                ],
                                vec![sym("call-void"), "rt_w2p_mon_free", sym("cur")],
                                vec![sym("call-void"), "rt_acr_desc_release", sym("peer")],
                                vec![sym("ret"), 1]
                            ]
                        ],
                        vec![sym("set!"), sym("prev"), sym("cur")],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ]
    ]
}

/// Collect helpers to force a local exit or deliver a detached exit message.
// local
fn xa_acr_links_exit_delivery() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_otp_force_exit",
            vec![vec![sym("target"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("widx"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 8]
                    ]
                ],
                vec![sym("if"), vec![sym("<"), sym("widx"), 0], vec![sym("ret")]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("warr"),
                            sym("i64"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_workers_ptr"]],
                                0
                            ]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("warr"), 0], vec![sym("ret")]],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("target"), 64]],
                            vec![sym("w"), sym("i64"), 0],
                            vec![sym("need_wake"), sym("i64"), 0],
                            vec![sym("pushed"), sym("i64"), 0],
                            vec![sym("marked"), sym("i64"), 0]
                        ],
                        vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 88], 0],
                            vec![
                                sym("progn"),
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 192, 2],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("tc"),
                                            sym("i64"),
                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 32]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("tc"), 0],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("job"),
                                                    sym("i64"),
                                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122984]], 0]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("job"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("child_pid"),
                                                            sym("i64"),
                                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 120]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">"), sym("child_pid"), 1],
                                                        vec![sym("sys-void"), sym("kill"), sym("child_pid"), 9]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("marked"), 1],
                                vec![
                                    sym("set!"),
                                    sym("widx"),
                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 8]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("widx"), 0],
                                    vec![
                                        sym("while"),
                                        vec![sym("=="), 1, 1],
                                        vec![sym("set!"), sym("w"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("widx"), 192]]],
                                        vec![sym("call-void"), "rt_spin_lock", sym("w")],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("widx2"),
                                                    sym("i64"),
                                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 8]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("widx2"), sym("widx")],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 16], 4],
                                                        vec![
                                                            sym("let-mv"),
                                                            vec![vec![sym("_old_fe"), sym("i64")], vec![sym("fe_ok"), sym("b1")]],
                                                            vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 16, 4, 0],
                                                            vec![
                                                                sym("if"),
                                                                sym("fe_ok"),
                                                                vec![
                                                                    sym("progn"),
                                                                    vec![sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("target")],
                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 128, 0],
                                                                    vec![sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("target")],
                                                                    vec![sym("set!"), sym("pushed"), 1],
                                                                    vec![sym("set!"), sym("need_wake"), vec![sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                                                    vec![sym("break")]
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("call-void"), "rt_spin_unlock", sym("w")],
                                                    vec![sym("set!"), sym("widx"), sym("widx2")],
                                                    vec![sym("if"), vec![sym("<"), sym("widx"), 0], vec![sym("break")]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("need_wake"), 0],
                            vec![sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("need_wake")],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("pushed"), 0],
                                vec![sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("marked"), 0],
                            vec![sym("call-void"), "rt_acr_reactor_cancel_actor", sym("target")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_otp_deliver_exit_sym",
            vec![
                vec![sym("dst_act"), sym("i64")],
                vec![sym("raw_pid"), sym("i64")],
                vec![sym("kind"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("enc"), sym("i64"), vec![sym("call"), "rt_w2p_msg_alloc", 0]]],
                vec![sym("if"), vec![sym("=="), sym("enc"), 0], vec![sym("ret")]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("enc"), 24]]],
                        vec![sym("plen"), sym("i64"), 33]
                    ],
                    vec![sym("store"), sym("i8"), sym("p"), 0, vec![sym("trunc"), sym("i8"), 5]],
                    vec![sym("store"), sym("i8"), sym("p"), 1, vec![sym("trunc"), sym("i8"), 4]],
                    vec![sym("store"), sym("i32"), sym("p"), 2, vec![sym("trunc"), sym("i32"), 4]],
                    vec![sym("store"), sym("i8"), sym("p"), 6, vec![sym("trunc"), sym("i8"), 101]],
                    vec![sym("store"), sym("i8"), sym("p"), 7, vec![sym("trunc"), sym("i8"), 120]],
                    vec![sym("store"), sym("i8"), sym("p"), 8, vec![sym("trunc"), sym("i8"), 105]],
                    vec![sym("store"), sym("i8"), sym("p"), 9, vec![sym("trunc"), sym("i8"), 116]],
                    vec![sym("store"), sym("i8"), sym("p"), 10, vec![sym("trunc"), sym("i8"), 5]],
                    vec![sym("store"), sym("i8"), sym("p"), 11, vec![sym("trunc"), sym("i8"), 8]],
                    vec![sym("store"), sym("i64"), sym("p"), 12, sym("raw_pid")],
                    vec![sym("store"), sym("i8"), sym("p"), 20, vec![sym("trunc"), sym("i8"), 5]],
                    vec![sym("store"), sym("i8"), sym("p"), 21, vec![sym("trunc"), sym("i8"), 4]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("kind"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i32"), sym("p"), 22, vec![sym("trunc"), sym("i32"), 6]],
                            vec![sym("store"), sym("i8"), sym("p"), 26, vec![sym("trunc"), sym("i8"), 110]],
                            vec![sym("store"), sym("i8"), sym("p"), 27, vec![sym("trunc"), sym("i8"), 111]],
                            vec![sym("store"), sym("i8"), sym("p"), 28, vec![sym("trunc"), sym("i8"), 114]],
                            vec![sym("store"), sym("i8"), sym("p"), 29, vec![sym("trunc"), sym("i8"), 109]],
                            vec![sym("store"), sym("i8"), sym("p"), 30, vec![sym("trunc"), sym("i8"), 97]],
                            vec![sym("store"), sym("i8"), sym("p"), 31, vec![sym("trunc"), sym("i8"), 108]],
                            vec![sym("store"), sym("i8"), sym("p"), 32, vec![sym("trunc"), sym("i8"), 0]],
                            vec![sym("set!"), sym("plen"), 33]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("kind"), 3],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i32"), sym("p"), 22, vec![sym("trunc"), sym("i32"), 6]],
                                vec![sym("store"), sym("i8"), sym("p"), 26, vec![sym("trunc"), sym("i8"), 110]],
                                vec![sym("store"), sym("i8"), sym("p"), 27, vec![sym("trunc"), sym("i8"), 111]],
                                vec![sym("store"), sym("i8"), sym("p"), 28, vec![sym("trunc"), sym("i8"), 112]],
                                vec![sym("store"), sym("i8"), sym("p"), 29, vec![sym("trunc"), sym("i8"), 114]],
                                vec![sym("store"), sym("i8"), sym("p"), 30, vec![sym("trunc"), sym("i8"), 111]],
                                vec![sym("store"), sym("i8"), sym("p"), 31, vec![sym("trunc"), sym("i8"), 99]],
                                vec![sym("store"), sym("i8"), sym("p"), 32, vec![sym("trunc"), sym("i8"), 0]],
                                vec![sym("set!"), sym("plen"), 33]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i32"), sym("p"), 22, vec![sym("trunc"), sym("i32"), 5]],
                                vec![sym("store"), sym("i8"), sym("p"), 26, vec![sym("trunc"), sym("i8"), 101]],
                                vec![sym("store"), sym("i8"), sym("p"), 27, vec![sym("trunc"), sym("i8"), 114]],
                                vec![sym("store"), sym("i8"), sym("p"), 28, vec![sym("trunc"), sym("i8"), 114]],
                                vec![sym("store"), sym("i8"), sym("p"), 29, vec![sym("trunc"), sym("i8"), 111]],
                                vec![sym("store"), sym("i8"), sym("p"), 30, vec![sym("trunc"), sym("i8"), 114]],
                                vec![sym("store"), sym("i8"), sym("p"), 31, vec![sym("trunc"), sym("i8"), 0]],
                                vec![sym("set!"), sym("plen"), 32]
                            ]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("enc")], 16, sym("plen")],
                    vec![
                        sym("if"),
                        vec![sym("<="), vec![sym("call"), "rt_acr_deliver_msg", sym("dst_act"), sym("enc"), 0], 0],
                        vec![sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                    ]
                ]
            ]
        ]
    ]
}

/// Collect local link, unlink, liveness and trap-exit entry points.
// local
fn xa_acr_links_link_api() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_link",
            vec![vec![sym("target_pid_val"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 32],
            vec![
                sym("let"),
                vec![vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("target_pid_val")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 5]], 0],
                                248
                            ],
                            72
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_not_pid"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![sym("call-void"), "rt_w2p_enter_multicore"],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("self_act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                        vec![
                            sym("raw_pid"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("target_pid_val")], 5]],
                                8
                            ]
                        ],
                        vec![sym("dst_node"), sym("i64"), vec![sym("shr"), sym("raw_pid"), 32]],
                        vec![sym("dst_local"), sym("i64"), vec![sym("and"), sym("raw_pid"), 4294967295]],
                        vec![
                            sym("my_node"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("dst_node"), sym("my_node")],
                            vec![sym("=="), sym("dst_node"), 0]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("target"), sym("i64"), vec![sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("target"), sym("self_act")],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_acr_desc_release", sym("target")],
                                    vec![sym("ret"), vec![sym("true")]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("target"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("n1"), sym("i64"), vec![sym("call"), "rt_w2p_mon_alloc"]],
                                        vec![sym("n2"), sym("i64"), vec![sym("call"), "rt_w2p_mon_alloc"]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("=="), sym("n1"), 0], vec![sym("=="), sym("n2"), 0]],
                                        vec![
                                            sym("progn"),
                                            vec![sym("if"), vec![sym("!="), sym("n1"), 0], vec![sym("call-void"), "rt_w2p_mon_free", sym("n1")]],
                                            vec![sym("if"), vec![sym("!="), sym("n2"), 0], vec![sym("call-void"), "rt_w2p_mon_free", sym("n2")]],
                                            vec![sym("call-void"), "rt_acr_desc_release", sym("target")],
                                            vec![sym("call-void"), "rt_gc_oom"],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("lo"),
                                                sym("i64"),
                                                vec![sym("if"), vec![sym("u<"), sym("self_act"), sym("target")], sym("self_act"), sym("target")]
                                            ],
                                            vec![
                                                sym("hi"),
                                                sym("i64"),
                                                vec![sym("if"), vec![sym("u<"), sym("self_act"), sym("target")], sym("target"), sym("self_act")]
                                            ],
                                            vec![sym("lo_lk"), sym("i64"), vec![sym("+"), sym("lo"), 64]],
                                            vec![sym("hi_lk"), sym("i64"), vec![sym("+"), sym("hi"), 64]],
                                            vec![sym("linked"), sym("i64"), 0]
                                        ],
                                        vec![sym("call-void"), "rt_spin_lock", sym("lo_lk")],
                                        vec![sym("call-void"), "rt_spin_lock", sym("hi_lk")],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 88], 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("linked"), 1],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), vec![sym("call"), "rt_acr_otp_link_has_locked", sym("self_act"), sym("target")], 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("self_act")], 208, 1],
                                                        vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 208, 1],
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("n1")], 0, sym("target")],
                                                        vec![
                                                            sym("store"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), sym("n1")],
                                                            8,
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("self_act")], 176]
                                                        ],
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("self_act")], 176, sym("n1")],
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("n2")], 0, sym("self_act")],
                                                        vec![
                                                            sym("store"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), sym("n2")],
                                                            8,
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 176]
                                                        ],
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 176, sym("n2")],
                                                        vec![sym("set!"), sym("n1"), 0],
                                                        vec![sym("set!"), sym("n2"), 0]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_spin_unlock", sym("hi_lk")],
                                        vec![sym("call-void"), "rt_spin_unlock", sym("lo_lk")],
                                        vec![sym("if"), vec![sym("!="), sym("n1"), 0], vec![sym("call-void"), "rt_w2p_mon_free", sym("n1")]],
                                        vec![sym("if"), vec![sym("!="), sym("n2"), 0], vec![sym("call-void"), "rt_w2p_mon_free", sym("n2")]],
                                        vec![sym("call-void"), "rt_acr_desc_release", sym("target")],
                                        vec![sym("if"), vec![sym("!="), sym("linked"), 0], vec![sym("ret"), vec![sym("true")]]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("self_act")], 184], 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_acr_otp_deliver_exit_sym", sym("self_act"), sym("raw_pid"), 3],
                            vec![sym("ret"), vec![sym("true")]]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_noproc"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_unlink",
            vec![vec![sym("target_pid_val"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 32],
            vec![
                sym("let"),
                vec![vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("target_pid_val")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 5]], 0],
                                248
                            ],
                            72
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_not_pid"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![sym("call-void"), "rt_w2p_enter_multicore"],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("self_act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                        vec![
                            sym("raw_pid"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("target_pid_val")], 5]],
                                8
                            ]
                        ],
                        vec![sym("dst_node"), sym("i64"), vec![sym("shr"), sym("raw_pid"), 32]],
                        vec![sym("dst_local"), sym("i64"), vec![sym("and"), sym("raw_pid"), 4294967295]],
                        vec![
                            sym("my_node"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("dst_node"), sym("my_node")],
                            vec![sym("=="), sym("dst_node"), 0]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("target"), sym("i64"), vec![sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("target"), 0], vec![sym("!="), sym("target"), sym("self_act")]],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("lo"),
                                            sym("i64"),
                                            vec![sym("if"), vec![sym("u<"), sym("self_act"), sym("target")], sym("self_act"), sym("target")]
                                        ],
                                        vec![
                                            sym("hi"),
                                            sym("i64"),
                                            vec![sym("if"), vec![sym("u<"), sym("self_act"), sym("target")], sym("target"), sym("self_act")]
                                        ],
                                        vec![sym("lo_lk"), sym("i64"), vec![sym("+"), sym("lo"), 64]],
                                        vec![sym("hi_lk"), sym("i64"), vec![sym("+"), sym("hi"), 64]]
                                    ],
                                    vec![sym("call-void"), "rt_spin_lock", sym("lo_lk")],
                                    vec![sym("call-void"), "rt_spin_lock", sym("hi_lk")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("_r1"),
                                                sym("i64"),
                                                vec![sym("call"), "rt_acr_otp_link_remove_locked", sym("self_act"), sym("target")]
                                            ],
                                            vec![
                                                sym("_r2"),
                                                sym("i64"),
                                                vec![sym("call"), "rt_acr_otp_link_remove_locked", sym("target"), sym("self_act")]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_spin_unlock", sym("hi_lk")],
                                        vec![sym("call-void"), "rt_spin_unlock", sym("lo_lk")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("target"), 0],
                                vec![sym("call-void"), "rt_acr_desc_release", sym("target")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("target"), sym("self_act")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("self_act"), 64]],
                                        vec![sym("st"), sym("i64"), 0]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym("=="), 1, 1],
                                        vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                                        vec![
                                            sym("set!"),
                                            sym("st"),
                                            vec![sym("call"), "rt_acr_otp_link_remove_lid_locked", sym("self_act"), sym("dst_local")]
                                        ],
                                        vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                        vec![sym("if"), vec![sym("!="), sym("st"), 2], vec![sym("break")]],
                                        vec![sym("sys-void"), sym("sched_yield")]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("true")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_pid_alive",
            vec![vec![sym("target_pid_val"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 32],
            vec![
                sym("let"),
                vec![vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("target_pid_val")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 5]], 0],
                                248
                            ],
                            72
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_not_pid"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("raw_pid"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 5]], 8]
                        ],
                        vec![sym("dst_node"), sym("i64"), vec![sym("shr"), sym("raw_pid"), 32]],
                        vec![sym("dst_local"), sym("i64"), vec![sym("and"), sym("raw_pid"), 4294967295]],
                        vec![
                            sym("my_node"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("dst_node"), sym("my_node")],
                            vec![sym("!="), sym("dst_node"), 0]
                        ],
                        vec![sym("ret"), vec![sym("true")]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("lf"), sym("i64"), vec![sym("call"), "rt_acr_tbl_alive_lf", sym("dst_local")]]],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("lf"), 0],
                            vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("lf"), 0], vec![sym("true")], vec![None]]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("target"), sym("i64"), vec![sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]],
                        vec![sym("if"), vec![sym("=="), sym("target"), 0], vec![sym("ret"), vec![None]]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("live"),
                                    sym("i64"),
                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 88]
                                ]
                            ],
                            vec![sym("call-void"), "rt_acr_desc_release", sym("target")],
                            vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("live"), 0], vec![sym("true")], vec![None]]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_trap_exit",
            vec![vec![sym("flag_val"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("self_act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![
                        sym("new_f"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("flag_val")], 7], 0, 1]
                    ],
                    vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("self_act"), 64]],
                    vec![sym("prev"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                vec![
                    sym("set!"),
                    sym("prev"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("self_act")], 184]
                ],
                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("self_act")], 184, sym("new_f")],
                vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("prev"), 0], vec![sym("true")], vec![None]]]
            ]
        ]
    ]
}

/// Collect the explicit exit-signal entry point and the reaper propagation hook.
// local
fn xa_acr_links_exit_propagation() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_exit_signal",
            vec![vec![sym("target_pid_val"), sym("val")], vec![sym("reason_val"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 32],
            vec![
                sym("let"),
                vec![vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("target_pid_val")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 5],
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("wp"), 5]], 0],
                                248
                            ],
                            72
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_not_pid"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![sym("call-void"), "rt_w2p_enter_multicore"],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("pid_keep"), sym("val"), sym("target_pid_val")],
                        vec![sym("reason_keep"), sym("val"), sym("reason_val")],
                        vec![
                            sym("kill_sym"),
                            sym("val"),
                            vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_kill"]]
                        ],
                        vec![
                            sym("norm_sym"),
                            sym("val"),
                            vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_normal"]]
                        ],
                        vec![
                            sym("is_kill"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("val->i64"), sym("reason_keep")], vec![sym("val->i64"), sym("kill_sym")]],
                                1,
                                0
                            ]
                        ],
                        vec![
                            sym("is_norm"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("val->i64"), sym("reason_keep")], vec![sym("val->i64"), sym("norm_sym")]],
                                1,
                                0
                            ]
                        ],
                        vec![
                            sym("raw_pid"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("pid_keep")], 5]],
                                8
                            ]
                        ],
                        vec![sym("dst_node"), sym("i64"), vec![sym("shr"), sym("raw_pid"), 32]],
                        vec![sym("dst_local"), sym("i64"), vec![sym("and"), sym("raw_pid"), 4294967295]],
                        vec![
                            sym("my_node"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("self_act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("dst_node"), sym("my_node")],
                                vec![sym("!="), sym("dst_node"), 0]
                            ],
                            vec![sym("ret"), vec![sym("true")]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("target"), sym("i64"), vec![sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]],
                            vec![sym("if"), vec![sym("=="), sym("target"), 0], vec![sym("ret"), vec![sym("true")]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("is_kill"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("=="), sym("target"), sym("self_act")],
                                            vec![sym(">="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 8], 0]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_acr_desc_release", sym("target")],
                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_killed"]],
                                            vec![sym("ret"), vec![sym("true")]]
                                        ]
                                    ],
                                    vec![sym("call-void"), "rt_acr_otp_force_exit", sym("target")],
                                    vec![sym("call-void"), "rt_acr_desc_release", sym("target")],
                                    vec![sym("ret"), vec![sym("true")]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("trap"),
                                        sym("i64"),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 184]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("trap"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("is_norm"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("=="), sym("target"), sym("self_act")],
                                                        vec![sym(">="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 8], 0]
                                                    ],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("call-void"), "rt_acr_desc_release", sym("target")],
                                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_killed"]],
                                                        vec![sym("ret"), vec![sym("true")]]
                                                    ]
                                                ],
                                                vec![sym("call-void"), "rt_acr_otp_force_exit", sym("target")]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_acr_desc_release", sym("target")],
                                        vec![sym("ret"), vec![sym("true")]]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_acr_desc_release", sym("target")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("sender_pid"), sym("val"), vec![sym("call"), "rt_acr_self"]],
                                    vec![
                                        sym("exit_sym"),
                                        sym("val"),
                                        vec![sym("call"), "rt_b_string_to_symbol", vec![sym("data"), "acr_d_sym_exit"]]
                                    ],
                                    vec![sym("tail1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("reason_keep"), vec![None]]],
                                    vec![sym("tail2"), sym("val"), vec![sym("call"), "rt_b_cons", sym("sender_pid"), sym("tail1")]],
                                    vec![sym("msg_val"), sym("val"), vec![sym("call"), "rt_b_cons", sym("exit_sym"), sym("tail2")]],
                                    vec![sym("enc"), sym("i64"), vec![sym("call"), "rt_wire_encode", sym("msg_val"), 256]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("enc"), 0],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("dst"), sym("i64"), vec![sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]],
                                            vec![sym("delivered"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("dst"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("dst")], 184], 0],
                                                    vec![
                                                        sym("set!"),
                                                        sym("delivered"),
                                                        vec![sym("call"), "rt_acr_deliver_msg", sym("dst"), sym("enc"), 0]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("is_norm"), 0],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("=="), sym("dst"), sym("self_act")],
                                                                vec![sym(">="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("dst")], 8], 0]
                                                            ],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                                                                vec![sym("set!"), sym("enc"), 0],
                                                                vec![sym("call-void"), "rt_acr_desc_release", sym("dst")],
                                                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_killed"]],
                                                                vec![sym("ret"), vec![sym("true")]]
                                                            ],
                                                            vec![sym("call-void"), "rt_acr_otp_force_exit", sym("dst")]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("call-void"), "rt_acr_desc_release", sym("dst")]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym("!="), sym("enc"), 0], vec![sym("<="), sym("delivered"), 0]],
                                            vec![sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                                        ]
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("true")]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_propagate_links",
            vec![vec![sym("dying_act"), sym("i64")], vec![sym("is_err"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("dying_act"), 64]],
                    vec![sym("links"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                vec![
                    sym("set!"),
                    sym("links"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dying_act")], 176]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("dying_act")], 176, 0],
                vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                vec![sym("if"), vec![sym("=="), sym("links"), 0], vec![sym("ret")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("nid"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                        ],
                        vec![
                            sym("lid"),
                            sym("i64"),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dying_act")], 0],
                                4294967295
                            ]
                        ],
                        vec![sym("raw_pid"), sym("i64"), vec![sym("or"), vec![sym("shl"), sym("nid"), 32], sym("lid")]],
                        vec![sym("cur"), sym("i64"), sym("links")]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("peer"),
                                    sym("i64"),
                                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0], -2]
                                ],
                                vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8]]
                            ],
                            vec![sym("call-void"), "rt_w2p_mon_free", sym("cur")],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("peer"), 0], vec![sym("!="), sym("peer"), sym("dying_act")]],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("plk"), sym("i64"), vec![sym("+"), sym("peer"), 64]],
                                        vec![sym("marked"), sym("i64"), 0],
                                        vec![sym("palive"), sym("i64"), 0],
                                        vec![sym("ptrap"), sym("i64"), 0]
                                    ],
                                    vec![sym("call-void"), "rt_spin_lock", sym("plk")],
                                    vec![
                                        sym("set!"),
                                        sym("marked"),
                                        vec![sym("call"), "rt_acr_otp_link_mark_locked", sym("peer"), sym("dying_act")]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("palive"),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 88]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("ptrap"),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 184]
                                    ],
                                    vec![sym("call-void"), "rt_spin_unlock", sym("plk")],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("marked"), 0], vec![sym("!="), sym("palive"), 0]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("ptrap"), 0],
                                            vec![
                                                sym("call-void"),
                                                "rt_acr_otp_deliver_exit_sym",
                                                sym("peer"),
                                                sym("raw_pid"),
                                                vec![sym("if"), vec![sym("=="), sym("is_err"), 0], 0, 1]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("is_err"), 0],
                                                vec![sym("call-void"), "rt_acr_otp_force_exit", sym("peer")]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("marked"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_spin_lock", sym("plk")],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("_r"),
                                                        sym("i64"),
                                                        vec![sym("call"), "rt_acr_otp_link_unmark_locked", sym("peer"), sym("dying_act")]
                                                    ]
                                                ],
                                                vec![sym("call-void"), "rt_spin_unlock", sym("plk")]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_acr_desc_release", sym("peer")],
                            vec![sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Collect connection lifecycle and outgoing remote-monitor bookkeeping routines.
// local
fn xa_acr_links_remote_monitor_nodes() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_conn_alloc",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_conn_fl_lock"]],
                    vec![sym("fl"), sym("i64"), vec![sym("sym-addr"), "acr_conn_fl_head"]],
                    vec![sym("n"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![sym("set!"), sym("n"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fl")], 0]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("n"), 0],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("fl")],
                        0,
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("n")], 0]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("n"), 0],
                    vec![sym("set!"), sym("n"), vec![sym("call"), "rt_perm_alloc_try", 48]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("n"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("np"), sym("ptr"), vec![sym("i64->ptr"), sym("n")]]],
                        vec![sym("store"), sym("i64"), sym("np"), 0, 0],
                        vec![sym("store-rel"), sym("i64"), sym("np"), 8, -1],
                        vec![sym("store-rel"), sym("i64"), sym("np"), 16, 1],
                        vec![sym("store"), sym("i64"), sym("np"), 24, -1],
                        vec![sym("store"), sym("i64"), sym("np"), 32, 0],
                        vec![sym("store"), sym("i64"), sym("np"), 40, 0]
                    ]
                ],
                vec![sym("ret"), sym("n")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_conn_release",
            vec![vec![sym("conn"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("conn"), 0], vec![sym("ret")]],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("prev"),
                        sym("i64"),
                        vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("conn")], 16, -1]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("prev"), 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_conn_fl_lock"]],
                            vec![sym("fl"), sym("i64"), vec![sym("sym-addr"), "acr_conn_fl_head"]]
                        ],
                        vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("conn")],
                            0,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fl")], 0]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fl")], 0, sym("conn")],
                        vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_conn_close",
            vec![vec![sym("conn"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("conn"), 0], vec![sym("ret")]],
            vec![
                sym("let"),
                vec![vec![sym("old_fd"), sym("i64"), -1]],
                vec![sym("call-void"), "rt_spin_lock", sym("conn")],
                vec![
                    sym("set!"),
                    sym("old_fd"),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("conn")], 8]
                ],
                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("conn")], 8, -1],
                vec![sym("call-void"), "rt_spin_unlock", sym("conn")],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("old_fd"), 0],
                    vec![sym("sys-void"), sym("close"), sym("old_fd")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_rmon_alloc",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_rmon_fl_lock"]],
                    vec![sym("fl"), sym("i64"), vec![sym("sym-addr"), "acr_rmon_fl_head"]],
                    vec![sym("n"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![sym("set!"), sym("n"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fl")], 0]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("n"), 0],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("fl")],
                        0,
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("n")], 0]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("n"), 0],
                    vec![sym("set!"), sym("n"), vec![sym("call"), "rt_perm_alloc_try", 64]]
                ],
                vec![sym("ret"), sym("n")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_rmon_free",
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("n"), 0], vec![sym("ret")]],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_rmon_fl_lock"]],
                    vec![sym("fl"), sym("i64"), vec![sym("sym-addr"), "acr_rmon_fl_head"]]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("n")],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fl")], 0]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fl")], 0, sym("n")],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_rmon_add",
            vec![
                vec![sym("ref"), sym("i64")],
                vec![sym("watcher_node"), sym("i64")],
                vec![sym("watcher_lid"), sym("i64")],
                vec![sym("remote_pid"), sym("i64")],
                vec![sym("target_node"), sym("i64")],
                vec![sym("conn_gen"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("n"), sym("i64"), vec![sym("call"), "rt_acr_rmon_alloc"]]],
                vec![sym("if"), vec![sym("=="), sym("n"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_rmon_lock"]],
                        vec![sym("hd"), sym("i64"), vec![sym("sym-addr"), "acr_rmon_head"]]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("n")], 8, sym("ref")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("n")], 16, sym("watcher_lid")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("n")], 24, sym("remote_pid")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("n")], 32, sym("target_node")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("n")], 40, sym("conn_gen")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("n")], 48, sym("watcher_node")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("n")], 56, 0],
                    vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("n")],
                        0,
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0]
                    ],
                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0, sym("n")],
                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                    vec![sym("ret"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_rmon_take_node",
            vec![vec![sym("ref"), sym("i64")], vec![sym("req_owner"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_rmon_lock"]],
                    vec![sym("hd"), sym("i64"), vec![sym("sym-addr"), "acr_rmon_head"]],
                    vec![sym("node"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0]],
                        vec![sym("prev"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8], sym("ref")],
                                    vec![
                                        sym("or"),
                                        vec![sym("=="), sym("req_owner"), 0],
                                        vec![
                                            sym("=="),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16],
                                            sym("req_owner")
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("prev"), 0],
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0, sym("nxt")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                    ],
                                    vec![sym("set!"), sym("node"), sym("cur")],
                                    vec![sym("break")]
                                ]
                            ],
                            vec![sym("set!"), sym("prev"), sym("cur")],
                            vec![sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                vec![sym("ret"), sym("node")]
            ]
        ]
    ]
}

/// Collect the encoding and authenticated delivery routines for remote DOWN messages.
// local
fn xa_acr_links_remote_monitor_delivery() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_deliver_rmon_down",
            vec![
                vec![sym("dst_act"), sym("i64")],
                vec![sym("ref"), sym("i64")],
                vec![sym("remote_pid"), sym("i64")],
                vec![sym("reason_code"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("enc"), sym("i64"), vec![sym("call"), "rt_w2p_msg_alloc", 0]]],
                vec![sym("if"), vec![sym("=="), sym("enc"), 0], vec![sym("ret")]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("enc"), 24]]],
                        vec![sym("plen"), sym("i64"), 44]
                    ],
                    vec![sym("store"), sym("i8"), sym("p"), 0, vec![sym("trunc"), sym("i8"), 5]],
                    vec![sym("store"), sym("i8"), sym("p"), 1, vec![sym("trunc"), sym("i8"), 4]],
                    vec![sym("store"), sym("i32"), sym("p"), 2, vec![sym("trunc"), sym("i32"), 5]],
                    vec![sym("store"), sym("i8"), sym("p"), 6, vec![sym("trunc"), sym("i8"), 58]],
                    vec![sym("store"), sym("i8"), sym("p"), 7, vec![sym("trunc"), sym("i8"), 100]],
                    vec![sym("store"), sym("i8"), sym("p"), 8, vec![sym("trunc"), sym("i8"), 111]],
                    vec![sym("store"), sym("i8"), sym("p"), 9, vec![sym("trunc"), sym("i8"), 119]],
                    vec![sym("store"), sym("i8"), sym("p"), 10, vec![sym("trunc"), sym("i8"), 110]],
                    vec![sym("store"), sym("i8"), sym("p"), 11, vec![sym("trunc"), sym("i8"), 5]],
                    vec![sym("store"), sym("i8"), sym("p"), 12, vec![sym("trunc"), sym("i8"), 1]],
                    vec![sym("store"), sym("i64"), sym("p"), 13, sym("ref")],
                    vec![sym("store"), sym("i8"), sym("p"), 21, vec![sym("trunc"), sym("i8"), 5]],
                    vec![sym("store"), sym("i8"), sym("p"), 22, vec![sym("trunc"), sym("i8"), 8]],
                    vec![sym("store"), sym("i64"), sym("p"), 23, sym("remote_pid")],
                    vec![sym("store"), sym("i8"), sym("p"), 31, vec![sym("trunc"), sym("i8"), 5]],
                    vec![sym("store"), sym("i8"), sym("p"), 32, vec![sym("trunc"), sym("i8"), 4]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("reason_code"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i32"), sym("p"), 33, vec![sym("trunc"), sym("i32"), 6]],
                            vec![sym("store"), sym("i8"), sym("p"), 37, vec![sym("trunc"), sym("i8"), 110]],
                            vec![sym("store"), sym("i8"), sym("p"), 38, vec![sym("trunc"), sym("i8"), 111]],
                            vec![sym("store"), sym("i8"), sym("p"), 39, vec![sym("trunc"), sym("i8"), 114]],
                            vec![sym("store"), sym("i8"), sym("p"), 40, vec![sym("trunc"), sym("i8"), 109]],
                            vec![sym("store"), sym("i8"), sym("p"), 41, vec![sym("trunc"), sym("i8"), 97]],
                            vec![sym("store"), sym("i8"), sym("p"), 42, vec![sym("trunc"), sym("i8"), 108]],
                            vec![sym("store"), sym("i8"), sym("p"), 43, vec![sym("trunc"), sym("i8"), 0]],
                            vec![sym("set!"), sym("plen"), 44]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("reason_code"), 1],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i32"), sym("p"), 33, vec![sym("trunc"), sym("i32"), 5]],
                                vec![sym("store"), sym("i8"), sym("p"), 37, vec![sym("trunc"), sym("i8"), 101]],
                                vec![sym("store"), sym("i8"), sym("p"), 38, vec![sym("trunc"), sym("i8"), 114]],
                                vec![sym("store"), sym("i8"), sym("p"), 39, vec![sym("trunc"), sym("i8"), 114]],
                                vec![sym("store"), sym("i8"), sym("p"), 40, vec![sym("trunc"), sym("i8"), 111]],
                                vec![sym("store"), sym("i8"), sym("p"), 41, vec![sym("trunc"), sym("i8"), 114]],
                                vec![sym("store"), sym("i8"), sym("p"), 42, vec![sym("trunc"), sym("i8"), 0]],
                                vec![sym("set!"), sym("plen"), 43]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("reason_code"), 2],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i32"), sym("p"), 33, vec![sym("trunc"), sym("i32"), 6]],
                                    vec![sym("store"), sym("i8"), sym("p"), 37, vec![sym("trunc"), sym("i8"), 110]],
                                    vec![sym("store"), sym("i8"), sym("p"), 38, vec![sym("trunc"), sym("i8"), 111]],
                                    vec![sym("store"), sym("i8"), sym("p"), 39, vec![sym("trunc"), sym("i8"), 112]],
                                    vec![sym("store"), sym("i8"), sym("p"), 40, vec![sym("trunc"), sym("i8"), 114]],
                                    vec![sym("store"), sym("i8"), sym("p"), 41, vec![sym("trunc"), sym("i8"), 111]],
                                    vec![sym("store"), sym("i8"), sym("p"), 42, vec![sym("trunc"), sym("i8"), 99]],
                                    vec![sym("store"), sym("i8"), sym("p"), 43, vec![sym("trunc"), sym("i8"), 0]],
                                    vec![sym("set!"), sym("plen"), 44]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i32"), sym("p"), 33, vec![sym("trunc"), sym("i32"), 13]],
                                    vec![sym("store"), sym("i8"), sym("p"), 37, vec![sym("trunc"), sym("i8"), 58]],
                                    vec![sym("store"), sym("i8"), sym("p"), 38, vec![sym("trunc"), sym("i8"), 110]],
                                    vec![sym("store"), sym("i8"), sym("p"), 39, vec![sym("trunc"), sym("i8"), 111]],
                                    vec![sym("store"), sym("i8"), sym("p"), 40, vec![sym("trunc"), sym("i8"), 99]],
                                    vec![sym("store"), sym("i8"), sym("p"), 41, vec![sym("trunc"), sym("i8"), 111]],
                                    vec![sym("store"), sym("i8"), sym("p"), 42, vec![sym("trunc"), sym("i8"), 110]],
                                    vec![sym("store"), sym("i8"), sym("p"), 43, vec![sym("trunc"), sym("i8"), 110]],
                                    vec![sym("store"), sym("i8"), sym("p"), 44, vec![sym("trunc"), sym("i8"), 101]],
                                    vec![sym("store"), sym("i8"), sym("p"), 45, vec![sym("trunc"), sym("i8"), 99]],
                                    vec![sym("store"), sym("i8"), sym("p"), 46, vec![sym("trunc"), sym("i8"), 116]],
                                    vec![sym("store"), sym("i8"), sym("p"), 47, vec![sym("trunc"), sym("i8"), 105]],
                                    vec![sym("store"), sym("i8"), sym("p"), 48, vec![sym("trunc"), sym("i8"), 111]],
                                    vec![sym("store"), sym("i8"), sym("p"), 49, vec![sym("trunc"), sym("i8"), 110]],
                                    vec![sym("store"), sym("i8"), sym("p"), 50, vec![sym("trunc"), sym("i8"), 0]],
                                    vec![sym("set!"), sym("plen"), 51]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("enc")], 16, sym("plen")],
                    vec![
                        sym("if"),
                        vec![sym("<="), vec![sym("call"), "rt_acr_deliver_msg", sym("dst_act"), sym("enc"), 0], 0],
                        vec![sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_rmon_handle_down",
            vec![
                vec![sym("peer_node"), sym("i64")],
                vec![sym("conn_gen"), sym("i64")],
                vec![sym("ref"), sym("i64")],
                vec![sym("remote_pid"), sym("i64")],
                vec![sym("reason_code"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("<"), sym("reason_code"), 0],
                    vec![sym(">"), sym("reason_code"), 3],
                    vec![sym("!="), vec![sym("shr"), sym("remote_pid"), 32], sym("peer_node")]
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_rmon_lock"]],
                    vec![sym("hd"), sym("i64"), vec![sym("sym-addr"), "acr_rmon_head"]],
                    vec![sym("wl"), sym("i64"), 0],
                    vec![sym("node"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0]],
                        vec![sym("prev"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                                vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("cp"), 8], sym("ref")],
                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("cp"), 24], sym("remote_pid")],
                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("cp"), 32], sym("peer_node")],
                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("cp"), 40], sym("conn_gen")]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("prev"), 0],
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0, sym("nxt")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                    ],
                                    vec![sym("set!"), sym("wl"), vec![sym("load"), sym("i64"), sym("cp"), 16]],
                                    vec![sym("set!"), sym("node"), sym("cur")],
                                    vec![sym("break")]
                                ]
                            ],
                            vec![sym("set!"), sym("prev"), sym("cur")],
                            vec![sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("node"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_rmon_free", sym("node")],
                        vec![
                            sym("let"),
                            vec![vec![sym("wact"), sym("i64"), vec![sym("call"), "rt_acr_tbl_lookup", sym("wl")]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("wact"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("call-void"),
                                        "rt_acr_deliver_rmon_down",
                                        sym("wact"),
                                        sym("ref"),
                                        sym("remote_pid"),
                                        sym("reason_code")
                                    ],
                                    vec![sym("call-void"), "rt_acr_desc_release", sym("wact")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Collect generation-scoped remote-monitor cleanup and incoming watcher allocation.
// local
fn xa_acr_links_remote_monitor_cleanup() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_rmon_flush_node_gen",
            vec![vec![sym("peer_node"), sym("i64")], vec![sym("conn_gen"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_rmon_head"]], 0],
                    0
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_rmon_lock"]],
                    vec![sym("hd"), sym("i64"), vec![sym("sym-addr"), "acr_rmon_head"]],
                    vec![sym("detached"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0]],
                        vec![sym("prev"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![
                                        sym("=="),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 32],
                                        sym("peer_node")
                                    ],
                                    vec![
                                        sym("=="),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 40],
                                        sym("conn_gen")
                                    ]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("prev"), 0],
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0, sym("nxt")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, sym("detached")],
                                    vec![sym("set!"), sym("detached"), sym("cur")]
                                ],
                                vec![sym("set!"), sym("prev"), sym("cur")]
                            ],
                            vec![sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                vec![
                    sym("let"),
                    vec![vec![sym("c"), sym("i64"), sym("detached")]],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("c"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 0]],
                                vec![sym("ref"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 8]],
                                vec![sym("wl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 16]],
                                vec![sym("rp"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 24]]
                            ],
                            vec![sym("call-void"), "rt_acr_rmon_free", sym("c")],
                            vec![
                                sym("let"),
                                vec![vec![sym("wact"), sym("i64"), vec![sym("call"), "rt_acr_tbl_lookup", sym("wl")]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("wact"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_acr_deliver_rmon_down", sym("wact"), sym("ref"), sym("rp"), 3],
                                        vec![sym("call-void"), "rt_acr_desc_release", sym("wact")]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("c"), sym("nxt")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_rmon_purge_watcher",
            vec![vec![sym("watcher_lid"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_rmon_lock"]],
                    vec![sym("hd"), sym("i64"), vec![sym("sym-addr"), "acr_rmon_head"]],
                    vec![sym("detached"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0]],
                        vec![sym("prev"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16],
                                    sym("watcher_lid")
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("prev"), 0],
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("hd")], 0, sym("nxt")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, sym("detached")],
                                    vec![sym("set!"), sym("detached"), sym("cur")]
                                ],
                                vec![sym("set!"), sym("prev"), sym("cur")]
                            ],
                            vec![sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                vec![
                    sym("let"),
                    vec![vec![sym("c"), sym("i64"), sym("detached")]],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("c"), 0],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), sym("c")]],
                                vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), sym("cp"), 0]],
                                vec![sym("ref"), sym("i64"), vec![sym("load"), sym("i64"), sym("cp"), 8]],
                                vec![sym("rp"), sym("i64"), vec![sym("load"), sym("i64"), sym("cp"), 24]],
                                vec![sym("tn"), sym("i64"), vec![sym("load"), sym("i64"), sym("cp"), 32]],
                                vec![sym("cgen"), sym("i64"), vec![sym("load"), sym("i64"), sym("cp"), 40]],
                                vec![sym("wn"), sym("i64"), vec![sym("load"), sym("i64"), sym("cp"), 48]]
                            ],
                            vec![sym("call-void"), "rt_acr_rmon_free", sym("c")],
                            vec![
                                sym("call-void"),
                                "rt_acr_node_send_demon_async",
                                sym("rp"),
                                sym("tn"),
                                sym("wn"),
                                sym("watcher_lid"),
                                sym("ref"),
                                sym("cgen")
                            ],
                            vec![sym("set!"), sym("c"), sym("nxt")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_rwatch_alloc",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_rwatch_fl_lock"]],
                    vec![sym("fl"), sym("i64"), vec![sym("sym-addr"), "acr_rwatch_fl_head"]],
                    vec![sym("n"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![sym("set!"), sym("n"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fl")], 0]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("n"), 0],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("fl")],
                        0,
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("n")], 0]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("n"), 0],
                    vec![sym("set!"), sym("n"), vec![sym("call"), "rt_perm_alloc_try", 64]]
                ],
                vec![sym("ret"), sym("n")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_rwatch_free",
            vec![vec![sym("n"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("n"), 0], vec![sym("ret")]],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_rwatch_fl_lock"]],
                    vec![sym("fl"), sym("i64"), vec![sym("sym-addr"), "acr_rwatch_fl_head"]]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("n")],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fl")], 0]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fl")], 0, sym("n")],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ]
    ]
}

/// Collect the operations that attach, remove and purge incoming watchers.
// local
fn xa_acr_links_remote_watcher_registry() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_rwatch_attach",
            vec![
                vec![sym("target_lid"), sym("i64")],
                vec![sym("remote_pid"), sym("i64")],
                vec![sym("watcher_node"), sym("i64")],
                vec![sym("watcher_lid"), sym("i64")],
                vec![sym("ref"), sym("i64")],
                vec![sym("conn"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("conn"), 0], vec![sym("ret"), -1]],
            vec![
                sym("let"),
                vec![vec![sym("target"), sym("i64"), vec![sym("call"), "rt_acr_tbl_lookup", sym("target_lid")]]],
                vec![sym("if"), vec![sym("=="), sym("target"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let"),
                    vec![vec![sym("rn"), sym("i64"), vec![sym("call"), "rt_acr_rwatch_alloc"]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("rn"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_acr_desc_release", sym("target")],
                            vec![sym("ret"), -1]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("target"), 64]],
                            vec![sym("status"), sym("i64"), 0]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("rn")], 8, sym("target_lid")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("rn")], 16, sym("remote_pid")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("rn")], 24, sym("watcher_node")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("rn")], 32, sym("watcher_lid")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("rn")], 40, sym("ref")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("rn")], 48, sym("conn")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("rn")], 56, 0],
                        vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 88], 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("rlk"), sym("i64"), vec![sym("sym-addr"), "acr_rwatch_lock"]],
                                    vec![sym("rhd"), sym("i64"), vec![sym("sym-addr"), "acr_rwatch_head"]],
                                    vec![sym("dup"), sym("i64"), 0]
                                ],
                                vec![sym("call-void"), "rt_spin_lock", sym("rlk")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("rhd")], 0]]],
                                    vec![
                                        sym("while"),
                                        vec![sym("!="), sym("cur"), 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("cp"), 24], sym("watcher_node")],
                                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("cp"), 32], sym("watcher_lid")],
                                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("cp"), 40], sym("ref")]
                                                ],
                                                vec![sym("progn"), vec![sym("set!"), sym("dup"), 1], vec![sym("break")]]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("dup"), 0],
                                    vec![sym("set!"), sym("status"), 2],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("gcnt"),
                                                sym("i64"),
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_rwatch_cnt"]], 0]
                                            ],
                                            vec![sym("ccnt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("conn")], 32]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("or"), vec![sym(">="), sym("ccnt"), 4096], vec![sym(">="), sym("gcnt"), 16384]],
                                            vec![sym("set!"), sym("status"), -1],
                                            vec![
                                                sym("progn"),
                                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("conn")], 16, 1],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("conn")],
                                                    32,
                                                    vec![sym("+"), sym("ccnt"), 1]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("rn")],
                                                    0,
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("rhd")], 0]
                                                ],
                                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("rhd")], 0, sym("rn")],
                                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_rwatch_cnt"]], 0, 1],
                                                vec![sym("set!"), sym("status"), 1]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_spin_unlock", sym("rlk")]
                            ]
                        ],
                        vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                        vec![sym("call-void"), "rt_acr_desc_release", sym("target")],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("status"), 1],
                            vec![sym("call-void"), "rt_acr_rwatch_free", sym("rn")]
                        ],
                        vec![sym("ret"), sym("status")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_rwatch_remove",
            vec![
                vec![sym("conn"), sym("i64")],
                vec![sym("target_lid"), sym("i64")],
                vec![sym("watcher_node"), sym("i64")],
                vec![sym("watcher_lid"), sym("i64")],
                vec![sym("ref"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("=="), sym("conn"), 0],
                    vec![
                        sym("=="),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_rwatch_cnt"]], 0],
                        0
                    ]
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("rlk"), sym("i64"), vec![sym("sym-addr"), "acr_rwatch_lock"]],
                    vec![sym("rhd"), sym("i64"), vec![sym("sym-addr"), "acr_rwatch_head"]],
                    vec![sym("found"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("rlk")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("rhd")], 0]],
                        vec![sym("prev"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                                vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), sym("cur")]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("cp"), 48], sym("conn")],
                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("cp"), 8], sym("target_lid")],
                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("cp"), 24], sym("watcher_node")],
                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("cp"), 32], sym("watcher_lid")],
                                    vec![sym("=="), vec![sym("load"), sym("i64"), sym("cp"), 40], sym("ref")]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("prev"), 0],
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("rhd")], 0, sym("nxt")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("conn")],
                                        32,
                                        vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("conn")], 32], 1]
                                    ],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_rwatch_cnt"]], 0, -1],
                                    vec![sym("set!"), sym("found"), sym("cur")],
                                    vec![sym("break")]
                                ]
                            ],
                            vec![sym("set!"), sym("prev"), sym("cur")],
                            vec![sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("rlk")],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("found"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_rwatch_free", sym("found")],
                        vec![sym("call-void"), "rt_acr_conn_release", sym("conn")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_rwatch_purge_conn",
            vec![vec![sym("conn"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("=="), sym("conn"), 0],
                    vec![
                        sym("=="),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_rwatch_cnt"]], 0],
                        0
                    ]
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("rlk"), sym("i64"), vec![sym("sym-addr"), "acr_rwatch_lock"]],
                    vec![sym("rhd"), sym("i64"), vec![sym("sym-addr"), "acr_rwatch_head"]],
                    vec![sym("detached"), sym("i64"), 0],
                    vec![sym("removed"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("rlk")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("rhd")], 0]],
                        vec![sym("prev"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 48], sym("conn")],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("prev"), 0],
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("rhd")], 0, sym("nxt")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, sym("detached")],
                                    vec![sym("set!"), sym("detached"), sym("cur")],
                                    vec![sym("set!"), sym("removed"), vec![sym("+"), sym("removed"), 1]]
                                ],
                                vec![sym("set!"), sym("prev"), sym("cur")]
                            ],
                            vec![sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("removed"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("conn")],
                            32,
                            vec![
                                sym("-"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("conn")], 32],
                                sym("removed")
                            ]
                        ],
                        vec![
                            sym("xadd"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_rwatch_cnt"]],
                            0,
                            vec![sym("-"), 0, sym("removed")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("rlk")],
                vec![
                    sym("let"),
                    vec![vec![sym("c"), sym("i64"), sym("detached")]],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("c"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 0]]],
                            vec![sym("call-void"), "rt_acr_rwatch_free", sym("c")],
                            vec![sym("call-void"), "rt_acr_conn_release", sym("conn")],
                            vec![sym("set!"), sym("c"), sym("nxt")]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Collect the reaper notification and outgoing demonitor routines.
// local
fn xa_acr_links_remote_watch_exit() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_rwatch_on_exit",
            vec![vec![sym("target_lid"), sym("i64")], vec![sym("is_err"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("rlk"), sym("i64"), vec![sym("sym-addr"), "acr_rwatch_lock"]],
                    vec![sym("rhd"), sym("i64"), vec![sym("sym-addr"), "acr_rwatch_head"]],
                    vec![sym("detached"), sym("i64"), 0],
                    vec![sym("removed"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("rlk")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("rhd")], 0]],
                        vec![sym("prev"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 8],
                                    sym("target_lid")
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("cn"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 48]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("prev"), 0],
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("rhd")], 0, sym("nxt")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("cn"), 0],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("cn")],
                                            32,
                                            vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cn")], 32], 1]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, sym("detached")],
                                    vec![sym("set!"), sym("detached"), sym("cur")],
                                    vec![sym("set!"), sym("removed"), vec![sym("+"), sym("removed"), 1]]
                                ],
                                vec![sym("set!"), sym("prev"), sym("cur")]
                            ],
                            vec![sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("removed"), 0],
                    vec![
                        sym("xadd"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_rwatch_cnt"]],
                        0,
                        vec![sym("-"), 0, sym("removed")]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("rlk")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("c"), sym("i64"), sym("detached")],
                        vec![sym("rc"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("is_err"), 0], 0, 1]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("c"), 0],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 0]],
                                vec![sym("rpid"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 16]],
                                vec![sym("wl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 32]],
                                vec![sym("ref"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 40]],
                                vec![sym("conn"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c")], 48]]
                            ],
                            vec![sym("call-void"), "rt_acr_rwatch_free", sym("c")],
                            vec![
                                sym("call-void"),
                                "rt_acr_node_send_down_async",
                                sym("conn"),
                                sym("rpid"),
                                sym("wl"),
                                sym("ref"),
                                sym("rc")
                            ],
                            vec![sym("set!"), sym("c"), sym("nxt")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_demonitor",
            vec![vec![sym("ref_val"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 32],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("ref_val")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 0],
                    vec![sym("ret"), vec![sym("true")]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("ref"), sym("i64"), vec![sym("sar"), sym("w"), 3]]],
                    vec![sym("if"), vec![sym("<="), sym("ref"), 0], vec![sym("ret"), vec![sym("true")]]],
                    vec![sym("call-void"), "rt_w2p_enter_multicore"],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("self_act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                            vec![
                                sym("my_lid"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("self_act")], 0],
                                    4294967295
                                ]
                            ],
                            vec![sym("node"), sym("i64"), vec![sym("call"), "rt_acr_rmon_take_node", sym("ref"), sym("my_lid")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("node"), 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("np"), sym("ptr"), vec![sym("i64->ptr"), sym("node")]],
                                    vec![sym("rpid"), sym("i64"), vec![sym("load"), sym("i64"), sym("np"), 24]],
                                    vec![sym("tn"), sym("i64"), vec![sym("load"), sym("i64"), sym("np"), 32]],
                                    vec![sym("cgen"), sym("i64"), vec![sym("load"), sym("i64"), sym("np"), 40]],
                                    vec![sym("wn"), sym("i64"), vec![sym("load"), sym("i64"), sym("np"), 48]]
                                ],
                                vec![sym("call-void"), "rt_acr_rmon_free", sym("node")],
                                vec![
                                    sym("call-void"),
                                    "rt_acr_node_send_demon_async",
                                    sym("rpid"),
                                    sym("tn"),
                                    sym("wn"),
                                    sym("my_lid"),
                                    sym("ref"),
                                    sym("cgen")
                                ]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("true")]]
                    ]
                ]
            ]
        ]
    ]
}

/// Return the ACR supervision and remote-monitor runtime routines in manifest order.
pub fn xa_acr_links_routines() -> Val {
    xa_append_fast(
        xa_acr_links_link_nodes(),
        xa_append_fast(
            xa_acr_links_exit_delivery(),
            xa_append_fast(
                xa_acr_links_link_api(),
                xa_append_fast(
                    xa_acr_links_exit_propagation(),
                    xa_append_fast(
                        xa_acr_links_remote_monitor_nodes(),
                        xa_append_fast(
                            xa_acr_links_remote_monitor_delivery(),
                            xa_append_fast(
                                xa_acr_links_remote_monitor_cleanup(),
                                xa_append_fast(xa_acr_links_remote_watcher_registry(), xa_acr_links_remote_watch_exit())
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Return the exact signature allowlist matching every (routine ...) in xa-acr-links-routines.
pub fn xa_acr_links_expected_sigs() -> Val {
    vec![
        vec!["rt_acr_otp_link_has_locked", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_otp_link_remove_locked", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_otp_link_remove_lid_locked", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_otp_link_mark_locked", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_otp_link_unmark_locked", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_otp_force_exit", vec!["i64"], None],
        vec!["rt_acr_otp_deliver_exit_sym", vec!["i64", "i64", "i64"], None],
        vec!["rt_acr_link", vec!["val"], vec!["val"]],
        vec!["rt_acr_unlink", vec!["val"], vec!["val"]],
        vec!["rt_acr_pid_alive", vec!["val"], vec!["val"]],
        vec!["rt_acr_trap_exit", vec!["val"], vec!["val"]],
        vec!["rt_acr_exit_signal", vec!["val", "val"], vec!["val"]],
        vec!["rt_acr_propagate_links", vec!["i64", "i64"], None],
        vec!["rt_acr_conn_alloc", None, vec!["i64"]],
        vec!["rt_acr_conn_release", vec!["i64"], None],
        vec!["rt_acr_conn_close", vec!["i64"], None],
        vec!["rt_acr_rmon_alloc", None, vec!["i64"]],
        vec!["rt_acr_rmon_free", vec!["i64"], None],
        vec!["rt_acr_rmon_add", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_rmon_take_node", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_deliver_rmon_down", vec!["i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_rmon_handle_down", vec!["i64", "i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_rmon_flush_node_gen", vec!["i64", "i64"], None],
        vec!["rt_acr_rmon_purge_watcher", vec!["i64"], None],
        vec!["rt_acr_rwatch_alloc", None, vec!["i64"]],
        vec!["rt_acr_rwatch_free", vec!["i64"], None],
        vec!["rt_acr_rwatch_attach", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_rwatch_remove", vec!["i64", "i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_rwatch_purge_conn", vec!["i64"], None],
        vec!["rt_acr_rwatch_on_exit", vec!["i64", "i64"], None],
        vec!["rt_acr_demonitor", vec!["val"], vec!["val"]]
    ]
}

