# [Alien pure view (python) | 12 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Provide the C ABI version, lifecycle lock, error buffer, and slab cleanup.
# local
def xa_air_rt_pal_lib_lifecycle_state():
    return [
        [
            sym("routine"),
            "rt_lib_abi_version",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("ret"), 1]
        ],
        [
            sym("routine"),
            "rt_lib_lock_acquire",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_lifecycle_lock"]]]],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("let-mv"),
                                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                [sym("cas"), sym("i64"), sym("lp"), 0, 0, 1],
                                [sym("if"), sym("ok"), [sym("break")]]
                            ],
                            [sym("spin-hint")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_lock_release",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_lifecycle_lock"]], 0, 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_set_init_err",
            [[sym("src_i"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("dst"), sym("i64"), [sym("sym-addr"), "rt_lib_init_errbuf"]], [sym("i"), sym("i64"), 0]],
                        [
                            sym("if"),
                            [sym("!="), sym("src_i"), 0],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), 255],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("b"),
                                            sym("i8"),
                                            [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("src_i"), sym("i")]], 0]
                                        ]
                                    ],
                                    [sym("if"), [sym("=="), [sym("zext"), sym("i64"), sym("b")], 0], [sym("break")]],
                                    [sym("store"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("dst"), sym("i")]], 0, sym("b")],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), [sym("+"), sym("dst"), sym("i")]],
                            0,
                            [sym("trunc"), sym("i8"), 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_free_perm_slabs",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [
                                sym("cur"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_chunk_head"]], 0]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("!="), sym("cur"), 0],
                            [
                                sym("let"),
                                [
                                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                    [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("sz")],
                                [sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_chunk_head"]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_ptr"]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_end"]], 0, 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_free_scratch",
            [[sym("sc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("=="), sym("sc"), 0], [sym("ret")]],
            [
                sym("let"),
                [
                    [sym("ns"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 0]],
                    [sym("nsz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 16]],
                    [sym("os"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 24]],
                    [sym("oe"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 32]],
                    [sym("rb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 48]],
                    [sym("rcap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sc")], 56]],
                    [
                        sym("nc"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2152]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("ns"), 0], [sym(">"), sym("nsz"), 0]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("ns"), sym("nsz")]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("os"), 0], [sym("u>"), sym("oe"), sym("os")]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("os"), [sym("-"), sym("oe"), sym("os")]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("rb"), 0], [sym(">"), sym("rcap"), 0]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("rb"), [sym("shl"), sym("rcap"), 3]]
                ],
                [sym("call-void"), "rt_w2p_poa_drop", [sym("+"), sym("sc"), 2672]],
                [sym("if"), [sym("u>"), sym("nc"), 64], [sym("set!"), sym("nc"), 64]],
                [
                    sym("let"),
                    [[sym("ci"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("ci"), sym("nc")],
                        [
                            sym("let*"),
                            [
                                [sym("slot"), sym("i64"), [sym("+"), [sym("+"), sym("sc"), 2160], [sym("shl"), sym("ci"), 3]]],
                                [sym("ch"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("ch"), 0],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0, 0],
                                    [sym("call-void"), "rt_pal_munmap_raw", sym("ch"), 16384]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1]]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 8, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 24, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 32, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 48, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sc")], 56, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2136]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2144]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sc"), 2152]], 0, 0]
            ]
        ]
    ]

# Release orphan messages and detach actors during lifecycle transitions.
# local
def xa_air_rt_pal_lib_messages_and_actors():
    return [
        [
            sym("routine"),
            "rt_lib_release_msgs",
            [[sym("head"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [sym("cur"), sym("i64"), sym("head")],
                            [sym("oh"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_orphan_msgs"]]]
                        ],
                        [
                            sym("while"),
                            [sym("and"), [sym("!="), sym("cur"), 0], [sym("!="), sym("cur"), 1]],
                            [
                                sym("let"),
                                [
                                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                    [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]],
                                    [sym("ab"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("fl"), 3746994889972252672], 0],
                                    [
                                        sym("let"),
                                        [[sym("done"), sym("i64"), 0]],
                                        [
                                            sym("while"),
                                            [sym("=="), sym("done"), 0],
                                            [
                                                sym("let"),
                                                [[sym("old"), sym("i64"), [sym("load-acq"), sym("i64"), sym("oh"), 0]]],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("old")],
                                                [
                                                    sym("let-mv"),
                                                    [[sym("o2"), sym("i64")], [sym("ok"), sym("b1")]],
                                                    [sym("cas"), sym("i64"), sym("oh"), 0, sym("old"), sym("cur")],
                                                    [sym("if"), sym("ok"), [sym("set!"), sym("done"), 1]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("ab"), 0],
                                        [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("ab")]
                                    ]
                                ],
                                [sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_drain_orphans",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("oh"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_orphan_msgs"]]]],
                        [sym("if"), [sym("=="), [sym("load-acq"), sym("i64"), sym("oh"), 0], 0], [sym("ret")]],
                        [
                            sym("let"),
                            [[sym("cur"), sym("i64"), [sym("xchg"), sym("i64"), sym("oh"), 0, 0]]],
                            [
                                sym("while"),
                                [sym("!="), sym("cur"), 0],
                                [
                                    sym("let"),
                                    [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                                    [sym("call-void"), "rt_w2p_msg_free", sym("cur")],
                                    [sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_free_orphans_raw",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [
                                sym("cur"),
                                sym("i64"),
                                [sym("xchg"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_orphan_msgs"]], 0, 0]
                            ],
                            [sym("nsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 16384, 4096]]
                        ],
                        [
                            sym("while"),
                            [sym("!="), sym("cur"), 0],
                            [
                                sym("let"),
                                [
                                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                    [sym("ab"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                [
                                    sym("if"),
                                    [sym(">="), sym("ab"), sym("nsz")],
                                    [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("ab")]
                                ],
                                [sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_actor_detach",
            [[sym("act"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [sym("if"), [sym("=="), sym("act"), 0], [sym("ret")]],
                    [
                        sym("let*"),
                        [
                            [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]],
                            [sym("lid"), sym("i64"), [sym("and"), [sym("load"), sym("i64"), sym("ap"), 0], 4294967295]],
                            [sym("alp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_actor_lock"]]],
                            [
                                sym("slot"),
                                sym("ptr"),
                                [
                                    sym("i64->ptr"),
                                    [sym("+"), [sym("sym-addr"), "rt_actor_buckets"], [sym("shl"), [sym("and"), sym("lid"), 1023], 3]]
                                ]
                            ],
                            [sym("mlp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("act"), 48]]]
                        ],
                        [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("alp"), 0, 1], 0], [sym("spin-hint")]],
                        [
                            sym("let"),
                            [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("slot"), 0]], [sym("prev"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("!="), sym("cur"), 0],
                                [
                                    sym("let"),
                                    [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("cur"), sym("act")],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [sym("=="), sym("prev"), 0],
                                                [sym("store-rel"), sym("i64"), sym("slot"), 0, sym("nxt")],
                                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8, sym("nxt")]
                                            ],
                                            [sym("break")]
                                        ]
                                    ],
                                    [sym("set!"), sym("prev"), sym("cur")],
                                    [sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ],
                        [sym("store-rel"), sym("i64"), sym("alp"), 0, 0],
                        [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("mlp"), 0, 1], 0], [sym("spin-hint")]],
                        [sym("store-rel"), sym("i64"), sym("ap"), 40, 0],
                        [sym("store-rel"), sym("i64"), sym("mlp"), 0, 0],
                        [
                            sym("let"),
                            [[sym("stash"), sym("i64"), [sym("load"), sym("i64"), sym("ap"), 24]]],
                            [sym("store"), sym("i64"), sym("ap"), 24, 0],
                            [sym("call-void"), "rt_lib_release_msgs", sym("stash")]
                        ],
                        [sym("call-void"), "rt_lib_release_msgs", [sym("xchg"), sym("i64"), sym("ap"), 16, 1]]
                    ],
                    [sym("ret")]
                ]
            ]
        ]
    ]

# Allocate, initialize, and destroy library thread contexts.
# local
def xa_air_rt_pal_lib_thread_contexts():
    return [
        [
            sym("routine"),
            "rt_lib_tc_free",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("=="), sym("tc"), 0], [sym("ret")]],
            [
                sym("if"),
                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70048]], 0], 0],
                [
                    sym("progn"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70048]], 0, 0],
                    [sym("call-void"), "rt_lib_err_active_add", -1]
                ]
            ],
            [
                sym("let"),
                [
                    [
                        sym("act"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("act"), 0],
                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 40], 0]
                    ],
                    [sym("call-void"), "rt_lib_actor_detach", sym("act")]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264]], 0, 0]
            ],
            [
                sym("let"),
                [
                    [
                        sym("cur"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70064]], 0]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70064]], 0, 0],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let"),
                        [
                            [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                            [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("sz"), 0],
                            [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("sz")]
                        ],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ]
            ],
            [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
            [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 1],
            [
                sym("call-void"),
                "rt_lib_free_scratch",
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69640]], 0]
            ],
            [
                sym("let"),
                [
                    [sym("rb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 120]], 0]],
                    [
                        sym("rcap"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 136]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("rb"), 0], [sym(">"), sym("rcap"), 0]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("rb"), [sym("shl"), sym("rcap"), 3]]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("os"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 40]], 0]],
                    [sym("oe"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 48]], 0]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("os"), 0], [sym("u>"), sym("oe"), sym("os")]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("os"), [sym("-"), sym("oe"), sym("os")]]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("as"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 64]], 0]],
                    [sym("ae"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 72]], 0]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("as"), 0], [sym("u>"), sym("ae"), sym("as")]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("as"), [sym("-"), sym("ae"), sym("as")]]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("ns"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 16]], 0]],
                    [sym("ne"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 24]], 0]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("ns"), 0], [sym("u>"), sym("ne"), sym("ns")]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("ns"), [sym("-"), sym("ne"), sym("ns")]]
                ]
            ],
            [sym("call-void"), "rt_pal_munmap_raw", sym("tc"), 131072]
        ],
        [
            sym("routine"),
            "rt_lib_tc_destroy",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [sym("if"), [sym("=="), sym("tc"), 0], [sym("ret")]],
                    [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                    [sym("call-void"), "rt_lib_lock_acquire"],
                    [
                        sym("let*"),
                        [
                            [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]]],
                            [sym("c"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("c"), 0],
                            [sym("store"), sym("i64"), sym("cp"), 0, [sym("-"), sym("c"), 1]]
                        ]
                    ],
                    [sym("call-void"), "rt_lib_lock_release"]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_alloc_tc_raw",
            [[sym("non_main"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 131072]]],
                [sym("if"), [sym("or"), [sym("<="), sym("tc"), 0], [sym("u>"), sym("tc"), -4096]], [sym("ret"), 0]],
                [
                    sym("let"),
                    [[sym("nur"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 4194304]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("nur"), 0], [sym("u>"), sym("nur"), -4096]],
                        [sym("progn"), [sym("call-void"), "rt_pal_munmap_raw", sym("tc"), 131072], [sym("ret"), 0]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 0, sym("tc")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 16]], 0, sym("nur")],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 24]],
                        0,
                        [sym("+"), sym("nur"), 4194304]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 32]], 0, 4194304],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 80]], 0, 4194304],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 272]], 0, sym("non_main")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0, 3],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70016]], 0, sym("nur")],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 70024]],
                        0,
                        [sym("+"), sym("nur"), 4194304]
                    ],
                    [
                        sym("let"),
                        [[sym("slim"), sym("i64"), [sym("call"), "rt_pal_stack_limit_raw"]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504]], 0, sym("slim")]
                    ],
                    [sym("ret"), sym("tc")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_init_main_tc",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("i64")], [sym("nursery_bytes"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("nur"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", sym("nursery_bytes")]]],
                [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("nur"), 0], [sym("u>"), sym("nur"), -4096]],
                    [sym("call-void"), "rt_pal_exit", 1]
                ],
                [
                    sym("store-rel"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("sym-addr"), "rt_semi_size"]],
                    0,
                    sym("nursery_bytes")
                ],
                [
                    sym("let"),
                    [[sym("end"), sym("i64"), [sym("+"), sym("nur"), sym("nursery_bytes")]]],
                    [sym("tc-store"), sym("nursery-start"), sym("nur")],
                    [sym("tc-store"), sym("nursery-end"), sym("end")],
                    [sym("tc-store"), sym("nursery-size"), sym("nursery_bytes")],
                    [sym("tc-store"), sym("semi-size"), sym("nursery_bytes")],
                    [sym("tc-store"), sym("ffi-saved-hp"), sym("nur")],
                    [sym("tc-store"), sym("ffi-saved-hl"), sym("end")],
                    [sym("hp-set"), sym("nur")],
                    [sym("hl-set"), sym("end")]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argc"]], 0, sym("argc")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argv"]], 0, sym("argv")],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]],
                    0,
                    -7046029254386353131
                ],
                [
                    sym("let"),
                    [[sym("tab"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 135168]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("tab"), 0], [sym("u>"), sym("tab"), -4096]],
                        [sym("call-void"), "rt_pal_exit", 1]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0, sym("tab")]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]],
                    0,
                    [sym("+"), [sym("sym-addr"), "rt_str_empty"], 2]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("tv"),
                            sym("val"),
                            [
                                sym("call"),
                                "rt_intern_buf",
                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_sym_t"]], 2], 16],
                                1
                            ]
                        ]
                    ],
                    [sym("store"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]], 0, sym("tv")]
                ],
                [sym("tc-store"), sym("ffi-saved-hp"), [sym("hp-get")]],
                [sym("tc-store"), sym("ffi-saved-hl"), [sym("hl-get")]],
                [sym("tc-store"), sym("ffi-tramp-prev"), 1]
            ]
        ]
    ]

# Initialize shared globals and roll back partial library initialization.
# local
def xa_air_rt_pal_lib_init_and_rollback():
    return [
        [
            sym("routine"),
            "rt_lib_init_globals_on_tc",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]],
                0,
                -7046029254386353131
            ],
            [
                sym("let"),
                [[sym("tab"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 135168]]],
                [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("tab"), 0], [sym("u>"), sym("tab"), -4096]],
                    [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0, sym("tab")]
            ],
            [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]],
                0,
                [sym("+"), [sym("sym-addr"), "rt_str_empty"], 2]
            ],
            [
                sym("let"),
                [
                    [
                        sym("tv"),
                        sym("val"),
                        [
                            sym("call"),
                            "rt_intern_buf",
                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_sym_t"]], 2], 16],
                            1
                        ]
                    ]
                ],
                [sym("store"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]], 0, sym("tv")]
            ],
            [sym("call-void"), "xa_init_program"],
            [sym("call-void"), "rt_freeze_const_globals"]
        ],
        [
            sym("routine"),
            "rt_lib_release_globals",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [
                                sym("sb"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("sb"), 0],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0, 0],
                                [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 135168]
                            ]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_ffi_state_root"]], 0, 7],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0, 0],
                    [sym("call-void"), "rt_lib_free_orphans_raw"],
                    [sym("call-void"), "rt_lib_free_perm_slabs"],
                    [sym("call-void"), "rt_pal_futex_table_destroy"],
                    [sym("ret")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_init_rollback",
            [[sym("itc"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), -1]],
                [sym("acr-lib"), [sym("tailcall"), "rt_acr_lib_init_rollback", sym("itc")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("src"), sym("i64"), [sym("call"), "rt_lib_stop_threads"]]],
                        [sym("if"), [sym("!="), sym("itc"), 0], [sym("call-void"), "rt_lib_tc_free", sym("itc")]],
                        [sym("if"), [sym("!="), sym("src"), 0], [sym("ret"), -3]],
                        [sym("call-void"), "rt_lib_release_globals"],
                        [sym("ret"), -1]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_do_init",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), -1]],
                [
                    sym("portable"),
                    [sym("call-void"), "rt_pal_init_fsgsbase"],
                    [
                        sym("let"),
                        [[sym("frc"), sym("i64"), [sym("call"), "rt_pal_futex_table_init"]]],
                        [
                            sym("if"),
                            [sym("!="), sym("frc"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("call-void"),
                                    "rt_lib_set_init_err",
                                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2], 16]
                                ],
                                [sym("ret"), -1]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("itc"), sym("i64"), [sym("call"), "rt_lib_alloc_tc_raw", 1]]],
                        [
                            sym("if"),
                            [sym("=="), sym("itc"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_pal_futex_table_destroy"],
                                [
                                    sym("call-void"),
                                    "rt_lib_set_init_err",
                                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2], 16]
                                ],
                                [sym("ret"), -1]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("irc"), sym("i64"), [sym("call"), "rt_lib_run_init_on_tc", sym("itc")]]],
                            [
                                sym("if"),
                                [sym("!="), sym("irc"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [
                                            sym("!="),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("itc"), 65536]], 0]
                                            ],
                                            0
                                        ],
                                        [sym("call-void"), "rt_lib_set_init_err", [sym("+"), sym("itc"), 65536]],
                                        [
                                            sym("call-void"),
                                            "rt_lib_set_init_err",
                                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2], 16]
                                        ]
                                    ],
                                    [sym("ret"), [sym("call"), "rt_lib_init_rollback", sym("itc")]]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_lib_tc_free", sym("itc")]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("krc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [
                                            sym("call-ext-raw"),
                                            "pthread_key_create",
                                            0,
                                            [sym("sym-addr"), "rt_lib_tc_key"],
                                            [sym("sym-addr"), "rt_lib_tc_destroy"]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("krc"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("call-void"),
                                    "rt_lib_set_init_err",
                                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2], 16]
                                ],
                                [sym("ret"), [sym("call"), "rt_lib_init_rollback", 0]]
                            ]
                        ]
                    ],
                    [sym("ret"), 0]
                ]
            ]
        ]
    ]

# Serialize initialization and attach caller threads to the library runtime.
# local
def xa_air_rt_pal_lib_init_and_attach():
    return [
        [
            sym("routine"),
            "rt_lib_ensure_init",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), -1]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("spins"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [sym("call-void"), "rt_lib_lock_acquire"],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("st"),
                                        sym("i64"),
                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("st"), 1],
                                    [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("st"), 0],
                                    [
                                        sym("progn"),
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_owner"]],
                                            0,
                                            [sym("call-ext-raw"), "pthread_self", 0]
                                        ],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, 2],
                                        [sym("call-void"), "rt_lib_lock_release"],
                                        [
                                            sym("let"),
                                            [[sym("rc"), sym("i64"), [sym("call"), "rt_lib_do_init"]]],
                                            [sym("call-void"), "rt_lib_lock_acquire"],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_owner"]], 0, 0],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("rc"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0, 1],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0, 1],
                                                    [
                                                        sym("store"),
                                                        sym("i8"),
                                                        [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_errbuf"]],
                                                        0,
                                                        [sym("trunc"), sym("i8"), 0]
                                                    ],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, 1]
                                                ],
                                                [
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]],
                                                    0,
                                                    sym("rc")
                                                ]
                                            ],
                                            [sym("call-void"), "rt_lib_lock_release"],
                                            [sym("ret"), [sym("if"), [sym("=="), sym("rc"), 0], 0, -1]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("st"), 2],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [
                                                sym("=="),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_owner"]], 0],
                                                [sym("call-ext-raw"), "pthread_self", 0]
                                            ],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("call-void"),
                                                    "rt_lib_set_init_err",
                                                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_reent"]], 2], 16]
                                                ],
                                                [sym("call-void"), "rt_lib_lock_release"],
                                                [sym("ret"), -1]
                                            ]
                                        ],
                                        [sym("call-void"), "rt_lib_lock_release"],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("spins"), 64],
                                            [sym("spin-hint")],
                                            [sym("call-void"), "rt_pal_sched_yield_raw"]
                                        ],
                                        [sym("set!"), sym("spins"), [sym("+"), sym("spins"), 1]],
                                        [sym("continue")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("=="), sym("st"), -2], [sym("=="), sym("st"), 3]],
                                    [
                                        sym("call-void"),
                                        "rt_lib_set_init_err",
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_shutdown_msg"]], 2], 16]
                                    ]
                                ],
                                [sym("call-void"), "rt_lib_lock_release"],
                                [sym("ret"), -1]
                            ]
                        ],
                        [sym("ret"), -1]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_init",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("tailcall"), "rt_lib_ensure_init"]
        ],
        [
            sym("routine"),
            "rt_lib_attach_tc",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), 0]],
                [
                    sym("portable"),
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                            1
                        ],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("key"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                ],
                                [sym("tc"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
                            ],
                            [sym("if"), [sym("!="), sym("tc"), 0], [sym("ret"), sym("tc")]]
                        ]
                    ],
                    [sym("if"), [sym("!="), [sym("call"), "rt_lib_ensure_init"], 0], [sym("ret"), 0]],
                    [sym("call-void"), "rt_lib_lock_acquire"],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                            1
                        ],
                        [
                            sym("progn"),
                            [
                                sym("call-void"),
                                "rt_lib_set_init_err",
                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_stopping_msg"]], 2], 16]
                            ],
                            [sym("call-void"), "rt_lib_lock_release"],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("key"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                            ],
                            [sym("tc0"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("tc0"), 0],
                            [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), sym("tc0")]]
                        ],
                        [
                            sym("let"),
                            [[sym("tc"), sym("i64"), [sym("call"), "rt_lib_alloc_tc_raw", 1]]],
                            [
                                sym("if"),
                                [sym("=="), sym("tc"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("call-void"),
                                        "rt_lib_set_init_err",
                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_attach_fail"]], 2], 16]
                                    ],
                                    [sym("call-void"), "rt_lib_lock_release"],
                                    [sym("ret"), 0]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("src"),
                                        sym("i64"),
                                        [
                                            sym("sext"),
                                            sym("i64"),
                                            [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_setspecific", 0, sym("key"), sym("tc")]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("src"), 0],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                        [
                                            sym("call-void"),
                                            "rt_lib_set_init_err",
                                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_attach_fail"]], 2], 16]
                                        ],
                                        [sym("call-void"), "rt_lib_lock_release"],
                                        [sym("ret"), 0]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]]]],
                                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), [sym("load"), sym("i64"), sym("cp"), 0], 1]]
                            ],
                            [sym("call-void"), "rt_lib_lock_release"],
                            [sym("ret"), sym("tc")]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Detach thread contexts and maintain thread stop bookkeeping.
# local
def xa_air_rt_pal_lib_detach_and_stop_check():
    return [
        [
            sym("routine"),
            "rt_lib_thread_detach",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), 0]],
                [
                    sym("portable"),
                    [sym("call-void"), "rt_lib_lock_acquire"],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                            1
                        ],
                        [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0]]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("key"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                            ],
                            [sym("tc"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("tc"), 0],
                            [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70040]], 0], 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70072]], 0], 0]
                            ],
                            [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1]]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "pthread_setspecific", 0, sym("key"), 0]]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("rc"), 0],
                                [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1]]
                            ]
                        ],
                        [sym("call-void"), "rt_lib_lock_release"],
                        [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                        [sym("call-void"), "rt_lib_lock_acquire"],
                        [
                            sym("let*"),
                            [
                                [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]]],
                                [sym("c"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("c"), 0],
                                [sym("store"), sym("i64"), sym("cp"), 0, [sym("-"), sym("c"), 1]]
                            ]
                        ],
                        [sym("call-void"), "rt_lib_lock_release"],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sched_yield_raw",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("apple"), [sym("call-ext-raw-void"), "sched_yield", 0]],
                [sym("portable"), [sym("sys-void"), sym("sched_yield")]]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_thr_key_set",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70072]], 0, 1],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                            1
                        ],
                        [
                            sym("call-ext-raw-void"),
                            "pthread_setspecific",
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0],
                            sym("tc")
                        ]
                    ],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_thr_key_clear",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
                    [
                        sym("let"),
                        [
                            [
                                sym("st"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("st"), 1], [sym("=="), sym("st"), 3]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("key"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")], sym("tc")],
                                    [sym("call-ext-raw-void"), "pthread_setspecific", 0, sym("key"), 0]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_stop_check",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0],
                            0
                        ],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_lib_stopping_msg"]]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("apple"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0],
                            0
                        ],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_lib_stopping_msg"]]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("android"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0],
                            0
                        ],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_lib_stopping_msg"]]
                    ],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ]
    ]

# Wake actors and evict pending handshakes during shutdown.
# local
def xa_air_rt_pal_lib_wake_and_evict():
    return [
        [
            sym("routine"),
            "rt_lib_wake_actors",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
                    [
                        sym("let"),
                        [
                            [sym("alp"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
                            [sym("bkts"), sym("i64"), [sym("sym-addr"), "rt_actor_buckets"]],
                            [sym("b"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0, 1], 0],
                            [sym("spin-hint")]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("b"), 1024],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("cur"),
                                        sym("i64"),
                                        [
                                            sym("load-acq"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("b"), 3]]],
                                            0
                                        ]
                                    ]
                                ],
                                [
                                    sym("while"),
                                    [sym("!="), sym("cur"), 0],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32, 2],
                                    [sym("sys-void"), sym("futex"), [sym("+"), sym("cur"), 32], 129, 2147483647, 0, 0, 0],
                                    [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                                ]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), 1]]
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0, 0]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("android"),
                    [
                        sym("let"),
                        [
                            [sym("alp"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
                            [sym("bkts"), sym("i64"), [sym("sym-addr"), "rt_actor_buckets"]],
                            [sym("b"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0, 1], 0],
                            [sym("spin-hint")]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("b"), 1024],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("cur"),
                                        sym("i64"),
                                        [
                                            sym("load-acq"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("b"), 3]]],
                                            0
                                        ]
                                    ]
                                ],
                                [
                                    sym("while"),
                                    [sym("!="), sym("cur"), 0],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32, 2],
                                    [sym("sys-void"), sym("futex"), [sym("+"), sym("cur"), 32], 129, 2147483647, 0, 0, 0],
                                    [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                                ]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), 1]]
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0, 0]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [sym("alp"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
                            [sym("bkts"), sym("i64"), [sym("sym-addr"), "rt_actor_buckets"]],
                            [sym("b"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("!="), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0, 1], 0],
                            [sym("spin-hint")]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("b"), 1024],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("cur"),
                                        sym("i64"),
                                        [
                                            sym("load-acq"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("b"), 3]]],
                                            0
                                        ]
                                    ]
                                ],
                                [
                                    sym("while"),
                                    [sym("!="), sym("cur"), 0],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32, 2],
                                    [sym("call-void"), "rt_pal_futex_wake", [sym("+"), sym("cur"), 32], 2147483647],
                                    [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                                ]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), 1]]
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("alp")], 0, 0]
                    ],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_evict_handshakes",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
                    [
                        sym("let"),
                        [
                            [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
                            [sym("e_bit"), sym("i64"), [sym("shl"), 1, 40]],
                            [sym("i"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 32],
                            [
                                sym("let*"),
                                [
                                    [sym("sp"), sym("i64"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3]]],
                                    [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("cur"), 0], [sym("u<"), sym("cur"), sym("e_bit")]],
                                    [
                                        sym("let-mv"),
                                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                        [
                                            sym("cas"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("sp")],
                                            0,
                                            sym("cur"),
                                            [sym("or"), sym("cur"), sym("e_bit")]
                                        ],
                                        [
                                            sym("if"),
                                            sym("ok"),
                                            [
                                                sym("progn"),
                                                [sym("sys-void"), sym("shutdown"), [sym("-"), sym("cur"), 1], 2],
                                                [
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("sp")],
                                                    0,
                                                    [sym("or"), sym("cur"), [sym("shl"), 1, 41]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("android"),
                    [
                        sym("let"),
                        [
                            [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
                            [sym("e_bit"), sym("i64"), [sym("shl"), 1, 40]],
                            [sym("i"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 32],
                            [
                                sym("let*"),
                                [
                                    [sym("sp"), sym("i64"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3]]],
                                    [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("cur"), 0], [sym("u<"), sym("cur"), sym("e_bit")]],
                                    [
                                        sym("let-mv"),
                                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                        [
                                            sym("cas"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("sp")],
                                            0,
                                            sym("cur"),
                                            [sym("or"), sym("cur"), sym("e_bit")]
                                        ],
                                        [
                                            sym("if"),
                                            sym("ok"),
                                            [
                                                sym("progn"),
                                                [sym("sys-void"), sym("shutdown"), [sym("-"), sym("cur"), 1], 2],
                                                [
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("sp")],
                                                    0,
                                                    [sym("or"), sym("cur"), [sym("shl"), 1, 41]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
                            [sym("e_bit"), sym("i64"), [sym("shl"), 1, 40]],
                            [sym("i"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 32],
                            [
                                sym("let*"),
                                [
                                    [sym("sp"), sym("i64"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3]]],
                                    [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("cur"), 0], [sym("u<"), sym("cur"), sym("e_bit")]],
                                    [
                                        sym("let-mv"),
                                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                        [
                                            sym("cas"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("sp")],
                                            0,
                                            sym("cur"),
                                            [sym("or"), sym("cur"), sym("e_bit")]
                                        ],
                                        [
                                            sym("if"),
                                            sym("ok"),
                                            [
                                                sym("progn"),
                                                [sym("sys-void"), sym("shutdown"), [sym("-"), sym("cur"), 1], 2],
                                                [
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("sp")],
                                                    0,
                                                    [sym("or"), sym("cur"), [sym("shl"), 1, 41]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ]
    ]

# Reap actors and release message slab and transfer block storage.
# local
def xa_air_rt_pal_lib_reap_and_free():
    return [
        [
            sym("routine"),
            "rt_lib_reap_all",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
                    [
                        sym("let"),
                        [
                            [sym("lk"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_lock"]]],
                            [sym("hd"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
                        ],
                        [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("lk"), 0, 1], 0], [sym("spin-hint")]],
                        [
                            sym("let"),
                            [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("hd"), 0]]],
                            [sym("store"), sym("i64"), sym("hd"), 0, 0],
                            [sym("store-rel"), sym("i64"), sym("lk"), 0, 0],
                            [
                                sym("while"),
                                [sym("!="), sym("cur"), 0],
                                [
                                    sym("let"),
                                    [
                                        [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32]],
                                        [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                        [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]],
                                        [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]],
                                        [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                                    ],
                                    [sym("call-void"), "rt_pal_thread_join", sym("h")],
                                    [sym("if"), [sym("!="), sym("tc"), 0], [sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("sb"), 0], [sym(">"), sym("ssz"), 0]],
                                        [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                                    ],
                                    [sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [sym("lk"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_lock"]]],
                            [sym("hd"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
                        ],
                        [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("lk"), 0, 1], 0], [sym("spin-hint")]],
                        [
                            sym("let"),
                            [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("hd"), 0]]],
                            [sym("store"), sym("i64"), sym("hd"), 0, 0],
                            [sym("store-rel"), sym("i64"), sym("lk"), 0, 0],
                            [
                                sym("while"),
                                [sym("!="), sym("cur"), 0],
                                [
                                    sym("let"),
                                    [
                                        [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32]],
                                        [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                        [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]],
                                        [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]],
                                        [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                                    ],
                                    [sym("call-void"), "rt_pal_thread_join", sym("h")],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">="), sym("h"), 0], [sym("!="), sym("tc"), 0]],
                                        [
                                            sym("while"),
                                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 192]], 0], 0],
                                            [sym("call-void"), "rt_pal_sched_yield_raw"]
                                        ]
                                    ],
                                    [sym("if"), [sym("!="), sym("tc"), 0], [sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("sb"), 0], [sym(">"), sym("ssz"), 0]],
                                        [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                                    ],
                                    [sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("android"),
                    [
                        sym("let"),
                        [
                            [sym("lk"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_lock"]]],
                            [sym("hd"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
                        ],
                        [sym("while"), [sym("!="), [sym("xchg"), sym("i64"), sym("lk"), 0, 1], 0], [sym("spin-hint")]],
                        [
                            sym("let"),
                            [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("hd"), 0]]],
                            [sym("store"), sym("i64"), sym("hd"), 0, 0],
                            [sym("store-rel"), sym("i64"), sym("lk"), 0, 0],
                            [
                                sym("while"),
                                [sym("!="), sym("cur"), 0],
                                [
                                    sym("let"),
                                    [
                                        [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32]],
                                        [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                        [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]],
                                        [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]],
                                        [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                                    ],
                                    [sym("call-void"), "rt_pal_thread_join", sym("h")],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">="), sym("h"), 0], [sym("!="), sym("tc"), 0]],
                                        [
                                            sym("while"),
                                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 192]], 0], 0],
                                            [sym("call-void"), "rt_pal_sched_yield_raw"]
                                        ]
                                    ],
                                    [sym("if"), [sym("!="), sym("tc"), 0], [sym("call-void"), "rt_lib_tc_free", sym("tc")]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("sb"), 0], [sym(">"), sym("ssz"), 0]],
                                        [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), sym("ssz")]
                                    ],
                                    [sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_free_msg_slabs",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [
                    [sym("hd"), sym("i64"), [sym("sym-addr"), "rt_msg_slab_head"]],
                    [sym("nsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 16384, 4096]],
                    [sym("cur"), sym("i64"), 0]
                ],
                [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_cnt"]], 0, 0],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let"),
                        [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                        [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("nsz")],
                        [sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_free_xf_blks",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [[sym("cls"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("cls"), 5],
                    [
                        sym("let*"),
                        [
                            [
                                sym("hd"),
                                sym("i64"),
                                [sym("+"), [sym("sym-addr"), "rt_xf_blk_head"], [sym("shl"), sym("cls"), 3]]
                            ],
                            [sym("bytes"), sym("i64"), [sym("shl"), 65536, [sym("shl"), sym("cls"), 1]]],
                            [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("hd")], 0, 0],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_cnt"], [sym("shl"), sym("cls"), 3]]],
                            0,
                            0
                        ],
                        [
                            sym("while"),
                            [sym("!="), sym("cur"), 0],
                            [
                                sym("let"),
                                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                                [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("bytes")],
                                [sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cls"), [sym("+"), sym("cls"), 1]]
                ],
                [sym("ret")]
            ]
        ]
    ]

# Stop and drain library pool workers before teardown.
# local
def xa_air_rt_pal_lib_stop_pool():
    return [
        [
            sym("routine"),
            "rt_lib_stop_pool",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("linux"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0],
                            0
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("nw"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0]
                                ],
                                [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_lib_pool_thr"]],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0, 1],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0, 1],
                            [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 129, 2147483647, 0, 0, 0],
                            [sym("if"), [sym(">"), sym("nw"), 8], [sym("set!"), sym("nw"), 8]],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("nw")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 4]]],
                                        [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0]],
                                        [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("h"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_pal_thread_join", sym("h")],
                                            [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                            [sym("call-void"), "rt_pal_munmap_raw", [sym("-"), sym("tc"), 2097152], 2097152]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8, 0]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0, 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0, 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0, 0]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("sc"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0]
                            ]
                        ],
                        [sym("call-void"), "rt_lib_free_scratch", sym("sc")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0, 0]
                    ],
                    [sym("call-void"), "rt_lib_free_msg_slabs"],
                    [sym("call-void"), "rt_lib_free_xf_blks"],
                    [sym("ret")]
                ],
                [
                    sym("apple"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0],
                            0
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("nw"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0]
                                ],
                                [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_lib_pool_thr"]],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0, 1],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0, 1],
                            [sym("call-void"), "rt_pal_futex_wake", [sym("sym-addr"), "rt_pool_wake_seq"], 2147483647],
                            [sym("if"), [sym(">"), sym("nw"), 8], [sym("set!"), sym("nw"), 8]],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("nw")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 4]]],
                                        [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0]],
                                        [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("h"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_pal_thread_join", sym("h")],
                                            [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                            [sym("call-void"), "rt_pal_munmap_raw", [sym("-"), sym("tc"), 2097152], 2097152]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8, 0]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0, 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0, 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0, 0]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("sc"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0]
                            ]
                        ],
                        [sym("call-void"), "rt_lib_free_scratch", sym("sc")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0, 0]
                    ],
                    [sym("call-void"), "rt_lib_free_msg_slabs"],
                    [sym("call-void"), "rt_lib_free_xf_blks"],
                    [sym("ret")]
                ],
                [
                    sym("android"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0],
                            0
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("nw"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0]
                                ],
                                [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_lib_pool_thr"]],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0, 1],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0, 1],
                            [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 129, 2147483647, 0, 0, 0],
                            [sym("if"), [sym(">"), sym("nw"), 8], [sym("set!"), sym("nw"), 8]],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("nw")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 4]]],
                                        [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0]],
                                        [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("h"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_pal_thread_join", sym("h")],
                                            [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                            [sym("call-void"), "rt_pal_munmap_raw", [sym("-"), sym("tc"), 2097152], 2097152]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], 8, 0]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0, 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0, 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_stop"]], 0, 0]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("sc"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0]
                            ]
                        ],
                        [sym("call-void"), "rt_lib_free_scratch", sym("sc")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0, 0]
                    ],
                    [sym("call-void"), "rt_lib_free_msg_slabs"],
                    [sym("call-void"), "rt_lib_free_xf_blks"],
                    [sym("ret")]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ]
    ]

# Stop and join library actor threads before teardown.
# local
def xa_air_rt_pal_lib_stop_threads():
    return [
        [
            sym("routine"),
            "rt_lib_stop_threads",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), 0]],
                [
                    sym("linux"),
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 1],
                    [sym("call-void"), "rt_lib_wake_actors"],
                    [
                        sym("let"),
                        [
                            [
                                sym("lfd"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        [sym("if"), [sym(">="), sym("lfd"), 0], [sym("sys-void"), sym("shutdown"), sym("lfd"), 2]]
                    ],
                    [sym("call-void"), "rt_lib_evict_handshakes"],
                    [
                        sym("let"),
                        [[sym("waited"), sym("i64"), 0], [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 1000000],
                        [
                            sym("while"),
                            [
                                sym("!="),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0],
                                0
                            ],
                            [
                                sym("if"),
                                [sym(">="), sym("waited"), 5000],
                                [
                                    sym("progn"),
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 0],
                                    [sym("ret"), -1]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("waited"), 63], 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_lib_wake_actors"],
                                    [sym("call-void"), "rt_lib_evict_handshakes"]
                                ]
                            ],
                            [sym("sys-void"), sym("nanosleep"), sym("ts"), 0],
                            [sym("set!"), sym("waited"), [sym("+"), sym("waited"), 1]]
                        ]
                    ],
                    [sym("call-void"), "rt_lib_reap_all"],
                    [
                        sym("let"),
                        [
                            [
                                sym("lfd2"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("lfd2"), 0],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0, -1],
                                [sym("sys-void"), sym("close"), sym("lfd2")]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_lib_stop_pool"],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 0],
                    [sym("ret"), 0]
                ],
                [
                    sym("apple"),
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 1],
                    [sym("call-void"), "rt_lib_wake_actors"],
                    [
                        sym("let"),
                        [
                            [
                                sym("lfd"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        [sym("if"), [sym(">="), sym("lfd"), 0], [sym("sys-void"), sym("shutdown"), sym("lfd"), 2]]
                    ],
                    [sym("call-void"), "rt_lib_evict_handshakes"],
                    [
                        sym("let"),
                        [[sym("waited"), sym("i64"), 0], [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 1000000],
                        [
                            sym("while"),
                            [
                                sym("!="),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0],
                                0
                            ],
                            [
                                sym("if"),
                                [sym(">="), sym("waited"), 5000],
                                [
                                    sym("progn"),
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 0],
                                    [sym("ret"), -1]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("waited"), 63], 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_lib_wake_actors"],
                                    [sym("call-void"), "rt_lib_evict_handshakes"]
                                ]
                            ],
                            [sym("sys-void"), sym("nanosleep"), sym("ts"), 0],
                            [sym("set!"), sym("waited"), [sym("+"), sym("waited"), 1]]
                        ]
                    ],
                    [sym("call-void"), "rt_lib_reap_all"],
                    [
                        sym("let"),
                        [
                            [
                                sym("lfd2"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("lfd2"), 0],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0, -1],
                                [sym("sys-void"), sym("close"), sym("lfd2")]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_lib_stop_pool"],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 0],
                    [sym("ret"), 0]
                ],
                [
                    sym("android"),
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 1],
                    [sym("call-void"), "rt_lib_wake_actors"],
                    [
                        sym("let"),
                        [
                            [
                                sym("lfd"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        [sym("if"), [sym(">="), sym("lfd"), 0], [sym("sys-void"), sym("shutdown"), sym("lfd"), 2]]
                    ],
                    [sym("call-void"), "rt_lib_evict_handshakes"],
                    [
                        sym("let"),
                        [[sym("waited"), sym("i64"), 0], [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 1000000],
                        [
                            sym("while"),
                            [
                                sym("!="),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0],
                                0
                            ],
                            [
                                sym("if"),
                                [sym(">="), sym("waited"), 5000],
                                [
                                    sym("progn"),
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 0],
                                    [sym("ret"), -1]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("waited"), 63], 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_lib_wake_actors"],
                                    [sym("call-void"), "rt_lib_evict_handshakes"]
                                ]
                            ],
                            [sym("sys-void"), sym("nanosleep"), sym("ts"), 0],
                            [sym("set!"), sym("waited"), [sym("+"), sym("waited"), 1]]
                        ]
                    ],
                    [sym("call-void"), "rt_lib_reap_all"],
                    [
                        sym("let"),
                        [
                            [
                                sym("lfd2"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("lfd2"), 0],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0, -1],
                                [sym("sys-void"), sym("close"), sym("lfd2")]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_lib_stop_pool"],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_stopping"]], 0, 0],
                    [sym("ret"), 0]
                ],
                [sym("portable"), [sym("ret"), 0]]
            ]
        ]
    ]

# Finish library shutdown and retrieve the current error string.
# local
def xa_air_rt_pal_lib_shutdown_and_error():
    return [
        [
            sym("routine"),
            "rt_lib_shutdown",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), 0]],
                [
                    sym("portable"),
                    [sym("call-void"), "rt_lib_lock_acquire"],
                    [
                        sym("let"),
                        [
                            [
                                sym("st"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("st"), -2],
                            [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("st"), 0],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -2],
                                [sym("call-void"), "rt_lib_lock_release"],
                                [sym("ret"), 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("st"), -1],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [
                                            sym("!="),
                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_thr_live"]], 0],
                                            0
                                        ],
                                        [
                                            sym("!="),
                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0],
                                            0
                                        ]
                                    ],
                                    [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1]]
                                ],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -2],
                                [sym("call-void"), "rt_lib_lock_release"],
                                [sym("ret"), 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("st"), -3],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, 4],
                                [sym("call-void"), "rt_lib_lock_release"],
                                [
                                    sym("let"),
                                    [[sym("frc"), sym("i64"), [sym("call"), "rt_lib_stop_threads"]]],
                                    [sym("call-void"), "rt_lib_lock_acquire"],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("frc"), 0],
                                        [
                                            sym("progn"),
                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -3],
                                            [sym("call-void"), "rt_lib_lock_release"],
                                            [sym("ret"), -1]
                                        ]
                                    ],
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -2],
                                    [sym("call-void"), "rt_lib_release_globals"],
                                    [sym("call-void"), "rt_lib_lock_release"],
                                    [sym("ret"), 0]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("st"), 1],
                            [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]], 0],
                                0
                            ],
                            [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1]]
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, 3],
                        [sym("call-void"), "rt_lib_lock_release"]
                    ],
                    [
                        sym("let"),
                        [[sym("src"), sym("i64"), [sym("call"), "rt_lib_stop_threads"]]],
                        [sym("call-void"), "rt_lib_lock_acquire"],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("!="), sym("src"), 0],
                                [
                                    sym("!="),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]], 0],
                                    0
                                ]
                            ],
                            [
                                sym("progn"),
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, 1],
                                [sym("call-void"), "rt_lib_lock_release"],
                                [sym("ret"), -1]
                            ]
                        ]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -2],
                    [
                        sym("let"),
                        [
                            [
                                sym("key"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                            ]
                        ],
                        [sym("call-ext-raw-void"), "pthread_key_delete", 0, sym("key")]
                    ],
                    [sym("call-void"), "rt_lib_release_globals"],
                    [sym("call-void"), "rt_lib_lock_release"],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_last_error",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), 0]],
                [
                    sym("portable"),
                    [sym("call-void"), "rt_lib_lock_acquire"],
                    [
                        sym("let"),
                        [
                            [
                                sym("st"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0]
                            ],
                            [sym("res"), sym("i64"), 0]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("st"), 0],
                            [sym("set!"), sym("res"), 0],
                            [
                                sym("if"),
                                [sym("!="), sym("st"), 1],
                                [
                                    sym("let"),
                                    [[sym("eb"), sym("i64"), [sym("sym-addr"), "rt_lib_init_errbuf"]]],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("eb")], 0]], 0],
                                        [sym("set!"), sym("res"), sym("eb")]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("key"),
                                            sym("i64"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                        ],
                                        [sym("tc"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("tc"), 0],
                                        [
                                            sym("let"),
                                            [[sym("eb"), sym("i64"), [sym("sym-addr"), "rt_lib_init_errbuf"]]],
                                            [
                                                sym("if"),
                                                [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("eb")], 0]], 0],
                                                [sym("set!"), sym("res"), sym("eb")]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70048]], 0], 0],
                                            [sym("set!"), sym("res"), [sym("+"), sym("tc"), 65536]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_lib_lock_release"],
                        [sym("ret"), sym("res")]
                    ]
                ]
            ]
        ]
    ]

# Return linearizable --lib lifecycle routines (rt_lib_lifecycle_lock, init, attach, detach, shutdown, last_error).
def xa_air_rt_pal_lib_routines():
    __th_1 = xa_air_rt_pal_lib_shutdown_and_error()
    __th_2 = xa_append_fast(xa_air_rt_pal_lib_stop_threads(), __th_1)
    __th_3 = xa_append_fast(xa_air_rt_pal_lib_stop_pool(), __th_2)
    __th_4 = xa_append_fast(xa_air_rt_pal_lib_reap_and_free(), __th_3)
    __th_5 = xa_append_fast(xa_air_rt_pal_lib_wake_and_evict(), __th_4)
    __th_6 = xa_append_fast(xa_air_rt_pal_lib_detach_and_stop_check(), __th_5)
    __th_7 = xa_append_fast(xa_air_rt_pal_lib_init_and_attach(), __th_6)
    __th_8 = xa_append_fast(xa_air_rt_pal_lib_init_and_rollback(), __th_7)
    __th_9 = xa_append_fast(xa_air_rt_pal_lib_thread_contexts(), __th_8)
    __th_10 = xa_append_fast(xa_air_rt_pal_lib_messages_and_actors(), __th_9)
    return xa_append_fast(xa_air_rt_pal_lib_lifecycle_state(), __th_10)

