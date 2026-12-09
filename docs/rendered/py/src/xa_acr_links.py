# [Alien pure view (python) | 12 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Return static AIR (data ...) forms for supervision exit symbols and error diagnostics.
def xa_acr_links_data_forms():
    return [
        [sym("data"), "acr_d_sym_exit", "string", "exit"],
        [sym("data"), "acr_d_sym_kill", "string", "kill"],
        [sym("data"), "acr_d_msg_noproc", "string", "link: target process does not exist\n"],
        [sym("data"), "acr_d_msg_killed", "string", "actor exited by signal\n"]
    ]

# Collect the locked link-list operations that manage peer pins and in-flight nodes.
# local
def xa_acr_links_link_nodes():
    return [
        [
            sym("routine"),
            "rt_acr_otp_link_has_locked",
            [[sym("act"), sym("i64")], [sym("peer"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 176]]],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], sym("peer")],
                        [sym("ret"), 1]
                    ],
                    [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_otp_link_remove_locked",
            [[sym("act"), sym("i64")], [sym("peer"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 176]],
                    [sym("prev"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let"),
                        [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], sym("peer")],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("prev"), 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 176, sym("nxt")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8, sym("nxt")]
                                ],
                                [sym("call-void"), "rt_w2p_mon_free", sym("cur")],
                                [sym("call-void"), "rt_acr_desc_release", sym("peer")],
                                [sym("ret"), 1]
                            ]
                        ],
                        [sym("set!"), sym("prev"), sym("cur")],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_otp_link_remove_lid_locked",
            [[sym("act"), sym("i64")], [sym("lid"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 176]],
                    [sym("prev"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]],
                            [sym("praw"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                            [sym("peer"), sym("i64"), [sym("and"), sym("praw"), -2]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("peer"), 0],
                                [
                                    sym("=="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("peer")], 0], 4294967295],
                                    sym("lid")
                                ]
                            ],
                            [
                                sym("progn"),
                                [sym("if"), [sym("!="), [sym("and"), sym("praw"), 1], 0], [sym("ret"), 2]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("prev"), 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 176, sym("nxt")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8, sym("nxt")]
                                ],
                                [sym("call-void"), "rt_w2p_mon_free", sym("cur")],
                                [sym("call-void"), "rt_acr_desc_release", sym("peer")],
                                [sym("ret"), 1]
                            ]
                        ],
                        [sym("set!"), sym("prev"), sym("cur")],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_otp_link_mark_locked",
            [[sym("act"), sym("i64")], [sym("peer"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 176]]],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], sym("peer")],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, [sym("or"), sym("peer"), 1]],
                            [sym("ret"), 1]
                        ]
                    ],
                    [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_otp_link_unmark_locked",
            [[sym("act"), sym("i64")], [sym("peer"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 176]],
                    [sym("prev"), sym("i64"), 0],
                    [sym("tag"), sym("i64"), [sym("or"), sym("peer"), 1]]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let"),
                        [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], sym("tag")],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("prev"), 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 176, sym("nxt")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8, sym("nxt")]
                                ],
                                [sym("call-void"), "rt_w2p_mon_free", sym("cur")],
                                [sym("call-void"), "rt_acr_desc_release", sym("peer")],
                                [sym("ret"), 1]
                            ]
                        ],
                        [sym("set!"), sym("prev"), sym("cur")],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ]
    ]

# Collect helpers to force a local exit or deliver a detached exit message.
# local
def xa_acr_links_exit_delivery():
    return [
        [
            sym("routine"),
            "rt_acr_otp_force_exit",
            [[sym("target"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("widx"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 8]]],
                [sym("if"), [sym("<"), sym("widx"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [
                            sym("warr"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("warr"), 0], [sym("ret")]],
                    [
                        sym("let"),
                        [
                            [sym("mlk"), sym("i64"), [sym("+"), sym("target"), 64]],
                            [sym("w"), sym("i64"), 0],
                            [sym("need_wake"), sym("i64"), 0],
                            [sym("pushed"), sym("i64"), 0],
                            [sym("marked"), sym("i64"), 0]
                        ],
                        [sym("call-void"), "rt_spin_lock", sym("mlk")],
                        [
                            sym("if"),
                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88], 0],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("target")], 192, 2],
                                [
                                    sym("let"),
                                    [[sym("tc"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 32]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("tc"), 0],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("job"),
                                                    sym("i64"),
                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122984]], 0]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("job"), 0],
                                                [
                                                    sym("let"),
                                                    [[sym("child_pid"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("job")], 120]]],
                                                    [sym("if"), [sym(">"), sym("child_pid"), 1], [sym("sys-void"), sym("kill"), sym("child_pid"), 9]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("marked"), 1],
                                [sym("set!"), sym("widx"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 8]],
                                [
                                    sym("if"),
                                    [sym(">="), sym("widx"), 0],
                                    [
                                        sym("while"),
                                        [sym("=="), 1, 1],
                                        [sym("set!"), sym("w"), [sym("+"), sym("warr"), [sym("*"), sym("widx"), 192]]],
                                        [sym("call-void"), "rt_spin_lock", sym("w")],
                                        [
                                            sym("let"),
                                            [[sym("widx2"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 8]]],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("widx2"), sym("widx")],
                                                [
                                                    sym("progn"),
                                                    [
                                                        sym("if"),
                                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("target")], 16], 4],
                                                        [
                                                            sym("let-mv"),
                                                            [[sym("_old_fe"), sym("i64")], [sym("fe_ok"), sym("b1")]],
                                                            [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("target")], 16, 4, 0],
                                                            [
                                                                sym("if"),
                                                                sym("fe_ok"),
                                                                [
                                                                    sym("progn"),
                                                                    [sym("call-void"), "rt_acr_timer_remove_locked", sym("w"), sym("target")],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("target")], 128, 0],
                                                                    [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("target")],
                                                                    [sym("set!"), sym("pushed"), 1],
                                                                    [sym("set!"), sym("need_wake"), [sym("call"), "rt_acr_claim_worker_wake_ex", sym("w")]]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [sym("call-void"), "rt_spin_unlock", sym("w")],
                                                    [sym("break")]
                                                ],
                                                [
                                                    sym("progn"),
                                                    [sym("call-void"), "rt_spin_unlock", sym("w")],
                                                    [sym("set!"), sym("widx"), sym("widx2")],
                                                    [sym("if"), [sym("<"), sym("widx"), 0], [sym("break")]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                        [
                            sym("if"),
                            [sym("!="), sym("need_wake"), 0],
                            [sym("call-void"), "rt_acr_signal_worker", sym("w"), sym("need_wake")],
                            [
                                sym("if"),
                                [sym("!="), sym("pushed"), 0],
                                [sym("call-void"), "rt_acr_wake_sleeping_peer", sym("w")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("marked"), 0],
                            [sym("call-void"), "rt_acr_reactor_cancel_actor", sym("target")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_otp_deliver_exit_sym",
            [[sym("dst_act"), sym("i64")], [sym("raw_pid"), sym("i64")], [sym("kind"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("enc"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", 0]]],
                [sym("if"), [sym("=="), sym("enc"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("enc"), 24]]],
                        [sym("plen"), sym("i64"), 33]
                    ],
                    [sym("store"), sym("i8"), sym("p"), 0, [sym("trunc"), sym("i8"), 5]],
                    [sym("store"), sym("i8"), sym("p"), 1, [sym("trunc"), sym("i8"), 4]],
                    [sym("store"), sym("i32"), sym("p"), 2, [sym("trunc"), sym("i32"), 4]],
                    [sym("store"), sym("i8"), sym("p"), 6, [sym("trunc"), sym("i8"), 101]],
                    [sym("store"), sym("i8"), sym("p"), 7, [sym("trunc"), sym("i8"), 120]],
                    [sym("store"), sym("i8"), sym("p"), 8, [sym("trunc"), sym("i8"), 105]],
                    [sym("store"), sym("i8"), sym("p"), 9, [sym("trunc"), sym("i8"), 116]],
                    [sym("store"), sym("i8"), sym("p"), 10, [sym("trunc"), sym("i8"), 5]],
                    [sym("store"), sym("i8"), sym("p"), 11, [sym("trunc"), sym("i8"), 8]],
                    [sym("store"), sym("i64"), sym("p"), 12, sym("raw_pid")],
                    [sym("store"), sym("i8"), sym("p"), 20, [sym("trunc"), sym("i8"), 5]],
                    [sym("store"), sym("i8"), sym("p"), 21, [sym("trunc"), sym("i8"), 4]],
                    [
                        sym("if"),
                        [sym("=="), sym("kind"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i32"), sym("p"), 22, [sym("trunc"), sym("i32"), 6]],
                            [sym("store"), sym("i8"), sym("p"), 26, [sym("trunc"), sym("i8"), 110]],
                            [sym("store"), sym("i8"), sym("p"), 27, [sym("trunc"), sym("i8"), 111]],
                            [sym("store"), sym("i8"), sym("p"), 28, [sym("trunc"), sym("i8"), 114]],
                            [sym("store"), sym("i8"), sym("p"), 29, [sym("trunc"), sym("i8"), 109]],
                            [sym("store"), sym("i8"), sym("p"), 30, [sym("trunc"), sym("i8"), 97]],
                            [sym("store"), sym("i8"), sym("p"), 31, [sym("trunc"), sym("i8"), 108]],
                            [sym("store"), sym("i8"), sym("p"), 32, [sym("trunc"), sym("i8"), 0]],
                            [sym("set!"), sym("plen"), 33]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("kind"), 3],
                            [
                                sym("progn"),
                                [sym("store"), sym("i32"), sym("p"), 22, [sym("trunc"), sym("i32"), 6]],
                                [sym("store"), sym("i8"), sym("p"), 26, [sym("trunc"), sym("i8"), 110]],
                                [sym("store"), sym("i8"), sym("p"), 27, [sym("trunc"), sym("i8"), 111]],
                                [sym("store"), sym("i8"), sym("p"), 28, [sym("trunc"), sym("i8"), 112]],
                                [sym("store"), sym("i8"), sym("p"), 29, [sym("trunc"), sym("i8"), 114]],
                                [sym("store"), sym("i8"), sym("p"), 30, [sym("trunc"), sym("i8"), 111]],
                                [sym("store"), sym("i8"), sym("p"), 31, [sym("trunc"), sym("i8"), 99]],
                                [sym("store"), sym("i8"), sym("p"), 32, [sym("trunc"), sym("i8"), 0]],
                                [sym("set!"), sym("plen"), 33]
                            ],
                            [
                                sym("progn"),
                                [sym("store"), sym("i32"), sym("p"), 22, [sym("trunc"), sym("i32"), 5]],
                                [sym("store"), sym("i8"), sym("p"), 26, [sym("trunc"), sym("i8"), 101]],
                                [sym("store"), sym("i8"), sym("p"), 27, [sym("trunc"), sym("i8"), 114]],
                                [sym("store"), sym("i8"), sym("p"), 28, [sym("trunc"), sym("i8"), 114]],
                                [sym("store"), sym("i8"), sym("p"), 29, [sym("trunc"), sym("i8"), 111]],
                                [sym("store"), sym("i8"), sym("p"), 30, [sym("trunc"), sym("i8"), 114]],
                                [sym("store"), sym("i8"), sym("p"), 31, [sym("trunc"), sym("i8"), 0]],
                                [sym("set!"), sym("plen"), 32]
                            ]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("enc")], 16, sym("plen")],
                    [
                        sym("if"),
                        [sym("<="), [sym("call"), "rt_acr_deliver_msg", sym("dst_act"), sym("enc"), 0], 0],
                        [sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                    ]
                ]
            ]
        ]
    ]

# Collect local link, unlink, liveness and trap-exit entry points.
# local
def xa_acr_links_link_api():
    return [
        [
            sym("routine"),
            "rt_acr_link",
            [[sym("target_pid_val"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("wp"), sym("i64"), [sym("val->i64"), sym("target_pid_val")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wp"), 7], 5],
                        [
                            sym("!="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5]], 0], 248],
                            72
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_not_pid"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [sym("call-void"), "rt_w2p_enter_multicore"],
                [
                    sym("let*"),
                    [
                        [sym("self_act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                        [
                            sym("raw_pid"),
                            sym("i64"),
                            [
                                sym("load"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("target_pid_val")], 5]],
                                8
                            ]
                        ],
                        [sym("dst_node"), sym("i64"), [sym("shr"), sym("raw_pid"), 32]],
                        [sym("dst_local"), sym("i64"), [sym("and"), sym("raw_pid"), 4294967295]],
                        [
                            sym("my_node"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("dst_node"), sym("my_node")], [sym("=="), sym("dst_node"), 0]],
                        [
                            sym("let"),
                            [[sym("target"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]],
                            [
                                sym("if"),
                                [sym("=="), sym("target"), sym("self_act")],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_acr_desc_release", sym("target")],
                                    [sym("ret"), [sym("true")]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("target"), 0],
                                [
                                    sym("let"),
                                    [
                                        [sym("n1"), sym("i64"), [sym("call"), "rt_w2p_mon_alloc"]],
                                        [sym("n2"), sym("i64"), [sym("call"), "rt_w2p_mon_alloc"]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("n1"), 0], [sym("=="), sym("n2"), 0]],
                                        [
                                            sym("progn"),
                                            [sym("if"), [sym("!="), sym("n1"), 0], [sym("call-void"), "rt_w2p_mon_free", sym("n1")]],
                                            [sym("if"), [sym("!="), sym("n2"), 0], [sym("call-void"), "rt_w2p_mon_free", sym("n2")]],
                                            [sym("call-void"), "rt_acr_desc_release", sym("target")],
                                            [sym("call-void"), "rt_gc_oom"],
                                            [sym("ret"), [None]]
                                        ]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("lo"),
                                                sym("i64"),
                                                [sym("if"), [sym("u<"), sym("self_act"), sym("target")], sym("self_act"), sym("target")]
                                            ],
                                            [
                                                sym("hi"),
                                                sym("i64"),
                                                [sym("if"), [sym("u<"), sym("self_act"), sym("target")], sym("target"), sym("self_act")]
                                            ],
                                            [sym("lo_lk"), sym("i64"), [sym("+"), sym("lo"), 64]],
                                            [sym("hi_lk"), sym("i64"), [sym("+"), sym("hi"), 64]],
                                            [sym("linked"), sym("i64"), 0]
                                        ],
                                        [sym("call-void"), "rt_spin_lock", sym("lo_lk")],
                                        [sym("call-void"), "rt_spin_lock", sym("hi_lk")],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88], 0],
                                            [
                                                sym("progn"),
                                                [sym("set!"), sym("linked"), 1],
                                                [
                                                    sym("if"),
                                                    [sym("=="), [sym("call"), "rt_acr_otp_link_has_locked", sym("self_act"), sym("target")], 0],
                                                    [
                                                        sym("progn"),
                                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 208, 1],
                                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("target")], 208, 1],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n1")], 0, sym("target")],
                                                        [
                                                            sym("store"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), sym("n1")],
                                                            8,
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 176]
                                                        ],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 176, sym("n1")],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n2")], 0, sym("self_act")],
                                                        [
                                                            sym("store"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), sym("n2")],
                                                            8,
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("target")], 176]
                                                        ],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("target")], 176, sym("n2")],
                                                        [sym("set!"), sym("n1"), 0],
                                                        [sym("set!"), sym("n2"), 0]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [sym("call-void"), "rt_spin_unlock", sym("hi_lk")],
                                        [sym("call-void"), "rt_spin_unlock", sym("lo_lk")],
                                        [sym("if"), [sym("!="), sym("n1"), 0], [sym("call-void"), "rt_w2p_mon_free", sym("n1")]],
                                        [sym("if"), [sym("!="), sym("n2"), 0], [sym("call-void"), "rt_w2p_mon_free", sym("n2")]],
                                        [sym("call-void"), "rt_acr_desc_release", sym("target")],
                                        [sym("if"), [sym("!="), sym("linked"), 0], [sym("ret"), [sym("true")]]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 184], 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_acr_otp_deliver_exit_sym", sym("self_act"), sym("raw_pid"), 3],
                            [sym("ret"), [sym("true")]]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_noproc"]],
                            [sym("ret"), [None]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_unlink",
            [[sym("target_pid_val"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("wp"), sym("i64"), [sym("val->i64"), sym("target_pid_val")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wp"), 7], 5],
                        [
                            sym("!="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5]], 0], 248],
                            72
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_not_pid"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [sym("call-void"), "rt_w2p_enter_multicore"],
                [
                    sym("let*"),
                    [
                        [sym("self_act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                        [
                            sym("raw_pid"),
                            sym("i64"),
                            [
                                sym("load"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("target_pid_val")], 5]],
                                8
                            ]
                        ],
                        [sym("dst_node"), sym("i64"), [sym("shr"), sym("raw_pid"), 32]],
                        [sym("dst_local"), sym("i64"), [sym("and"), sym("raw_pid"), 4294967295]],
                        [
                            sym("my_node"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("dst_node"), sym("my_node")], [sym("=="), sym("dst_node"), 0]],
                        [
                            sym("let"),
                            [[sym("target"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("target"), 0], [sym("!="), sym("target"), sym("self_act")]],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("lo"),
                                            sym("i64"),
                                            [sym("if"), [sym("u<"), sym("self_act"), sym("target")], sym("self_act"), sym("target")]
                                        ],
                                        [
                                            sym("hi"),
                                            sym("i64"),
                                            [sym("if"), [sym("u<"), sym("self_act"), sym("target")], sym("target"), sym("self_act")]
                                        ],
                                        [sym("lo_lk"), sym("i64"), [sym("+"), sym("lo"), 64]],
                                        [sym("hi_lk"), sym("i64"), [sym("+"), sym("hi"), 64]]
                                    ],
                                    [sym("call-void"), "rt_spin_lock", sym("lo_lk")],
                                    [sym("call-void"), "rt_spin_lock", sym("hi_lk")],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("_r1"),
                                                sym("i64"),
                                                [sym("call"), "rt_acr_otp_link_remove_locked", sym("self_act"), sym("target")]
                                            ],
                                            [
                                                sym("_r2"),
                                                sym("i64"),
                                                [sym("call"), "rt_acr_otp_link_remove_locked", sym("target"), sym("self_act")]
                                            ]
                                        ],
                                        [sym("call-void"), "rt_spin_unlock", sym("hi_lk")],
                                        [sym("call-void"), "rt_spin_unlock", sym("lo_lk")]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("!="), sym("target"), 0], [sym("call-void"), "rt_acr_desc_release", sym("target")]],
                            [
                                sym("if"),
                                [sym("!="), sym("target"), sym("self_act")],
                                [
                                    sym("let"),
                                    [[sym("mlk"), sym("i64"), [sym("+"), sym("self_act"), 64]], [sym("st"), sym("i64"), 0]],
                                    [
                                        sym("while"),
                                        [sym("=="), 1, 1],
                                        [sym("call-void"), "rt_spin_lock", sym("mlk")],
                                        [
                                            sym("set!"),
                                            sym("st"),
                                            [sym("call"), "rt_acr_otp_link_remove_lid_locked", sym("self_act"), sym("dst_local")]
                                        ],
                                        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                        [sym("if"), [sym("!="), sym("st"), 2], [sym("break")]],
                                        [sym("sys-void"), sym("sched_yield")]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret"), [sym("true")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_pid_alive",
            [[sym("target_pid_val"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("wp"), sym("i64"), [sym("val->i64"), sym("target_pid_val")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wp"), 7], 5],
                        [
                            sym("!="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5]], 0], 248],
                            72
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_not_pid"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("raw_pid"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5]], 8]
                        ],
                        [sym("dst_node"), sym("i64"), [sym("shr"), sym("raw_pid"), 32]],
                        [sym("dst_local"), sym("i64"), [sym("and"), sym("raw_pid"), 4294967295]],
                        [
                            sym("my_node"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("dst_node"), sym("my_node")], [sym("!="), sym("dst_node"), 0]],
                        [sym("ret"), [sym("true")]]
                    ],
                    [
                        sym("let"),
                        [[sym("lf"), sym("i64"), [sym("call"), "rt_acr_tbl_alive_lf", sym("dst_local")]]],
                        [
                            sym("if"),
                            [sym(">="), sym("lf"), 0],
                            [sym("ret"), [sym("if"), [sym("!="), sym("lf"), 0], [sym("true")], [None]]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("target"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]],
                        [sym("if"), [sym("=="), sym("target"), 0], [sym("ret"), [None]]],
                        [
                            sym("let"),
                            [[sym("live"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88]]],
                            [sym("call-void"), "rt_acr_desc_release", sym("target")],
                            [sym("ret"), [sym("if"), [sym("!="), sym("live"), 0], [sym("true")], [None]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_trap_exit",
            [[sym("flag_val"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("self_act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("new_f"), sym("i64"), [sym("if"), [sym("=="), [sym("val->i64"), sym("flag_val")], 7], 0, 1]],
                    [sym("mlk"), sym("i64"), [sym("+"), sym("self_act"), 64]],
                    [sym("prev"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_spin_lock", sym("mlk")],
                [sym("set!"), sym("prev"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 184]],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 184, sym("new_f")],
                [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                [sym("ret"), [sym("if"), [sym("!="), sym("prev"), 0], [sym("true")], [None]]]
            ]
        ]
    ]

# Collect the explicit exit-signal entry point and the reaper propagation hook.
# local
def xa_acr_links_exit_propagation():
    return [
        [
            sym("routine"),
            "rt_acr_exit_signal",
            [[sym("target_pid_val"), sym("val")], [sym("reason_val"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("wp"), sym("i64"), [sym("val->i64"), sym("target_pid_val")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wp"), 7], 5],
                        [
                            sym("!="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5]], 0], 248],
                            72
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_not_pid"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [sym("call-void"), "rt_w2p_enter_multicore"],
                [
                    sym("let*"),
                    [
                        [sym("pid_keep"), sym("val"), sym("target_pid_val")],
                        [sym("reason_keep"), sym("val"), sym("reason_val")],
                        [
                            sym("kill_sym"),
                            sym("val"),
                            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_kill"]]
                        ],
                        [
                            sym("norm_sym"),
                            sym("val"),
                            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_normal"]]
                        ],
                        [
                            sym("is_kill"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), [sym("val->i64"), sym("reason_keep")], [sym("val->i64"), sym("kill_sym")]],
                                1,
                                0
                            ]
                        ],
                        [
                            sym("is_norm"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), [sym("val->i64"), sym("reason_keep")], [sym("val->i64"), sym("norm_sym")]],
                                1,
                                0
                            ]
                        ],
                        [
                            sym("raw_pid"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pid_keep")], 5]], 8]
                        ],
                        [sym("dst_node"), sym("i64"), [sym("shr"), sym("raw_pid"), 32]],
                        [sym("dst_local"), sym("i64"), [sym("and"), sym("raw_pid"), 4294967295]],
                        [
                            sym("my_node"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("self_act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]]],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("dst_node"), sym("my_node")], [sym("!="), sym("dst_node"), 0]],
                            [sym("ret"), [sym("true")]]
                        ],
                        [
                            sym("let"),
                            [[sym("target"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]],
                            [sym("if"), [sym("=="), sym("target"), 0], [sym("ret"), [sym("true")]]],
                            [
                                sym("if"),
                                [sym("!="), sym("is_kill"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("=="), sym("target"), sym("self_act")],
                                            [sym(">="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 8], 0]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_acr_desc_release", sym("target")],
                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_killed"]],
                                            [sym("ret"), [sym("true")]]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_acr_otp_force_exit", sym("target")],
                                    [sym("call-void"), "rt_acr_desc_release", sym("target")],
                                    [sym("ret"), [sym("true")]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("trap"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 184]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("trap"), 0],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("is_norm"), 0],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym("=="), sym("target"), sym("self_act")],
                                                        [sym(">="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 8], 0]
                                                    ],
                                                    [
                                                        sym("progn"),
                                                        [sym("call-void"), "rt_acr_desc_release", sym("target")],
                                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_killed"]],
                                                        [sym("ret"), [sym("true")]]
                                                    ]
                                                ],
                                                [sym("call-void"), "rt_acr_otp_force_exit", sym("target")]
                                            ]
                                        ],
                                        [sym("call-void"), "rt_acr_desc_release", sym("target")],
                                        [sym("ret"), [sym("true")]]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_acr_desc_release", sym("target")],
                            [
                                sym("let*"),
                                [
                                    [sym("sender_pid"), sym("val"), [sym("call"), "rt_acr_self"]],
                                    [
                                        sym("exit_sym"),
                                        sym("val"),
                                        [sym("call"), "rt_b_string_to_symbol", [sym("data"), "acr_d_sym_exit"]]
                                    ],
                                    [sym("tail1"), sym("val"), [sym("call"), "rt_b_cons", sym("reason_keep"), [None]]],
                                    [sym("tail2"), sym("val"), [sym("call"), "rt_b_cons", sym("sender_pid"), sym("tail1")]],
                                    [sym("msg_val"), sym("val"), [sym("call"), "rt_b_cons", sym("exit_sym"), sym("tail2")]],
                                    [sym("enc"), sym("i64"), [sym("call"), "rt_wire_encode", sym("msg_val"), 256]]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("enc"), 0],
                                    [
                                        sym("let"),
                                        [
                                            [sym("dst"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]],
                                            [sym("delivered"), sym("i64"), 0]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("dst"), 0],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("dst")], 184], 0],
                                                    [sym("set!"), sym("delivered"), [sym("call"), "rt_acr_deliver_msg", sym("dst"), sym("enc"), 0]],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("is_norm"), 0],
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("and"),
                                                                [sym("=="), sym("dst"), sym("self_act")],
                                                                [sym(">="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("dst")], 8], 0]
                                                            ],
                                                            [
                                                                sym("progn"),
                                                                [sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                                                                [sym("set!"), sym("enc"), 0],
                                                                [sym("call-void"), "rt_acr_desc_release", sym("dst")],
                                                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_killed"]],
                                                                [sym("ret"), [sym("true")]]
                                                            ],
                                                            [sym("call-void"), "rt_acr_otp_force_exit", sym("dst")]
                                                        ]
                                                    ]
                                                ],
                                                [sym("call-void"), "rt_acr_desc_release", sym("dst")]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("!="), sym("enc"), 0], [sym("<="), sym("delivered"), 0]],
                                            [sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                                        ]
                                    ]
                                ],
                                [sym("ret"), [sym("true")]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_propagate_links",
            [[sym("dying_act"), sym("i64")], [sym("is_err"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("mlk"), sym("i64"), [sym("+"), sym("dying_act"), 64]], [sym("links"), sym("i64"), 0]],
                [sym("call-void"), "rt_spin_lock", sym("mlk")],
                [sym("set!"), sym("links"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dying_act")], 176]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("dying_act")], 176, 0],
                [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                [sym("if"), [sym("=="), sym("links"), 0], [sym("ret")]],
                [
                    sym("let*"),
                    [
                        [
                            sym("nid"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                        ],
                        [
                            sym("lid"),
                            sym("i64"),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dying_act")], 0], 4294967295]
                        ],
                        [sym("raw_pid"), sym("i64"), [sym("or"), [sym("shl"), sym("nid"), 32], sym("lid")]],
                        [sym("cur"), sym("i64"), sym("links")]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("peer"),
                                    sym("i64"),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], -2]
                                ],
                                [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                            ],
                            [sym("call-void"), "rt_w2p_mon_free", sym("cur")],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("peer"), 0], [sym("!="), sym("peer"), sym("dying_act")]],
                                [
                                    sym("let"),
                                    [
                                        [sym("plk"), sym("i64"), [sym("+"), sym("peer"), 64]],
                                        [sym("marked"), sym("i64"), 0],
                                        [sym("palive"), sym("i64"), 0],
                                        [sym("ptrap"), sym("i64"), 0]
                                    ],
                                    [sym("call-void"), "rt_spin_lock", sym("plk")],
                                    [
                                        sym("set!"),
                                        sym("marked"),
                                        [sym("call"), "rt_acr_otp_link_mark_locked", sym("peer"), sym("dying_act")]
                                    ],
                                    [sym("set!"), sym("palive"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 88]],
                                    [sym("set!"), sym("ptrap"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 184]],
                                    [sym("call-void"), "rt_spin_unlock", sym("plk")],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("marked"), 0], [sym("!="), sym("palive"), 0]],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("ptrap"), 0],
                                            [
                                                sym("call-void"),
                                                "rt_acr_otp_deliver_exit_sym",
                                                sym("peer"),
                                                sym("raw_pid"),
                                                [sym("if"), [sym("=="), sym("is_err"), 0], 0, 1]
                                            ],
                                            [sym("if"), [sym("!="), sym("is_err"), 0], [sym("call-void"), "rt_acr_otp_force_exit", sym("peer")]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("marked"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_spin_lock", sym("plk")],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("_r"),
                                                        sym("i64"),
                                                        [sym("call"), "rt_acr_otp_link_unmark_locked", sym("peer"), sym("dying_act")]
                                                    ]
                                                ],
                                                [sym("call-void"), "rt_spin_unlock", sym("plk")]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_acr_desc_release", sym("peer")],
                            [sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Collect connection lifecycle and outgoing remote-monitor bookkeeping routines.
# local
def xa_acr_links_remote_monitor_nodes():
    return [
        [
            sym("routine"),
            "rt_acr_conn_alloc",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_conn_fl_lock"]],
                    [sym("fl"), sym("i64"), [sym("sym-addr"), "acr_conn_fl_head"]],
                    [sym("n"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [sym("set!"), sym("n"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0]],
                [
                    sym("if"),
                    [sym("!="), sym("n"), 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("fl")],
                        0,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 0]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [
                    sym("if"),
                    [sym("=="), sym("n"), 0],
                    [sym("set!"), sym("n"), [sym("call"), "rt_perm_alloc_try", 48]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("n"), 0],
                    [
                        sym("let"),
                        [[sym("np"), sym("ptr"), [sym("i64->ptr"), sym("n")]]],
                        [sym("store"), sym("i64"), sym("np"), 0, 0],
                        [sym("store-rel"), sym("i64"), sym("np"), 8, -1],
                        [sym("store-rel"), sym("i64"), sym("np"), 16, 1],
                        [sym("store"), sym("i64"), sym("np"), 24, -1],
                        [sym("store"), sym("i64"), sym("np"), 32, 0],
                        [sym("store"), sym("i64"), sym("np"), 40, 0]
                    ]
                ],
                [sym("ret"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_conn_release",
            [[sym("conn"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("conn"), 0], [sym("ret")]],
            [
                sym("let"),
                [[sym("prev"), sym("i64"), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("conn")], 16, -1]]],
                [
                    sym("if"),
                    [sym("=="), sym("prev"), 1],
                    [
                        sym("let"),
                        [
                            [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_conn_fl_lock"]],
                            [sym("fl"), sym("i64"), [sym("sym-addr"), "acr_conn_fl_head"]]
                        ],
                        [sym("call-void"), "rt_spin_lock", sym("lk")],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("conn")],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0, sym("conn")],
                        [sym("call-void"), "rt_spin_unlock", sym("lk")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_conn_close",
            [[sym("conn"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("conn"), 0], [sym("ret")]],
            [
                sym("let"),
                [[sym("old_fd"), sym("i64"), -1]],
                [sym("call-void"), "rt_spin_lock", sym("conn")],
                [sym("set!"), sym("old_fd"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("conn")], 8]],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("conn")], 8, -1],
                [sym("call-void"), "rt_spin_unlock", sym("conn")],
                [sym("if"), [sym(">="), sym("old_fd"), 0], [sym("sys-void"), sym("close"), sym("old_fd")]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_rmon_alloc",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rmon_fl_lock"]],
                    [sym("fl"), sym("i64"), [sym("sym-addr"), "acr_rmon_fl_head"]],
                    [sym("n"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [sym("set!"), sym("n"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0]],
                [
                    sym("if"),
                    [sym("!="), sym("n"), 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("fl")],
                        0,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 0]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [
                    sym("if"),
                    [sym("=="), sym("n"), 0],
                    [sym("set!"), sym("n"), [sym("call"), "rt_perm_alloc_try", 64]]
                ],
                [sym("ret"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_rmon_free",
            [[sym("n"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("n"), 0], [sym("ret")]],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rmon_fl_lock"]],
                    [sym("fl"), sym("i64"), [sym("sym-addr"), "acr_rmon_fl_head"]]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("n")],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0, sym("n")],
                [sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_rmon_add",
            [
                [sym("ref"), sym("i64")],
                [sym("watcher_node"), sym("i64")],
                [sym("watcher_lid"), sym("i64")],
                [sym("remote_pid"), sym("i64")],
                [sym("target_node"), sym("i64")],
                [sym("conn_gen"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("n"), sym("i64"), [sym("call"), "rt_acr_rmon_alloc"]]],
                [sym("if"), [sym("=="), sym("n"), 0], [sym("ret"), 0]],
                [
                    sym("let"),
                    [
                        [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rmon_lock"]],
                        [sym("hd"), sym("i64"), [sym("sym-addr"), "acr_rmon_head"]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 8, sym("ref")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 16, sym("watcher_lid")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 24, sym("remote_pid")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 32, sym("target_node")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 40, sym("conn_gen")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 48, sym("watcher_node")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 56, 0],
                    [sym("call-void"), "rt_spin_lock", sym("lk")],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("n")],
                        0,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0, sym("n")],
                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_rmon_take_node",
            [[sym("ref"), sym("i64")], [sym("req_owner"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rmon_lock"]],
                    [sym("hd"), sym("i64"), [sym("sym-addr"), "acr_rmon_head"]],
                    [sym("node"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("let"),
                    [
                        [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0]],
                        [sym("prev"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("let"),
                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8], sym("ref")],
                                    [
                                        sym("or"),
                                        [sym("=="), sym("req_owner"), 0],
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], sym("req_owner")]
                                    ]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("prev"), 0],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0, sym("nxt")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                    ],
                                    [sym("set!"), sym("node"), sym("cur")],
                                    [sym("break")]
                                ]
                            ],
                            [sym("set!"), sym("prev"), sym("cur")],
                            [sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [sym("ret"), sym("node")]
            ]
        ]
    ]

# Collect the encoding and authenticated delivery routines for remote DOWN messages.
# local
def xa_acr_links_remote_monitor_delivery():
    return [
        [
            sym("routine"),
            "rt_acr_deliver_rmon_down",
            [
                [sym("dst_act"), sym("i64")],
                [sym("ref"), sym("i64")],
                [sym("remote_pid"), sym("i64")],
                [sym("reason_code"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("enc"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", 0]]],
                [sym("if"), [sym("=="), sym("enc"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("enc"), 24]]],
                        [sym("plen"), sym("i64"), 44]
                    ],
                    [sym("store"), sym("i8"), sym("p"), 0, [sym("trunc"), sym("i8"), 5]],
                    [sym("store"), sym("i8"), sym("p"), 1, [sym("trunc"), sym("i8"), 4]],
                    [sym("store"), sym("i32"), sym("p"), 2, [sym("trunc"), sym("i32"), 5]],
                    [sym("store"), sym("i8"), sym("p"), 6, [sym("trunc"), sym("i8"), 58]],
                    [sym("store"), sym("i8"), sym("p"), 7, [sym("trunc"), sym("i8"), 100]],
                    [sym("store"), sym("i8"), sym("p"), 8, [sym("trunc"), sym("i8"), 111]],
                    [sym("store"), sym("i8"), sym("p"), 9, [sym("trunc"), sym("i8"), 119]],
                    [sym("store"), sym("i8"), sym("p"), 10, [sym("trunc"), sym("i8"), 110]],
                    [sym("store"), sym("i8"), sym("p"), 11, [sym("trunc"), sym("i8"), 5]],
                    [sym("store"), sym("i8"), sym("p"), 12, [sym("trunc"), sym("i8"), 1]],
                    [sym("store"), sym("i64"), sym("p"), 13, sym("ref")],
                    [sym("store"), sym("i8"), sym("p"), 21, [sym("trunc"), sym("i8"), 5]],
                    [sym("store"), sym("i8"), sym("p"), 22, [sym("trunc"), sym("i8"), 8]],
                    [sym("store"), sym("i64"), sym("p"), 23, sym("remote_pid")],
                    [sym("store"), sym("i8"), sym("p"), 31, [sym("trunc"), sym("i8"), 5]],
                    [sym("store"), sym("i8"), sym("p"), 32, [sym("trunc"), sym("i8"), 4]],
                    [
                        sym("if"),
                        [sym("=="), sym("reason_code"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i32"), sym("p"), 33, [sym("trunc"), sym("i32"), 6]],
                            [sym("store"), sym("i8"), sym("p"), 37, [sym("trunc"), sym("i8"), 110]],
                            [sym("store"), sym("i8"), sym("p"), 38, [sym("trunc"), sym("i8"), 111]],
                            [sym("store"), sym("i8"), sym("p"), 39, [sym("trunc"), sym("i8"), 114]],
                            [sym("store"), sym("i8"), sym("p"), 40, [sym("trunc"), sym("i8"), 109]],
                            [sym("store"), sym("i8"), sym("p"), 41, [sym("trunc"), sym("i8"), 97]],
                            [sym("store"), sym("i8"), sym("p"), 42, [sym("trunc"), sym("i8"), 108]],
                            [sym("store"), sym("i8"), sym("p"), 43, [sym("trunc"), sym("i8"), 0]],
                            [sym("set!"), sym("plen"), 44]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("reason_code"), 1],
                            [
                                sym("progn"),
                                [sym("store"), sym("i32"), sym("p"), 33, [sym("trunc"), sym("i32"), 5]],
                                [sym("store"), sym("i8"), sym("p"), 37, [sym("trunc"), sym("i8"), 101]],
                                [sym("store"), sym("i8"), sym("p"), 38, [sym("trunc"), sym("i8"), 114]],
                                [sym("store"), sym("i8"), sym("p"), 39, [sym("trunc"), sym("i8"), 114]],
                                [sym("store"), sym("i8"), sym("p"), 40, [sym("trunc"), sym("i8"), 111]],
                                [sym("store"), sym("i8"), sym("p"), 41, [sym("trunc"), sym("i8"), 114]],
                                [sym("store"), sym("i8"), sym("p"), 42, [sym("trunc"), sym("i8"), 0]],
                                [sym("set!"), sym("plen"), 43]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("reason_code"), 2],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i32"), sym("p"), 33, [sym("trunc"), sym("i32"), 6]],
                                    [sym("store"), sym("i8"), sym("p"), 37, [sym("trunc"), sym("i8"), 110]],
                                    [sym("store"), sym("i8"), sym("p"), 38, [sym("trunc"), sym("i8"), 111]],
                                    [sym("store"), sym("i8"), sym("p"), 39, [sym("trunc"), sym("i8"), 112]],
                                    [sym("store"), sym("i8"), sym("p"), 40, [sym("trunc"), sym("i8"), 114]],
                                    [sym("store"), sym("i8"), sym("p"), 41, [sym("trunc"), sym("i8"), 111]],
                                    [sym("store"), sym("i8"), sym("p"), 42, [sym("trunc"), sym("i8"), 99]],
                                    [sym("store"), sym("i8"), sym("p"), 43, [sym("trunc"), sym("i8"), 0]],
                                    [sym("set!"), sym("plen"), 44]
                                ],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i32"), sym("p"), 33, [sym("trunc"), sym("i32"), 13]],
                                    [sym("store"), sym("i8"), sym("p"), 37, [sym("trunc"), sym("i8"), 58]],
                                    [sym("store"), sym("i8"), sym("p"), 38, [sym("trunc"), sym("i8"), 110]],
                                    [sym("store"), sym("i8"), sym("p"), 39, [sym("trunc"), sym("i8"), 111]],
                                    [sym("store"), sym("i8"), sym("p"), 40, [sym("trunc"), sym("i8"), 99]],
                                    [sym("store"), sym("i8"), sym("p"), 41, [sym("trunc"), sym("i8"), 111]],
                                    [sym("store"), sym("i8"), sym("p"), 42, [sym("trunc"), sym("i8"), 110]],
                                    [sym("store"), sym("i8"), sym("p"), 43, [sym("trunc"), sym("i8"), 110]],
                                    [sym("store"), sym("i8"), sym("p"), 44, [sym("trunc"), sym("i8"), 101]],
                                    [sym("store"), sym("i8"), sym("p"), 45, [sym("trunc"), sym("i8"), 99]],
                                    [sym("store"), sym("i8"), sym("p"), 46, [sym("trunc"), sym("i8"), 116]],
                                    [sym("store"), sym("i8"), sym("p"), 47, [sym("trunc"), sym("i8"), 105]],
                                    [sym("store"), sym("i8"), sym("p"), 48, [sym("trunc"), sym("i8"), 111]],
                                    [sym("store"), sym("i8"), sym("p"), 49, [sym("trunc"), sym("i8"), 110]],
                                    [sym("store"), sym("i8"), sym("p"), 50, [sym("trunc"), sym("i8"), 0]],
                                    [sym("set!"), sym("plen"), 51]
                                ]
                            ]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("enc")], 16, sym("plen")],
                    [
                        sym("if"),
                        [sym("<="), [sym("call"), "rt_acr_deliver_msg", sym("dst_act"), sym("enc"), 0], 0],
                        [sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_rmon_handle_down",
            [
                [sym("peer_node"), sym("i64")],
                [sym("conn_gen"), sym("i64")],
                [sym("ref"), sym("i64")],
                [sym("remote_pid"), sym("i64")],
                [sym("reason_code"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("<"), sym("reason_code"), 0],
                    [sym(">"), sym("reason_code"), 3],
                    [sym("!="), [sym("shr"), sym("remote_pid"), 32], sym("peer_node")]
                ],
                [sym("ret")]
            ],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rmon_lock"]],
                    [sym("hd"), sym("i64"), [sym("sym-addr"), "acr_rmon_head"]],
                    [sym("wl"), sym("i64"), 0],
                    [sym("node"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("let"),
                    [
                        [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0]],
                        [sym("prev"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("let"),
                            [
                                [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 8], sym("ref")],
                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 24], sym("remote_pid")],
                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 32], sym("peer_node")],
                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 40], sym("conn_gen")]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("prev"), 0],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0, sym("nxt")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                    ],
                                    [sym("set!"), sym("wl"), [sym("load"), sym("i64"), sym("cp"), 16]],
                                    [sym("set!"), sym("node"), sym("cur")],
                                    [sym("break")]
                                ]
                            ],
                            [sym("set!"), sym("prev"), sym("cur")],
                            [sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [
                    sym("if"),
                    [sym("!="), sym("node"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_acr_rmon_free", sym("node")],
                        [
                            sym("let"),
                            [[sym("wact"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("wl")]]],
                            [
                                sym("if"),
                                [sym("!="), sym("wact"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("call-void"),
                                        "rt_acr_deliver_rmon_down",
                                        sym("wact"),
                                        sym("ref"),
                                        sym("remote_pid"),
                                        sym("reason_code")
                                    ],
                                    [sym("call-void"), "rt_acr_desc_release", sym("wact")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Collect generation-scoped remote-monitor cleanup and incoming watcher allocation.
# local
def xa_acr_links_remote_monitor_cleanup():
    return [
        [
            sym("routine"),
            "rt_acr_rmon_flush_node_gen",
            [[sym("peer_node"), sym("i64")], [sym("conn_gen"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rmon_head"]], 0],
                    0
                ],
                [sym("ret")]
            ],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rmon_lock"]],
                    [sym("hd"), sym("i64"), [sym("sym-addr"), "acr_rmon_head"]],
                    [sym("detached"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("let"),
                    [
                        [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0]],
                        [sym("prev"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("let"),
                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32], sym("peer_node")],
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 40], sym("conn_gen")]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("prev"), 0],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0, sym("nxt")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("detached")],
                                    [sym("set!"), sym("detached"), sym("cur")]
                                ],
                                [sym("set!"), sym("prev"), sym("cur")]
                            ],
                            [sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [
                    sym("let"),
                    [[sym("c"), sym("i64"), sym("detached")]],
                    [
                        sym("while"),
                        [sym("!="), sym("c"), 0],
                        [
                            sym("let"),
                            [
                                [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 0]],
                                [sym("ref"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 8]],
                                [sym("wl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 16]],
                                [sym("rp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 24]]
                            ],
                            [sym("call-void"), "rt_acr_rmon_free", sym("c")],
                            [
                                sym("let"),
                                [[sym("wact"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("wl")]]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("wact"), 0],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_acr_deliver_rmon_down", sym("wact"), sym("ref"), sym("rp"), 3],
                                        [sym("call-void"), "rt_acr_desc_release", sym("wact")]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("c"), sym("nxt")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_rmon_purge_watcher",
            [[sym("watcher_lid"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rmon_lock"]],
                    [sym("hd"), sym("i64"), [sym("sym-addr"), "acr_rmon_head"]],
                    [sym("detached"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("let"),
                    [
                        [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0]],
                        [sym("prev"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("let"),
                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], sym("watcher_lid")],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("prev"), 0],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0, sym("nxt")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("detached")],
                                    [sym("set!"), sym("detached"), sym("cur")]
                                ],
                                [sym("set!"), sym("prev"), sym("cur")]
                            ],
                            [sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [
                    sym("let"),
                    [[sym("c"), sym("i64"), sym("detached")]],
                    [
                        sym("while"),
                        [sym("!="), sym("c"), 0],
                        [
                            sym("let*"),
                            [
                                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("c")]],
                                [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]],
                                [sym("ref"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]],
                                [sym("rp"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 24]],
                                [sym("tn"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 32]],
                                [sym("cgen"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 40]],
                                [sym("wn"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 48]]
                            ],
                            [sym("call-void"), "rt_acr_rmon_free", sym("c")],
                            [
                                sym("call-void"),
                                "rt_acr_node_send_demon_async",
                                sym("rp"),
                                sym("tn"),
                                sym("wn"),
                                sym("watcher_lid"),
                                sym("ref"),
                                sym("cgen")
                            ],
                            [sym("set!"), sym("c"), sym("nxt")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_rwatch_alloc",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rwatch_fl_lock"]],
                    [sym("fl"), sym("i64"), [sym("sym-addr"), "acr_rwatch_fl_head"]],
                    [sym("n"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [sym("set!"), sym("n"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0]],
                [
                    sym("if"),
                    [sym("!="), sym("n"), 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("fl")],
                        0,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 0]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [
                    sym("if"),
                    [sym("=="), sym("n"), 0],
                    [sym("set!"), sym("n"), [sym("call"), "rt_perm_alloc_try", 64]]
                ],
                [sym("ret"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_rwatch_free",
            [[sym("n"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("n"), 0], [sym("ret")]],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_rwatch_fl_lock"]],
                    [sym("fl"), sym("i64"), [sym("sym-addr"), "acr_rwatch_fl_head"]]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("n")],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fl")], 0, sym("n")],
                [sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ]
    ]

# Collect the operations that attach, remove and purge incoming watchers.
# local
def xa_acr_links_remote_watcher_registry():
    return [
        [
            sym("routine"),
            "rt_acr_rwatch_attach",
            [
                [sym("target_lid"), sym("i64")],
                [sym("remote_pid"), sym("i64")],
                [sym("watcher_node"), sym("i64")],
                [sym("watcher_lid"), sym("i64")],
                [sym("ref"), sym("i64")],
                [sym("conn"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("conn"), 0], [sym("ret"), -1]],
            [
                sym("let"),
                [[sym("target"), sym("i64"), [sym("call"), "rt_acr_tbl_lookup", sym("target_lid")]]],
                [sym("if"), [sym("=="), sym("target"), 0], [sym("ret"), 0]],
                [
                    sym("let"),
                    [[sym("rn"), sym("i64"), [sym("call"), "rt_acr_rwatch_alloc"]]],
                    [
                        sym("if"),
                        [sym("=="), sym("rn"), 0],
                        [sym("progn"), [sym("call-void"), "rt_acr_desc_release", sym("target")], [sym("ret"), -1]]
                    ],
                    [
                        sym("let"),
                        [[sym("mlk"), sym("i64"), [sym("+"), sym("target"), 64]], [sym("status"), sym("i64"), 0]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rn")], 8, sym("target_lid")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rn")], 16, sym("remote_pid")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rn")], 24, sym("watcher_node")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rn")], 32, sym("watcher_lid")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rn")], 40, sym("ref")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rn")], 48, sym("conn")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("rn")], 56, 0],
                        [sym("call-void"), "rt_spin_lock", sym("mlk")],
                        [
                            sym("if"),
                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88], 0],
                            [
                                sym("let"),
                                [
                                    [sym("rlk"), sym("i64"), [sym("sym-addr"), "acr_rwatch_lock"]],
                                    [sym("rhd"), sym("i64"), [sym("sym-addr"), "acr_rwatch_head"]],
                                    [sym("dup"), sym("i64"), 0]
                                ],
                                [sym("call-void"), "rt_spin_lock", sym("rlk")],
                                [
                                    sym("let"),
                                    [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0]]],
                                    [
                                        sym("while"),
                                        [sym("!="), sym("cur"), 0],
                                        [
                                            sym("let"),
                                            [[sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                                            [
                                                sym("if"),
                                                [
                                                    sym("and"),
                                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 24], sym("watcher_node")],
                                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 32], sym("watcher_lid")],
                                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 40], sym("ref")]
                                                ],
                                                [sym("progn"), [sym("set!"), sym("dup"), 1], [sym("break")]]
                                            ]
                                        ],
                                        [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("dup"), 0],
                                    [sym("set!"), sym("status"), 2],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("gcnt"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]], 0]
                                            ],
                                            [sym("ccnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("conn")], 32]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("or"), [sym(">="), sym("ccnt"), 4096], [sym(">="), sym("gcnt"), 16384]],
                                            [sym("set!"), sym("status"), -1],
                                            [
                                                sym("progn"),
                                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("conn")], 16, 1],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("conn")], 32, [sym("+"), sym("ccnt"), 1]],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("rn")],
                                                    0,
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0]
                                                ],
                                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0, sym("rn")],
                                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]], 0, 1],
                                                [sym("set!"), sym("status"), 1]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("call-void"), "rt_spin_unlock", sym("rlk")]
                            ]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                        [sym("call-void"), "rt_acr_desc_release", sym("target")],
                        [sym("if"), [sym("!="), sym("status"), 1], [sym("call-void"), "rt_acr_rwatch_free", sym("rn")]],
                        [sym("ret"), sym("status")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_rwatch_remove",
            [
                [sym("conn"), sym("i64")],
                [sym("target_lid"), sym("i64")],
                [sym("watcher_node"), sym("i64")],
                [sym("watcher_lid"), sym("i64")],
                [sym("ref"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("=="), sym("conn"), 0],
                    [
                        sym("=="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]], 0],
                        0
                    ]
                ],
                [sym("ret")]
            ],
            [
                sym("let"),
                [
                    [sym("rlk"), sym("i64"), [sym("sym-addr"), "acr_rwatch_lock"]],
                    [sym("rhd"), sym("i64"), [sym("sym-addr"), "acr_rwatch_head"]],
                    [sym("found"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_spin_lock", sym("rlk")],
                [
                    sym("let"),
                    [
                        [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0]],
                        [sym("prev"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("let"),
                            [
                                [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 48], sym("conn")],
                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 8], sym("target_lid")],
                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 24], sym("watcher_node")],
                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 32], sym("watcher_lid")],
                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 40], sym("ref")]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("prev"), 0],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0, sym("nxt")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("conn")],
                                        32,
                                        [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("conn")], 32], 1]
                                    ],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]], 0, -1],
                                    [sym("set!"), sym("found"), sym("cur")],
                                    [sym("break")]
                                ]
                            ],
                            [sym("set!"), sym("prev"), sym("cur")],
                            [sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("rlk")],
                [
                    sym("if"),
                    [sym("!="), sym("found"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_acr_rwatch_free", sym("found")],
                        [sym("call-void"), "rt_acr_conn_release", sym("conn")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_rwatch_purge_conn",
            [[sym("conn"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("=="), sym("conn"), 0],
                    [
                        sym("=="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]], 0],
                        0
                    ]
                ],
                [sym("ret")]
            ],
            [
                sym("let"),
                [
                    [sym("rlk"), sym("i64"), [sym("sym-addr"), "acr_rwatch_lock"]],
                    [sym("rhd"), sym("i64"), [sym("sym-addr"), "acr_rwatch_head"]],
                    [sym("detached"), sym("i64"), 0],
                    [sym("removed"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_spin_lock", sym("rlk")],
                [
                    sym("let"),
                    [
                        [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0]],
                        [sym("prev"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("let"),
                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 48], sym("conn")],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("prev"), 0],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0, sym("nxt")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("detached")],
                                    [sym("set!"), sym("detached"), sym("cur")],
                                    [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1]]
                                ],
                                [sym("set!"), sym("prev"), sym("cur")]
                            ],
                            [sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("removed"), 0],
                    [
                        sym("progn"),
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("conn")],
                            32,
                            [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("conn")], 32], sym("removed")]
                        ],
                        [
                            sym("xadd"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]],
                            0,
                            [sym("-"), 0, sym("removed")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("rlk")],
                [
                    sym("let"),
                    [[sym("c"), sym("i64"), sym("detached")]],
                    [
                        sym("while"),
                        [sym("!="), sym("c"), 0],
                        [
                            sym("let"),
                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 0]]],
                            [sym("call-void"), "rt_acr_rwatch_free", sym("c")],
                            [sym("call-void"), "rt_acr_conn_release", sym("conn")],
                            [sym("set!"), sym("c"), sym("nxt")]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Collect the reaper notification and outgoing demonitor routines.
# local
def xa_acr_links_remote_watch_exit():
    return [
        [
            sym("routine"),
            "rt_acr_rwatch_on_exit",
            [[sym("target_lid"), sym("i64")], [sym("is_err"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("rlk"), sym("i64"), [sym("sym-addr"), "acr_rwatch_lock"]],
                    [sym("rhd"), sym("i64"), [sym("sym-addr"), "acr_rwatch_head"]],
                    [sym("detached"), sym("i64"), 0],
                    [sym("removed"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_spin_lock", sym("rlk")],
                [
                    sym("let"),
                    [
                        [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0]],
                        [sym("prev"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("let"),
                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8], sym("target_lid")],
                                [
                                    sym("let"),
                                    [[sym("cn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 48]]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("prev"), 0],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("rhd")], 0, sym("nxt")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("cn"), 0],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("cn")],
                                            32,
                                            [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cn")], 32], 1]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("detached")],
                                    [sym("set!"), sym("detached"), sym("cur")],
                                    [sym("set!"), sym("removed"), [sym("+"), sym("removed"), 1]]
                                ],
                                [sym("set!"), sym("prev"), sym("cur")]
                            ],
                            [sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("removed"), 0],
                    [
                        sym("xadd"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_rwatch_cnt"]],
                        0,
                        [sym("-"), 0, sym("removed")]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("rlk")],
                [
                    sym("let"),
                    [
                        [sym("c"), sym("i64"), sym("detached")],
                        [sym("rc"), sym("i64"), [sym("if"), [sym("=="), sym("is_err"), 0], 0, 1]]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("c"), 0],
                        [
                            sym("let*"),
                            [
                                [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 0]],
                                [sym("rpid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 16]],
                                [sym("wl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 32]],
                                [sym("ref"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 40]],
                                [sym("conn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 48]]
                            ],
                            [sym("call-void"), "rt_acr_rwatch_free", sym("c")],
                            [
                                sym("call-void"),
                                "rt_acr_node_send_down_async",
                                sym("conn"),
                                sym("rpid"),
                                sym("wl"),
                                sym("ref"),
                                sym("rc")
                            ],
                            [sym("set!"), sym("c"), sym("nxt")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_demonitor",
            [[sym("ref_val"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("ref_val")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 0], [sym("ret"), [sym("true")]]],
                [
                    sym("let"),
                    [[sym("ref"), sym("i64"), [sym("sar"), sym("w"), 3]]],
                    [sym("if"), [sym("<="), sym("ref"), 0], [sym("ret"), [sym("true")]]],
                    [sym("call-void"), "rt_w2p_enter_multicore"],
                    [
                        sym("let*"),
                        [
                            [sym("self_act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                            [
                                sym("my_lid"),
                                sym("i64"),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 0], 4294967295]
                            ],
                            [sym("node"), sym("i64"), [sym("call"), "rt_acr_rmon_take_node", sym("ref"), sym("my_lid")]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("node"), 0],
                            [
                                sym("let*"),
                                [
                                    [sym("np"), sym("ptr"), [sym("i64->ptr"), sym("node")]],
                                    [sym("rpid"), sym("i64"), [sym("load"), sym("i64"), sym("np"), 24]],
                                    [sym("tn"), sym("i64"), [sym("load"), sym("i64"), sym("np"), 32]],
                                    [sym("cgen"), sym("i64"), [sym("load"), sym("i64"), sym("np"), 40]],
                                    [sym("wn"), sym("i64"), [sym("load"), sym("i64"), sym("np"), 48]]
                                ],
                                [sym("call-void"), "rt_acr_rmon_free", sym("node")],
                                [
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
                        [sym("ret"), [sym("true")]]
                    ]
                ]
            ]
        ]
    ]

# Return the ACR supervision and remote-monitor runtime routines in manifest order.
def xa_acr_links_routines():
    return xa_append_fast(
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

# Return the exact signature allowlist matching every (routine ...) in xa-acr-links-routines.
def xa_acr_links_expected_sigs():
    return [
        ["rt_acr_otp_link_has_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_otp_link_remove_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_otp_link_remove_lid_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_otp_link_mark_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_otp_link_unmark_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_otp_force_exit", ["i64"], None],
        ["rt_acr_otp_deliver_exit_sym", ["i64", "i64", "i64"], None],
        ["rt_acr_link", ["val"], ["val"]],
        ["rt_acr_unlink", ["val"], ["val"]],
        ["rt_acr_pid_alive", ["val"], ["val"]],
        ["rt_acr_trap_exit", ["val"], ["val"]],
        ["rt_acr_exit_signal", ["val", "val"], ["val"]],
        ["rt_acr_propagate_links", ["i64", "i64"], None],
        ["rt_acr_conn_alloc", None, ["i64"]],
        ["rt_acr_conn_release", ["i64"], None],
        ["rt_acr_conn_close", ["i64"], None],
        ["rt_acr_rmon_alloc", None, ["i64"]],
        ["rt_acr_rmon_free", ["i64"], None],
        ["rt_acr_rmon_add", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_rmon_take_node", ["i64", "i64"], ["i64"]],
        ["rt_acr_deliver_rmon_down", ["i64", "i64", "i64", "i64"], None],
        ["rt_acr_rmon_handle_down", ["i64", "i64", "i64", "i64", "i64"], None],
        ["rt_acr_rmon_flush_node_gen", ["i64", "i64"], None],
        ["rt_acr_rmon_purge_watcher", ["i64"], None],
        ["rt_acr_rwatch_alloc", None, ["i64"]],
        ["rt_acr_rwatch_free", ["i64"], None],
        ["rt_acr_rwatch_attach", ["i64", "i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_rwatch_remove", ["i64", "i64", "i64", "i64", "i64"], None],
        ["rt_acr_rwatch_purge_conn", ["i64"], None],
        ["rt_acr_rwatch_on_exit", ["i64", "i64"], None],
        ["rt_acr_demonitor", ["val"], ["val"]]
    ]

