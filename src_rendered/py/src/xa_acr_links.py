# [Alien pure view (python) | 3 fns, 0 structs | 0 effectful]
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

# Return Alien-S v2 runtime routines implementing actor links, trap-exit, exit signals,
# and reap-time link propagation.
def xa_acr_links_routines():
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
                            [sym("marked"), sym("i64"), 0]
                        ],
                        [sym("call-void"), "rt_spin_lock", sym("mlk")],
                        [
                            sym("if"),
                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 88], 0],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("target")], 192, 2],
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
                                                            sym("progn"),
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("target")], 16, 0],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("target")], 128, 0],
                                                            [sym("call-void"), "rt_acr_runq_push_locked", sym("w"), sym("target")],
                                                            [sym("set!"), sym("need_wake"), [sym("call"), "rt_acr_claim_worker_wake", sym("w")]]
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
                            [sym("sys-void"), sym("futex"), [sym("+"), sym("w"), 32], 129, 1, 0, 0, 0]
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
        ],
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
                        [sym("=="), sym("dst_node"), sym("my_node")],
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
                        [sym("=="), sym("dst_node"), sym("my_node")],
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
                            [sym("if"), [sym("!="), sym("target"), 0], [sym("call-void"), "rt_acr_desc_release", sym("target")]]
                        ]
                    ],
                    [sym("ret"), [sym("true")]]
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
        ],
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
                        [sym("if"), [sym("!="), sym("dst_node"), sym("my_node")], [sym("ret"), [sym("true")]]],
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
                                [sym("peer"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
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
                                        [sym("removed"), sym("i64"), 0],
                                        [sym("palive"), sym("i64"), 0],
                                        [sym("ptrap"), sym("i64"), 0]
                                    ],
                                    [sym("call-void"), "rt_spin_lock", sym("plk")],
                                    [
                                        sym("set!"),
                                        sym("removed"),
                                        [sym("call"), "rt_acr_otp_link_remove_locked", sym("peer"), sym("dying_act")]
                                    ],
                                    [sym("set!"), sym("palive"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 88]],
                                    [sym("set!"), sym("ptrap"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 184]],
                                    [sym("call-void"), "rt_spin_unlock", sym("plk")],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("removed"), 0], [sym("!="), sym("palive"), 0]],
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

# Return the exact signature allowlist matching every (routine ...) in xa-acr-links-routines.
def xa_acr_links_expected_sigs():
    return [
        ["rt_acr_otp_link_has_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_otp_link_remove_locked", ["i64", "i64"], ["i64"]],
        ["rt_acr_otp_force_exit", ["i64"], None],
        ["rt_acr_otp_deliver_exit_sym", ["i64", "i64", "i64"], None],
        ["rt_acr_link", ["val"], ["val"]],
        ["rt_acr_unlink", ["val"], ["val"]],
        ["rt_acr_trap_exit", ["val"], ["val"]],
        ["rt_acr_exit_signal", ["val", "val"], ["val"]],
        ["rt_acr_propagate_links", ["i64", "i64"], None]
    ]

