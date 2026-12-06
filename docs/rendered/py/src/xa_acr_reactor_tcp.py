# [Alien pure view (python) | 1 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Return Alien-S v2 routines for owned-handle TCP reads: the worker scratch-region lookup, the stack-buffer entry for
# threads with no ACR worker, and the shared receive loop.
def xa_acr_reactor_tcp_read_routines():
    return [
        [
            sym("routine"),
            "rt_acr_tcp_rbuf",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("slot"), sym("i64"), [sym("sym-addr"), "acr_tcp_rbufs"]],
                    [sym("pages"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0]],
                    [
                        sym("cw"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 122896]], 0]
                    ],
                    [
                        sym("warr"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_workers_ptr"]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("cw"), 0],
                        [sym("u<"), sym("cw"), sym("warr")],
                        [sym("u>="), [sym("-"), sym("cw"), sym("warr")], 12288]
                    ],
                    [sym("ret"), 0]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("pages"), 0],
                    [
                        sym("let"),
                        [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, 12451840, 3, 16418, -1, 0]]],
                        [sym("if"), [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]], [sym("ret"), 0]],
                        [sym("call"), "rt_acr_madvise", sym("m"), 12451840, 15],
                        [
                            sym("let-mv"),
                            [[sym("seen"), sym("i64")], [sym("ok"), sym("b1")]],
                            [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0, 0, sym("m")],
                            [
                                sym("if"),
                                sym("ok"),
                                [sym("set!"), sym("pages"), sym("m")],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("munmap"), sym("m"), 12451840],
                                    [sym("set!"), sym("pages"), sym("seen")]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("ret"),
                    [sym("+"), sym("pages"), [sym("shl"), [sym("shr"), [sym("-"), sym("cw"), sym("warr")], 6], 16]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tcp_read_stk",
            [
                [sym("fd_val"), sym("val")],
                [sym("max_bytes_val"), sym("val")],
                [sym("timeout_ms_val"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("sbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]]],
                [
                    sym("ret"),
                    [
                        sym("call"),
                        "rt_acr_tcp_read_core",
                        sym("fd_val"),
                        sym("max_bytes_val"),
                        sym("timeout_ms_val"),
                        sym("sbuf")
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_tcp_read_core",
            [
                [sym("fd_val"), sym("val")],
                [sym("max_bytes_val"), sym("val")],
                [sym("timeout_ms_val"), sym("val")],
                [sym("sbuf"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("let"),
                [
                    [sym("fw"), sym("i64"), [sym("val->i64"), sym("fd_val")]],
                    [sym("mw"), sym("i64"), [sym("val->i64"), sym("max_bytes_val")]],
                    [sym("tw"), sym("i64"), [sym("val->i64"), sym("timeout_ms_val")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("fw"), 7], 0],
                        [sym("!="), [sym("and"), sym("mw"), 7], 0],
                        [sym("!="), [sym("and"), sym("tw"), 7], 0]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("max_b"), sym("i64"), [sym("sar"), sym("mw"), 3]],
                        [sym("tmo_ms"), sym("i64"), [sym("sar"), sym("tw"), 3]],
                        [sym("th"), sym("i64"), [sym("sar"), sym("fw"), 3]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("max_b"), 0], [sym(">"), sym("max_b"), 16777216]],
                        [sym("ret"), [None]]
                    ],
                    [
                        sym("let"),
                        [[sym("fd"), sym("i64"), [sym("call"), "rt_acr_tcp_fd_get", sym("th")]]],
                        [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [None]]],
                        [
                            sym("if"),
                            [sym("=="), sym("max_b"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                [sym("ret"), [sym("data"), "acr_d_reactor_empty"]]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("u"),
                                    sym("val"),
                                    [sym("call"), "rt_acr_upb_read", sym("th"), sym("fd"), sym("max_b"), sym("tmo_ms")]
                                ]
                            ],
                            [sym("if"), [sym("!="), [sym("val->i64"), sym("u")], 0], [sym("ret"), sym("u")]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("buf"), sym("i64"), 0],
                                [sym("mcap"), sym("i64"), 0],
                                [sym("deadline"), sym("i64"), -1],
                                [sym("rc"), sym("i64"), -1],
                                [
                                    sym("tslot"),
                                    sym("i64"),
                                    [
                                        sym("+"),
                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_tcp_fd_tbl"]], 0],
                                        [sym("shl"), [sym("and"), sym("th"), 4095], 6]
                                    ]
                                ],
                                [sym("epp"), sym("i64"), [sym("call"), "rt_acr_reactor_fdep_ptr", sym("fd")]],
                                [
                                    sym("dtok"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 24], 1],
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 16],
                                        0
                                    ]
                                ],
                                [
                                    sym("wtok"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("dtok"), 0], [sym("!="), sym("epp"), 0], [sym("!="), sym("tmo_ms"), 0]],
                                        sym("dtok"),
                                        0
                                    ]
                                ],
                                [sym("dlp"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                                [sym("rel_used"), sym("i64"), 0]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("dtok"), 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 16, 0]
                            ],
                            [
                                sym("if"),
                                [sym("<="), sym("max_b"), [sym("if"), [sym("=="), sym("sbuf"), 0], 65536, 4096]],
                                [sym("set!"), sym("buf"), sym("sbuf")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("cap"), sym("i64"), [sym("and"), [sym("+"), sym("max_b"), 4095], -4096]],
                                        [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                        [sym("progn"), [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")], [sym("ret"), [None]]]
                                    ],
                                    [sym("set!"), sym("buf"), sym("m")],
                                    [sym("set!"), sym("mcap"), sym("cap")]
                                ]
                            ],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("=="), sym("sbuf"), 0], [sym("=="), sym("mcap"), 0], [sym("=="), sym("wtok"), 0]],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("buf"), [sym("call"), "rt_acr_tcp_rbuf"]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("buf"), 0],
                                            [sym("progn"), [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")], [sym("ret"), [None]]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("e0"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                [sym("=="), sym("epp"), 0],
                                                0,
                                                [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("epp")], 0]]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("set!"),
                                        sym("rc"),
                                        [
                                            sym("if"),
                                            [sym("!="), sym("wtok"), 0],
                                            -11,
                                            [sym("sys"), sym("recvfrom"), sym("fd"), sym("buf"), sym("max_b"), 64, 0, 0]
                                        ]
                                    ],
                                    [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("rc"), -11],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [
                                                    sym("and"),
                                                    [sym(">"), sym("rc"), 0],
                                                    [sym("<"), sym("rc"), sym("max_b")],
                                                    [sym("!="), sym("epp"), 0],
                                                    [sym("<"), sym("e0"), 2147483648],
                                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 24], 1]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 16, [sym("+"), sym("e0"), 1]]
                                            ],
                                            [sym("break")]
                                        ]
                                    ]
                                ],
                                [sym("if"), [sym("=="), sym("tmo_ms"), 0], [sym("break")]],
                                [
                                    sym("let"),
                                    [[sym("wdl"), sym("i64"), -1], [sym("tk"), sym("i64"), sym("wtok")], [sym("relp"), sym("i64"), 0]],
                                    [sym("set!"), sym("wtok"), 0],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("tmo_ms"), 0],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("rel_used"), 0],
                                            [
                                                sym("progn"),
                                                [sym("set!"), sym("rel_used"), 1],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("dlp")],
                                                    0,
                                                    [sym("*"), [sym("if"), [sym(">"), sym("tmo_ms"), 86400000], 86400000, sym("tmo_ms")], 1000000]
                                                ],
                                                [sym("set!"), sym("relp"), sym("dlp")]
                                            ],
                                            [
                                                sym("let-mv"),
                                                [[sym("d2"), sym("i64")], [sym("w2"), sym("i64")]],
                                                [sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                                                [sym("set!"), sym("deadline"), sym("d2")],
                                                [sym("set!"), sym("wdl"), sym("w2")]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">"), sym("tmo_ms"), 0], [sym("=="), sym("relp"), 0], [sym("<"), sym("wdl"), 0]],
                                        [sym("break")]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("wr"),
                                                sym("i64"),
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("relp"), 0],
                                                    [
                                                        sym("call"),
                                                        "rt_acr_reactor_wait_fd_rel",
                                                        sym("fd"),
                                                        1,
                                                        sym("relp"),
                                                        [sym("+"), sym("th"), 1],
                                                        sym("tk")
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("tk"), 0],
                                                        [sym("call"), "rt_acr_reactor_wait_fd_dl", sym("fd"), 1, sym("wdl"), [sym("+"), sym("th"), 1]],
                                                        [
                                                            sym("call"),
                                                            "rt_acr_reactor_wait_fd_tok",
                                                            sym("fd"),
                                                            1,
                                                            sym("wdl"),
                                                            [sym("+"), sym("th"), 1],
                                                            sym("tk")
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("relp"), 0],
                                            [
                                                sym("let"),
                                                [[sym("d"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dlp")], 0]]],
                                                [sym("if"), [sym(">"), sym("d"), 0], [sym("set!"), sym("deadline"), sym("d")]]
                                            ]
                                        ],
                                        [sym("if"), [sym("<="), sym("wr"), 0], [sym("break")]]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("rc"), 0],
                                    [
                                        sym("!="),
                                        [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("tslot")], 8], 131072],
                                        0
                                    ]
                                ],
                                [sym("set!"), sym("rc"), -1]
                            ],
                            [sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                            [
                                sym("if"),
                                [sym("<="), sym("rc"), 0],
                                [
                                    sym("progn"),
                                    [sym("if"), [sym(">"), sym("mcap"), 0], [sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]],
                                    [sym("ret"), [sym("if"), [sym("=="), sym("rc"), 0], [sym("data"), "acr_d_reactor_empty"], [None]]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("out"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("rc")]]],
                                [sym("if"), [sym(">"), sym("mcap"), 0], [sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]],
                                [sym("ret"), sym("out")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

