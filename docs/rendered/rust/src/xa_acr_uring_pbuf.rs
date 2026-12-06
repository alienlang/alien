// [Alien pure view (rust) | 13 fns, 0 structs | 0 effectful]

/// Return the environment key read once when the DEFER ring mode is chosen.
// local
fn xa_acr_upb_data_forms() -> Val {
    vec![
        vec![sym("data"), "acr_d_env_uring_pbuf", "raw", "ALIEN_ACR_URING_PBUF="],
        vec![sym("data"), "acr_d_env_uring_send_all", "raw", "ALIEN_ACR_URING_SEND_ALL="]
    ]
}

/// Return the provided-buffer-ring lifecycle routines: mode choice, setup, teardown and
/// buffer return. Setup runs on the enabled ring owner under the shard lock.
// local
fn xa_acr_upb_ring_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_upb_choose",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("v"),
                        sym("i64"),
                        vec![
                            sym("call"),
                            "rt_acr_parse_env_u64",
                            vec![sym("val->i64"), vec![sym("data"), "acr_d_env_uring_pbuf"]],
                            21,
                            1,
                            0,
                            256
                        ]
                    ],
                    vec![
                        sym("sa"),
                        sym("i64"),
                        vec![
                            sym("call"),
                            "rt_acr_parse_env_u64",
                            vec![sym("val->i64"), vec![sym("data"), "acr_d_env_uring_send_all"]],
                            25,
                            0,
                            0,
                            1
                        ]
                    ],
                    vec![sym("n"), sym("i64"), 2]
                ],
                vec![sym("if"), vec![sym("=="), sym("v"), 1], vec![sym("set!"), sym("v"), 256]],
                vec![
                    sym("while"),
                    vec![sym("<="), vec![sym("shl"), sym("n"), 1], sym("v")],
                    vec![sym("set!"), sym("n"), vec![sym("shl"), sym("n"), 1]]
                ],
                vec![
                    sym("store-rel"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_uring_pbuf_on"]],
                    0,
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("v"), 2],
                        0,
                        vec![sym("or"), sym("n"), vec![sym("shl"), sym("sa"), 16]]
                    ]
                ],
                vec![sym("ret"), 12801]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_setup",
            vec![vec![sym("r"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("n"),
                        sym("i64"),
                        vec![
                            sym("and"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_uring_pbuf_on"]],
                                0
                            ],
                            65535
                        ]
                    ],
                    vec![
                        sym("st"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("n"), 2],
                            0,
                            vec![sym("sys"), sym("mmap"), 0, 2105344, 3, 34, -1, 0]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("st"), 0], vec![sym("u>"), sym("st"), -4096]],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("base"),
                            sym("i64"),
                            vec![sym("sys"), sym("mmap"), 0, vec![sym("shl"), sym("n"), 12], 3, 34, -1, 0]
                        ],
                        vec![sym("reg"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 40]]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<="), sym("base"), 0], vec![sym("u>"), sym("base"), -4096]],
                        vec![sym("progn"), vec![sym("sys-void"), sym("munmap"), sym("st"), 2105344], vec![sym("ret"), 0]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("n")],
                        vec![
                            sym("let"),
                            vec![vec![sym("e"), sym("i64"), vec![sym("+"), sym("st"), vec![sym("shl"), sym("i"), 4]]]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("e")],
                                0,
                                vec![sym("+"), sym("base"), vec![sym("shl"), sym("i"), 12]]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("e")],
                                8,
                                vec![sym("trunc"), sym("i32"), 4096]
                            ],
                            vec![
                                sym("store"),
                                sym("i16"),
                                vec![sym("i64->ptr"), sym("e")],
                                12,
                                vec![sym("trunc"), sym("i16"), sym("i")]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i16"),
                        vec![sym("i64->ptr"), sym("st")],
                        14,
                        vec![sym("trunc"), sym("i16"), sym("n")]
                    ],
                    vec![sym("memset"), vec![sym("i64->ptr"), sym("reg")], 0, 40],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("reg")], 0, sym("st")],
                    vec![
                        sym("store"),
                        sym("i32"),
                        vec![sym("i64->ptr"), sym("reg")],
                        8,
                        vec![sym("trunc"), sym("i32"), sym("n")]
                    ],
                    vec![
                        sym("store"),
                        sym("i16"),
                        vec![sym("i64->ptr"), sym("reg")],
                        12,
                        vec![sym("trunc"), sym("i16"), 1]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("<"),
                            vec![
                                sym("call"),
                                "rt_acr_sys_io_uring_register",
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 0],
                                22,
                                sym("reg"),
                                1
                            ],
                            0
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("sys-void"), sym("munmap"), sym("base"), vec![sym("shl"), sym("n"), 12]],
                            vec![sym("sys-void"), sym("munmap"), sym("st"), 2105344],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4072, sym("base")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4080, sym("n")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4088, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4064, sym("st")],
                    vec![sym("ret"), sym("n")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_uring_dispose",
            vec![vec![sym("r"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("sq"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 8]],
                    vec![sym("cq"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 16]],
                    vec![sym("es"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 24]],
                    vec![sym("st"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4064]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("st"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("reg"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 40]]]],
                        vec![sym("memset"), vec![sym("i64->ptr"), sym("reg")], 0, 40],
                        vec![
                            sym("store"),
                            sym("i16"),
                            vec![sym("i64->ptr"), sym("reg")],
                            12,
                            vec![sym("trunc"), sym("i16"), 1]
                        ],
                        vec![
                            sym("call"),
                            "rt_acr_sys_io_uring_register",
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 0],
                            23,
                            sym("reg"),
                            1
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4064, 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("es"), 0],
                    vec![
                        sym("sys-void"),
                        sym("munmap"),
                        sym("es"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 48]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("cq"), 0], vec![sym("!="), sym("cq"), sym("sq")]],
                    vec![
                        sym("sys-void"),
                        sym("munmap"),
                        sym("cq"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 40]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("sq"), 0],
                    vec![
                        sym("sys-void"),
                        sym("munmap"),
                        sym("sq"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 32]
                    ]
                ],
                vec![
                    sym("sys-void"),
                    sym("close"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("st"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("sys-void"),
                            sym("munmap"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4072],
                            vec![sym("shl"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 376], 12]
                        ],
                        vec![sym("sys-void"), sym("munmap"), sym("st"), 2105344]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_uring_clear_queue", sym("r")],
                vec![sym("sys-void"), sym("munmap"), sym("r"), 4096]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_recycle_locked",
            vec![vec![sym("r"), sym("i64")], vec![sym("bid"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("ring"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4064]],
                    vec![sym("tail"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4080]],
                    vec![
                        sym("e"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            sym("ring"),
                            vec![
                                sym("shl"),
                                vec![
                                    sym("and"),
                                    sym("tail"),
                                    vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 376], 1]
                                ],
                                4
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("e")],
                    0,
                    vec![
                        sym("+"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4072],
                        vec![sym("shl"), sym("bid"), 12]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    vec![sym("i64->ptr"), sym("e")],
                    8,
                    vec![sym("trunc"), sym("i32"), 4096]
                ],
                vec![
                    sym("store"),
                    sym("i16"),
                    vec![sym("i64->ptr"), sym("e")],
                    12,
                    vec![sym("trunc"), sym("i16"), sym("bid")]
                ],
                vec![sym("set!"), sym("tail"), vec![sym("and"), vec![sym("+"), sym("tail"), 1], 65535]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4080, sym("tail")],
                vec![
                    sym("store-rel"),
                    sym("i16"),
                    vec![sym("i64->ptr"), sym("ring")],
                    14,
                    vec![sym("trunc"), sym("i16"), sym("tail")]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("r")],
                    344,
                    vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 344], 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_ent",
            vec![vec![sym("r"), sym("i64")], vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("ret"),
                vec![
                    sym("+"),
                    vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4064], 8192],
                    vec![sym("shl"), sym("fd"), 5]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_pinned",
            vec![vec![sym("sb"), sym("i64")], vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 64], 0],
                    vec![sym("u>="), sym("fd"), 65536]
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![vec![sym("r"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 48]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("r"), 0],
                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4064], 0]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("e"), sym("i64"), vec![sym("call"), "rt_acr_upb_ent", sym("r"), sym("fd")]]],
                    vec![
                        sym("ret"),
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("or"),
                                    vec![
                                        sym("or"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0],
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 8]
                                    ],
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 24]
                                ],
                                0
                            ],
                            0,
                            1
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Return the SQE and stash routines: SQE construction for both op kinds, ordered stash
/// append/drain, and the forget hook that discards a closing fd's state.
// local
fn xa_acr_upb_stash_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_upb_sqe_locked",
            vec![vec![sym("r"), sym("i64")], vec![sym("id"), sym("i64")], vec![sym("w"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 216], 0],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("id"), 2305843009213693952], 0],
                vec![
                    sym("progn"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![
                                        sym("call"),
                                        "rt_acr_upb_ent",
                                        sym("r"),
                                        vec![sym("-"), vec![sym("and"), sym("id"), 131071], 1]
                                    ]
                                ],
                                0
                            ],
                            sym("id")
                        ],
                        vec![sym("ret"), 1]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("r")],
                        192,
                        vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 192], 1]
                    ]
                ]
            ],
            vec![sym("tailcall"), "rt_acr_upb_put_sqe", sym("r"), sym("id"), sym("w")]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_put_sqe",
            vec![vec![sym("r"), sym("i64")], vec![sym("id"), sym("i64")], vec![sym("w"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![
                        sym(">="),
                        vec![sym("call"), "rt_acr_uring_pending", sym("r")],
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 88]
                    ],
                    vec![sym("=="), vec![sym("call"), "rt_acr_uring_flush_locked", sym("r")], 0]
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("ms"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("id"), 2305843009213693952], 0], 1, 0]
                    ],
                    vec![
                        sym("st"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 64]]
                    ],
                    vec![
                        sym("tail"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("st"), 0]]
                    ],
                    vec![
                        sym("slot"),
                        sym("i64"),
                        vec![sym("and"), sym("tail"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 80]]
                    ],
                    vec![
                        sym("p"),
                        sym("ptr"),
                        vec![
                            sym("i64->ptr"),
                            vec![
                                sym("+"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 24],
                                vec![sym("shl"), sym("slot"), 6]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("p"),
                    0,
                    vec![
                        sym("or"),
                        vec![sym("if"), vec![sym("!="), sym("ms"), 0], 204827, 26],
                        vec![sym("shl"), vec![sym("-"), vec![sym("and"), sym("id"), 131071], 1], 32]
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("p"), 8, 0],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("p"),
                    16,
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("ms"), 0],
                        0,
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 184]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("p"),
                    24,
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("ms"), 0],
                        0,
                        vec![
                            sym("or"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 192],
                            vec![sym("shl"), 16384, 32]
                        ]
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("p"), 32, sym("id")],
                vec![sym("store"), sym("i64"), sym("p"), 40, sym("ms")],
                vec![sym("store"), sym("i64"), sym("p"), 48, 0],
                vec![sym("store"), sym("i64"), sym("p"), 56, 0],
                vec![
                    sym("store"),
                    sym("i32"),
                    vec![
                        sym("i64->ptr"),
                        vec![
                            sym("+"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 72],
                            vec![sym("shl"), sym("slot"), 2]
                        ]
                    ],
                    0,
                    vec![sym("trunc"), sym("i32"), sym("slot")]
                ],
                vec![
                    sym("store-rel"),
                    sym("i32"),
                    sym("st"),
                    0,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("tail"), 1]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("off"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("ms"), 0], 320, 328]]],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("r")],
                        sym("off"),
                        vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], sym("off")], 1]
                    ]
                ],
                vec![sym("ret"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_push_locked",
            vec![
                vec![sym("r"), sym("i64")],
                vec![sym("e"), sym("i64")],
                vec![sym("bid"), sym("i64")],
                vec![sym("n"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("meta"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4064], 4096]
                    ],
                    vec![sym("m"), sym("i64"), vec![sym("+"), sym("meta"), vec![sym("shl"), sym("bid"), 3]]],
                    vec![
                        sym("tail"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("e")], 12]]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    vec![sym("i64->ptr"), sym("m")],
                    0,
                    vec![sym("trunc"), sym("i32"), 0]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    vec![sym("i64->ptr"), sym("m")],
                    4,
                    vec![sym("trunc"), sym("i32"), sym("n")]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("tail"), 0],
                    vec![
                        sym("store"),
                        sym("i32"),
                        vec![
                            sym("i64->ptr"),
                            vec![sym("+"), sym("meta"), vec![sym("shl"), vec![sym("-"), sym("tail"), 1], 3]]
                        ],
                        0,
                        vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("bid"), 1]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        vec![sym("i64->ptr"), sym("e")],
                        8,
                        vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("bid"), 1]]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    vec![sym("i64->ptr"), sym("e")],
                    12,
                    vec![sym("trunc"), sym("i32"), vec![sym("+"), sym("bid"), 1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_take_locked",
            vec![
                vec![sym("r"), sym("i64")],
                vec![sym("e"), sym("i64")],
                vec![sym("dst"), sym("i64")],
                vec![sym("max"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("got"), sym("i64"), 0],
                    vec![
                        sym("meta"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4064], 4096]
                    ],
                    vec![sym("base"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4072]]
                ],
                vec![
                    sym("while"),
                    vec![
                        sym("and"),
                        vec![sym("<"), sym("got"), sym("max")],
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("e")], 8],
                            vec![sym("trunc"), sym("i32"), 0]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("bid"),
                                sym("i64"),
                                vec![
                                    sym("-"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("e")], 8]],
                                    1
                                ]
                            ],
                            vec![sym("m"), sym("i64"), vec![sym("+"), sym("meta"), vec![sym("shl"), sym("bid"), 3]]],
                            vec![sym("off"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 16]],
                            vec![
                                sym("left"),
                                sym("i64"),
                                vec![
                                    sym("-"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("m")], 4]],
                                    sym("off")
                                ]
                            ],
                            vec![
                                sym("k"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("left"), vec![sym("-"), sym("max"), sym("got")]],
                                    vec![sym("-"), sym("max"), sym("got")],
                                    sym("left")
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("k"), 0],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("dst"), sym("got")]],
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("+"), vec![sym("+"), sym("base"), vec![sym("shl"), sym("bid"), 12]], sym("off")]
                                ],
                                sym("k")
                            ]
                        ],
                        vec![sym("set!"), sym("got"), vec![sym("+"), sym("got"), sym("k")]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("k"), sym("left")],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("e")],
                                    8,
                                    vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("m")], 0]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("=="),
                                        vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("e")], 8],
                                        vec![sym("trunc"), sym("i32"), 0]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i32"),
                                        vec![sym("i64->ptr"), sym("e")],
                                        12,
                                        vec![sym("trunc"), sym("i32"), 0]
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 16, 0],
                                vec![sym("call-void"), "rt_acr_upb_recycle_locked", sym("r"), sym("bid")]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("e")],
                                16,
                                vec![sym("+"), sym("off"), sym("k")]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("got")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_forget_locked",
            vec![vec![sym("sb"), sym("i64")], vec![sym("r"), sym("i64")], vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4064], 0],
                    vec![sym("u>="), sym("fd"), 65536]
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("e"), sym("i64"), vec![sym("call"), "rt_acr_upb_ent", sym("r"), sym("fd")]],
                    vec![sym("id"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0]],
                    vec![
                        sym("meta"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4064], 4096]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("e")], 8],
                        vec![sym("trunc"), sym("i32"), 0]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("bid"),
                                sym("i64"),
                                vec![
                                    sym("-"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("e")], 8]],
                                    1
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i32"),
                            vec![sym("i64->ptr"), sym("e")],
                            8,
                            vec![
                                sym("load"),
                                sym("i32"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("meta"), vec![sym("shl"), sym("bid"), 3]]],
                                0
                            ]
                        ],
                        vec![sym("call-void"), "rt_acr_upb_recycle_locked", sym("r"), sym("bid")]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 8, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 16, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 24, 0],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("id"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("r")],
                            208,
                            vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 208], 1]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("r")],
                            360,
                            vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 360], 1]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), sym("id")], 0],
                            vec![sym("ret"), 2]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("call"), "rt_acr_uring_local_p", sym("sb")], 0],
                            vec![sym("ret"), 1]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("r")],
                            248,
                            vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 248], 1]
                        ],
                        vec![sym("call-void"), "rt_acr_uring_kick", sym("sb")]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ]
    ]
}

/// Return the completion-side routines: multishot RECV and SEND CQE delivery, SEND
/// cancellation and ring teardown. Each keeps kernel-visible memory reserved until it is safe.
// local
fn xa_acr_upb_cqe_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_upb_ms_cqe_locked",
            vec![
                vec![sym("sb"), sym("i64")],
                vec![sym("r"), sym("i64")],
                vec![sym("id"), sym("i64")],
                vec![sym("res"), sym("i64")],
                vec![sym("flags"), sym("i64")],
                vec![sym("wake0"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("fd"), sym("i64"), vec![sym("-"), vec![sym("and"), sym("id"), 131071], 1]],
                    vec![sym("e"), sym("i64"), vec![sym("call"), "rt_acr_upb_ent", sym("r"), sym("fd")]],
                    vec![sym("bid"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("flags"), 16], 65535]],
                    vec![
                        sym("buf"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), vec![sym("and"), sym("flags"), 1], 0],
                                vec![sym("!="), sym("res"), -105],
                                vec![sym("u<"), sym("bid"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 376]]
                            ],
                            1,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("buf"), 0],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("r")],
                        336,
                        vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 336], 1]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0], sym("id")],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("buf"), 0],
                            vec![sym("call-void"), "rt_acr_upb_recycle_locked", sym("r"), sym("bid")]
                        ],
                        vec![sym("ret"), sym("wake0")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("buf"), 0],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("res"), 0],
                        vec![sym("call-void"), "rt_acr_upb_push_locked", sym("r"), sym("e"), sym("bid"), sym("res")],
                        vec![sym("call-void"), "rt_acr_upb_recycle_locked", sym("r"), sym("bid")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), sym("flags"), 2], 0],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0, 0],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("res"), -105],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("r")],
                                352,
                                vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 352], 1]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), sym("res"), 0],
                                vec![
                                    sym("and"),
                                    vec![sym("<"), sym("res"), 0],
                                    vec![sym("!="), sym("res"), -105],
                                    vec![sym("!="), sym("res"), -125]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("e")],
                                24,
                                vec![sym("if"), vec![sym("=="), sym("res"), 0], 1, sym("res")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("res"), 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 272, 1]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("flags"), 2], 0],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("r")],
                        200,
                        vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 200], 1]
                    ]
                ],
                vec![sym("tailcall"), "rt_acr_upb_deliver_locked", sym("sb"), sym("r"), sym("fd"), sym("wake0")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_deliver_locked",
            vec![
                vec![sym("sb"), sym("i64")],
                vec![sym("r"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("wake0"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("e"), sym("i64"), vec![sym("call"), "rt_acr_upb_ent", sym("r"), sym("fd")]],
                    vec![sym("wake"), sym("i64"), sym("wake0")]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("c0"), sym("i64")], vec![sym("noff"), sym("i64")]],
                    vec![sym("call"), "rt_acr_reactor_fd_iter", vec![sym("+"), sym("sb"), 24], sym("fd")],
                    vec![
                        sym("let"),
                        vec![vec![sym("w"), sym("i64"), sym("c0")]],
                        vec![
                            sym("while"),
                            vec![sym("!="), sym("w"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("n"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), sym("noff")]], 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 112], 4],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("rc"),
                                                sym("i64"),
                                                vec![
                                                    sym("call"),
                                                    "rt_acr_upb_take_locked",
                                                    sym("r"),
                                                    sym("e"),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 184],
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 192]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("rc"), 0],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("end"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 24]]],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 24, 0],
                                                vec![
                                                    sym("set!"),
                                                    sym("rc"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("end"), 1],
                                                        -2000,
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("end"), 0],
                                                            sym("end"),
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0], 0],
                                                                -105,
                                                                0
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("ret"), sym("wake")]],
                                        vec![sym("call-void"), "rt_acr_reactor_unlink_locked", vec![sym("+"), sym("sb"), 24], sym("w")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48, sym("rc")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0, sym("wake")],
                                        vec![sym("set!"), sym("wake"), sym("w")]
                                    ]
                                ],
                                vec![sym("set!"), sym("w"), sym("n")]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("wake")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_find_locked",
            vec![
                vec![sym("whd"), sym("i64")],
                vec![sym("r"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("id"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let-mv"),
                vec![vec![sym("c0"), sym("i64")], vec![sym("noff"), sym("i64")]],
                vec![sym("call"), "rt_acr_reactor_fd_iter", sym("whd"), sym("fd")],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), sym("c0")]],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("w"), 0],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104], sym("id")],
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 112], 3]
                            ],
                            vec![sym("ret"), sym("w")]
                        ],
                        vec![
                            sym("set!"),
                            sym("w"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), sym("noff")]], 0]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("slot"), sym("i64"), vec![sym("+"), sym("r"), 4088]]],
                vec![
                    sym("while"),
                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0], 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104], sym("id")],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("slot")],
                                    0,
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0]
                                ],
                                vec![sym("ret"), vec![sym("-"), 0, sym("w")]]
                            ]
                        ],
                        vec![sym("set!"), sym("slot"), sym("w")]
                    ]
                ]
            ],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_cqe_locked",
            vec![
                vec![sym("sb"), sym("i64")],
                vec![sym("r"), sym("i64")],
                vec![sym("id"), sym("i64")],
                vec![sym("res"), sym("i64")],
                vec![sym("flags"), sym("i64")],
                vec![sym("wake0"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4064], 0],
                vec![sym("ret"), sym("wake0")]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("id"), 2305843009213693952], 0],
                vec![
                    sym("tailcall"),
                    "rt_acr_upb_ms_cqe_locked",
                    sym("sb"),
                    sym("r"),
                    sym("id"),
                    sym("res"),
                    sym("flags"),
                    sym("wake0")
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), sym("r")],
                368,
                vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 368], 1]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("whd"), sym("i64"), vec![sym("+"), sym("sb"), 24]],
                    vec![
                        sym("w0"),
                        sym("i64"),
                        vec![
                            sym("call"),
                            "rt_acr_upb_find_locked",
                            sym("whd"),
                            sym("r"),
                            vec![sym("-"), vec![sym("and"), sym("id"), 131071], 1],
                            sym("id")
                        ]
                    ],
                    vec![
                        sym("w"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("<"), sym("w0"), 0], vec![sym("-"), 0, sym("w0")], sym("w0")]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("w"), 0], vec![sym("ret"), sym("wake0")]],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("w0"), 0],
                    vec![sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("w")],
                    48,
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("<"), sym("w0"), 0], vec![sym("<="), sym("res"), 0]],
                        -125,
                        sym("res")
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 176, sym("flags")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0, sym("wake0")],
                vec![sym("ret"), sym("w")]
            ]
        ]
    ]
}

/// Return the cancellation and teardown routines: reserved-waiter cancellation (oneshot ADDs and SEND
/// ops), ring retirement, and the test counters. None releases memory the kernel may still touch.
// local
fn xa_acr_upb_cancel_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_uring_cancel_locked",
            vec![vec![sym("sb"), sym("i64")], vec![sym("w"), sym("i64")], vec![sym("res"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 112], 3],
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_acr_upb_cancel_locked", sym("sb"), sym("w"), sym("res")],
                    vec![sym("ret")]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("id"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104]]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48, sym("res")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("w")],
                    104,
                    vec![sym("xor"), sym("id"), -1]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("id"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("r"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 40]]],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72, 7],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("w")],
                            0,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 144]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 144, sym("w")],
                        vec![sym("call-void"), "rt_acr_uring_queue_locked", sym("sb"), sym("w")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_cancel_locked",
            vec![vec![sym("sb"), sym("i64")], vec![sym("w"), sym("i64")], vec![sym("res"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("r"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 48]]],
                vec![sym("if"), vec![sym("=="), sym("r"), 0], vec![sym("ret")]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 160, 1],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 168, sym("res")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("w")],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4088]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4088, sym("w")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("r")],
                    360,
                    vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 360], 1]
                ],
                vec![
                    sym("call"),
                    "rt_acr_uring_cancel_token_locked",
                    sym("r"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("call"), "rt_acr_uring_local_p", sym("sb")], 0],
                    vec![sym("call-void"), "rt_acr_uring_kick", sym("sb")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_retire_locked",
            vec![vec![sym("sb"), sym("i64")], vec![sym("r"), sym("i64")], vec![sym("wake0"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4064], 0],
                vec![sym("ret"), sym("wake0")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("whd"), sym("i64"), vec![sym("+"), sym("sb"), 24]],
                    vec![
                        sym("wake"),
                        sym("i64"),
                        vec![sym("call"), "rt_acr_uring_harvest_locked", sym("sb"), sym("r"), sym("wake0")]
                    ],
                    vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("whd")], 0]]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("w"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0]]],
                        vec![
                            sym("if"),
                            vec![sym(">="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 112], 3],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("e"),
                                        sym("i64"),
                                        vec![
                                            sym("call"),
                                            "rt_acr_upb_ent",
                                            sym("r"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16]
                                        ]
                                    ],
                                    vec![
                                        sym("got"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 112], 3],
                                            0,
                                            vec![
                                                sym("call"),
                                                "rt_acr_upb_take_locked",
                                                sym("r"),
                                                sym("e"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 184],
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 192]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("end"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![sym(">"), sym("got"), 0],
                                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 112], 3]
                                            ],
                                            0,
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 24]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("end"), 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 24, 0]
                                ],
                                vec![sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("w")],
                                    48,
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("got"), 0],
                                        sym("got"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("end"), 1],
                                            -2000,
                                            vec![sym("if"), vec![sym("!="), sym("end"), 0], sym("end"), -1000]
                                        ]
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0, sym("wake")],
                                vec![sym("set!"), sym("wake"), sym("w")]
                            ]
                        ],
                        vec![sym("set!"), sym("w"), sym("n")]
                    ]
                ],
                vec![sym("set!"), sym("w"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4088]],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("w"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0]]],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48, -125],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0, sym("wake")],
                        vec![sym("set!"), sym("wake"), sym("w")],
                        vec![sym("set!"), sym("w"), sym("n")]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4088, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 368, 0],
                vec![sym("call-void"), "rt_acr_upb_spill_all_locked", sym("r")],
                vec![sym("ret"), sym("wake")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_test_stat",
            vec![vec![sym("which"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("<"), sym("which"), 16],
                vec![sym("tailcall"), "rt_acr_uring_test_stat", sym("which")]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("which"), 25],
                vec![
                    sym("ret"),
                    vec![
                        sym("and"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_uring_pbuf_on"]],
                            0
                        ],
                        65535
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("u>"), sym("which"), 26],
                    vec![
                        sym("=="),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_inited"]],
                            0
                        ],
                        0
                    ]
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("ws"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_wshards"]],
                            0
                        ]
                    ],
                    vec![
                        sym("nw"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_nwshards"]],
                            0
                        ]
                    ],
                    vec![sym("i"), sym("i64"), 0],
                    vec![sym("n"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("and"), vec![sym("!="), sym("ws"), 0], vec![sym("<"), sym("i"), sym("nw")]],
                    vec![
                        sym("let"),
                        vec![vec![sym("sb"), sym("i64"), vec![sym("+"), sym("ws"), vec![sym("shl"), sym("i"), 7]]]],
                        vec![sym("call-void"), "rt_spin_lock", sym("sb")],
                        vec![
                            sym("let"),
                            vec![vec![sym("r"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 48]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("which"), 26],
                                    vec![sym("!="), sym("r"), 0],
                                    vec![sym(">"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 160], 0]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 216, 1],
                                    vec![sym("call-void"), "rt_acr_uring_kick", sym("sb")],
                                    vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("<"), sym("which"), 26],
                                    vec![sym("!="), sym("r"), 0],
                                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4064], 0]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("n"),
                                    vec![
                                        sym("+"),
                                        sym("n"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("which"), 16],
                                            1,
                                            vec![
                                                sym("load"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("r")],
                                                vec![sym("+"), 320, vec![sym("shl"), vec![sym("-"), sym("which"), 17], 3]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_spin_unlock", sym("sb")]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), sym("n")]
            ]
        ]
    ]
}

/// Return the actor-side routines: routing, parking a reader or SEND waiter and the read
/// hook. Every exit before a kernel op exists leaves the socket untouched for epoll.
// local
fn xa_acr_upb_op_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_upb_begin",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("u>="), sym("fd"), 65536], vec![sym("ret"), 0]],
            vec![sym("call-void"), "rt_acr_reactor_ensure"],
            vec![
                sym("let"),
                vec![vec![sym("sb"), sym("i64"), vec![sym("call"), "rt_acr_reactor_lock_route", sym("fd"), 1]]],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("call"), "rt_acr_uring_local_p", sym("sb")], 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("call"), "rt_acr_upb_pinned", sym("sb"), sym("fd")], 0],
                            vec![sym("ret"), sym("sb")]
                        ],
                        vec![sym("call-void"), "rt_spin_unlock", sym("sb")],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("r"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 48]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("r"), 0],
                            vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 216], 0],
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 232], 0],
                            vec![
                                sym("=="),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 240], 8192],
                                0
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("r"), 0],
                                    vec![sym("!="), vec![sym("call"), "rt_acr_upb_pinned", sym("sb"), sym("fd")], 0]
                                ],
                                vec![sym("ret"), sym("sb")]
                            ],
                            vec![sym("call-void"), "rt_spin_unlock", sym("sb")],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 376], 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("n"), sym("i64"), vec![sym("call"), "rt_acr_upb_setup", sym("r")]]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("r")],
                                376,
                                vec![sym("if"), vec![sym("=="), sym("n"), 0], -1, sym("n")]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 376], 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("sb")], vec![sym("ret"), 0]]
                    ],
                    vec![sym("ret"), vec![sym("or"), sym("sb"), 1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_park",
            vec![vec![sym("sb"), sym("i64")], vec![sym("w"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("r"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 48]],
                    vec![sym("act"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 40]],
                    vec![sym("dl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 32]],
                    vec![
                        sym("op"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 112], 3],
                            1,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("sb")], vec![sym("ret"), -4]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![
                            sym("call"),
                            "rt_acr_tcp_fd_live_p",
                            vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 64], 1]
                        ],
                        0
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("sb")], vec![sym("ret"), -9]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 56, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 88, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 160, 0],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("op"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("tok"),
                                sym("i64"),
                                vec![
                                    sym("call"),
                                    "rt_acr_upb_token_locked",
                                    sym("r"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("tok"), 0],
                            vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("sb")], vec![sym("ret"), -1000]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104, sym("tok")]
                    ]
                ],
                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 216, 0],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("dl"), 0],
                        vec![sym("<"), vec![sym("call"), "rt_acr_reactor_heap_push", sym("sb"), sym("w")], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("sb")], vec![sym("ret"), -12]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("op"), 0],
                        vec![
                            sym("=="),
                            vec![
                                sym("call"),
                                "rt_acr_uring_enqueue_locked",
                                sym("r"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104],
                                sym("w")
                            ],
                            0
                        ]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_reactor_heap_remove", sym("sb"), sym("w")],
                        vec![sym("call-void"), "rt_spin_unlock", sym("sb")],
                        vec![sym("ret"), -1000]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_reactor_link_locked", vec![sym("+"), sym("sb"), 24], sym("w")],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("op"), 0],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("r")],
                        368,
                        vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 368], 1]
                    ]
                ],
                vec![
                    sym("call-void"),
                    "rt_acr_reactor_publish_wait",
                    sym("sb"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 64],
                    sym("dl"),
                    2
                ],
                vec![sym("call-void"), "rt_acr_park_wait_io", sym("act")],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 56], 0],
                    vec![sym("call-void"), "rt_acr_park_wait_io", sym("act")]
                ],
                vec![sym("ret"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_token_locked",
            vec![vec![sym("r"), sym("i64")], vec![sym("fd"), sym("i64")], vec![sym("ms"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("gen"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 128], 1]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("gen"), 17592186044416],
                    vec![
                        sym("progn"),
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 216, 1],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 128, sym("gen")],
                vec![
                    sym("ret"),
                    vec![
                        sym("or"),
                        vec![
                            sym("or"),
                            vec![
                                sym("or"),
                                4611686018427387904,
                                vec![sym("if"), vec![sym("!="), sym("ms"), 0], 2305843009213693952, 0]
                            ],
                            vec![sym("shl"), sym("gen"), 17]
                        ],
                        vec![sym("+"), sym("fd"), 1]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_stream_p",
            vec![vec![sym("th"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tbl"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_fd_tbl"]], 0]
                    ]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("tbl"), 0],
                            vec![
                                sym("=="),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![
                                        sym("i64->ptr"),
                                        vec![sym("+"), sym("tbl"), vec![sym("shl"), vec![sym("and"), sym("th"), 4095], 6]]
                                    ],
                                    24
                                ],
                                1
                            ]
                        ],
                        1,
                        0
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_fill",
            vec![
                vec![sym("w"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("th"), sym("i64")],
                vec![sym("op"), sym("i64")],
                vec![sym("rel"), sym("i64")],
                vec![sym("dl"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16, sym("fd")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("w")],
                    24,
                    vec![sym("if"), vec![sym("=="), sym("op"), 27], 1, 4]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("w")],
                    32,
                    vec![sym("if"), vec![sym("!="), sym("rel"), 0], 1, sym("dl")]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 40, sym("act")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 64, vec![sym("+"), sym("th"), 1]],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("w")],
                    112,
                    vec![sym("if"), vec![sym("=="), sym("op"), 27], 4, 3]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 144, sym("rel")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 152, sym("op")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 168, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 176, 0]
            ]
        ]
    ]
}

/// Return the read routines: stash drain or RECV arm and park under the home shard lock, and the
/// rt_acr_tcp_read hook that turns the result into an Alien string or hands over to epoll.
// local
fn xa_acr_upb_read_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_upb_unlock_wake",
            vec![vec![sym("sb"), sym("i64")], vec![sym("wake"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-void"), "rt_spin_unlock", sym("sb")],
            vec![
                sym("if"),
                vec![sym("!="), sym("wake"), 0],
                vec![sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_recv_locked",
            vec![
                vec![sym("sb"), sym("i64")],
                vec![sym("w"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("local"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("r"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 48]],
                    vec![sym("e"), sym("i64"), vec![sym("call"), "rt_acr_upb_ent", sym("r"), sym("fd")]],
                    vec![sym("detach"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 168]],
                    vec![
                        sym("wk"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 32], -1],
                                vec![sym("!="), sym("local"), 0],
                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0], 0],
                                vec![
                                    sym("=="),
                                    vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("e")], 8],
                                    vec![sym("trunc"), sym("i32"), 0]
                                ],
                                vec![sym("!="), vec![sym("call"), "rt_acr_uring_cq_ready", sym("r")], 0]
                            ],
                            vec![sym("call"), "rt_acr_uring_harvest_locked", sym("sb"), sym("r"), 0],
                            0
                        ]
                    ],
                    vec![
                        sym("got"),
                        sym("i64"),
                        vec![
                            sym("call"),
                            "rt_acr_upb_take_locked",
                            sym("r"),
                            sym("e"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 184],
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 192]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("got"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_upb_unlock_wake", sym("sb"), sym("wk")],
                        vec![sym("ret"), sym("got")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("end"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 24]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("end"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 24, 0],
                            vec![sym("call-void"), "rt_acr_upb_unlock_wake", sym("sb"), sym("wk")],
                            vec![sym("ret"), vec![sym("if"), vec![sym("=="), sym("end"), 1], -2000, sym("end")]]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 32], -1],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_upb_unlock_wake", sym("sb"), sym("wk")],
                        vec![
                            sym("ret"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0], 0],
                                -1000,
                                -11
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("detach"), 0],
                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("sb")], vec![sym("ret"), -1000]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0], 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("tok"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("local"), 0],
                                    0,
                                    vec![sym("call"), "rt_acr_upb_token_locked", sym("r"), sym("fd"), 1]
                                ]
                            ],
                            vec![sym("sp"), sym("i64"), vec![sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), sym("tok"), 0],
                                vec![sym("=="), vec![sym("call"), "rt_acr_uring_enqueue_locked", sym("r"), sym("tok"), 0], 0]
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("sb")], vec![sym("ret"), -1000]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0, sym("tok")],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 24], 0],
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("load"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("call"), "rt_acr_reactor_fdwt_ptr", sym("fd")]],
                                        0
                                    ],
                                    0
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("wid"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 24]],
                                    vec![sym("armed"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 48]]
                                ],
                                vec![sym("call-void"), "rt_acr_uring_unwatch_locked", sym("r"), sym("sp")],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("armed"), 0],
                                    vec![sym("call"), "rt_acr_uring_cancel_token_locked", sym("r"), sym("wid")]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("local"), 0], vec![sym("!="), sym("detach"), 0]],
                    vec![
                        sym("progn"),
                        vec![
                            sym("call"),
                            "rt_acr_uring_cancel_token_locked",
                            sym("r"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("local"), 0],
                            vec![sym("call-void"), "rt_acr_uring_kick", sym("sb")]
                        ]
                    ]
                ],
                vec![sym("tailcall"), "rt_acr_upb_park", sym("sb"), sym("w")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_ring_read",
            vec![
                vec![sym("sbl"), sym("i64")],
                vec![sym("w"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("th"), sym("i64")],
                vec![sym("stg"), sym("i64")],
                vec![sym("max_b"), sym("i64")],
                vec![sym("tmo_ms"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("rel"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("tmo_ms"), 0],
                            vec![
                                sym("*"),
                                vec![sym("if"), vec![sym(">"), sym("tmo_ms"), 86400000], 86400000, sym("tmo_ms")],
                                1000000
                            ],
                            0
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_upb_fill", sym("w"), sym("fd"), sym("th"), 27, sym("rel"), 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 184, sym("stg")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("w")],
                    192,
                    vec![sym("if"), vec![sym(">"), sym("max_b"), 4096], 4096, sym("max_b")]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tmo_ms"), 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 32, -1]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("and"), sym("sbl"), 1], 0],
                        vec![sym("!="), sym("rel"), 0]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 144, 0],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("w")],
                            32,
                            vec![sym("if"), vec![sym("<"), sym("now"), 0], 1, vec![sym("+"), sym("now"), sym("rel")]]
                        ]
                    ]
                ],
                vec![
                    sym("tailcall"),
                    "rt_acr_upb_recv_locked",
                    vec![sym("and"), sym("sbl"), -2],
                    sym("w"),
                    sym("fd"),
                    vec![sym("and"), sym("sbl"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_read_result",
            vec![vec![sym("th"), sym("i64")], vec![sym("rc0"), sym("i64")], vec![sym("stg"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("rc"), sym("i64"), sym("rc0")],
                    vec![
                        sym("tslot"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_fd_tbl"]], 0],
                            vec![sym("shl"), vec![sym("and"), sym("th"), 4095], 6]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("rc"), -2000],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("tslot")], 8], 131072],
                            0
                        ]
                    ],
                    vec![sym("set!"), sym("rc"), -1]
                ],
                vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("rc"), -2000],
                    vec![sym("ret"), vec![sym("data"), "acr_d_reactor_empty"]]
                ],
                vec![sym("if"), vec![sym("<="), sym("rc"), 0], vec![sym("ret"), vec![None]]],
                vec![
                    sym("let"),
                    vec![vec![sym("out"), sym("val"), vec![sym("call"), "rt_w1s_str_from_buf", sym("stg"), sym("rc")]]],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_read",
            vec![
                vec![sym("th"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("max_b"), sym("i64")],
                vec![sym("tmo_ms"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![
                        sym("=="),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_uring_pbuf_on"]],
                            0
                        ],
                        0
                    ],
                    vec![sym("=="), vec![sym("call"), "rt_acr_upb_stream_p", sym("th")], 0]
                ],
                vec![sym("ret"), vec![sym("fix-word"), 0]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("stg"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![
                        sym("tslot"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_fd_tbl"]], 0],
                            vec![sym("shl"), vec![sym("and"), sym("th"), 4095], 6]
                        ]
                    ],
                    vec![
                        sym("rc"),
                        sym("i64"),
                        vec![
                            sym("call"),
                            "rt_acr_upb_spill_take",
                            sym("th"),
                            sym("stg"),
                            vec![sym("if"), vec![sym(">"), sym("max_b"), 4096], 4096, sym("max_b")]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("rc"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("v"),
                                sym("val"),
                                vec![sym("call"), "rt_acr_upb_read_result", sym("th"), sym("rc"), sym("stg")]
                            ]
                        ],
                        vec![sym("ret"), sym("v")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("sbl"), sym("i64"), vec![sym("call"), "rt_acr_upb_begin", sym("fd")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("sbl"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("w"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 208]]]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tslot")], 16, 0],
                            vec![
                                sym("set!"),
                                sym("rc"),
                                vec![
                                    sym("call"),
                                    "rt_acr_upb_ring_read",
                                    sym("sbl"),
                                    sym("w"),
                                    sym("fd"),
                                    sym("th"),
                                    sym("stg"),
                                    sym("max_b"),
                                    sym("tmo_ms")
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("rc"), -1000], vec![sym("!="), sym("rc"), -105]],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("v"),
                                            sym("val"),
                                            vec![sym("call"), "rt_acr_upb_read_result", sym("th"), sym("rc"), sym("stg")]
                                        ]
                                    ],
                                    vec![sym("ret"), sym("v")]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("rc"),
                        vec![
                            sym("call"),
                            "rt_acr_upb_spill_take",
                            sym("th"),
                            sym("stg"),
                            vec![sym("if"), vec![sym(">"), sym("max_b"), 4096], 4096, sym("max_b")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("rc"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("v"),
                                    sym("val"),
                                    vec![sym("call"), "rt_acr_upb_read_result", sym("th"), sym("rc"), sym("stg")]
                                ]
                            ],
                            vec![sym("ret"), sym("v")]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), 0]]
                ]
            ]
        ]
    ]
}

/// Return the spill routines: a retired ring hands every undelivered stash and end to its handle's
/// slot +32 so the next read (or splice) of that handle consumes them before the socket.
// local
fn xa_acr_upb_spill_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_upb_spill_all_locked",
            vec![vec![sym("r"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tbl"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_fd_tbl"]], 0]
                    ],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("tbl"), 0],
                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4064], 0]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), 4096],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ep"), sym("i64"), vec![sym("+"), sym("tbl"), vec![sym("shl"), sym("i"), 6]]],
                            vec![
                                sym("fd"),
                                sym("i64"),
                                vec![
                                    sym("-"),
                                    vec![sym("and"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8], 131071],
                                    1
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("fd"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("e"), sym("i64"), vec![sym("call"), "rt_acr_upb_ent", sym("r"), sym("fd")]]],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![
                                            sym("!="),
                                            vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("e")], 8],
                                            vec![sym("trunc"), sym("i32"), 0]
                                        ],
                                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 24], 0]
                                    ],
                                    vec![sym("call-void"), "rt_acr_upb_spill_put_locked", sym("r"), sym("e"), sym("i"), sym("fd")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_spill_put_locked",
            vec![
                vec![sym("r"), sym("i64")],
                vec![sym("e"), sym("i64")],
                vec![sym("i"), sym("i64")],
                vec![sym("fd"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("meta"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 4064], 4096]
                    ],
                    vec![
                        sym("bid"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("e")], 8]]
                    ],
                    vec![
                        sym("n"),
                        sym("i64"),
                        vec![sym("-"), 0, vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 16]]
                    ],
                    vec![
                        sym("ep"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_fd_tbl"]], 0],
                            vec![sym("shl"), sym("i"), 6]
                        ]
                    ],
                    vec![sym("lk"), sym("i64"), vec![sym("call"), "rt_acr_tcp_fd_lock_ptr", sym("i")]],
                    vec![sym("end"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 24]]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("bid"), 0],
                    vec![
                        sym("set!"),
                        sym("n"),
                        vec![
                            sym("+"),
                            sym("n"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![
                                    sym("load"),
                                    sym("i32"),
                                    vec![
                                        sym("i64->ptr"),
                                        vec![sym("+"), sym("meta"), vec![sym("shl"), vec![sym("-"), sym("bid"), 1], 3]]
                                    ],
                                    4
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("bid"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i32"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("+"), sym("meta"), vec![sym("shl"), vec![sym("-"), sym("bid"), 1], 3]]
                                ],
                                0
                            ]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8], 131071],
                        vec![sym("+"), sym("fd"), 1]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret")]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("old"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 32]],
                        vec![
                            sym("olen"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("old"), 1],
                                vec![
                                    sym("-"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("old")], 8],
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("old")], 16]
                                ],
                                0
                            ]
                        ],
                        vec![
                            sym("sz"),
                            sym("i64"),
                            vec![sym("and"), vec![sym("+"), vec![sym("+"), sym("n"), sym("olen")], 4127], -4096]
                        ],
                        vec![
                            sym("p"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("old"), 1],
                                0,
                                vec![sym("sys"), sym("mmap"), 0, sym("sz"), 3, 34, -1, 0]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<="), sym("p"), 0], vec![sym("u>"), sym("p"), -4096]],
                        vec![
                            sym("progn"),
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 32, 1],
                            vec![sym("set!"), sym("p"), 0]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0, sym("sz")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("p")],
                                8,
                                vec![sym("+"), sym("n"), sym("olen")]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 16, 0],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("p")],
                                24,
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("end"), 0],
                                    sym("end"),
                                    vec![
                                        sym("if"),
                                        vec![sym("u>"), sym("old"), 1],
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("old")], 24],
                                        0
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("olen"), 0],
                                vec![
                                    sym("memcpy"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 32]],
                                    vec![
                                        sym("i64->ptr"),
                                        vec![
                                            sym("+"),
                                            vec![sym("+"), sym("old"), 32],
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("old")], 16]
                                        ]
                                    ],
                                    sym("olen")
                                ]
                            ],
                            vec![
                                sym("call"),
                                "rt_acr_upb_take_locked",
                                sym("r"),
                                sym("e"),
                                vec![sym("+"), vec![sym("+"), sym("p"), 32], sym("olen")],
                                sym("n")
                            ],
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 32, sym("p")]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 24, 0],
                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("old"), 1],
                        vec![
                            sym("sys-void"),
                            sym("munmap"),
                            sym("old"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("old")], 0]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_spill_take",
            vec![vec![sym("th"), sym("i64")], vec![sym("dst"), sym("i64")], vec![sym("max"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("ep"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_fd_tbl"]], 0],
                            vec![sym("shl"), vec![sym("and"), sym("th"), 4095], 6]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 32], 0],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("lk"), sym("i64"), vec![sym("call"), "rt_acr_tcp_fd_lock_ptr", sym("th")]],
                        vec![sym("rc"), sym("i64"), 0],
                        vec![sym("dead"), sym("i64"), 0]
                    ],
                    vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                    vec![
                        sym("let"),
                        vec![vec![sym("p"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 32]]],
                        vec![sym("if"), vec![sym("=="), sym("p"), 1], vec![sym("set!"), sym("rc"), -5]],
                        vec![
                            sym("if"),
                            vec![sym("u>"), sym("p"), 1],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("off"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 16]],
                                    vec![
                                        sym("left"),
                                        sym("i64"),
                                        vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 8], sym("off")]
                                    ],
                                    vec![
                                        sym("k"),
                                        sym("i64"),
                                        vec![sym("if"), vec![sym(">"), sym("left"), sym("max")], sym("max"), sym("left")]
                                    ],
                                    vec![sym("end"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 24]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("k"), 0],
                                    vec![
                                        sym("memcpy"),
                                        vec![sym("i64->ptr"), sym("dst")],
                                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("p"), 32], sym("off")]],
                                        sym("k")
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("p")],
                                    16,
                                    vec![sym("+"), sym("off"), sym("k")]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("rc"),
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("k"), 0],
                                        sym("k"),
                                        vec![sym("if"), vec![sym("=="), sym("end"), 1], -2000, sym("end")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("=="), sym("k"), 0],
                                        vec![sym("and"), vec![sym("=="), sym("k"), sym("left")], vec![sym("=="), sym("end"), 0]]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 32, 0],
                                        vec![sym("set!"), sym("dead"), sym("p")]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("dead"), 0],
                        vec![
                            sym("sys-void"),
                            sym("munmap"),
                            sym("dead"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dead")], 0]
                        ]
                    ],
                    vec![sym("ret"), sym("rc")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_spill_drop",
            vec![vec![sym("ep"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("p"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 32]]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 32, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 40, 0],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("p"), 1],
                    vec![
                        sym("sys-void"),
                        sym("munmap"),
                        sym("p"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0]
                    ]
                ]
            ]
        ]
    ]
}

/// Return the splice routines: rt_acr_tcp_xfer op 2's relay, which first hands the source's
/// completion-path bytes over and disarms its RECV so splice(2) never skips or races them.
// local
fn xa_acr_upb_splice_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_upb_relay",
            vec![
                vec![sym("th"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("sh"), sym("i64")],
                vec![sym("stg"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("stp"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("off"), sym("i64"), 0],
                    vec![sym("tmo_ms"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 0]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("off"), sym("n")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sys"),
                                    sym("sendto"),
                                    sym("fd"),
                                    vec![sym("+"), sym("stg"), sym("off")],
                                    vec![sym("-"), sym("n"), sym("off")],
                                    16448,
                                    0,
                                    0
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("rc"), -11],
                            vec![
                                sym("progn"),
                                vec![sym("if"), vec![sym("=="), sym("tmo_ms"), 0], vec![sym("ret"), 0]],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("wr"), sym("i64")], vec![sym("d2"), sym("i64")]],
                                    vec![
                                        sym("call"),
                                        "rt_acr_reactor_wait_op",
                                        sym("fd"),
                                        4,
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 8],
                                        sym("tmo_ms"),
                                        vec![sym("+"), sym("th"), 1],
                                        vec![sym("+"), sym("sh"), 1]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 8, sym("d2")],
                                    vec![sym("if"), vec![sym("<="), sym("wr"), 0], vec![sym("ret"), 0]]
                                ],
                                vec![sym("continue")]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<="), sym("rc"), 0], vec![sym("ret"), 0]],
                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                vec![sym("ret"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_detach_read",
            vec![
                vec![sym("sh"), sym("i64")],
                vec![sym("sfd"), sym("i64")],
                vec![sym("w"), sym("i64")],
                vec![sym("stg"), sym("i64")],
                vec![sym("want"), sym("i64")],
                vec![sym("stp"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("sbl"), sym("i64"), vec![sym("call"), "rt_acr_upb_begin", sym("sfd")]],
                    vec![sym("dl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 8]]
                ],
                vec![sym("if"), vec![sym("=="), sym("sbl"), 0], vec![sym("ret"), -1000]],
                vec![
                    sym("call-void"),
                    "rt_acr_upb_fill",
                    sym("w"),
                    sym("sfd"),
                    sym("sh"),
                    27,
                    0,
                    vec![sym("if"), vec![sym("<"), sym("dl"), 0], 0, sym("dl")]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 168, 1],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 184, sym("stg")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 192, sym("want")],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 0], 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 32, -1]
                ],
                vec![
                    sym("tailcall"),
                    "rt_acr_upb_recv_locked",
                    vec![sym("and"), sym("sbl"), -2],
                    sym("w"),
                    sym("sfd"),
                    vec![sym("and"), sym("sbl"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_splice_pre",
            vec![
                vec![sym("th"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("sh"), sym("i64")],
                vec![sym("sfd"), sym("i64")],
                vec![sym("cnt"), sym("i64")],
                vec![sym("stp"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![
                        sym("=="),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_uring_pbuf_on"]],
                            0
                        ],
                        0
                    ],
                    vec![sym("=="), vec![sym("call"), "rt_acr_upb_stream_p", sym("sh")], 0]
                ],
                vec![sym("ret"), 0, 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 208]]],
                    vec![sym("stg"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![
                        sym("ep"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_fd_tbl"]], 0],
                            vec![sym("shl"), vec![sym("and"), sym("sh"), 4095], 6]
                        ]
                    ],
                    vec![sym("tot"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("or"), vec![sym("<"), sym("cnt"), 0], vec![sym("<"), sym("tot"), sym("cnt")]],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![
                                sym("call"),
                                "rt_acr_xfer_live",
                                sym("act"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 8]
                            ],
                            0
                        ],
                        vec![sym("ret"), sym("tot"), 2]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("want"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("<"), sym("cnt"), 0],
                                        vec![sym(">"), vec![sym("-"), sym("cnt"), sym("tot")], 4096]
                                    ],
                                    4096,
                                    vec![sym("-"), sym("cnt"), sym("tot")]
                                ]
                            ],
                            vec![
                                sym("sp"),
                                sym("i64"),
                                vec![sym("call"), "rt_acr_upb_spill_take", sym("sh"), sym("stg"), sym("want")]
                            ],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("sp"), 0],
                                    sym("sp"),
                                    vec![
                                        sym("call"),
                                        "rt_acr_upb_detach_read",
                                        sym("sh"),
                                        sym("sfd"),
                                        sym("w"),
                                        sym("stg"),
                                        sym("want"),
                                        sym("stp")
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("=="), sym("rc"), -1000], vec![sym("=="), sym("rc"), -105]],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 32], 0],
                                    vec![sym("ret"), sym("tot"), 0]
                                ],
                                vec![sym("continue")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("rc"), -2000],
                            vec![
                                sym("ret"),
                                sym("tot"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("=="), vec![sym("call"), "rt_acr_tcp_fd_live_p", sym("sh")], 0],
                                        vec![sym("=="), vec![sym("call"), "rt_acr_tcp_fd_live_p", sym("th")], 0]
                                    ],
                                    2,
                                    1
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<="), sym("rc"), 0], vec![sym("ret"), sym("tot"), 2]],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("call"),
                                    "rt_acr_upb_relay",
                                    sym("th"),
                                    sym("fd"),
                                    sym("sh"),
                                    sym("stg"),
                                    sym("rc"),
                                    sym("stp")
                                ],
                                0
                            ],
                            vec![sym("ret"), sym("tot"), 2]
                        ],
                        vec![sym("set!"), sym("tot"), vec![sym("+"), sym("tot"), sym("rc")]]
                    ]
                ],
                vec![sym("ret"), sym("tot"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_splice_impl",
            vec![
                vec![sym("th"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("sh"), sym("i64")],
                vec![sym("sfd"), sym("i64")],
                vec![sym("cnt"), sym("i64")],
                vec![sym("tmo_ms"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("stp"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 24]]],
                    vec![sym("dl"), sym("i64"), vec![sym("call"), "rt_acr_xfer_deadline", sym("tmo_ms")]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 0, sym("tmo_ms")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 8, sym("dl")],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("pre"), sym("i64")], vec![sym("pst"), sym("i64")]],
                    vec![
                        sym("call"),
                        "rt_acr_upb_splice_pre",
                        sym("th"),
                        sym("fd"),
                        sym("sh"),
                        sym("sfd"),
                        sym("cnt"),
                        sym("stp")
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("pst"), 0],
                        vec![sym("ret"), vec![sym("if"), vec![sym("=="), sym("pst"), 1], sym("pre"), -1]]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 16, sym("pre")],
                    vec![
                        sym("ret"),
                        vec![
                            sym("call"),
                            "rt_acr_upb_splice_pipe",
                            sym("th"),
                            sym("fd"),
                            sym("sh"),
                            sym("sfd"),
                            sym("cnt"),
                            sym("stp")
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_splice_pipe",
            vec![
                vec![sym("th"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("sh"), sym("i64")],
                vec![sym("sfd"), sym("i64")],
                vec![sym("cnt"), sym("i64")],
                vec![sym("stp"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("pfds"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("tmo_ms"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 0]],
                    vec![
                        sym("deadline"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 8]
                    ],
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![sym("prc"), sym("i64"), vec![sym("sys"), sym("pipe2"), sym("pfds"), 526336]]
                ],
                vec![sym("if"), vec![sym("<"), sym("prc"), 0], vec![sym("ret"), -1]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("pr"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("pfds")], 0]]
                        ],
                        vec![
                            sym("pw"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("pfds")], 4]]
                        ],
                        vec![sym("tot"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 16]],
                        vec![sym("inpipe"), sym("i64"), 0],
                        vec![sym("eof"), sym("i64"), 0],
                        vec![sym("ok"), sym("i64"), 1]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("ok"), 0],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0],
                            vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("inpipe"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("!="), sym("eof"), 0],
                                        vec![sym("and"), vec![sym(">="), sym("cnt"), 0], vec![sym(">="), sym("tot"), sym("cnt")]]
                                    ],
                                    vec![sym("break")]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("want"),
                                            sym("i64"),
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("or"),
                                                    vec![sym("<"), sym("cnt"), 0],
                                                    vec![sym(">"), vec![sym("-"), sym("cnt"), sym("tot")], 65536]
                                                ],
                                                65536,
                                                vec![sym("-"), sym("cnt"), sym("tot")]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("rc"),
                                                sym("i64"),
                                                vec![sym("call"), "rt_acr_sys_splice", sym("sfd"), 0, sym("pw"), 0, sym("want"), 3]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("rc"), -11],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("tmo_ms"), 0],
                                                    vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                                ],
                                                vec![
                                                    sym("let-mv"),
                                                    vec![vec![sym("wr"), sym("i64")], vec![sym("d2"), sym("i64")]],
                                                    vec![
                                                        sym("call"),
                                                        "rt_acr_reactor_wait_op",
                                                        sym("sfd"),
                                                        1,
                                                        sym("deadline"),
                                                        sym("tmo_ms"),
                                                        vec![sym("+"), sym("sh"), 1],
                                                        vec![sym("+"), sym("th"), 1]
                                                    ],
                                                    vec![sym("set!"), sym("deadline"), sym("d2")],
                                                    vec![sym("if"), vec![sym("<="), sym("wr"), 0], vec![sym("set!"), sym("ok"), 0]]
                                                ],
                                                vec![sym("continue")]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("rc"), 0],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("or"),
                                                    vec![sym("=="), vec![sym("call"), "rt_acr_tcp_fd_live_p", sym("sh")], 0],
                                                    vec![sym("=="), vec![sym("call"), "rt_acr_tcp_fd_live_p", sym("th")], 0]
                                                ],
                                                vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]],
                                                vec![sym("progn"), vec![sym("set!"), sym("eof"), 1], vec![sym("continue")]]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("rc"), 0],
                                            vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                        ],
                                        vec![sym("set!"), sym("inpipe"), sym("rc")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("rc"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_acr_sys_splice", sym("pr"), 0, sym("fd"), 0, sym("inpipe"), 3]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("rc"), -11],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("tmo_ms"), 0],
                                            vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                        ],
                                        vec![
                                            sym("let-mv"),
                                            vec![vec![sym("wr"), sym("i64")], vec![sym("d2"), sym("i64")]],
                                            vec![
                                                sym("call"),
                                                "rt_acr_reactor_wait_op",
                                                sym("fd"),
                                                4,
                                                sym("deadline"),
                                                sym("tmo_ms"),
                                                vec![sym("+"), sym("th"), 1],
                                                vec![sym("+"), sym("sh"), 1]
                                            ],
                                            vec![sym("set!"), sym("deadline"), sym("d2")],
                                            vec![sym("if"), vec![sym("<="), sym("wr"), 0], vec![sym("set!"), sym("ok"), 0]]
                                        ],
                                        vec![sym("continue")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<="), sym("rc"), 0],
                                    vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                ],
                                vec![sym("set!"), sym("inpipe"), vec![sym("-"), sym("inpipe"), sym("rc")]],
                                vec![sym("set!"), sym("tot"), vec![sym("+"), sym("tot"), sym("rc")]]
                            ]
                        ]
                    ],
                    vec![sym("sys-void"), sym("close"), sym("pr")],
                    vec![sym("sys-void"), sym("close"), sym("pw")],
                    vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("ok"), 0], sym("tot"), -1]]
                ]
            ]
        ]
    ]
}

/// Return the SEND routines: staged chunk loop, the write hook and the synchronous tail
/// that finishes a write whose ring retired mid-transfer without resending any byte.
// local
fn xa_acr_upb_send_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_upb_send_loop",
            vec![
                vec![sym("sb"), sym("i64")],
                vec![sym("th"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("data"), sym("val")],
                vec![sym("tmo_ms"), sym("i64")],
                vec![sym("stg"), sym("i64")],
                vec![sym("off0"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("slen"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("data")], 2]],
                            8
                        ]
                    ],
                    vec![
                        sym("cap"),
                        sym("i64"),
                        vec![sym("if"), vec![sym(">"), vec![sym("-"), sym("slen"), sym("off0")], 4096], 65536, 4096]
                    ],
                    vec![sym("w"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 208]]],
                    vec![sym("lk"), sym("i64"), sym("sb")],
                    vec![sym("off"), sym("i64"), sym("off0")],
                    vec![sym("deadline"), sym("i64"), -1],
                    vec![sym("first"), sym("i64"), 1]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("off"), sym("slen")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("chunk"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym(">"), vec![sym("-"), sym("slen"), sym("off")], sym("cap")],
                                    sym("cap"),
                                    vec![sym("-"), sym("slen"), sym("off")]
                                ]
                            ],
                            vec![sym("sent"), sym("i64"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("off"), sym("off0")],
                            vec![
                                sym("memcpy"),
                                vec![sym("i64->ptr"), sym("stg")],
                                vec![
                                    sym("i64->ptr"),
                                    vec![
                                        sym("+"),
                                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("data")], 2], 16],
                                        sym("off")
                                    ]
                                ],
                                sym("chunk")
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("sent"), sym("chunk")],
                            vec![
                                sym("let"),
                                vec![vec![sym("rel"), sym("i64"), 0], vec![sym("dl"), sym("i64"), 0]],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("tmo_ms"), 0],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("first"), 0],
                                        vec![
                                            sym("set!"),
                                            sym("rel"),
                                            vec![
                                                sym("*"),
                                                vec![sym("if"), vec![sym(">"), sym("tmo_ms"), 86400000], 86400000, sym("tmo_ms")],
                                                1000000
                                            ]
                                        ],
                                        vec![
                                            sym("let-mv"),
                                            vec![vec![sym("d2"), sym("i64")], vec![sym("w2"), sym("i64")]],
                                            vec![sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                                            vec![sym("set!"), sym("deadline"), sym("d2")],
                                            vec![sym("set!"), sym("dl"), sym("w2")]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("first"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("dl"), 0],
                                    vec![sym("ret"), vec![sym("+"), sym("off"), sym("sent")], 1]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("lk"), 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("b"), sym("i64"), vec![sym("call"), "rt_acr_upb_begin", sym("fd")]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("and"), sym("b"), 1], 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("if"), vec![sym("!="), sym("b"), 0], vec![sym("call-void"), "rt_spin_unlock", sym("b")]],
                                                vec![sym("ret"), vec![sym("+"), sym("off"), sym("sent")], 2]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("lk"), vec![sym("and"), sym("b"), -2]]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_acr_upb_fill", sym("w"), sym("fd"), sym("th"), 26, sym("rel"), sym("dl")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("w")],
                                    184,
                                    vec![sym("+"), sym("stg"), sym("sent")]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("w")],
                                    192,
                                    vec![sym("-"), sym("chunk"), sym("sent")]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("rc"), sym("i64"), vec![sym("call"), "rt_acr_upb_park", sym("lk"), sym("w")]]],
                                    vec![sym("set!"), sym("lk"), 0],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("rel"), 0],
                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 144], 0]
                                        ],
                                        vec![
                                            sym("set!"),
                                            sym("deadline"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 32]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("rc"), -1000],
                                        vec![sym("ret"), vec![sym("+"), sym("off"), sym("sent")], 2]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<="), sym("rc"), 0],
                                        vec![sym("ret"), vec![sym("+"), sym("off"), sym("sent")], 1]
                                    ],
                                    vec![sym("set!"), sym("sent"), vec![sym("+"), sym("sent"), sym("rc")]]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("chunk")]]
                    ]
                ],
                vec![sym("ret"), sym("off"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_send_sync",
            vec![
                vec![sym("th"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("data"), sym("val")],
                vec![sym("off0"), sym("i64")],
                vec![sym("tmo_ms"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("slen"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("data")], 2]],
                            8
                        ]
                    ],
                    vec![sym("off"), sym("i64"), sym("off0")],
                    vec![sym("deadline"), sym("i64"), -1]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("off"), sym("slen")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("p"),
                                sym("i64"),
                                vec![
                                    sym("+"),
                                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("data")], 2], 16],
                                    sym("off")
                                ]
                            ],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sys"),
                                    sym("sendto"),
                                    sym("fd"),
                                    sym("p"),
                                    vec![sym("-"), sym("slen"), sym("off")],
                                    16448,
                                    0,
                                    0
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("rc"), -11],
                            vec![
                                sym("let"),
                                vec![vec![sym("wdl"), sym("i64"), -1]],
                                vec![sym("if"), vec![sym("=="), sym("tmo_ms"), 0], vec![sym("ret"), -1]],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("tmo_ms"), 0],
                                    vec![
                                        sym("let-mv"),
                                        vec![vec![sym("d2"), sym("i64")], vec![sym("w2"), sym("i64")]],
                                        vec![sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                                        vec![sym("set!"), sym("deadline"), sym("d2")],
                                        vec![sym("set!"), sym("wdl"), sym("w2")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym(">"), sym("tmo_ms"), 0], vec![sym("<"), sym("wdl"), 0]],
                                    vec![sym("ret"), -1]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("<="),
                                        vec![
                                            sym("call"),
                                            "rt_acr_reactor_wait_fd_dl",
                                            sym("fd"),
                                            4,
                                            sym("wdl"),
                                            vec![sym("+"), sym("th"), 1]
                                        ],
                                        0
                                    ],
                                    vec![sym("ret"), -1]
                                ],
                                vec![sym("continue")]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<="), sym("rc"), 0], vec![sym("ret"), -1]],
                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                vec![sym("ret"), sym("off")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_write_sync",
            vec![
                vec![sym("th"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("data"), sym("val")],
                vec![sym("off0"), sym("i64")],
                vec![sym("tmo_ms"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("if"), vec![sym("=="), sym("off0"), 0], vec![sym("ret"), vec![sym("fix-word"), -8]]],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("total"),
                        sym("i64"),
                        vec![
                            sym("call"),
                            "rt_acr_upb_send_sync",
                            sym("th"),
                            sym("fd"),
                            sym("data"),
                            sym("off0"),
                            sym("tmo_ms")
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("total"), 0],
                        vec![sym("fix-word"), vec![sym("shl"), sym("total"), 3]],
                        vec![None]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_write_ops",
            vec![
                vec![sym("th"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("data"), sym("val")],
                vec![sym("tmo_ms"), sym("i64")],
                vec![sym("off0"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("slen"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("data")], 2]],
                            8
                        ]
                    ],
                    vec![
                        sym("big"),
                        sym("i64"),
                        vec![sym("if"), vec![sym(">"), vec![sym("-"), sym("slen"), sym("off0")], 4096], 1, 0]
                    ],
                    vec![sym("sbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![
                        sym("tslot"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_fd_tbl"]], 0],
                            vec![sym("shl"), vec![sym("and"), sym("th"), 4095], 6]
                        ]
                    ],
                    vec![
                        sym("stg"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("big"), 0],
                            vec![sym("sys"), sym("mmap"), 0, 65536, 3, 34, -1, 0],
                            sym("sbuf")
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("stg"), 0], vec![sym("u>"), sym("stg"), -4096]],
                    vec![
                        sym("tailcall"),
                        "rt_acr_upb_write_sync",
                        sym("th"),
                        sym("fd"),
                        sym("data"),
                        sym("off0"),
                        sym("tmo_ms")
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("chunk"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![
                                    sym(">"),
                                    vec![sym("-"), sym("slen"), sym("off0")],
                                    vec![sym("if"), vec![sym("!="), sym("big"), 0], 65536, 4096]
                                ],
                                vec![sym("if"), vec![sym("!="), sym("big"), 0], 65536, 4096],
                                vec![sym("-"), sym("slen"), sym("off0")]
                            ]
                        ]
                    ],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), sym("stg")],
                        vec![
                            sym("i64->ptr"),
                            vec![
                                sym("+"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("data")], 2], 16],
                                sym("off0")
                            ]
                        ],
                        sym("chunk")
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("sbl"), sym("i64"), vec![sym("call"), "rt_acr_upb_begin", sym("fd")]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("and"), sym("sbl"), 1], 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("sbl"), 0],
                                vec![sym("call-void"), "rt_spin_unlock", sym("sbl")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("big"), 0],
                                vec![sym("sys-void"), sym("munmap"), sym("stg"), 65536]
                            ],
                            vec![
                                sym("tailcall"),
                                "rt_acr_upb_write_sync",
                                sym("th"),
                                sym("fd"),
                                sym("data"),
                                sym("off0"),
                                sym("tmo_ms")
                            ]
                        ]
                    ],
                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("tslot")], 40, 1],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("off"), sym("i64")], vec![sym("status"), sym("i64")]],
                        vec![
                            sym("call"),
                            "rt_acr_upb_send_loop",
                            vec![sym("and"), sym("sbl"), -2],
                            sym("th"),
                            sym("fd"),
                            sym("data"),
                            sym("tmo_ms"),
                            sym("stg"),
                            sym("off0")
                        ],
                        vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("tslot")], 40, -1],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("big"), 0],
                            vec![sym("sys-void"), sym("munmap"), sym("stg"), 65536]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("total"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("status"), 0],
                                        sym("off"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("status"), 2],
                                            vec![
                                                sym("call"),
                                                "rt_acr_upb_send_sync",
                                                sym("th"),
                                                sym("fd"),
                                                sym("data"),
                                                sym("off"),
                                                sym("tmo_ms")
                                            ],
                                            -1
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("total"), 0],
                                    vec![sym("fix-word"), vec![sym("shl"), sym("total"), 3]],
                                    vec![None]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_alone_p",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("cw"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122896]],
                            0
                        ]
                    ]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("cw"), 0],
                            vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cw")], 152], 0],
                            vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cw")], 80], 0]
                        ],
                        1,
                        0
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_upb_write",
            vec![
                vec![sym("th"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("data"), sym("val")],
                vec![sym("tmo_ms"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("on"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_uring_pbuf_on"]],
                            0
                        ]
                    ],
                    vec![
                        sym("slen"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("data")], 2]],
                            8
                        ]
                    ],
                    vec![
                        sym("tslot"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_fd_tbl"]], 0],
                            vec![sym("shl"), vec![sym("and"), sym("th"), 4095], 6]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("on"), 0],
                        vec![sym("=="), sym("tmo_ms"), 0],
                        vec![sym("=="), sym("slen"), 0],
                        vec![sym(">"), sym("slen"), 1048576],
                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tslot")], 24], 1]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), -8]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym(">"), sym("slen"), 65536],
                        vec![sym("!="), vec![sym("and"), sym("on"), 65536], 0],
                        vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("tslot")], 40], 0],
                        vec![sym("=="), vec![sym("call"), "rt_acr_upb_alone_p"], 0]
                    ],
                    vec![sym("tailcall"), "rt_acr_upb_write_ops", sym("th"), sym("fd"), sym("data"), sym("tmo_ms"), 0]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("rc"),
                            sym("i64"),
                            vec![
                                sym("sys"),
                                sym("sendto"),
                                sym("fd"),
                                vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("data")], 2], 16],
                                sym("slen"),
                                16448,
                                0,
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("rc"), -11], vec![sym("=="), sym("rc"), -4]],
                        vec![sym("tailcall"), "rt_acr_upb_write_ops", sym("th"), sym("fd"), sym("data"), sym("tmo_ms"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym(">"), sym("rc"), 0], vec![sym("<"), sym("rc"), sym("slen")]],
                        vec![
                            sym("tailcall"),
                            "rt_acr_upb_write_ops",
                            sym("th"),
                            sym("fd"),
                            sym("data"),
                            sym("tmo_ms"),
                            sym("rc")
                        ]
                    ],
                    vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                    vec![
                        sym("ret"),
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("rc"), 0],
                            vec![sym("fix-word"), vec![sym("shl"), sym("rc"), 3]],
                            vec![None]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Return every completion I/O Alien-S v2 form, appended to the reactor's form list.
pub fn xa_acr_upb_routines() -> Val {
    xa_append_fast(
        xa_acr_upb_data_forms(),
        xa_append_fast(
            xa_acr_upb_ring_routines(),
            xa_append_fast(
                xa_acr_upb_stash_routines(),
                xa_append_fast(
                    xa_acr_upb_cqe_routines(),
                    xa_append_fast(
                        xa_acr_upb_cancel_routines(),
                        xa_append_fast(
                            xa_acr_upb_op_routines(),
                            xa_append_fast(
                                xa_acr_upb_read_routines(),
                                xa_append_fast(
                                    xa_acr_upb_spill_routines(),
                                    xa_append_fast(xa_acr_upb_splice_routines(), xa_acr_upb_send_routines())
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Return the exact signature allowlist for every routine in xa-acr-upb-routines.
pub fn xa_acr_upb_expected_sigs() -> Val {
    vec![
        vec!["rt_acr_upb_choose", None, vec!["i64"]],
        vec!["rt_acr_upb_setup", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_uring_dispose", vec!["i64"], None],
        vec!["rt_acr_upb_recycle_locked", vec!["i64", "i64"], None],
        vec!["rt_acr_upb_ent", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_pinned", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_sqe_locked", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_put_sqe", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_push_locked", vec!["i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_upb_take_locked", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_forget_locked", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_ms_cqe_locked", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_deliver_locked", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_find_locked", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_cqe_locked", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_cancel_locked", vec!["i64", "i64", "i64"], None],
        vec!["rt_acr_upb_retire_locked", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_test_stat", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_upb_begin", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_upb_park", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_token_locked", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_stream_p", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_upb_fill", vec!["i64", "i64", "i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_upb_unlock_wake", vec!["i64", "i64"], None],
        vec!["rt_acr_upb_recv_locked", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_ring_read", vec!["i64", "i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_read_result", vec!["i64", "i64", "i64"], vec!["val"]],
        vec!["rt_acr_upb_read", vec!["i64", "i64", "i64", "i64"], vec!["val"]],
        vec!["rt_acr_upb_spill_all_locked", vec!["i64"], None],
        vec!["rt_acr_upb_spill_put_locked", vec!["i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_upb_spill_take", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_spill_drop", vec!["i64"], None],
        vec!["rt_acr_upb_relay", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_detach_read", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_splice_pre", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64", "i64"]],
        vec!["rt_acr_tcp_splice_impl", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_splice_pipe", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec![
            "rt_acr_upb_send_loop",
            vec!["i64", "i64", "i64", "val", "i64", "i64", "i64"],
            vec!["i64", "i64"]
        ],
        vec!["rt_acr_upb_send_sync", vec!["i64", "i64", "val", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_upb_write_sync", vec!["i64", "i64", "val", "i64", "i64"], vec!["val"]],
        vec!["rt_acr_upb_write_ops", vec!["i64", "i64", "val", "i64", "i64"], vec!["val"]],
        vec!["rt_acr_upb_alone_p", None, vec!["i64"]],
        vec!["rt_acr_upb_write", vec!["i64", "i64", "val", "i64"], vec!["val"]]
    ]
}

/// Return the trailing uring-only .data IR: the issuer-rejection counter and the requested
/// buffer count. Emitters place it after all other data so no epoll offset moves.
pub fn xa_acr_upb_uring_data_ir() -> Val {
    reverse(xa_asm(None, label("acr_uring_eexist"), quad_data(0), label("acr_uring_pbuf_on"), quad_data(0)))
}

