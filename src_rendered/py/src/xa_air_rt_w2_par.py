# [Alien pure view (python) | 27 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)

# Stage-0 tail-recursive reverse-prepend helper used to flatten Wave 2 Parallel routine lists.
def xa_air_rt_w2p_rev_prepend(rxs, acc):
    if (rxs is None):
        return acc
    else:
        return xa_air_rt_w2p_rev_prepend(tail(rxs), cons(head(rxs), acc))

# Stage-0 tail-recursive list append preserving element order without stack growth.
def xa_air_rt_w2p_append(xs, ys):
    return xa_air_rt_w2p_rev_prepend(reverse(xs), ys)

# Tail-recursively folds a list of routine groups into a single reversed accumulator.
def xa_air_rt_w2p_concat_rev(groups, acc):
    if (groups is None):
        return acc
    else:
        return xa_air_rt_w2p_concat_rev(tail(groups), xa_air_rt_w2p_rev_prepend(head(groups), acc))

# Flattens Wave 2 Parallel routine-group lists in declaration order.
def xa_air_rt_w2p_concat(groups):
    return reverse(xa_air_rt_w2p_concat_rev(groups, None))

# Builds the 256-byte ASCII lowercase map rt_intern_buf_ptr folds 1..4-byte names through (A-Z -> a-z, every
# other byte unchanged, matching rt_w2p_copy_lower) in reverse countdown order.
def xa_air_rt_w2p_lc256_rev(i, acc):
    if (i < 0):
        return acc
    else:
        return xa_air_rt_w2p_lc256_rev((i - 1), cons((i if ((i < 65) or (i > 90)) else (i + 32)), acc))

# Public export returning Wave 2 Parallel static (data ...) forms: actor/future/network errors,
# monitor/result symbols, ALNODE02 handshake tags, /proc or /sys paths, and the symbol-interning lowercase map.
def xa_air_rt_w2p_data():
    return cons(
        [sym("data"), "rt_d_w2p_lc256", "raw", xa_air_rt_w2p_lc256_rev(255, None)],
        [
            [sym("data"), "rt_d_w2p_msg_not_pid", "string", "Expected pid\n"],
            [
                sym("data"),
                "rt_d_w2p_msg_pid_rng",
                "string",
                "make-pid expects node and local ids in 0..4294967295\n"
            ],
            [sym("data"), "rt_d_w2p_msg_not_fut", "string", "Expected future\n"],
            [sym("data"), "rt_d_w2p_msg_msg_err", "string", "Message encoding/decoding error"],
            [sym("data"), "rt_d_w2p_msg_unser", "string", "Unserializable message value\n"],
            [sym("data"), "rt_d_w2p_msg_clone_err", "string", "Thread spawn/pool error"],
            [sym("data"), "rt_d_w2p_msg_jit_spawn", "string", "spawn is not allowed inside xa-jit-call"],
            [sym("data"), "rt_d_w2p_msg_net_err", "string", "Actor network error"],
            [sym("data"), "rt_d_w2p_msg_sb_fut", "string", "Cannot force pending future inside sandbox"],
            [
                sym("data"),
                "rt_d_w2p_msg_cookie",
                "string",
                "node-listen/node-connect require env ALIEN_NODE_COOKIE (shared secret, 16..256 bytes)\n"
            ],
            [
                sym("data"),
                "rt_d_w2p_msg_bind",
                "string",
                "ALIEN_NODE_BIND must be a dotted-quad IPv4 address (node-listen binds 127.0.0.1 by default)\n"
            ],
            [
                sym("data"),
                "rt_d_w2p_msg_nc_cap",
                "string",
                "node-connect: listener closed or refused the connection (listener at capacity, or not an Alien node); retry later\n"
            ],
            [
                sym("data"),
                "rt_d_w2p_msg_nc_to",
                "string",
                "node-connect: timed out waiting for the listener's handshake greeting (not an Alien node, or listener overloaded)\n"
            ],
            [
                sym("data"),
                "rt_d_w2p_msg_nc_sh",
                "string",
                "node-connect: truncated handshake greeting (listener closed the connection or timed out mid-greeting; not an Alien node?)\n"
            ],
            [
                sym("data"),
                "rt_d_w2p_msg_nc_rst",
                "string",
                "node-connect: network error while reading the listener's handshake greeting (connection reset)\n"
            ],
            [
                sym("data"),
                "rt_d_w2p_msg_auth",
                "string",
                "node-connect: peer failed ALIEN_NODE_COOKIE authentication (wrong cookie, not an Alien node, or handshake timeout)\n"
            ],
            [
                sym("data"),
                "rt_d_w2p_msg_xfer_big",
                "string",
                "Task value too large to transfer between threads (over 512 MiB)\n"
            ],
            [
                sym("data"),
                "rt_d_w2p_msg_xfer_cell",
                "string",
                "Task value holds a mutable cell and cannot be transferred between threads\n"
            ],
            [sym("data"), "rt_d_w2p_msg_xfer_bad", "string", "Task value has a corrupt object header\n"],
            [sym("data"), "rt_d_w2p_msg_intern_heap", "string", "rt_intern_buf: on-heap buffer > 512 bytes"],
            [sym("data"), "rt_d_w2p_sym_ok", "string", "ok"],
            [sym("data"), "rt_d_w2p_sym_err", "string", "err"],
            [sym("data"), "rt_d_w2p_sym_down", "string", "down"],
            [sym("data"), "rt_d_w2p_sym_normal", "string", "normal"],
            [sym("data"), "rt_d_w2p_sym_error", "string", "error"],
            [sym("data"), "rt_d_w2p_sym_noproc", "string", "noproc"],
            [sym("data"), "rt_d_w2p_nsec_magic", "raw", [65, 76, 78, 79, 68, 69, 48, 50]],
            [sym("data"), "rt_d_w2p_nsec_lbl_c", "raw", [65, 76, 78, 79, 68, 69, 45, 67]],
            [sym("data"), "rt_d_w2p_nsec_lbl_s", "raw", [65, 76, 78, 79, 68, 69, 45, 83]],
            [sym("data"), "rt_d_w2p_env_cookie", "raw", "ALIEN_NODE_COOKIE="],
            [sym("data"), "rt_d_w2p_env_bind", "raw", "ALIEN_NODE_BIND="],
            [sym("data"), "rt_d_w2p_cpu_online", "raw", "/sys/devices/system/cpu/online"],
            [sym("data"), "rt_d_w2p_proc_task", "raw", "/proc/self/task/"],
            [sym("data"), "rt_d_w2p_localhost", "raw", "localhost"]
        ]
    )

# Returns Wave 2 Parallel TTAS spinlocks, permanent allocator, multicore symbol interning,
# per-thread TC/dead-thread reaping, shared-bin lifecycle, and cross-heap wire codec routines.
def xa_air_rt_w2p_lock_codec_routines():
    return [
        [
            sym("routine"),
            "rt_spin_lock",
            [[sym("lock_ptr"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("lock_ptr")]]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("if"),
                        [sym("=="), [sym("load-acq"), sym("i64"), sym("lp"), 0], 0],
                        [
                            sym("let-mv"),
                            [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                            [sym("cas"), sym("i64"), sym("lp"), 0, 0, 1],
                            [sym("if"), sym("ok"), [sym("ret")]]
                        ]
                    ],
                    [sym("spin-hint")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_spin_unlock",
            [[sym("lock_ptr"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("lock_ptr")], 0, 0]
        ],
        [
            sym("routine"),
            "rt_w2p_tc_lock_set",
            [[sym("bit"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432]]]],
                [
                    sym("store"),
                    sym("i64"),
                    sym("lp"),
                    0,
                    [sym("or"), [sym("load"), sym("i64"), sym("lp"), 0], sym("bit")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_tc_lock_clr",
            [[sym("bit"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 432]]]],
                [
                    sym("store"),
                    sym("i64"),
                    sym("lp"),
                    0,
                    [sym("and"), [sym("load"), sym("i64"), sym("lp"), 0], [sym("xor"), -1, sym("bit")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_perm_alloc_try",
            [[sym("nbytes"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("u>"), sym("nbytes"), 536870912], [sym("ret"), 0]],
            [
                sym("let*"),
                [
                    [
                        sym("sz"),
                        sym("i64"),
                        [sym("if"), [sym("<="), sym("nbytes"), 0], 8, [sym("and"), [sym("+"), sym("nbytes"), 7], -8]]
                    ],
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0], 2],
                    [
                        sym("let*"),
                        [
                            [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                            [
                                sym("sbhp"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                            ],
                            [
                                sym("used"),
                                sym("i64"),
                                [sym("if"), [sym("u>"), sym("cur_hp"), sym("sbhp")], [sym("-"), sym("cur_hp"), sym("sbhp")], 0]
                            ],
                            [
                                sym("mlft"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("u>"), sym("used"), sym("mlft")],
                                [sym("u>"), sym("sz"), [sym("-"), sym("mlft"), sym("used")]]
                            ],
                            [sym("progn"), [sym("call-void"), "rt_sandbox_mem_err"], [sym("ret"), 0]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("nrem"), sym("i64"), [sym("-"), [sym("-"), sym("mlft"), sym("used")], sym("sz")]],
                                [
                                    sym("orig_hl"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0]
                                ],
                                [
                                    sym("avail"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("u>="), sym("orig_hl"), sym("cur_hp")],
                                        [sym("-"), sym("orig_hl"), sym("cur_hp")],
                                        0
                                    ]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0, sym("nrem")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("cur_hp")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416]], 0, sym("cur_hp")],
                            [
                                sym("hl-set"),
                                [
                                    sym("if"),
                                    [sym("u<"), sym("nrem"), sym("avail")],
                                    [sym("+"), sym("cur_hp"), sym("nrem")],
                                    sym("orig_hl")
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("laddr"), sym("i64"), [sym("sym-addr"), "rt_perm_lock"]]],
                    [sym("call-void"), "rt_spin_lock", sym("laddr")],
                    [sym("call-void"), "rt_w2p_tc_lock_set", 1],
                    [
                        sym("let*"),
                        [
                            [sym("pp_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_ptr"]]],
                            [sym("pe_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_end"]]],
                            [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("pp_addr"), 0]],
                            [sym("pend"), sym("i64"), [sym("load"), sym("i64"), sym("pe_addr"), 0]]
                        ],
                        [
                            sym("if"),
                            [sym("u>"), [sym("+"), sym("p"), sym("sz")], sym("pend")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("chunk"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("u<"), sym("sz"), 8388608],
                                            8388608,
                                            [sym("and"), [sym("+"), sym("sz"), 4095], -4096]
                                        ]
                                    ],
                                    [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("chunk"), 3, 34, -1, 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_w2p_tc_lock_clr", 1],
                                        [sym("call-void"), "rt_spin_unlock", sym("laddr")],
                                        [sym("ret"), 0]
                                    ]
                                ],
                                [sym("set!"), sym("p"), sym("m")],
                                [sym("set!"), sym("pend"), [sym("+"), sym("m"), sym("chunk")]],
                                [sym("store"), sym("i64"), sym("pe_addr"), 0, sym("pend")]
                            ]
                        ],
                        [sym("store"), sym("i64"), sym("pp_addr"), 0, [sym("+"), sym("p"), sym("sz")]],
                        [sym("call-void"), "rt_w2p_tc_lock_clr", 1],
                        [sym("call-void"), "rt_spin_unlock", sym("laddr")],
                        [sym("ret"), sym("p")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_perm_alloc",
            [[sym("nbytes"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>"), sym("nbytes"), 536870912],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0]]
            ],
            [
                sym("let"),
                [[sym("p"), sym("i64"), [sym("call"), "rt_perm_alloc_try", sym("nbytes")]]],
                [
                    sym("if"),
                    [sym("=="), sym("p"), 0],
                    [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0]]
                ],
                [sym("ret"), sym("p")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_alloc_local_id",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ap"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_next_local_id"]]]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let*"),
                        [
                            [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("ap"), 0]],
                            [sym("base"), sym("i64"), [sym("if"), [sym("<"), sym("cur"), 2], 2, sym("cur")]],
                            [sym("nxt"), sym("i64"), [sym("+"), sym("base"), 1]]
                        ],
                        [
                            sym("let-mv"),
                            [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                            [sym("cas"), sym("i64"), sym("ap"), 0, sym("cur"), sym("nxt")],
                            [sym("if"), sym("ok"), [sym("ret"), sym("base")]]
                        ]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_semi_sz",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("s"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_semi_size"]], 0]
                    ]
                ],
                [sym("ret"), [sym("if"), [sym("<="), sym("s"), 0], 33554432, sym("s")]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_sym_find_bucket",
            [
                [sym("bkt"), sym("i64")],
                [sym("src_bytes"), sym("i64")],
                [sym("slen"), sym("i64")],
                [sym("h"), sym("i64")],
                [sym("downcase_src"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [
                        sym("bkts"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                    ],
                    [sym("m80"), sym("i64"), -9187201950435737472],
                    [sym("c3f"), sym("i64"), 4557430888798830399],
                    [sym("c25"), sym("i64"), 2676586395008836901],
                    [
                        sym("cur"),
                        sym("i64"),
                        [
                            sym("load-acq"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3]]],
                            0
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], sym("h")],
                        [
                            sym("let*"),
                            [
                                [sym("nv"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("cur")], 8]],
                                [sym("no"), sym("i64"), [sym("-"), [sym("val->i64"), sym("nv")], 2]],
                                [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("nl"), sym("slen")],
                                [
                                    sym("let"),
                                    [
                                        [sym("sb"), sym("i64"), [sym("+"), sym("no"), 16]],
                                        [sym("k"), sym("i64"), 0],
                                        [sym("ok"), sym("i64"), 1]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("<="), [sym("+"), sym("k"), 8], sym("slen")],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("q1"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("src_bytes"), sym("k")]], 0]
                                                ],
                                                [
                                                    sym("q2"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("sb"), sym("k")]], 0]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("q1"), sym("q2")],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym("!="), sym("downcase_src"), 0],
                                                        [sym("=="), [sym("and"), sym("q1"), sym("m80")], 0]
                                                    ],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("up"),
                                                                sym("i64"),
                                                                [
                                                                    sym("and"),
                                                                    [sym("xor"), [sym("+"), sym("q1"), sym("c3f")], [sym("+"), sym("q1"), sym("c25")]],
                                                                    sym("m80")
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), [sym("or"), sym("q1"), [sym("shr"), sym("up"), 2]], sym("q2")],
                                                            [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("downcase_src"), 0],
                                                        [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]],
                                                        [sym("break")]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("ok"), 0],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("k"), sym("slen")],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("c1"),
                                                        sym("i64"),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("src_bytes")], sym("k")]]
                                                    ],
                                                    [
                                                        sym("c2"),
                                                        sym("i64"),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("sb")], sym("k")]]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("c1"), sym("c2")],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("or"),
                                                            [sym("=="), sym("downcase_src"), 0],
                                                            [sym("u>="), [sym("-"), sym("c1"), 65], 26],
                                                            [sym("!="), [sym("+"), sym("c1"), 32], sym("c2")]
                                                        ],
                                                        [sym("progn"), [sym("set!"), sym("ok"), 0], [sym("break")]]
                                                    ]
                                                ],
                                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                            ]
                                        ]
                                    ],
                                    [sym("if"), [sym("!="), sym("ok"), 0], [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 3]]]]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                ],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_copy_lower",
            [[sym("dst"), sym("i64")], [sym("buf"), sym("i64")], [sym("slen"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("m80"), sym("i64"), -9187201950435737472],
                    [sym("c3f"), sym("i64"), 4557430888798830399],
                    [sym("c25"), sym("i64"), 2676586395008836901],
                    [sym("j"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("j"), 8], sym("slen")],
                    [
                        sym("let"),
                        [
                            [
                                sym("w"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("buf"), sym("j")]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("w"), sym("m80")], 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("up"),
                                        sym("i64"),
                                        [
                                            sym("and"),
                                            [sym("xor"), [sym("+"), sym("w"), sym("c3f")], [sym("+"), sym("w"), sym("c25")]],
                                            sym("m80")
                                        ]
                                    ]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("dst"), sym("j")]],
                                    0,
                                    [sym("or"), sym("w"), [sym("shr"), sym("up"), 2]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("e8"), sym("i64"), [sym("+"), sym("j"), 8]], [sym("k"), sym("i64"), sym("j")]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("k"), sym("e8")],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("c"),
                                                sym("i64"),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("k")]]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("u<"), [sym("-"), sym("c"), 65], 26],
                                            [sym("set!"), sym("c"), [sym("+"), sym("c"), 32]]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i8"),
                                            [sym("i64->ptr"), sym("dst")],
                                            sym("k"),
                                            [sym("trunc"), sym("i8"), sym("c")]
                                        ],
                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 8]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("j"), sym("slen")],
                    [
                        sym("let"),
                        [
                            [
                                sym("c"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("j")]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), [sym("-"), sym("c"), 65], 26],
                            [sym("set!"), sym("c"), [sym("+"), sym("c"), 32]]
                        ],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), sym("dst")],
                            sym("j"),
                            [sym("trunc"), sym("i8"), sym("c")]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_perm_sym_str_ptr",
            [[sym("buf"), sym("i64")], [sym("slen"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("stot"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16, sym("slen")], 8], -8]],
                    [sym("sp"), sym("i64"), [sym("call"), "rt_perm_alloc", sym("stot")]],
                    [sym("spp"), sym("ptr"), [sym("i64->ptr"), sym("sp")]]
                ],
                [sym("if"), [sym("=="), sym("sp"), 0], [sym("ret"), 0]],
                [sym("store"), sym("i64"), sym("spp"), 0, [sym("or"), [sym("shl"), sym("stot"), 8], 16]],
                [sym("store"), sym("i64"), sym("spp"), 8, sym("slen")],
                [sym("call-void"), "rt_w2p_copy_lower", [sym("+"), sym("sp"), 16], sym("buf"), sym("slen")],
                [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), [sym("+"), sym("sp"), 16]],
                    sym("slen"),
                    [sym("trunc"), sym("i8"), 0]
                ],
                [sym("ret"), sym("sp")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_perm_sym_str",
            [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("os3"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]]],
                [sym("tailcall"), "rt_w2p_perm_sym_str_ptr", [sym("+"), sym("os3"), 16], sym("slen")]
            ]
        ],
        [
            sym("routine"),
            "rt_intern_buf_miss",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")], [sym("bkt"), sym("i64")], [sym("h"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0],
                    0
                ],
                [
                    sym("let"),
                    [[sym("slk"), sym("i64"), [sym("sym-addr"), "rt_sym_lock"]]],
                    [sym("call-void"), "rt_spin_lock", sym("slk")],
                    [sym("call-void"), "rt_w2p_tc_lock_set", 2],
                    [
                        sym("let"),
                        [
                            [
                                sym("found"),
                                sym("val"),
                                [sym("call"), "rt_w2p_sym_find_bucket", sym("bkt"), sym("buf"), sym("n"), sym("h"), 1]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("val->i64"), sym("found")], 7],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w2p_tc_lock_clr", 2],
                                [sym("call-void"), "rt_spin_unlock", sym("slk")],
                                [sym("ret"), sym("found")]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("stot"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16, sym("n")], 8], -8]],
                                [sym("np"), sym("i64"), [sym("call"), "rt_perm_alloc", [sym("+"), 32, sym("stot")]]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("np"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_w2p_tc_lock_clr", 2],
                                    [sym("call-void"), "rt_spin_unlock", sym("slk")],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("sp"), sym("i64"), [sym("+"), sym("np"), 32]],
                                    [sym("spp"), sym("ptr"), [sym("i64->ptr"), sym("sp")]],
                                    [sym("npp"), sym("ptr"), [sym("i64->ptr"), sym("np")]],
                                    [
                                        sym("bkts"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                                    ],
                                    [sym("slot_a"), sym("i64"), [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3]]],
                                    [sym("head"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0]]
                                ],
                                [sym("store"), sym("i64"), sym("spp"), 0, [sym("or"), [sym("shl"), sym("stot"), 8], 16]],
                                [sym("store"), sym("i64"), sym("spp"), 8, sym("n")],
                                [sym("call-void"), "rt_w2p_copy_lower", [sym("+"), sym("sp"), 16], sym("buf"), sym("n")],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), [sym("+"), sym("sp"), 16]],
                                    sym("n"),
                                    [sym("trunc"), sym("i8"), 0]
                                ],
                                [sym("store"), sym("i64"), sym("npp"), 0, 8216],
                                [sym("store"), sym("val"), sym("npp"), 8, [sym("i64->val"), [sym("or"), sym("sp"), 2]]],
                                [sym("store"), sym("i64"), sym("npp"), 16, sym("h")],
                                [sym("store"), sym("i64"), sym("npp"), 24, sym("head")],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0, sym("np")],
                                [sym("call-void"), "rt_w2p_tc_lock_clr", 2],
                                [sym("call-void"), "rt_spin_unlock", sym("slk")],
                                [sym("ret"), [sym("i64->val"), [sym("or"), sym("np"), 3]]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym(">"), [sym("tc-load"), sym("arena-depth")], 0],
                [
                    sym("let*"),
                    [
                        [sym("stot"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16, sym("n")], 8], -8]],
                        [sym("np"), sym("i64"), [sym("call"), "rt_perm_alloc", [sym("+"), 32, sym("stot")]]]
                    ],
                    [sym("if"), [sym("=="), sym("np"), 0], [sym("ret"), [None]]],
                    [
                        sym("let*"),
                        [
                            [sym("sp"), sym("i64"), [sym("+"), sym("np"), 32]],
                            [sym("spp"), sym("ptr"), [sym("i64->ptr"), sym("sp")]],
                            [sym("npp"), sym("ptr"), [sym("i64->ptr"), sym("np")]],
                            [
                                sym("bkts"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                            ],
                            [sym("slot_a"), sym("i64"), [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3]]],
                            [sym("head"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0]]
                        ],
                        [sym("store"), sym("i64"), sym("spp"), 0, [sym("or"), [sym("shl"), sym("stot"), 8], 16]],
                        [sym("store"), sym("i64"), sym("spp"), 8, sym("n")],
                        [sym("call-void"), "rt_w2p_copy_lower", [sym("+"), sym("sp"), 16], sym("buf"), sym("n")],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), [sym("+"), sym("sp"), 16]],
                            sym("n"),
                            [sym("trunc"), sym("i8"), 0]
                        ],
                        [sym("store"), sym("i64"), sym("npp"), 0, 8216],
                        [sym("store"), sym("val"), sym("npp"), 8, [sym("i64->val"), [sym("or"), sym("sp"), 2]]],
                        [sym("store"), sym("i64"), sym("npp"), 16, sym("h")],
                        [sym("store"), sym("i64"), sym("npp"), 24, sym("head")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0, sym("np")],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("np"), 3]]]
                    ]
                ]
            ],
            [
                sym("let"),
                [[sym("nm"), sym("val"), [sym("data"), "rt_d_empty"]]],
                [
                    sym("if"),
                    [sym(">"), sym("n"), 0],
                    [
                        sym("if"),
                        [sym("<="), sym("n"), 512],
                        [
                            sym("let"),
                            [[sym("tmp_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512]]]],
                            [sym("call-void"), "rt_w2p_copy_lower", sym("tmp_i"), sym("buf"), sym("n")],
                            [sym("set!"), sym("nm"), [sym("call"), "rt_str_alloc", sym("n")]],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2], 16]],
                                [sym("i64->ptr"), sym("tmp_i")],
                                sym("n")
                            ]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("let"),
                                [
                                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                                    [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                                    [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("ns"), 0],
                                            [sym("u>="), sym("buf"), sym("ns")],
                                            [sym("u<"), sym("buf"), sym("ne")]
                                        ],
                                        [
                                            sym("and"),
                                            [sym("!="), sym("os"), 0],
                                            [sym("u>="), sym("buf"), sym("os")],
                                            [sym("u<"), sym("buf"), sym("oe")]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_intern_heap"]]
                                ]
                            ],
                            [sym("set!"), sym("nm"), [sym("call"), "rt_str_alloc", sym("n")]],
                            [
                                sym("call-void"),
                                "rt_w2p_copy_lower",
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2], 16],
                                sym("buf"),
                                sym("n")
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32]],
                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                        [
                            sym("slot_a"),
                            sym("i64"),
                            [
                                sym("+"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0],
                                [sym("shl"), sym("bkt"), 3]
                            ]
                        ],
                        [sym("head"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0]]
                    ],
                    [sym("store"), sym("i64"), sym("pp"), 0, 8216],
                    [sym("store"), sym("val"), sym("pp"), 8, sym("nm")],
                    [sym("store"), sym("i64"), sym("pp"), 16, sym("h")],
                    [sym("store"), sym("i64"), sym("pp"), 24, sym("head")],
                    [sym("call-void"), "rt_rem_slot", [sym("+"), sym("p"), 8], [sym("val->i64"), sym("nm")]],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0, sym("p")],
                    [sym("tc-store"), sym("weak-sym-dirty"), [sym("or"), [sym("tc-load"), sym("weak-sym-dirty")], 1]],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_enter_multicore",
            None,
            sym("->"),
            None,
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0],
                    0
                ],
                [sym("ret")]
            ],
            [
                sym("let"),
                [[sym("slk"), sym("i64"), [sym("sym-addr"), "rt_sym_lock"]]],
                [sym("call-void"), "rt_spin_lock", sym("slk")],
                [sym("call-void"), "rt_w2p_tc_lock_set", 2],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0],
                        0
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w2p_tc_lock_clr", 2],
                        [sym("call-void"), "rt_spin_unlock", sym("slk")],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("tc-load"), sym("weak-sym-dirty")], 0],
                        [sym("=="), [sym("tc-load"), sym("weak-sym-head")], 0]
                    ],
                    [
                        sym("progn"),
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0, 1],
                        [sym("call-void"), "rt_w2p_tc_lock_clr", 2],
                        [sym("call-void"), "rt_spin_unlock", sym("slk")],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("bkts"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                        ],
                        [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                        [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                        [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                        [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
                        [sym("need_gc"), sym("i64"), 0],
                        [sym("bkt"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("bkt"), 16384],
                        [
                            sym("let*"),
                            [
                                [sym("pa"), sym("i64"), [sym("+"), sym("bkts"), [sym("shl"), sym("bkt"), 3]]],
                                [sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0]]
                            ],
                            [
                                sym("while"),
                                [sym("!="), sym("cur"), 0],
                                [
                                    sym("let*"),
                                    [
                                        [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]],
                                        [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]],
                                        [
                                            sym("in_n"),
                                            sym("b1"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("ns"), 0],
                                                [sym("u>="), sym("cur"), sym("ns")],
                                                [sym("u<"), sym("cur"), sym("ne")]
                                            ]
                                        ],
                                        [
                                            sym("in_o"),
                                            sym("b1"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("os"), 0],
                                                [sym("u>="), sym("cur"), sym("os")],
                                                [sym("u<"), sym("cur"), sym("oe")]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), sym("in_n"), sym("in_o")],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("nv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]],
                                                [sym("fnv"), sym("i64"), [sym("call"), "rt_w1s_freeze_val", sym("nv")]],
                                                [sym("np"), sym("i64"), [sym("call"), "rt_perm_alloc", 32]],
                                                [sym("npp"), sym("ptr"), [sym("i64->ptr"), sym("np")]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("np"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i64"), sym("npp"), 0, 8216],
                                                    [sym("store"), sym("i64"), sym("npp"), 8, sym("fnv")],
                                                    [sym("store"), sym("i64"), sym("npp"), 16, sym("h")],
                                                    [sym("store"), sym("i64"), sym("npp"), 24, sym("nxt")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0, sym("np")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, [sym("or"), sym("np"), 1]],
                                                    [sym("set!"), sym("pa"), [sym("+"), sym("np"), 24]],
                                                    [sym("set!"), sym("need_gc"), 1]
                                                ],
                                                [sym("set!"), sym("pa"), [sym("+"), sym("cur"), 24]]
                                            ]
                                        ],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("nv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]],
                                                [sym("fnv"), sym("i64"), [sym("call"), "rt_w1s_freeze_val", sym("nv")]]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8, sym("fnv")],
                                            [sym("set!"), sym("pa"), [sym("+"), sym("cur"), 24]]
                                        ]
                                    ],
                                    [sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("bkt"), [sym("+"), sym("bkt"), 1]]
                    ],
                    [
                        sym("let"),
                        [[sym("wcur"), sym("i64"), [sym("tc-load"), sym("weak-sym-head")]]],
                        [
                            sym("while"),
                            [sym("!="), sym("wcur"), 0],
                            [
                                sym("let*"),
                                [
                                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 24]],
                                    [sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 16]],
                                    [sym("wbkt"), sym("i64"), [sym("and"), sym("h"), 16383]],
                                    [
                                        sym("in_n"),
                                        sym("b1"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("ns"), 0],
                                            [sym("u>="), sym("wcur"), sym("ns")],
                                            [sym("u<"), sym("wcur"), sym("ne")]
                                        ]
                                    ],
                                    [
                                        sym("in_o"),
                                        sym("b1"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("os"), 0],
                                            [sym("u>="), sym("wcur"), sym("os")],
                                            [sym("u<"), sym("wcur"), sym("oe")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), sym("in_n"), sym("in_o")],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("nv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 8]],
                                            [sym("fnv"), sym("i64"), [sym("call"), "rt_w1s_freeze_val", sym("nv")]],
                                            [sym("np"), sym("i64"), [sym("call"), "rt_perm_alloc", 32]],
                                            [sym("npp"), sym("ptr"), [sym("i64->ptr"), sym("np")]],
                                            [
                                                sym("head"),
                                                sym("i64"),
                                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8, 0]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("np"), 0],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i64"), sym("npp"), 0, 8216],
                                                [sym("store"), sym("i64"), sym("npp"), 8, sym("fnv")],
                                                [sym("store"), sym("i64"), sym("npp"), 16, sym("h")],
                                                [sym("store"), sym("i64"), sym("npp"), 24, sym("head")],
                                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8, 0, sym("np")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 0, [sym("or"), sym("np"), 1]],
                                                [sym("set!"), sym("need_gc"), 1]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("nv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 8]],
                                            [sym("fnv"), sym("i64"), [sym("call"), "rt_w1s_freeze_val", sym("nv")]],
                                            [
                                                sym("head"),
                                                sym("i64"),
                                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8, 0]
                                            ]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 8, sym("fnv")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wcur")], 24, sym("head")],
                                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("bkts")], sym("wbkt"), 8, 0, sym("wcur")]
                                    ]
                                ],
                                [sym("set!"), sym("wcur"), sym("nxt")]
                            ]
                        ],
                        [sym("tc-store"), sym("weak-sym-head"), 0],
                        [sym("tc-store"), sym("weak-sym-dirty"), 0]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0, 1],
                    [sym("call-void"), "rt_w2p_tc_lock_clr", 2],
                    [sym("call-void"), "rt_spin_unlock", sym("slk")],
                    [
                        sym("if"),
                        [sym("!="), sym("need_gc"), 0],
                        [sym("progn"), [sym("tc-store"), sym("is-major"), 1], [sym("call-void"), "rt_gc_entry"]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_alloc_thread_tc",
            [
                [sym("local_id"), sym("i64")],
                [sym("kind"), sym("i64")],
                [sym("nursery_sz"), sym("i64")],
                [sym("stack_guard"), sym("i64")],
                [sym("cap_base"), sym("i64")],
                [sym("cap_bump"), sym("i64")],
                [sym("cap_end"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("sys"), sym("mmap"), 0, 131072, 3, 34, -1, 0]]],
                [sym("if"), [sym("or"), [sym("<="), sym("tc"), 0], [sym("u>"), sym("tc"), -4096]], [sym("ret"), 0]],
                [
                    sym("let"),
                    [
                        [sym("ns"), sym("i64"), 0],
                        [sym("ne"), sym("i64"), 0],
                        [sym("os"), sym("i64"), sym("cap_base")],
                        [sym("oe"), sym("i64"), sym("cap_end")],
                        [sym("ob"), sym("i64"), sym("cap_bump")],
                        [sym("rb"), sym("i64"), 0],
                        [sym("rcap"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("nursery_sz"), 0],
                        [
                            sym("progn"),
                            [sym("set!"), sym("ns"), [sym("sys"), sym("mmap"), 0, sym("nursery_sz"), 3, 34, -1, 0]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("ns"), 0], [sym("u>"), sym("ns"), -4096]],
                                [sym("progn"), [sym("sys-void"), sym("munmap"), sym("tc"), 131072], [sym("ret"), 0]]
                            ],
                            [sym("set!"), sym("ne"), [sym("+"), sym("ns"), sym("nursery_sz")]],
                            [
                                sym("let"),
                                [[sym("rbytes"), sym("i64"), [sym("if"), [sym("=="), sym("kind"), 2], 16384, 4096]]],
                                [sym("set!"), sym("rcap"), [sym("shr"), sym("rbytes"), 3]],
                                [sym("set!"), sym("rb"), [sym("sys"), sym("mmap"), 0, sym("rbytes"), 3, 34, -1, 0]],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<="), sym("rb"), 0], [sym("u>"), sym("rb"), -4096]],
                                    [
                                        sym("progn"),
                                        [sym("sys-void"), sym("munmap"), sym("ns"), sym("nursery_sz")],
                                        [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                        [sym("ret"), 0]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]],
                            [
                                sym("nid"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                            ]
                        ],
                        [sym("store"), sym("i64"), sym("tp"), 0, sym("tc")],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("tp"),
                            8,
                            [sym("or"), [sym("shl"), sym("nid"), 32], [sym("and"), sym("local_id"), 4294967295]]
                        ],
                        [sym("store"), sym("i64"), sym("tp"), 16, sym("ns")],
                        [sym("store"), sym("i64"), sym("tp"), 24, sym("ne")],
                        [sym("store"), sym("i64"), sym("tp"), 32, sym("nursery_sz")],
                        [sym("store"), sym("i64"), sym("tp"), 40, sym("os")],
                        [sym("store"), sym("i64"), sym("tp"), 48, sym("oe")],
                        [sym("store"), sym("i64"), sym("tp"), 56, sym("ob")],
                        [sym("store"), sym("i64"), sym("tp"), 64, 0],
                        [sym("store"), sym("i64"), sym("tp"), 72, 0],
                        [
                            sym("let"),
                            [[sym("fb_nsz"), sym("i64"), sym("nursery_sz")]],
                            [
                                sym("if"),
                                [sym("<="), sym("fb_nsz"), 0],
                                [
                                    sym("let"),
                                    [[sym("s"), sym("i64"), [sym("call"), "rt_w2p_semi_sz"]]],
                                    [sym("set!"), sym("fb_nsz"), [sym("if"), [sym("u>"), sym("s"), 2097152], 2097152, sym("s")]]
                                ]
                            ],
                            [sym("store"), sym("i64"), sym("tp"), 80, sym("fb_nsz")]
                        ],
                        [sym("store"), sym("i64"), sym("tp"), 120, sym("rb")],
                        [sym("store"), sym("i64"), sym("tp"), 136, sym("rcap")],
                        [sym("store"), sym("val"), sym("tp"), 232, [None]],
                        [sym("store"), sym("val"), sym("tp"), 240, [None]],
                        [sym("store"), sym("val"), sym("tp"), 248, [None]],
                        [sym("store"), sym("val"), sym("tp"), 256, [None]],
                        [sym("store"), sym("i64"), sym("tp"), 272, sym("kind")],
                        [sym("store"), sym("i64"), sym("tp"), 504, sym("stack_guard")],
                        [sym("store"), sym("val"), sym("tp"), 65480, [None]],
                        [sym("store"), sym("i64"), sym("tp"), 69648, 0],
                        [sym("ret"), sym("tc")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_dead_push",
            [
                [sym("sbase"), sym("i64")],
                [sym("ssz"), sym("i64")],
                [sym("tc"), sym("i64")],
                [sym("tid"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("node"), sym("i64"), [sym("call"), "rt_perm_alloc_try", 40]]],
                [sym("if"), [sym("=="), sym("node"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("np"), sym("ptr"), [sym("i64->ptr"), sym("node")]],
                        [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_dead_thr_lock"]],
                        [sym("hd_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
                    ],
                    [sym("store"), sym("i64"), sym("np"), 0, sym("sbase")],
                    [sym("store"), sym("i64"), sym("np"), 8, sym("ssz")],
                    [sym("store"), sym("i64"), sym("np"), 16, sym("tc")],
                    [sym("store"), sym("i64"), sym("np"), 24, sym("tid")],
                    [sym("call-void"), "rt_spin_lock", sym("lk")],
                    [sym("store"), sym("i64"), sym("np"), 32, [sym("load"), sym("i64"), sym("hd_addr"), 0]],
                    [sym("store"), sym("i64"), sym("hd_addr"), 0, sym("node")],
                    [sym("call-void"), "rt_spin_unlock", sym("lk")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_tid_dead_p",
            [[sym("tid"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("<="), sym("tid"), 0], [sym("ret"), 0]],
            [
                sym("let"),
                [
                    [sym("pbuf"), sym("ptr"), [sym("alloca"), 64]],
                    [sym("pfx"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w2p_proc_task"]]]]
                ],
                [sym("memcpy"), sym("pbuf"), sym("pfx"), 16],
                [
                    sym("let"),
                    [
                        [sym("tmp"), sym("ptr"), [sym("alloca"), 32]],
                        [sym("u"), sym("i64"), sym("tid")],
                        [sym("len_d"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym(">"), sym("u"), 0],
                        [
                            sym("store"),
                            sym("i8"),
                            sym("tmp"),
                            sym("len_d"),
                            [sym("trunc"), sym("i8"), [sym("+"), [sym("urem"), sym("u"), 10], 48]]
                        ],
                        [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10]],
                        [sym("set!"), sym("len_d"), [sym("+"), sym("len_d"), 1]]
                    ],
                    [
                        sym("let"),
                        [[sym("i"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("len_d")],
                            [
                                sym("store"),
                                sym("i8"),
                                sym("pbuf"),
                                [sym("+"), 16, sym("i")],
                                [sym("load"), sym("i8"), sym("tmp"), [sym("-"), [sym("-"), sym("len_d"), 1], sym("i")]]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("store"), sym("i8"), sym("pbuf"), [sym("+"), 16, sym("len_d")], [sym("trunc"), sym("i8"), 0]],
                    [
                        sym("let"),
                        [[sym("fd"), sym("i64"), [sym("sys"), sym("openat"), -100, [sym("ptr->i64"), sym("pbuf")], 0, 0]]],
                        [
                            sym("if"),
                            [sym(">="), sym("fd"), 0],
                            [sym("progn"), [sym("sys-void"), sym("close"), sym("fd")], [sym("ret"), 0]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("fd"), -2],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("dfd"),
                                        sym("i64"),
                                        [sym("sys"), sym("openat"), -100, [sym("val->i64"), [sym("data"), "rt_d_w2p_proc_task"]], 0, 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym(">="), sym("dfd"), 0],
                                    [sym("progn"), [sym("sys-void"), sym("close"), sym("dfd")], [sym("ret"), 1]]
                                ]
                            ]
                        ],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_reap_dead_threads",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_dead_thr_lock"]],
                    [sym("hd_addr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_dead_thr_head"]]]
                ],
                [sym("if"), [sym("=="), [sym("load-acq"), sym("i64"), sym("hd_addr"), 0], 0], [sym("ret")]],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("let"),
                    [[sym("list"), sym("i64"), [sym("load"), sym("i64"), sym("hd_addr"), 0]]],
                    [sym("store"), sym("i64"), sym("hd_addr"), 0, 0],
                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                    [
                        sym("let"),
                        [[sym("keep"), sym("i64"), 0], [sym("cur"), sym("i64"), sym("list")]],
                        [
                            sym("while"),
                            [sym("!="), sym("cur"), 0],
                            [
                                sym("let"),
                                [
                                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32]],
                                    [sym("tid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("call"), "rt_w2p_tid_dead_p", sym("tid")], 0],
                                    [
                                        sym("let"),
                                        [
                                            [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                            [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]],
                                            [sym("tc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("!="), sym("sb"), 0], [sym(">"), sym("ssz"), 0]],
                                            [sym("sys-void"), sym("munmap"), sym("sb"), sym("ssz")]
                                        ],
                                        [sym("if"), [sym("!="), sym("tc"), 0], [sym("sys-void"), sym("munmap"), sym("tc"), 131072]]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 32, sym("keep")],
                                        [sym("set!"), sym("keep"), sym("cur")]
                                    ]
                                ],
                                [sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("keep"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_spin_lock", sym("lk")],
                                [
                                    sym("let"),
                                    [[sym("tail"), sym("i64"), sym("keep")]],
                                    [
                                        sym("while"),
                                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tail")], 32], 0],
                                        [sym("set!"), sym("tail"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tail")], 32]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("tail")],
                                        32,
                                        [sym("load"), sym("i64"), sym("hd_addr"), 0]
                                    ],
                                    [sym("store"), sym("i64"), sym("hd_addr"), 0, sym("keep")]
                                ],
                                [sym("call-void"), "rt_spin_unlock", sym("lk")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_msg_alloc",
            [[sym("cap_hint"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>"), sym("cap_hint"), 67108864],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0]]
            ],
            [
                sym("let"),
                [[sym("need"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), sym("cap_hint"), 24], 4095], -4096]]],
                [
                    sym("if"),
                    [sym("<="), sym("need"), 4096],
                    [
                        sym("let"),
                        [
                            [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_msg_slab_lock"]],
                            [sym("hd_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_head"]]],
                            [sym("cnt_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_cnt"]]]
                        ],
                        [sym("call-void"), "rt_spin_lock", sym("lk")],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("hd_a"), 0]]],
                            [
                                sym("if"),
                                [sym("!="), sym("n"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        sym("hd_a"),
                                        0,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 0]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        sym("cnt_a"),
                                        0,
                                        [sym("-"), [sym("load"), sym("i64"), sym("cnt_a"), 0], 1]
                                    ],
                                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 0, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 8, 4096],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 16, 0],
                                    [sym("ret"), sym("n")]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("lk")],
                        [sym("set!"), sym("need"), 4096]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("need"), 3, 34, -1, 0]]],
                    [sym("if"), [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]], [sym("ret"), 0]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 8, sym("need")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 16, 0],
                    [sym("ret"), sym("m")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_msg_free_sbins",
            [[sym("cur_in"), sym("i64")], [sym("end"), sym("i64")], [sym("depth"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("or"), [sym(">="), sym("depth"), 260], [sym("u>="), sym("cur_in"), sym("end")]],
                [sym("ret"), 0]
            ],
            [
                sym("let"),
                [
                    [
                        sym("op"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cur_in")], 0]]
                    ],
                    [sym("cur"), sym("i64"), [sym("+"), sym("cur_in"), 1]]
                ],
                [sym("if"), [sym("=="), sym("op"), 0], [sym("ret"), sym("cur")]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 1], [sym("=="), sym("op"), 8], [sym("=="), sym("op"), 11]],
                    [
                        sym("ret"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")], 0, [sym("+"), sym("cur"), 8]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 10],
                    [
                        sym("progn"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")], [sym("ret"), 0]],
                        [
                            sym("let*"),
                            [
                                [sym("sv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                [sym("m"), sym("i64"), [sym("-"), [sym("-"), sym("sv"), 2], 16]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("m")], 8, -1], 1],
                                [
                                    sym("sys-void"),
                                    sym("munmap"),
                                    sym("m"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0]
                                ]
                            ]
                        ],
                        [sym("ret"), [sym("+"), sym("cur"), 8]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 3], [sym("=="), sym("op"), 4], [sym("=="), sym("op"), 15]],
                    [
                        sym("progn"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("n"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                ],
                                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4]]
                            ],
                            [
                                sym("ret"),
                                [
                                    sym("if"),
                                    [sym("u>"), sym("n"), [sym("-"), sym("end"), sym("p0")]],
                                    0,
                                    [sym("+"), sym("p0"), sym("n")]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 2],
                    [
                        sym("progn"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 12], sym("end")], [sym("ret"), 0]],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("nl"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 12]],
                                [sym("lb"), sym("i64"), [sym("shl"), sym("nl"), 2]]
                            ],
                            [
                                sym("ret"),
                                [
                                    sym("if"),
                                    [sym("u>"), sym("lb"), [sym("-"), sym("end"), sym("p0")]],
                                    0,
                                    [sym("+"), sym("p0"), sym("lb")]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 5],
                    [
                        sym("let"),
                        [[sym("c"), sym("i64"), sym("cur")]],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("set!"),
                                sym("c"),
                                [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1]]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("c"), 0], [sym("u>="), sym("c"), sym("end")]],
                                [sym("ret"), 0]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("c")], 0]], 5],
                                [sym("set!"), sym("c"), [sym("+"), sym("c"), 1]],
                                [
                                    sym("ret"),
                                    [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1]]
                                ]
                            ]
                        ],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 6], [sym("=="), sym("op"), 7]],
                    [
                        sym("progn"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("cnt"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                ],
                                [sym("c"), sym("i64"), [sym("+"), sym("cur"), 4]],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [sym("if"), [sym("=="), sym("op"), 7], [sym("set!"), sym("cnt"), [sym("shl"), sym("cnt"), 1]]],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("cnt")],
                                [
                                    sym("set!"),
                                    sym("c"),
                                    [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1]]
                                ],
                                [sym("if"), [sym("=="), sym("c"), 0], [sym("ret"), 0]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("ret"), sym("c")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("op"), 12],
                        [sym("=="), sym("op"), 21],
                        [sym("=="), sym("op"), 16],
                        [sym("=="), sym("op"), 17],
                        [sym("=="), sym("op"), 18]
                    ],
                    [
                        sym("progn"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")], [sym("ret"), 0]],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("cnt"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                ],
                                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4]],
                                [
                                    sym("eb"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("op"), 12], [sym("=="), sym("op"), 21]],
                                        8,
                                        [sym("if"), [sym("or"), [sym("=="), sym("op"), 16], [sym("=="), sym("op"), 17]], 4, 1]
                                    ]
                                ],
                                [sym("db"), sym("i64"), [sym("*"), sym("cnt"), sym("eb")]]
                            ],
                            [
                                sym("ret"),
                                [
                                    sym("if"),
                                    [sym("u>"), sym("db"), [sym("-"), sym("end"), sym("p0")]],
                                    0,
                                    [sym("+"), sym("p0"), sym("db")]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 13], [sym("=="), sym("op"), 14]],
                    [
                        sym("progn"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")], [sym("ret"), 0]],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("nf"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                ],
                                [
                                    sym("c"),
                                    sym("i64"),
                                    [
                                        sym("call"),
                                        "rt_w2p_msg_free_sbins",
                                        [sym("+"), sym("cur"), 4],
                                        sym("end"),
                                        [sym("+"), sym("depth"), 1]
                                    ]
                                ],
                                [sym("db"), sym("i64"), [sym("shl"), sym("nf"), 3]]
                            ],
                            [
                                sym("ret"),
                                [
                                    sym("if"),
                                    [sym("or"), [sym("=="), sym("c"), 0], [sym("u>"), sym("db"), [sym("-"), sym("end"), sym("c")]]],
                                    0,
                                    [sym("+"), sym("c"), sym("db")]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 19],
                    [
                        sym("progn"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [[sym("pend"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("pend"), 0], [sym("!="), sym("pend"), 1], [sym("!="), sym("pend"), 2]],
                                [sym("call-void"), "rt_w2p_fut_release_blk", sym("pend")]
                            ]
                        ],
                        [
                            sym("ret"),
                            [
                                sym("call"),
                                "rt_w2p_msg_free_sbins",
                                [sym("+"), sym("cur"), 8],
                                sym("end"),
                                [sym("+"), sym("depth"), 1]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 20],
                    [
                        sym("progn"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 20], sym("end")], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("cnt"),
                                    sym("i64"),
                                    [
                                        sym("+"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 16]],
                                        1
                                    ]
                                ],
                                [sym("c"), sym("i64"), [sym("+"), sym("cur"), 20]],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("cnt")],
                                [
                                    sym("set!"),
                                    sym("c"),
                                    [sym("call"), "rt_w2p_msg_free_sbins", sym("c"), sym("end"), [sym("+"), sym("depth"), 1]]
                                ],
                                [sym("if"), [sym("=="), sym("c"), 0], [sym("ret"), 0]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("ret"), sym("c")]
                        ]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_msg_free",
            [[sym("msg"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("msg"), 0], [sym("ret")]],
            [
                sym("let*"),
                [
                    [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]],
                    [sym("fl"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 16]],
                    [sym("ab"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 8]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 58], 1], 0],
                    [
                        sym("call-void"),
                        "rt_w2p_xf_release_refs",
                        [sym("+"), [sym("+"), sym("msg"), 48], [sym("load"), sym("i64"), sym("mp"), 32]],
                        [sym("load"), sym("i64"), sym("mp"), 40]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), [sym("shr"), sym("fl"), 62], 1], 0],
                        [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 60], 1], 0]
                    ],
                    [
                        sym("let"),
                        [[sym("plen"), sym("i64"), [sym("and"), sym("fl"), 4294967295]]],
                        [
                            sym("if"),
                            [sym(">"), sym("plen"), 0],
                            [
                                sym("call"),
                                "rt_w2p_msg_free_sbins",
                                [sym("+"), sym("msg"), 24],
                                [sym("+"), [sym("+"), sym("msg"), 24], sym("plen")],
                                0
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 61], 1], 0],
                    [
                        sym("let"),
                        [
                            [sym("tok"), sym("i64"), [sym("and"), [sym("shr"), sym("fl"), 32], 2097151]],
                            [sym("gen"), sym("i64"), 0],
                            [sym("idx"), sym("i64"), 0]
                        ],
                        [
                            sym("xadd"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("sym-addr"), "rt_remote_pend"]],
                            0,
                            [sym("-"), 0, sym("ab")]
                        ],
                        [sym("set!"), sym("gen"), [sym("shr"), sym("tok"), 8]],
                        [sym("set!"), sym("idx"), [sym("and"), sym("tok"), 255]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("slot_p"),
                                    sym("ptr"),
                                    [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("idx"), 3]]]
                                ]
                            ],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [
                                    sym("let*"),
                                    [
                                        [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("slot_p"), 0]],
                                        [sym("cgen"), sym("i64"), [sym("and"), [sym("shr"), sym("cur"), 48], 8191]],
                                        [sym("cnt"), sym("i64"), [sym("and"), sym("cur"), 1099511627775]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("!="), sym("cgen"), sym("gen")], [sym("u<"), sym("cnt"), sym("ab")]],
                                        [sym("break")]
                                    ],
                                    [
                                        sym("let-mv"),
                                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                        [sym("cas"), sym("i64"), sym("slot_p"), 0, sym("cur"), [sym("-"), sym("cur"), sym("ab")]],
                                        [sym("if"), sym("ok"), [sym("break")]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("ab"), 4096],
                    [
                        sym("let"),
                        [
                            [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_msg_slab_lock"]],
                            [sym("hd_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_head"]]],
                            [sym("cnt_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_msg_slab_cnt"]]]
                        ],
                        [sym("call-void"), "rt_spin_lock", sym("lk")],
                        [
                            sym("let"),
                            [[sym("cnt"), sym("i64"), [sym("load"), sym("i64"), sym("cnt_a"), 0]]],
                            [
                                sym("if"),
                                [sym("<"), sym("cnt"), 256],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), sym("mp"), 0, [sym("load"), sym("i64"), sym("hd_a"), 0]],
                                    [sym("store"), sym("i64"), sym("hd_a"), 0, sym("msg")],
                                    [sym("store"), sym("i64"), sym("cnt_a"), 0, [sym("+"), sym("cnt"), 1]],
                                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                    [sym("ret")]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("lk")]
                    ]
                ],
                [sym("call-void"), "rt_w2p_xf_blk_release", sym("msg"), sym("ab")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_fut_drain_dead",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16]]],
                    [sym("if"), [sym("=="), sym("cur"), 0], [sym("ret")]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16, 0],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("let*"),
                            [
                                [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                [
                                    sym("enc"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), 40]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), [sym("and"), sym("enc"), 7], 0], [sym("!="), sym("enc"), 7]],
                                [sym("call-void"), "rt_w2p_msg_free", [sym("and"), sym("enc"), -8]]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8, 4096],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16, 0],
                            [sym("call-void"), "rt_w2p_msg_free", sym("cur")],
                            [sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_sbin_register_tc",
            [[sym("tc"), sym("i64")], [sym("m"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("tab"), 0],
                    [
                        sym("let"),
                        [
                            [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                            [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0]],
                            [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 16]],
                            [sym("i"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("len")],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("shl"), sym("i"), 4]],
                                    sym("m")
                                ],
                                [sym("ret"), 1]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("len"), sym("cap")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("old_bytes"),
                                        sym("i64"),
                                        [sym("and"), [sym("+"), [sym("+"), 16, [sym("shl"), sym("cap"), 4]], 4095], -4096]
                                    ],
                                    [sym("new_bytes"), sym("i64"), [sym("shl"), sym("old_bytes"), 1]],
                                    [sym("new_cap"), sym("i64"), [sym("shr"), [sym("-"), sym("new_bytes"), 16], 4]],
                                    [sym("ntab"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("new_bytes"), 3, 34, -1, 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<="), sym("ntab"), 0], [sym("u>"), sym("ntab"), -4096]],
                                    [sym("ret"), 0]
                                ],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), sym("ntab")],
                                    [sym("i64->ptr"), sym("tab")],
                                    [sym("+"), 16, [sym("shl"), sym("len"), 4]]
                                ],
                                [sym("sys-void"), sym("munmap"), sym("tab"), sym("old_bytes")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ntab")], 0, sym("new_cap")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0, sym("ntab")],
                                [sym("set!"), sym("tab"), sym("ntab")]
                            ]
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("set!"), sym("tab"), [sym("sys"), sym("mmap"), 0, 4096, 3, 34, -1, 0]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("tab"), 0], [sym("u>"), sym("tab"), -4096]],
                            [sym("ret"), 0]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0, 255],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0, sym("tab")]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("len2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                        [sym("woff"), sym("i64"), [sym("shl"), sym("len2"), 4]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tab"), 16]], sym("woff"), sym("m")],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tab"), 16]],
                        [sym("+"), sym("woff"), 8],
                        0
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, [sym("+"), sym("len2"), 1]],
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("m")], 8, 1],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]],
                        0,
                        [
                            sym("+"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]], 0],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]],
                        0,
                        [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]], 0], 1]
                    ],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_sbin_register",
            [[sym("m"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w2p_sbin_register_tc", [sym("tc-load"), sym("base")], sym("m")]
        ],
        [
            sym("routine"),
            "rt_w2p_sbin_release_all_tc",
            [[sym("tc"), sym("i64")], [sym("unmap_tab"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]], 0, 0],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]], 0, 0],
            [
                sym("let"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                        [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0]],
                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 16]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("len")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("m"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("shl"), sym("i"), 4]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("m")], 8, -1], 1],
                                [
                                    sym("sys-void"),
                                    sym("munmap"),
                                    sym("m"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, 0],
                    [
                        sym("if"),
                        [sym("!="), sym("unmap_tab"), 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("bytes"),
                                    sym("i64"),
                                    [sym("and"), [sym("+"), [sym("+"), 16, [sym("shl"), sym("cap"), 4]], 4095], -4096]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0, 0],
                            [sym("sys-void"), sym("munmap"), sym("tab"), sym("bytes")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_sbin_release_all",
            [[sym("unmap_tab"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w2p_sbin_release_all_tc", [sym("tc-load"), sym("base")], sym("unmap_tab")]
        ],
        [
            sym("routine"),
            "rt_w2p_enc_abort",
            [[sym("est"), sym("i64")], [sym("err_kind"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                    [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0]],
                    [sym("used"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8]],
                    [sym("no_throw"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 32]]
                ],
                [sym("store"), sym("i64"), sym("ep"), 40, sym("err_kind")],
                [
                    sym("if"),
                    [sym("!="), sym("m"), 0],
                    [
                        sym("let"),
                        [[sym("old_fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 16]]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("m")],
                            16,
                            [sym("or"), [sym("and"), sym("old_fl"), [sym("shl"), 1, 60]], sym("used")]
                        ],
                        [sym("store"), sym("i64"), sym("ep"), 0, 0],
                        [sym("call-void"), "rt_w2p_msg_free", sym("m")]
                    ]
                ],
                [sym("if"), [sym("!="), sym("no_throw"), 0], [sym("ret")]],
                [
                    sym("if"),
                    [sym("=="), sym("err_kind"), 1],
                    [sym("call-void"), "rt_prim_oob"],
                    [
                        sym("if"),
                        [sym("=="), sym("err_kind"), 2],
                        [sym("call-void"), "rt_gc_oom"],
                        [
                            sym("if"),
                            [sym("=="), sym("err_kind"), 3],
                            [sym("call-void"), "rt_sb_stack_err"],
                            [
                                sym("if"),
                                [sym("=="), sym("err_kind"), 4],
                                [sym("call-void"), "rt_sandbox_fuel_err"],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_unser"]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_enc_reserve",
            [[sym("est"), sym("i64")], [sym("need"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                    [sym("old_msg"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0]]
                ],
                [sym("if"), [sym("=="), sym("old_msg"), 0], [sym("ret")]],
                [
                    sym("let*"),
                    [
                        [sym("used"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8]],
                        [sym("cap"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 16]],
                        [sym("rem"), sym("i64"), [sym("-"), sym("cap"), sym("used")]]
                    ],
                    [sym("if"), [sym("u>="), sym("rem"), sym("need")], [sym("ret")]],
                    [
                        sym("let*"),
                        [
                            [sym("is_rem"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 24]],
                            [sym("lim"), sym("i64"), [sym("if"), [sym("=="), sym("is_rem"), 1], 16781312, 67108864]],
                            [sym("old_ab"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("old_msg")], 8]],
                            [sym("req"), sym("i64"), [sym("+"), [sym("+"), 24, sym("used")], sym("need")]],
                            [sym("new_ab"), sym("i64"), [sym("shl"), sym("old_ab"), 1]]
                        ],
                        [
                            sym("while"),
                            [sym("u<"), sym("new_ab"), sym("req")],
                            [sym("set!"), sym("new_ab"), [sym("shl"), sym("new_ab"), 1]]
                        ],
                        [sym("set!"), sym("new_ab"), [sym("and"), [sym("+"), sym("new_ab"), 4095], -4096]],
                        [
                            sym("if"),
                            [sym("u>"), sym("new_ab"), sym("lim")],
                            [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0], [sym("ret")]]
                        ],
                        [
                            sym("let"),
                            [[sym("nm"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", [sym("-"), sym("new_ab"), 24]]]],
                            [
                                sym("if"),
                                [sym("=="), sym("nm"), 0],
                                [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 2], [sym("ret")]]
                            ],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), sym("nm")],
                                [sym("i64->ptr"), sym("old_msg")],
                                [sym("+"), 24, sym("used")]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nm")], 8, sym("new_ab")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("old_msg")], 16, 0],
                            [sym("call-void"), "rt_w2p_msg_free", sym("old_msg")],
                            [
                                sym("let"),
                                [[sym("ep2"), sym("ptr"), [sym("i64->ptr"), sym("est")]]],
                                [sym("store"), sym("i64"), sym("ep2"), 0, sym("nm")],
                                [sym("store"), sym("i64"), sym("ep2"), 16, [sym("-"), sym("new_ab"), 24]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_enc_u8",
            [[sym("est"), sym("i64")], [sym("b"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("m"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0]],
                    [sym("u"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 8]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("m"), 0],
                        [sym("u>="), sym("u"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 16]]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 1],
                        [sym("set!"), sym("m"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0]],
                        [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]]
                    ]
                ],
                [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), [sym("+"), sym("m"), 24]],
                    sym("u"),
                    [sym("trunc"), sym("i8"), sym("b")]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8, [sym("+"), sym("u"), 1]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_enc_u32",
            [[sym("est"), sym("i64")], [sym("v"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("m"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0]],
                    [sym("u"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 8]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("m"), 0],
                        [sym("u>"), [sym("+"), sym("u"), 4], [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 16]]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 4],
                        [sym("set!"), sym("m"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0]],
                        [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]]
                    ]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    [sym("i64->ptr"), [sym("+"), sym("m"), 24]],
                    sym("u"),
                    [sym("trunc"), sym("i32"), sym("v")]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8, [sym("+"), sym("u"), 4]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_enc_u64",
            [[sym("est"), sym("i64")], [sym("v"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("m"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0]],
                    [sym("u"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 8]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("m"), 0],
                        [sym("u>"), [sym("+"), sym("u"), 8], [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 16]]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 8],
                        [sym("set!"), sym("m"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0]],
                        [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("m"), 24]], sym("u"), sym("v")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8, [sym("+"), sym("u"), 8]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_enc_bytes",
            [[sym("est"), sym("i64")], [sym("src"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("<="), sym("n"), 0], [sym("ret")]],
            [
                sym("let*"),
                [
                    [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                    [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0]],
                    [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("m"), 0],
                        [sym("u>"), [sym("+"), sym("u"), sym("n")], [sym("load"), sym("i64"), sym("ep"), 16]]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("n")],
                        [sym("set!"), sym("m"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0]],
                        [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("dst"), sym("i64"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]]],
                    [
                        sym("if"),
                        [sym("<"), sym("n"), 64],
                        [
                            sym("let"),
                            [
                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                                [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
                                [sym("k"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<="), [sym("+"), sym("k"), 8], sym("n")],
                                [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("k"), sym("n")],
                                [sym("store"), sym("i8"), sym("dp"), sym("k"), [sym("load"), sym("i8"), sym("sp"), sym("k")]],
                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                            ]
                        ],
                        [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("src")], sym("n")]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8, [sym("+"), sym("u"), sym("n")]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_enc_str",
            [[sym("est"), sym("i64")], [sym("s"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("s")]],
                    [sym("obj"), sym("i64"), [sym("-"), sym("w"), 2]],
                    [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]],
                    [sym("is_rem"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 24]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("is_rem"), 0], [sym("u>="), sym("slen"), 4096]],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("hdr"), 248], 144],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 9],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                                    [sym("ret")]
                                ],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("obj"), 16]], 8, 1],
                                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 10],
                                [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("w")],
                                [
                                    sym("let"),
                                    [[sym("m_cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("m_cur"), 0],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("m_cur")],
                                            16,
                                            [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m_cur")], 16], [sym("shl"), 1, 60]]
                                        ]
                                    ]
                                ],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("u>"), sym("slen"), 67108864],
                            [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 1], [sym("ret")]]
                        ],
                        [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 9],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                            [sym("ret")]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("mbytes"), sym("i64"), [sym("and"), [sym("+"), sym("slen"), 4128], -4096]],
                                [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("mbytes"), 3, 34, -1, 0]]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                                [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 2], [sym("ret")]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("m")]],
                                    [sym("atotb"), sym("i64"), [sym("and"), [sym("+"), sym("slen"), 24], -8]],
                                    [sym("shdr"), sym("i64"), [sym("or"), [sym("shl"), sym("atotb"), 8], 144]],
                                    [sym("obj2"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]]
                                ],
                                [sym("store"), sym("i64"), sym("mp"), 0, sym("mbytes")],
                                [sym("store"), sym("i64"), sym("mp"), 8, 1],
                                [sym("store"), sym("i64"), sym("mp"), 16, sym("shdr")],
                                [sym("store"), sym("i64"), sym("mp"), 24, sym("slen")],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), sym("m"), 32]],
                                    [sym("i64->ptr"), [sym("+"), sym("obj2"), 16]],
                                    sym("slen")
                                ],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), [sym("+"), sym("m"), 32]],
                                    sym("slen"),
                                    [sym("trunc"), sym("i8"), 0]
                                ],
                                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 10],
                                [sym("call-void"), "rt_w2p_enc_u64", sym("est"), [sym("or"), [sym("+"), sym("m"), 16], 2]],
                                [
                                    sym("let"),
                                    [[sym("m_cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("m_cur"), 0],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("m_cur")],
                                            16,
                                            [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m_cur")], 16], [sym("shl"), 1, 60]]
                                        ]
                                    ]
                                ],
                                [sym("ret")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                        [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0]],
                        [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8]],
                        [sym("need"), sym("i64"), [sym("+"), 5, sym("slen")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), sym("m"), 0],
                            [sym("u>"), [sym("+"), sym("u"), sym("need")], [sym("load"), sym("i64"), sym("ep"), 16]]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("need")],
                            [sym("set!"), sym("m"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0]],
                            [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("bp"), sym("i64"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]],
                            [sym("src"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]]
                        ],
                        [sym("store"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0, [sym("trunc"), sym("i8"), 3]],
                        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1, [sym("trunc"), sym("i32"), sym("slen")]],
                        [
                            sym("if"),
                            [sym("<"), sym("slen"), 64],
                            [
                                sym("let"),
                                [
                                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5]]],
                                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("src")]],
                                    [sym("k"), sym("i64"), 0]
                                ],
                                [
                                    sym("while"),
                                    [sym("<="), [sym("+"), sym("k"), 8], sym("slen")],
                                    [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("k"), sym("slen")],
                                    [sym("store"), sym("i8"), sym("dp"), sym("k"), [sym("load"), sym("i8"), sym("sp"), sym("k")]],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                ]
                            ],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), sym("bp"), 5]],
                                [sym("i64->ptr"), sym("src")],
                                sym("slen")
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8, [sym("+"), sym("u"), sym("need")]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_enc_hnode",
            [[sym("est"), sym("i64")], [sym("hn"), sym("val")], [sym("depth"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("hn")]]],
                [sym("if"), [sym("=="), sym("w"), 7], [sym("ret")]],
                [
                    sym("let"),
                    [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]],
                    [
                        sym("if"),
                        [sym("=="), sym("tg"), 1],
                        [
                            sym("let"),
                            [
                                [sym("pk"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1]], 8]],
                                [sym("pv"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1]], 16]]
                            ],
                            [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pk"), sym("depth")],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                                [sym("ret")]
                            ],
                            [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("pv"), sym("depth")],
                            [sym("ret")]
                        ]
                    ],
                    [sym("if"), [sym("!="), sym("tg"), 5], [sym("ret")]],
                    [
                        sym("let*"),
                        [
                            [
                                sym("totb"),
                                sym("i64"),
                                [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 8]
                            ],
                            [sym("off"), sym("i64"), 16]
                        ],
                        [
                            sym("while"),
                            [sym("u<"), sym("off"), sym("totb")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("el"),
                                        sym("val"),
                                        [
                                            sym("load"),
                                            sym("val"),
                                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5]],
                                            sym("off")
                                        ]
                                    ]
                                ],
                                [sym("call-void"), "rt_w2p_enc_hnode", sym("est"), sym("el"), sym("depth")],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                                    [sym("ret")]
                                ]
                            ],
                            [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_enc_val",
            [[sym("est"), sym("i64")], [sym("v"), sym("val")], [sym("depth"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("no_throw"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 32]]],
                [
                    sym("if"),
                    [sym("=="), sym("no_throw"), 0],
                    [sym("call-void"), "rt_w1s_sb_tick"],
                    [
                        sym("progn"),
                        [
                            sym("let"),
                            [
                                [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                [sym("slim"), sym("i64"), [sym("tc-load"), sym("stack-limit")]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0], 2],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("f"),
                                            sym("i64"),
                                            [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0], 1]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0, sym("f")],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("f"), 0],
                                        [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 4], [sym("ret")]]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("slim"), 0], [sym("u<="), [sym("fp-get")], sym("slim")]],
                                [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 3], [sym("ret")]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                [sym("ret")]
            ],
            [
                sym("if"),
                [sym(">"), sym("depth"), 256],
                [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0], [sym("ret")]]
            ],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("w"), 7],
                    [
                        sym("let*"),
                        [
                            [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                            [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0]],
                            [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8]]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), sym("u"), [sym("load"), sym("i64"), sym("ep"), 16]],
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i8"),
                                    [sym("i64->ptr"), [sym("+"), sym("m"), 24]],
                                    sym("u"),
                                    [sym("trunc"), sym("i8"), 0]
                                ],
                                [sym("store"), sym("i64"), sym("ep"), 8, [sym("+"), sym("u"), 1]],
                                [sym("ret")]
                            ]
                        ],
                        [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 0],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                            [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0]],
                            [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8]]
                        ],
                        [
                            sym("if"),
                            [sym("u<="), [sym("+"), sym("u"), 9], [sym("load"), sym("i64"), sym("ep"), 16]],
                            [
                                sym("let"),
                                [[sym("bp"), sym("i64"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]]],
                                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0, [sym("trunc"), sym("i8"), 1]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bp")], 1, [sym("sar"), sym("w"), 3]],
                                [sym("store"), sym("i64"), sym("ep"), 8, [sym("+"), sym("u"), 9]],
                                [sym("ret")]
                            ]
                        ],
                        [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 1],
                        [sym("call-void"), "rt_w2p_enc_u64", sym("est"), [sym("sar"), sym("w"), 3]],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 1],
                    [
                        sym("let"),
                        [[sym("cur"), sym("val"), sym("v")]],
                        [
                            sym("while"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                            [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 5],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                                [sym("ret")]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("hd"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                                    ]
                                ],
                                [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("hd"), [sym("+"), sym("depth"), 1]],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                                    [sym("ret")]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("cur"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                            ]
                        ],
                        [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("cur"), [sym("+"), sym("depth"), 1]],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 2],
                    [sym("progn"), [sym("call-void"), "rt_w2p_enc_str", sym("est"), sym("v")], [sym("ret")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 3],
                    [
                        sym("let*"),
                        [
                            [sym("ns"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 3]], 8]],
                            [sym("no"), sym("i64"), [sym("-"), [sym("val->i64"), sym("ns")], 2]],
                            [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("no")], 8]],
                            [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                            [sym("m"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 0]],
                            [sym("u"), sym("i64"), [sym("load"), sym("i64"), sym("ep"), 8]],
                            [sym("need"), sym("i64"), [sym("+"), 5, sym("nl")]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), sym("m"), 0],
                                [sym("u>"), [sym("+"), sym("u"), sym("need")], [sym("load"), sym("i64"), sym("ep"), 16]]
                            ],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), sym("need")],
                                [sym("set!"), sym("m"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0]],
                                [sym("if"), [sym("=="), sym("m"), 0], [sym("ret")]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("bp"), sym("i64"), [sym("+"), [sym("+"), sym("m"), 24], sym("u")]]],
                            [sym("store"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0, [sym("trunc"), sym("i8"), 4]],
                            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("bp")], 1, [sym("trunc"), sym("i32"), sym("nl")]],
                            [
                                sym("if"),
                                [sym("<"), sym("nl"), 64],
                                [
                                    sym("let"),
                                    [
                                        [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("bp"), 5]]],
                                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("no"), 16]]],
                                        [sym("k"), sym("i64"), 0]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("<="), [sym("+"), sym("k"), 8], sym("nl")],
                                        [sym("store"), sym("i64"), sym("dp"), sym("k"), [sym("load"), sym("i64"), sym("sp"), sym("k")]],
                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("k"), sym("nl")],
                                        [sym("store"), sym("i8"), sym("dp"), sym("k"), [sym("load"), sym("i8"), sym("sp"), sym("k")]],
                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                    ]
                                ],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), sym("bp"), 5]],
                                    [sym("i64->ptr"), [sym("+"), sym("no"), 16]],
                                    sym("nl")
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("est")], 8, [sym("+"), sym("u"), sym("need")]],
                            [sym("ret")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 6],
                    [
                        sym("let*"),
                        [
                            [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 6]]],
                            [sym("sign"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8]],
                            [sym("nl"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 16]]
                        ],
                        [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 2],
                        [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("sign")],
                        [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("nl")],
                        [
                            sym("call-void"),
                            "rt_w2p_enc_bytes",
                            sym("est"),
                            [sym("+"), [sym("-"), sym("w"), 6], 24],
                            [sym("shl"), sym("nl"), 2]
                        ],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 4],
                    [
                        sym("let"),
                        [[sym("is_rem"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 24]]],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), sym("is_rem"), 1],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 48], 0]
                            ],
                            [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0], [sym("ret")]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 4]]],
                                [sym("fn_p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]],
                                [sym("ar"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 16]],
                                [sym("nenv"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 24]],
                                [sym("sv"), sym("val"), [sym("load"), sym("val"), sym("cp"), 32]],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 20],
                            [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("fn_p")],
                            [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("ar")],
                            [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("nenv")],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                                [sym("ret")]
                            ],
                            [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("sv"), [sym("+"), sym("depth"), 1]],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                                [sym("ret")]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("nenv")],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("ev"),
                                            sym("val"),
                                            [
                                                sym("loadx"),
                                                sym("val"),
                                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 4]],
                                                sym("i"),
                                                8,
                                                40
                                            ]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("ev"), [sym("+"), sym("depth"), 1]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                                        [sym("ret")]
                                    ]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("ret")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    [
                        sym("let*"),
                        [
                            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0]],
                            [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 72],
                            [
                                sym("let"),
                                [[sym("fv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]],
                                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 8],
                                [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("fv")],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 216],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("pid_raw"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]
                                    ]
                                ],
                                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 11],
                                [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("pid_raw")],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 104],
                            [
                                sym("let"),
                                [
                                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]],
                                    [sym("i"), sym("i64"), 0]
                                ],
                                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 6],
                                [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                                    [sym("ret")]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("n")],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("el"),
                                                sym("val"),
                                                [
                                                    sym("loadx"),
                                                    sym("val"),
                                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                                                    sym("i"),
                                                    8,
                                                    16
                                                ]
                                            ]
                                        ],
                                        [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("el"), [sym("+"), sym("depth"), 1]],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                                            [sym("ret")]
                                        ]
                                    ],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 168],
                            [
                                sym("let"),
                                [
                                    [sym("cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]],
                                    [sym("root"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 16]]
                                ],
                                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 7],
                                [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("cnt")],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                                    [sym("ret")]
                                ],
                                [sym("call-void"), "rt_w2p_enc_hnode", sym("est"), sym("root"), [sym("+"), sym("depth"), 1]],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("sub"), 136], [sym("=="), sym("sub"), 56]],
                            [
                                sym("let"),
                                [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]],
                                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), [sym("if"), [sym("=="), sym("sub"), 136], 12, 21]],
                                [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
                                [
                                    sym("call-void"),
                                    "rt_w2p_enc_bytes",
                                    sym("est"),
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5], 16],
                                    [sym("shl"), sym("n"), 3]
                                ],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("sub"), 88], [sym("=="), sym("sub"), 184]],
                            [
                                sym("let"),
                                [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]],
                                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), [sym("if"), [sym("=="), sym("sub"), 88], 16, 17]],
                                [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
                                [
                                    sym("call-void"),
                                    "rt_w2p_enc_bytes",
                                    sym("est"),
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5], 16],
                                    [sym("shl"), sym("n"), 2]
                                ],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 248],
                            [
                                sym("let"),
                                [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]],
                                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 18],
                                [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("n")],
                                [
                                    sym("call-void"),
                                    "rt_w2p_enc_bytes",
                                    sym("est"),
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5], 16],
                                    sym("n")
                                ],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("sub"), 120], [sym("=="), sym("sub"), 152]],
                            [
                                sym("let"),
                                [
                                    [sym("nf"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8], 16], 3]],
                                    [sym("tval"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]
                                ],
                                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), [sym("if"), [sym("=="), sym("sub"), 120], 13, 14]],
                                [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("nf")],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                                    [sym("ret")]
                                ],
                                [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("tval"), [sym("+"), sym("depth"), 1]],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                                    [sym("ret")]
                                ],
                                [
                                    sym("call-void"),
                                    "rt_w2p_enc_bytes",
                                    sym("est"),
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("v")], 5], 16],
                                    [sym("shl"), sym("nf"), 3]
                                ],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 200],
                            [
                                sym("let*"),
                                [
                                    [sym("op2"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]]],
                                    [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("op2"), 8]],
                                    [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("op2"), 16]],
                                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("op2"), 24]]
                                ],
                                [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 15],
                                [sym("call-void"), "rt_w2p_enc_u32", sym("est"), sym("slen")],
                                [
                                    sym("call-void"),
                                    "rt_w2p_enc_bytes",
                                    sym("est"),
                                    [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2], 16], sym("off")],
                                    sym("slen")
                                ],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 176],
                            [
                                sym("let"),
                                [[sym("is_rem"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 24]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("is_rem"), 1],
                                    [sym("progn"), [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0], [sym("ret")]]
                                ],
                                [sym("call-void"), "rt_w2p_enc_reserve", sym("est"), 9],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                                    [sym("ret")]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("pend"),
                                            sym("i64"),
                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 16]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("pend"), 0], [sym("!="), sym("pend"), 1], [sym("!="), sym("pend"), 2]],
                                        [
                                            sym("progn"),
                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 64]], 0, 1],
                                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 56]], 0, 1],
                                            [
                                                sym("let"),
                                                [[sym("m_cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0]]],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("m_cur"), 0],
                                                    [
                                                        sym("store"),
                                                        sym("i64"),
                                                        [sym("i64->ptr"), sym("m_cur")],
                                                        16,
                                                        [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m_cur")], 16], [sym("shl"), 1, 60]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("fslot"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]],
                                        [sym("call-void"), "rt_w2p_enc_u8", sym("est"), 19],
                                        [sym("call-void"), "rt_w2p_enc_u64", sym("est"), sym("pend")],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("est")], 0], 0],
                                            [sym("ret")]
                                        ],
                                        [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("fslot"), [sym("+"), sym("depth"), 1]],
                                        [sym("ret")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_w2p_enc_abort", sym("est"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_encode_impl",
            [[sym("v"), sym("val")], [sym("is_remote"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("msg"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", 0]]],
                [sym("if"), [sym("=="), sym("msg"), 0], [sym("ret"), 0, 2]],
                [
                    sym("let*"),
                    [
                        [sym("est"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 56]]],
                        [sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("est")]]
                    ],
                    [sym("store"), sym("i64"), sym("ep"), 0, sym("msg")],
                    [sym("store"), sym("i64"), sym("ep"), 8, 0],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("ep"),
                        16,
                        [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("msg")], 8], 24]
                    ],
                    [sym("store"), sym("i64"), sym("ep"), 24, [sym("and"), sym("is_remote"), 255]],
                    [sym("store"), sym("i64"), sym("ep"), 32, 1],
                    [sym("store"), sym("i64"), sym("ep"), 40, 0],
                    [sym("store"), sym("i64"), sym("ep"), 48, [sym("shr"), sym("is_remote"), 8]],
                    [sym("call-void"), "rt_w2p_enc_val", sym("est"), sym("v"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("ep2"), sym("ptr"), [sym("i64->ptr"), sym("est")]],
                            [sym("fmsg"), sym("i64"), [sym("load"), sym("i64"), sym("ep2"), 0]],
                            [sym("used"), sym("i64"), [sym("load"), sym("i64"), sym("ep2"), 8]],
                            [sym("ek"), sym("i64"), [sym("load"), sym("i64"), sym("ep2"), 40]]
                        ],
                        [sym("if"), [sym("=="), sym("fmsg"), 0], [sym("ret"), 0, sym("ek")]],
                        [
                            sym("let"),
                            [[sym("old_fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fmsg")], 16]]],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("fmsg")],
                                16,
                                [sym("or"), [sym("and"), sym("old_fl"), [sym("shl"), 1, 60]], sym("used")]
                            ],
                            [sym("ret"), sym("fmsg"), 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_wire_encode_status",
            [[sym("v"), sym("val")], [sym("is_remote"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let-mv"),
                [[sym("fmsg"), sym("i64")], [sym("ek"), sym("i64")]],
                [sym("call"), "rt_w2p_encode_impl", sym("v"), sym("is_remote")],
                [sym("ret"), sym("fmsg"), [sym("if"), [sym("!="), sym("fmsg"), 0], 1, 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_wire_encode",
            [[sym("v"), sym("val")], [sym("is_remote"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let-mv"),
                [[sym("fmsg"), sym("i64")], [sym("ek"), sym("i64")]],
                [sym("call"), "rt_w2p_encode_impl", sym("v"), sym("is_remote")],
                [sym("if"), [sym("!="), sym("fmsg"), 0], [sym("ret"), sym("fmsg")]],
                [
                    sym("if"),
                    [sym("=="), sym("ek"), 1],
                    [sym("call-void"), "rt_prim_oob"],
                    [
                        sym("if"),
                        [sym("=="), sym("ek"), 2],
                        [sym("call-void"), "rt_gc_oom"],
                        [
                            sym("if"),
                            [sym("=="), sym("ek"), 3],
                            [sym("call-void"), "rt_sb_stack_err"],
                            [
                                sym("if"),
                                [sym("=="), sym("ek"), 4],
                                [sym("call-void"), "rt_sandbox_fuel_err"],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_unser"]]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_dec_fail",
            [[sym("cst"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cst")]]],
                [sym("store"), sym("i64"), sym("cp"), 16, 0],
                [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 24], 0],
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_msg_err"]]
                ],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_dec_val",
            [[sym("cst"), sym("i64")], [sym("depth"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym(">"), sym("depth"), 256],
                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
            ],
            [
                sym("let*"),
                [
                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cst")]],
                    [sym("cur"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]],
                    [sym("end"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]],
                    [sym("is_rem"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 24]]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("cur"), sym("end")],
                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("op"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cur")], 0]]
                        ]
                    ],
                    [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 1]],
                    [sym("store"), sym("i64"), sym("cp"), 0, sym("cur")],
                    [sym("if"), [sym("=="), sym("op"), 0], [sym("ret"), [None]]],
                    [
                        sym("if"),
                        [sym("=="), sym("op"), 1],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")],
                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                            ],
                            [
                                sym("let"),
                                [[sym("xv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("cur"), 8]],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("sar"), [sym("shl"), sym("xv"), 3], 3], sym("xv")],
                                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("xv"), 3]]]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("op"), 10],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("or"), [sym("!="), sym("is_rem"), 0], [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")]],
                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("sv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                    [sym("m"), sym("i64"), [sym("-"), [sym("-"), sym("sv"), 2], 16]]
                                ],
                                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("cur"), 8]],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("call"), "rt_w2p_sbin_register", sym("m")], 0],
                                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                                ],
                                [sym("ret"), [sym("i64->val"), [sym("or"), [sym("+"), sym("m"), 16], 2]]]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("op"), 3],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")],
                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("slen"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                    ],
                                    [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("u>"), sym("slen"), 67108864],
                                        [sym("u>"), [sym("+"), sym("p0"), sym("slen")], sym("end")]
                                    ],
                                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                                ],
                                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p0"), sym("slen")]],
                                [sym("ret"), [sym("call"), "rt_w1s_str_from_buf", sym("p0"), sym("slen")]]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("op"), 4],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")],
                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("slen"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                    ],
                                    [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("u>"), sym("slen"), 4096],
                                        [sym("u>"), [sym("+"), sym("p0"), sym("slen")], sym("end")]
                                    ],
                                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                                ],
                                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p0"), sym("slen")]],
                                [sym("ret"), [sym("call"), "rt_intern_buf", sym("p0"), sym("slen")]]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("op"), 8],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")],
                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                            ],
                            [
                                sym("let"),
                                [[sym("raw_pid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("cur"), 8]],
                                [
                                    sym("let"),
                                    [[sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16]]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0, 4168],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8, sym("raw_pid")],
                                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("op"), 11],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")],
                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                            ],
                            [
                                sym("let"),
                                [[sym("bits"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("cur"), 8]],
                                [
                                    sym("let"),
                                    [[sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16]]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0, 4312],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8, sym("bits")],
                                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("op"), 2],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("u>"), [sym("+"), sym("cur"), 12], sym("end")],
                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("sign"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                    [
                                        sym("nl"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 8]]
                                    ],
                                    [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 12]],
                                    [sym("lbytes"), sym("i64"), [sym("shl"), sym("nl"), 2]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("and"), [sym("!="), sym("sign"), 1], [sym("!="), sym("sign"), -1]],
                                        [sym("=="), sym("nl"), 0],
                                        [sym("u>"), sym("nl"), 65536],
                                        [sym("u>"), [sym("+"), sym("p0"), sym("lbytes")], sym("end")]
                                    ],
                                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("=="),
                                        [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("p0")], [sym("-"), sym("nl"), 1], 4, 0],
                                        0
                                    ],
                                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                                ],
                                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p0"), sym("lbytes")]],
                                [
                                    sym("let*"),
                                    [
                                        [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 24, sym("lbytes")], 7], -8]],
                                        [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                                    ],
                                    [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 48]],
                                    [sym("store"), sym("i64"), sym("pp"), 8, sym("sign")],
                                    [sym("store"), sym("i64"), sym("pp"), 16, sym("nl")],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("totb"), 24],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("totb")]], -8, 0]
                                    ],
                                    [
                                        sym("memcpy"),
                                        [sym("i64->ptr"), [sym("+"), sym("p"), 24]],
                                        [sym("i64->ptr"), sym("p0")],
                                        sym("lbytes")
                                    ],
                                    [sym("ret"), [sym("call"), "rt_big_norm", [sym("i64->val"), [sym("or"), sym("p"), 6]]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("op"), 5],
                        [
                            sym("let"),
                            [[sym("rlst"), sym("val"), [None]], [sym("cont"), sym("i64"), 1]],
                            [
                                sym("while"),
                                [sym("!="), sym("cont"), 0],
                                [
                                    sym("let"),
                                    [[sym("el"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16], 0],
                                        [sym("ret"), [None]]
                                    ],
                                    [sym("set!"), sym("rlst"), [sym("call"), "rt_b_cons", sym("el"), sym("rlst")]]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [sym("nc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0]],
                                        [sym("ne"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 8]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("u>="), sym("nc"), sym("ne")],
                                        [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("nc")], 0]], 5],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("nc"), 1]],
                                        [sym("set!"), sym("cont"), 0]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("tl"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]]],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16], 0],
                                    [sym("ret"), [None]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("acc"), sym("val"), sym("tl")], [sym("rc"), sym("val"), sym("rlst")]],
                                    [
                                        sym("while"),
                                        [sym("=="), [sym("and"), [sym("val->i64"), sym("rc")], 7], 1],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("hd"),
                                                    sym("val"),
                                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rc")], 1]], 8]
                                                ],
                                                [
                                                    sym("nx"),
                                                    sym("val"),
                                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rc")], 1]], 16]
                                                ]
                                            ],
                                            [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("hd"), sym("acc")]],
                                            [sym("set!"), sym("rc"), sym("nx")]
                                        ]
                                    ],
                                    [sym("ret"), sym("acc")]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("op"), 6],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")],
                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("cnt"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                    ],
                                    [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4]]
                                ],
                                [
                                    sym("if"),
                                    [sym("u>"), sym("cnt"), 33554432],
                                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                                ],
                                [sym("store"), sym("i64"), sym("cp"), 0, sym("p0")],
                                [
                                    sym("let"),
                                    [[sym("rlst"), sym("val"), [None]], [sym("i"), sym("i64"), 0]],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("i"), sym("cnt")],
                                        [
                                            sym("let"),
                                            [[sym("el"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]]],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16], 0],
                                                [sym("ret"), [None]]
                                            ],
                                            [sym("set!"), sym("rlst"), [sym("call"), "rt_b_cons", sym("el"), sym("rlst")]]
                                        ],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("totb"), sym("i64"), [sym("+"), 16, [sym("*"), sym("cnt"), 8]]],
                                            [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("vp")],
                                            0,
                                            [sym("or"), [sym("shl"), sym("totb"), 8], 104]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("vp")], 8, sym("cnt")],
                                        [
                                            sym("let"),
                                            [[sym("j"), sym("i64"), [sym("-"), sym("cnt"), 1]], [sym("rc"), sym("val"), sym("rlst")]],
                                            [
                                                sym("while"),
                                                [sym(">="), sym("j"), 0],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("hd"),
                                                            sym("val"),
                                                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rc")], 1]], 8]
                                                        ],
                                                        [
                                                            sym("nx"),
                                                            sym("val"),
                                                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rc")], 1]], 16]
                                                        ]
                                                    ],
                                                    [sym("storex"), sym("val"), [sym("i64->ptr"), sym("vp")], sym("j"), 8, 16, sym("hd")],
                                                    [sym("set!"), sym("rc"), sym("nx")],
                                                    [sym("set!"), sym("j"), [sym("-"), sym("j"), 1]]
                                                ]
                                            ]
                                        ],
                                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("vp"), 5]]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("op"), 7],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")],
                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("cnt"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("u>"), sym("cnt"), 16777216],
                                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                                ],
                                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("cur"), 4]],
                                [
                                    sym("let"),
                                    [[sym("m"), sym("val"), [sym("call"), "rt_b_make_map"]], [sym("i"), sym("i64"), 0]],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("i"), sym("cnt")],
                                        [
                                            sym("let"),
                                            [[sym("mk"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]]],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16], 0],
                                                [sym("ret"), [None]]
                                            ],
                                            [
                                                sym("let"),
                                                [[sym("mv"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]]],
                                                [
                                                    sym("if"),
                                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16], 0],
                                                    [sym("ret"), [None]]
                                                ],
                                                [sym("set!"), sym("m"), [sym("call"), "rt_b_map_put", sym("m"), sym("mk"), sym("mv")]]
                                            ]
                                        ],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                    ],
                                    [sym("ret"), sym("m")]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), sym("op"), 12],
                            [sym("=="), sym("op"), 21],
                            [sym("=="), sym("op"), 16],
                            [sym("=="), sym("op"), 17],
                            [sym("=="), sym("op"), 18]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")],
                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("cnt"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                    ],
                                    [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4]],
                                    [
                                        sym("eb"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("or"), [sym("=="), sym("op"), 12], [sym("=="), sym("op"), 21]],
                                            8,
                                            [sym("if"), [sym("=="), sym("op"), 18], 1, 4]
                                        ]
                                    ],
                                    [
                                        sym("maxc"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("or"), [sym("=="), sym("op"), 12], [sym("=="), sym("op"), 21]],
                                            33554430,
                                            [sym("if"), [sym("=="), sym("op"), 18], 268435456, 134217724]
                                        ]
                                    ],
                                    [
                                        sym("sub"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("op"), 12],
                                            136,
                                            [
                                                sym("if"),
                                                [sym("=="), sym("op"), 21],
                                                56,
                                                [sym("if"), [sym("=="), sym("op"), 16], 88, [sym("if"), [sym("=="), sym("op"), 17], 184, 248]]
                                            ]
                                        ]
                                    ],
                                    [sym("dbytes"), sym("i64"), [sym("*"), sym("cnt"), sym("eb")]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("u>"), sym("cnt"), sym("maxc")],
                                        [sym("u>"), [sym("+"), sym("p0"), sym("dbytes")], sym("end")]
                                    ],
                                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                                ],
                                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p0"), sym("dbytes")]],
                                [
                                    sym("let*"),
                                    [
                                        [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16, sym("dbytes")], 7], -8]],
                                        [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("p")],
                                        0,
                                        [sym("or"), [sym("shl"), sym("totb"), 8], sym("sub")]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8, sym("cnt")],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("totb"), 16],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("totb")]], -8, 0]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("dbytes"), 0],
                                        [
                                            sym("memcpy"),
                                            [sym("i64->ptr"), [sym("+"), sym("p"), 16]],
                                            [sym("i64->ptr"), sym("p0")],
                                            sym("dbytes")
                                        ]
                                    ],
                                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("op"), 13], [sym("=="), sym("op"), 14]],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")],
                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("nf"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                    ],
                                    [sym("sub"), sym("i64"), [sym("if"), [sym("=="), sym("op"), 13], 120, 152]]
                                ],
                                [
                                    sym("if"),
                                    [sym("u>"), sym("nf"), 33554432],
                                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                                ],
                                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("cur"), 4]],
                                [
                                    sym("let"),
                                    [[sym("tval"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16], 0],
                                        [sym("ret"), [None]]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("c2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0]],
                                            [sym("e2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 8]],
                                            [sym("dbytes"), sym("i64"), [sym("shl"), sym("nf"), 3]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("u>"), [sym("+"), sym("c2"), sym("dbytes")], sym("e2")],
                                            [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cst")], 0, [sym("+"), sym("c2"), sym("dbytes")]],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("totb"), sym("i64"), [sym("+"), 16, sym("dbytes")]],
                                                [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("p")],
                                                0,
                                                [sym("or"), [sym("shl"), sym("totb"), 8], sym("sub")]
                                            ],
                                            [sym("store"), sym("val"), [sym("i64->ptr"), sym("p")], 8, sym("tval")],
                                            [
                                                sym("if"),
                                                [sym(">"), sym("dbytes"), 0],
                                                [
                                                    sym("memcpy"),
                                                    [sym("i64->ptr"), [sym("+"), sym("p"), 16]],
                                                    [sym("i64->ptr"), sym("c2")],
                                                    sym("dbytes")
                                                ]
                                            ],
                                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("op"), 15],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")],
                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("slen"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                    ],
                                    [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("u>"), sym("slen"), 67108864],
                                        [sym("u>"), [sym("+"), sym("p0"), sym("slen")], sym("end")]
                                    ],
                                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                                ],
                                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p0"), sym("slen")]],
                                [
                                    sym("let*"),
                                    [
                                        [sym("bstr"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("p0"), sym("slen")]],
                                        [sym("sp"), sym("i64"), [sym("call"), "rt_alloc", 32]]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0, 8392],
                                    [sym("store"), sym("val"), [sym("i64->ptr"), sym("sp")], 8, sym("bstr")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 16, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp")], 24, sym("slen")],
                                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("sp"), 5]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("op"), 19],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("or"), [sym("!="), sym("is_rem"), 0], [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")]],
                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                            ],
                            [
                                sym("let"),
                                [[sym("pend"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("cur"), 8]],
                                [
                                    sym("let"),
                                    [[sym("fslot"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16], 0],
                                        [sym("ret"), [None]]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("fp"), sym("i64"), [sym("call"), "rt_alloc", 24]]],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0, 6320],
                                        [sym("store"), sym("val"), [sym("i64->ptr"), sym("fp")], 8, sym("fslot")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 16, sym("pend")],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("!="), sym("pend"), 0], [sym("!="), sym("pend"), 1], [sym("!="), sym("pend"), 2]],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("call"), "rt_w1s_fut_weak_reg", sym("fp"), sym("pend"), 0], 0],
                                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]],
                                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 56]], 0, 1]
                                            ]
                                        ],
                                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("fp"), 5]]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("op"), 20],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("or"), [sym("!="), sym("is_rem"), 0], [sym("u>"), [sym("+"), sym("cur"), 20], sym("end")]],
                                [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("fn_p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                    [sym("ar"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]],
                                    [
                                        sym("nenv"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 16]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("u>"), sym("nenv"), 65536],
                                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                                ],
                                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("cur"), 20]],
                                [
                                    sym("let"),
                                    [[sym("sv"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16], 0],
                                        [sym("ret"), [None]]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("rlst"), sym("val"), [None]], [sym("i"), sym("i64"), 0]],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("i"), sym("nenv")],
                                            [
                                                sym("let"),
                                                [[sym("ev"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), [sym("+"), sym("depth"), 1]]]],
                                                [
                                                    sym("if"),
                                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cst")], 16], 0],
                                                    [sym("ret"), [None]]
                                                ],
                                                [sym("set!"), sym("rlst"), [sym("call"), "rt_b_cons", sym("ev"), sym("rlst")]]
                                            ],
                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                        ],
                                        [
                                            sym("let*"),
                                            [
                                                [
                                                    sym("clo"),
                                                    sym("val"),
                                                    [sym("call"), "rt_alloc_clo", sym("fn_p"), sym("ar"), sym("nenv"), sym("sv")]
                                                ],
                                                [sym("j"), sym("i64"), [sym("-"), sym("nenv"), 1]],
                                                [sym("rc"), sym("val"), sym("rlst")]
                                            ],
                                            [
                                                sym("while"),
                                                [sym(">="), sym("j"), 0],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("hd"),
                                                            sym("val"),
                                                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rc")], 1]], 8]
                                                        ],
                                                        [
                                                            sym("nx"),
                                                            sym("val"),
                                                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rc")], 1]], 16]
                                                        ]
                                                    ],
                                                    [
                                                        sym("storex"),
                                                        sym("val"),
                                                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("clo")], 4]],
                                                        sym("j"),
                                                        8,
                                                        40,
                                                        sym("hd")
                                                    ],
                                                    [sym("set!"), sym("rc"), sym("nx")],
                                                    [sym("set!"), sym("j"), [sym("-"), sym("j"), 1]]
                                                ]
                                            ],
                                            [sym("ret"), sym("clo")]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret"), [sym("call"), "rt_w2p_dec_fail", sym("cst")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_wire_decode",
            [[sym("msg"), sym("i64")]],
            sym("->"),
            [sym("val"), sym("i64")],
            [
                sym("let*"),
                [
                    [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]],
                    [sym("fl"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 16]],
                    [sym("is_rem"), sym("i64"), [sym("and"), [sym("shr"), sym("fl"), 62], 1]],
                    [sym("plen"), sym("i64"), [sym("and"), sym("fl"), 4294967295]],
                    [sym("beg"), sym("i64"), [sym("+"), sym("msg"), 24]],
                    [sym("end"), sym("i64"), [sym("+"), sym("beg"), sym("plen")]],
                    [sym("cst"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]],
                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cst")]]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0, sym("beg")],
                [sym("store"), sym("i64"), sym("cp"), 8, sym("end")],
                [sym("store"), sym("i64"), sym("cp"), 16, 1],
                [sym("store"), sym("i64"), sym("cp"), 24, sym("is_rem")],
                [
                    sym("let*"),
                    [
                        [sym("v"), sym("val"), [sym("call"), "rt_w2p_dec_val", sym("cst"), 0]],
                        [sym("cp2"), sym("ptr"), [sym("i64->ptr"), sym("cst")]],
                        [sym("ok"), sym("i64"), [sym("load"), sym("i64"), sym("cp2"), 16]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("ok"), 0],
                            [sym("!="), sym("is_rem"), 0],
                            [sym("!="), [sym("load"), sym("i64"), sym("cp2"), 0], [sym("load"), sym("i64"), sym("cp2"), 8]]
                        ],
                        [sym("set!"), sym("ok"), 0]
                    ],
                    [sym("ret"), [sym("if"), [sym("!="), sym("ok"), 0], sym("v"), [None]], sym("ok")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_xheap_copy",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("msg"), sym("i64"), [sym("call"), "rt_wire_encode", sym("v"), 0]]],
                [
                    sym("let-mv"),
                    [[sym("out"), sym("val")], [sym("ok"), sym("i64")]],
                    [sym("call"), "rt_wire_decode", sym("msg")],
                    [sym("call-void"), "rt_w2p_msg_free", sym("msg")],
                    [
                        sym("if"),
                        [sym("=="), sym("ok"), 0],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_msg_err"]]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_xf_fields",
            [[sym("obj"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]],
                    [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]],
                    [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]],
                    [sym("fs"), sym("i64"), 0],
                    [sym("fe"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sub"), 8],
                    [sym("progn"), [sym("set!"), sym("fs"), 8], [sym("set!"), sym("fe"), 24]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), sym("sub"), 24],
                            [sym("=="), sym("sub"), 40],
                            [sym("=="), sym("sub"), 120],
                            [sym("=="), sym("sub"), 152],
                            [sym("=="), sym("sub"), 176],
                            [sym("=="), sym("sub"), 200]
                        ],
                        [sym("progn"), [sym("set!"), sym("fs"), 8], [sym("set!"), sym("fe"), 16]],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 32],
                            [sym("progn"), [sym("set!"), sym("fs"), 32], [sym("set!"), sym("fe"), sym("totb")]],
                            [
                                sym("if"),
                                [sym("=="), sym("sub"), 104],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("fs"), 16],
                                    [
                                        sym("set!"),
                                        sym("fe"),
                                        [sym("+"), 16, [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8], 3]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sub"), 168],
                                    [sym("progn"), [sym("set!"), sym("fs"), 16], [sym("set!"), sym("fe"), 24]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("sub"), 232],
                                        [sym("progn"), [sym("set!"), sym("fs"), 16], [sym("set!"), sym("fe"), sym("totb")]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("if"), [sym("u>"), sym("fe"), sym("totb")], [sym("set!"), sym("fe"), sym("totb")]],
                [sym("ret"), sym("fs"), sym("fe")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_xf_blk_cls",
            [[sym("bytes"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("bytes"), 65536], [sym("ret"), 0]],
            [sym("if"), [sym("=="), sym("bytes"), 262144], [sym("ret"), 1]],
            [sym("if"), [sym("=="), sym("bytes"), 1048576], [sym("ret"), 2]],
            [sym("if"), [sym("=="), sym("bytes"), 4194304], [sym("ret"), 3]],
            [sym("if"), [sym("=="), sym("bytes"), 16777216], [sym("ret"), 4]],
            [sym("ret"), -1]
        ],
        [
            sym("routine"),
            "rt_w2p_xf_blk_get",
            [[sym("bytes"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cls"), sym("i64"), [sym("call"), "rt_w2p_xf_blk_cls", sym("bytes")]]],
                [sym("if"), [sym("<"), sym("cls"), 0], [sym("ret"), 0]],
                [
                    sym("let*"),
                    [
                        [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_xf_blk_lock"]],
                        [sym("off"), sym("i64"), [sym("shl"), sym("cls"), 3]],
                        [
                            sym("hd_a"),
                            sym("ptr"),
                            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_head"], sym("off")]]
                        ],
                        [
                            sym("cnt_a"),
                            sym("ptr"),
                            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_cnt"], sym("off")]]
                        ]
                    ],
                    [sym("call-void"), "rt_spin_lock", sym("lk")],
                    [
                        sym("let"),
                        [[sym("b"), sym("i64"), [sym("load"), sym("i64"), sym("hd_a"), 0]]],
                        [
                            sym("if"),
                            [sym("!="), sym("b"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i64"),
                                    sym("hd_a"),
                                    0,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("b")], 0]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    sym("cnt_a"),
                                    0,
                                    [sym("-"), [sym("load"), sym("i64"), sym("cnt_a"), 0], 1]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("lk")],
                        [sym("ret"), sym("b")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_xf_blk_release",
            [[sym("m"), sym("i64")], [sym("bytes"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cls"), sym("i64"), [sym("call"), "rt_w2p_xf_blk_cls", sym("bytes")]]],
                [
                    sym("if"),
                    [sym(">="), sym("cls"), 0],
                    [
                        sym("let*"),
                        [
                            [
                                sym("cap"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("cls"), 0],
                                    32,
                                    [sym("if"), [sym("=="), sym("cls"), 3], 8, [sym("if"), [sym("=="), sym("cls"), 4], 4, 16]]
                                ]
                            ],
                            [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_xf_blk_lock"]],
                            [sym("off"), sym("i64"), [sym("shl"), sym("cls"), 3]],
                            [
                                sym("hd_a"),
                                sym("ptr"),
                                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_head"], sym("off")]]
                            ],
                            [
                                sym("cnt_a"),
                                sym("ptr"),
                                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_xf_blk_cnt"], sym("off")]]
                            ]
                        ],
                        [sym("call-void"), "rt_spin_lock", sym("lk")],
                        [
                            sym("let"),
                            [[sym("cnt"), sym("i64"), [sym("load"), sym("i64"), sym("cnt_a"), 0]]],
                            [
                                sym("if"),
                                [sym("<"), sym("cnt"), sym("cap")],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("m")],
                                        0,
                                        [sym("load"), sym("i64"), sym("hd_a"), 0]
                                    ],
                                    [sym("store"), sym("i64"), sym("hd_a"), 0, sym("m")],
                                    [sym("store"), sym("i64"), sym("cnt_a"), 0, [sym("+"), sym("cnt"), 1]],
                                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                    [sym("ret")]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("lk")]
                    ]
                ]
            ],
            [sym("sys-void"), sym("munmap"), sym("m"), sym("bytes")]
        ],
        [
            sym("routine"),
            "rt_w2p_xf_reserve",
            [[sym("st"), sym("i64")], [sym("need"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("used"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 16]],
                    [sym("want"), sym("i64"), [sym("+"), sym("used"), sym("need")]],
                    [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 8]]
                ],
                [sym("if"), [sym("u<="), [sym("+"), sym("want"), 48], sym("cap")], [sym("ret"), 1]],
                [
                    sym("if"),
                    [sym("u>"), sym("want"), 536870912],
                    [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48, 3], [sym("ret"), 0]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("ncap0"), sym("i64"), [sym("and"), [sym("+"), sym("want"), 4143], -4096]],
                        [
                            sym("grown"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("u<"), sym("cap"), 16777216],
                                [sym("shl"), sym("cap"), 2],
                                [sym("shl"), sym("cap"), 1]
                            ]
                        ],
                        [sym("ncap1"), sym("i64"), [sym("if"), [sym("u>"), sym("grown"), 65536], sym("grown"), 65536]],
                        [
                            sym("ncap2"),
                            sym("i64"),
                            [sym("if"), [sym("u>"), sym("ncap1"), 536875008], 536875008, sym("ncap1")]
                        ],
                        [
                            sym("ncap"),
                            sym("i64"),
                            [sym("if"), [sym("u>"), sym("ncap2"), sym("ncap0")], sym("ncap2"), sym("ncap0")]
                        ],
                        [sym("nb0"), sym("i64"), [sym("call"), "rt_w2p_xf_blk_get", sym("ncap")]],
                        [
                            sym("nb"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("!="), sym("nb0"), 0],
                                sym("nb0"),
                                [sym("sys"), sym("mmap"), 0, sym("ncap"), 3, 34, -1, 0]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("nb"), 0], [sym("u>"), sym("nb"), -4096]],
                        [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48, 2], [sym("ret"), 0]]
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), sym("nb")],
                        [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0]],
                        [sym("+"), sym("used"), 48]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 56], 0],
                        [
                            sym("call-void"),
                            "rt_w2p_xf_blk_release",
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0],
                            sym("cap")
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 0, sym("nb")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 8, sym("ncap")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 56, 1],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_xf_htgrow",
            [[sym("st"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("ht"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 24]],
                    [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 32]],
                    [
                        sym("ncap"),
                        sym("i64"),
                        [sym("if"), [sym("u>"), [sym("shl"), sym("cap"), 2], 4096], [sym("shl"), sym("cap"), 2], 4096]
                    ],
                    [sym("nbytes"), sym("i64"), [sym("shl"), sym("ncap"), 4]],
                    [sym("mask"), sym("i64"), [sym("-"), sym("ncap"), 1]],
                    [sym("nt0"), sym("i64"), [sym("call"), "rt_w2p_xf_blk_get", sym("nbytes")]],
                    [
                        sym("nt"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("nt0"), 0],
                            sym("nt0"),
                            [sym("sys"), sym("mmap"), 0, sym("nbytes"), 3, 34, -1, 0]
                        ]
                    ],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("nt"), 0], [sym("u>"), sym("nt"), -4096]],
                    [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48, 2], [sym("ret"), 0]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("nt0"), 0],
                    [sym("memset"), [sym("i64->ptr"), sym("nt")], [sym("trunc"), sym("i8"), 0], sym("nbytes")]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("cap")],
                    [
                        sym("let"),
                        [
                            [
                                sym("k"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ht"), [sym("shl"), sym("i"), 4]]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("k"), 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("j"),
                                        sym("i64"),
                                        [
                                            sym("and"),
                                            [sym("shr"), [sym("*"), [sym("shr"), sym("k"), 3], -7046029254386353131], 32],
                                            sym("mask")
                                        ]
                                    ]
                                ],
                                [
                                    sym("while"),
                                    [
                                        sym("!="),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("nt"), [sym("shl"), sym("j"), 4]]], 0],
                                        0
                                    ],
                                    [sym("set!"), sym("j"), [sym("and"), [sym("+"), sym("j"), 1], sym("mask")]]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("nt"), [sym("shl"), sym("j"), 4]]],
                                    0,
                                    sym("k")
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("nt"), [sym("shl"), sym("j"), 4]]],
                                    8,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ht"), [sym("shl"), sym("i"), 4]]], 8]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 64], 0],
                    [sym("call-void"), "rt_w2p_xf_blk_release", sym("ht"), [sym("shl"), sym("cap"), 4]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 24, sym("nt")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 32, sym("ncap")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 64, 1],
                [sym("ret"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_xf_addref",
            [[sym("st"), sym("i64")], [sym("r"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 88]],
                    [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 80]]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("n"), sym("cap")],
                    [
                        sym("let*"),
                        [
                            [
                                sym("ncap"),
                                sym("i64"),
                                [sym("if"), [sym("u>"), [sym("shl"), sym("cap"), 1], 512], [sym("shl"), sym("cap"), 1], 512]
                            ],
                            [sym("nr"), sym("i64"), [sym("sys"), sym("mmap"), 0, [sym("shl"), sym("ncap"), 3], 3, 34, -1, 0]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("nr"), 0], [sym("u>"), sym("nr"), -4096]],
                            [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48, 2], [sym("ret"), 0]]
                        ],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), sym("nr")],
                            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 72]],
                            [sym("shl"), sym("n"), 3]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 96], 0],
                            [
                                sym("sys-void"),
                                sym("munmap"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 72],
                                [sym("shl"), sym("cap"), 3]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 72, sym("nr")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 80, sym("ncap")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 96, 1]
                    ]
                ],
                [
                    sym("storex"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 72]],
                    sym("n"),
                    8,
                    0,
                    sym("r")
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 88, [sym("+"), sym("n"), 1]],
                [sym("ret"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_xf_release_refs",
            [[sym("refs"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                        sym("let*"),
                        [
                            [sym("e"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("refs")], sym("i"), 8, 0]],
                            [sym("k"), sym("i64"), [sym("and"), sym("e"), 7]],
                            [sym("p"), sym("i64"), [sym("-"), sym("e"), sym("k")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("k"), 1],
                            [
                                sym("if"),
                                [sym("=="), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("p")], 8, -1], 1],
                                [
                                    sym("sys-void"),
                                    sym("munmap"),
                                    sym("p"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0]
                                ]
                            ],
                            [sym("if"), [sym("=="), sym("k"), 2], [sym("call-void"), "rt_w2p_fut_release_blk", sym("p")]]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_xf_val",
            [[sym("st"), sym("i64")], [sym("w"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("tg"), 7], [sym("=="), sym("tg"), 3]],
                    [sym("ret"), sym("w")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("obj"), sym("i64"), [sym("-"), sym("w"), sym("tg")]],
                        [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]],
                        [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]],
                        [sym("is_sbin"), sym("b1"), [sym("and"), [sym("=="), sym("tg"), 2], [sym("=="), sym("sub"), 144]]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 40],
                        [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48, 1], [sym("ret"), 0]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("not"), sym("is_sbin")],
                            [
                                sym("or"),
                                [sym("!="), [sym("and"), sym("hdr"), 7], 0],
                                [sym("!="), [sym("and"), sym("hdr"), 1792], 0]
                            ]
                        ],
                        [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48, 4], [sym("ret"), 0]]
                    ],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [
                            sym("let*"),
                            [
                                [sym("ht"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 24]],
                                [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 32]],
                                [sym("mask"), sym("i64"), [sym("-"), sym("cap"), 1]],
                                [
                                    sym("j"),
                                    sym("i64"),
                                    [
                                        sym("and"),
                                        [sym("shr"), [sym("*"), [sym("shr"), sym("obj"), 3], -7046029254386353131], 32],
                                        sym("mask")
                                    ]
                                ],
                                [
                                    sym("k"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ht"), [sym("shl"), sym("j"), 4]]], 0]
                                ]
                            ],
                            [
                                sym("while"),
                                [sym("and"), [sym("!="), sym("k"), 0], [sym("!="), sym("k"), sym("obj")]],
                                [sym("set!"), sym("j"), [sym("and"), [sym("+"), sym("j"), 1], sym("mask")]],
                                [
                                    sym("set!"),
                                    sym("k"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ht"), [sym("shl"), sym("j"), 4]]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("k"), sym("obj")],
                                [
                                    sym("ret"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ht"), [sym("shl"), sym("j"), 4]]], 8]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    sym("is_sbin"),
                                    [
                                        sym("u<="),
                                        [sym("shl"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 40], 1], 1],
                                        sym("cap")
                                    ]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [
                                            sym("=="),
                                            [sym("call"), "rt_w2p_xf_addref", sym("st"), [sym("or"), [sym("-"), sym("obj"), 16], 1]],
                                            0
                                        ],
                                        [sym("ret"), 0]
                                    ],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("obj"), 16]], 8, 1],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("ht"), [sym("shl"), sym("j"), 4]]],
                                        0,
                                        sym("obj")
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("ht"), [sym("shl"), sym("j"), 4]]],
                                        8,
                                        sym("w")
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("st")],
                                        40,
                                        [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 40], 1]
                                    ],
                                    [sym("ret"), sym("w")]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("u<="),
                                    [sym("shl"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 40], 1], 1],
                                    sym("cap")
                                ],
                                [
                                    sym("let"),
                                    [[sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]]],
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("totb"), 16],
                                        [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48, 4], [sym("ret"), 0]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("call"), "rt_w2p_xf_reserve", sym("st"), sym("totb")], 0],
                                        [sym("ret"), 0]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("off"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 16]],
                                            [sym("ref"), sym("i64"), [sym("or"), [sym("or"), sym("off"), sym("tg")], -9223372036854775808]]
                                        ],
                                        [
                                            sym("memcpy"),
                                            [
                                                sym("i64->ptr"),
                                                [sym("+"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0], 48], sym("off")]
                                            ],
                                            [sym("i64->ptr"), sym("obj")],
                                            sym("totb")
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 16, [sym("+"), sym("off"), sym("totb")]],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("ht"), [sym("shl"), sym("j"), 4]]],
                                            0,
                                            sym("obj")
                                        ],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("ht"), [sym("shl"), sym("j"), 4]]],
                                            8,
                                            sym("ref")
                                        ],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("st")],
                                            40,
                                            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 40], 1]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("sub"), 176],
                                            [
                                                sym("let"),
                                                [[sym("pend"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16]]],
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym("!="), sym("pend"), 0], [sym("!="), sym("pend"), 1], [sym("!="), sym("pend"), 2]],
                                                    [
                                                        sym("progn"),
                                                        [
                                                            sym("if"),
                                                            [sym("=="), [sym("call"), "rt_w2p_xf_addref", sym("st"), [sym("or"), sym("pend"), 2]], 0],
                                                            [sym("ret"), 0]
                                                        ],
                                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 64]], 0, 1],
                                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 56]], 0, 1]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [sym("ret"), sym("ref")]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("=="), [sym("call"), "rt_w2p_xf_htgrow", sym("st")], 0], [sym("ret"), 0]]
                        ]
                    ],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_xfer_pack",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("st"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 104]]],
                    [sym("sbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("sht"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1024]]],
                    [sym("sref"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 256]]],
                    [sym("root"), sym("i64"), 0],
                    [sym("scan"), sym("i64"), 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 0, sym("sbuf")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 8, 4096],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 16, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 24, sym("sht")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 32, 64],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 40, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 48, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 56, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 64, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 72, sym("sref")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 80, 32],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 88, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 96, 0],
                [sym("memset"), [sym("i64->ptr"), sym("sht")], [sym("trunc"), sym("i8"), 0], 1024],
                [sym("set!"), sym("root"), [sym("call"), "rt_w2p_xf_val", sym("st"), [sym("val->i64"), sym("v")]]],
                [
                    sym("while"),
                    [
                        sym("and"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 48], 0],
                        [sym("u<"), sym("scan"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 16]]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("totb"),
                                sym("i64"),
                                [
                                    sym("shr"),
                                    [
                                        sym("load"),
                                        sym("i64"),
                                        [
                                            sym("i64->ptr"),
                                            [sym("+"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0], 48], sym("scan")]
                                        ],
                                        0
                                    ],
                                    8
                                ]
                            ]
                        ],
                        [
                            sym("let-mv"),
                            [[sym("fs"), sym("i64")], [sym("fe"), sym("i64")]],
                            [
                                sym("call"),
                                "rt_w2p_xf_fields",
                                [sym("+"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0], 48], sym("scan")]
                            ],
                            [
                                sym("let"),
                                [[sym("f"), sym("i64"), sym("fs")]],
                                [
                                    sym("while"),
                                    [
                                        sym("and"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 48], 0],
                                        [sym("u<"), sym("f"), sym("fe")]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("fa"),
                                                sym("i64"),
                                                [
                                                    sym("+"),
                                                    [sym("+"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0], 48], sym("scan")],
                                                    sym("f")
                                                ]
                                            ],
                                            [
                                                sym("nw"),
                                                sym("i64"),
                                                [
                                                    sym("call"),
                                                    "rt_w2p_xf_val",
                                                    sym("st"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fa")], 0]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [
                                                sym("i64->ptr"),
                                                [
                                                    sym("+"),
                                                    [sym("+"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0], 48], sym("scan")],
                                                    sym("f")
                                                ]
                                            ],
                                            0,
                                            sym("nw")
                                        ]
                                    ],
                                    [sym("set!"), sym("f"), [sym("+"), sym("f"), 8]]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 48], 0],
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 56], 0]
                    ],
                    [
                        sym("call"),
                        "rt_w2p_xf_reserve",
                        sym("st"),
                        [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 88], 3]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("status"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 48]],
                        [sym("used"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 16]],
                        [sym("nref"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 88]],
                        [sym("plen"), sym("i64"), [sym("+"), [sym("+"), 24, sym("used")], [sym("shl"), sym("nref"), 3]]],
                        [sym("need"), sym("i64"), [sym("and"), [sym("+"), sym("plen"), 4119], -4096]],
                        [sym("msg"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), sym("status"), 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 56], 0]
                        ],
                        [
                            sym("let"),
                            [[sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 8]]],
                            [sym("set!"), sym("msg"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("st")], 56, 0],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("<"), [sym("call"), "rt_w2p_xf_blk_cls", sym("cap")], 0],
                                    [sym(">="), [sym("-"), sym("cap"), sym("need")], 65536]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("sys-void"),
                                        sym("munmap"),
                                        [sym("+"), sym("msg"), sym("need")],
                                        [sym("-"), sym("cap"), sym("need")]
                                    ],
                                    [sym("set!"), sym("cap"), sym("need")]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 0, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 8, sym("cap")]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("status"), 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("msg"), [sym("call"), "rt_w2p_msg_alloc", sym("plen")]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("msg"), 0],
                                    [sym("set!"), sym("status"), 2],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym(">"), sym("need"), 4096],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 0, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 8, sym("need")]
                                            ]
                                        ],
                                        [
                                            sym("memcpy"),
                                            [sym("i64->ptr"), [sym("+"), sym("msg"), 48]],
                                            [sym("i64->ptr"), [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0], 48]],
                                            sym("used")
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("status"), 0],
                        [
                            sym("progn"),
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("msg")],
                                16,
                                [sym("if"), [sym(">"), sym("nref"), 0], [sym("or"), sym("plen"), 288230376151711744], sym("plen")]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 24, sym("root")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 32, sym("used")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("msg")], 40, sym("nref")],
                            [
                                sym("if"),
                                [sym(">"), sym("nref"), 0],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), [sym("+"), sym("msg"), 48], sym("used")]],
                                    [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 72]],
                                    [sym("shl"), sym("nref"), 3]
                                ]
                            ]
                        ],
                        [
                            sym("call-void"),
                            "rt_w2p_xf_release_refs",
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 72],
                            sym("nref")
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 56], 0],
                        [
                            sym("call-void"),
                            "rt_w2p_xf_blk_release",
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 0],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 8]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 64], 0],
                        [
                            sym("call-void"),
                            "rt_w2p_xf_blk_release",
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 24],
                            [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 32], 4]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 96], 0],
                        [
                            sym("sys-void"),
                            sym("munmap"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 72],
                            [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st")], 80], 3]
                        ]
                    ],
                    [sym("ret"), sym("msg"), sym("status")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_xfer_fail_msg",
            [[sym("status"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("status"), 3], [sym("ret"), [sym("data"), "rt_d_w2p_msg_xfer_big"]]],
            [sym("if"), [sym("=="), sym("status"), 1], [sym("ret"), [sym("data"), "rt_d_w2p_msg_xfer_cell"]]],
            [sym("ret"), [sym("data"), "rt_d_w2p_msg_xfer_bad"]]
        ],
        [
            sym("routine"),
            "rt_w2p_xfer_raise",
            [[sym("status"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("if"), [sym("=="), sym("status"), 2], [sym("call-void"), "rt_gc_oom"]],
            [
                sym("let"),
                [[sym("m"), sym("val"), [sym("call"), "rt_w2p_xfer_fail_msg", sym("status")]]],
                [sym("tailcall"), "rt_fatal_str", sym("m")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_xfer_unpack",
            [[sym("msg"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("=="), sym("msg"), 0],
                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("root"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("msg")], 24]],
                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("msg")], 32]],
                    [sym("nref"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("msg")], 40]],
                    [
                        sym("dst"),
                        sym("i64"),
                        [sym("if"), [sym("=="), sym("n"), 0], 0, [sym("call"), "rt_alloc", sym("n")]]
                    ],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("nref")],
                    [
                        sym("let"),
                        [
                            [
                                sym("e"),
                                sym("i64"),
                                [
                                    sym("loadx"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), [sym("+"), sym("msg"), 48], sym("n")]],
                                    sym("i"),
                                    8,
                                    0
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("e"), 7], 1],
                            [
                                sym("if"),
                                [sym("=="), [sym("call"), "rt_w2p_sbin_register", [sym("-"), sym("e"), 1]], 0],
                                [sym("call-void"), "rt_gc_oom"]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("if"), [sym("=="), sym("n"), 0], [sym("ret"), [sym("i64->val"), sym("root")]]],
                [
                    sym("let*"),
                    [[sym("p"), sym("i64"), sym("dst")], [sym("end"), sym("i64"), [sym("+"), sym("dst"), sym("n")]]],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), sym("dst")],
                        [sym("i64->ptr"), [sym("+"), sym("msg"), 48]],
                        sym("n")
                    ],
                    [
                        sym("while"),
                        [sym("u<"), sym("p"), sym("end")],
                        [
                            sym("let"),
                            [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0]]],
                            [
                                sym("let-mv"),
                                [[sym("fs"), sym("i64")], [sym("fe"), sym("i64")]],
                                [sym("call"), "rt_w2p_xf_fields", sym("p")],
                                [
                                    sym("let"),
                                    [[sym("f"), sym("i64"), sym("fs")]],
                                    [
                                        sym("while"),
                                        [sym("u<"), sym("f"), sym("fe")],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("w"),
                                                    sym("i64"),
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("f")]], 0]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [
                                                    sym("and"),
                                                    [sym("!="), [sym("and"), sym("w"), 7], 0],
                                                    [sym("!="), [sym("and"), sym("w"), 7], 7],
                                                    [sym("<"), sym("w"), 0]
                                                ],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), [sym("+"), sym("p"), sym("f")]],
                                                    0,
                                                    [sym("+"), sym("dst"), [sym("and"), sym("w"), 9223372036854775807]]
                                                ]
                                            ]
                                        ],
                                        [sym("set!"), sym("f"), [sym("+"), sym("f"), 8]]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("hdr"), 248], 176],
                                [
                                    sym("let"),
                                    [[sym("pend"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 16]]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("pend"), 0], [sym("!="), sym("pend"), 1], [sym("!="), sym("pend"), 2]],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("call"), "rt_w1s_fut_weak_reg", sym("p"), sym("pend"), 0], 0],
                                            [sym("call-void"), "rt_gc_oom"],
                                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 56]], 0, 1]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("p"), [sym("+"), sym("p"), [sym("shr"), sym("hdr"), 8]]]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), [sym("and"), sym("root"), 7], 0],
                            [sym("!="), [sym("and"), sym("root"), 7], 7],
                            [sym("<"), sym("root"), 0]
                        ],
                        [
                            sym("ret"),
                            [sym("i64->val"), [sym("+"), sym("dst"), [sym("and"), sym("root"), 9223372036854775807]]]
                        ]
                    ],
                    [sym("ret"), [sym("i64->val"), sym("root")]]
                ]
            ]
        ]
    ]

# Alien-S let* bindings for t = w & 0x7f.. and out = the i64 variable w with every ASCII A-Z byte lane folded to
# a-z: the lane test ((t + 0x3f..) ^ (t + 0x25..)) & ~(w | 0x7f..) is branch-free and exact for all 256 byte
# values (lanes >= 0x80 never fold), matching rt_w2p_copy_lower and rt_d_w2p_lc256.
def xa_air_rt_w2p_lc_binds(w, tv, out):
    return [
        [tv, sym("i64"), [sym("and"), w, 9187201950435737471]],
        [
            out,
            sym("i64"),
            [
                sym("or"),
                w,
                [
                    sym("shr"),
                    [
                        sym("and"),
                        [sym("xor"), [sym("+"), tv, 4557430888798830399], [sym("+"), tv, 2676586395008836901]],
                        [sym("xor"), [sym("or"), w, 9187201950435737471], -1]
                    ],
                    2
                ]
            ]
        ]
    ]

# Alien-S expression folding input byte k of bp through the rt_d_w2p_lc256 map (bound as tbl), shifted to lane k.
def xa_air_rt_w2p_lc_byte(k):
    b = [
        sym("zext"),
        sym("i64"),
        [
            sym("loadx"),
            sym("i8"),
            sym("tbl"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), k]],
            1,
            0
        ]
    ]
    if (k < 1):
        return b
    else:
        return [sym("shl"), b, (8 * k)]

# Alien-S let* bindings of the 2..4-byte class word lw: with fold, the bytes of bp folded through rt_d_w2p_lc256
# (bound as tbl); without, the raw little-endian bytes from i16, i16 + i8 or i32 loads (never past bp + k).
def xa_air_rt_w2p_cls_binds(fold, k):
    if al_truthy(fold):
        return [
            [sym("tbl"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w2p_lc256"]]]],
            [
                sym("lw"),
                sym("i64"),
                ([sym("or"), xa_air_rt_w2p_lc_byte(0), xa_air_rt_w2p_lc_byte(1)] if al_num_eq(k, 2) else ([
                    sym("or"),
                    [sym("or"), xa_air_rt_w2p_lc_byte(0), xa_air_rt_w2p_lc_byte(1)],
                    xa_air_rt_w2p_lc_byte(2)
                ] if al_num_eq(k, 3) else [
                    sym("or"),
                    [sym("or"), xa_air_rt_w2p_lc_byte(0), xa_air_rt_w2p_lc_byte(1)],
                    [sym("or"), xa_air_rt_w2p_lc_byte(2), xa_air_rt_w2p_lc_byte(3)]
                ]))
            ]
        ]
    else:
        return [
            [
                sym("lw"),
                sym("i64"),
                ([sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("bp"), 0]] if al_num_eq(k, 2) else ([
                    sym("or"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("bp"), 0]],
                    [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), 2]], 16]
                ] if al_num_eq(k, 3) else [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 0]]))
            ]
        ]

# Alien-S statements probing the symbol table with the hash h bound by the enclosing let*: load the bucket head (a
# plain indexed load on x86-64, whose loads already have acquire order; load-acq elsewhere), walk the chain to a
# node whose hash matches and whose name nvp satisfies `match` (length at nvp+6, bytes at nvp+14), else run `miss`.
def xa_air_rt_w2p_sym_probe(match_, miss):
    return [
        [
            sym("impl"),
            [
                sym("x86-64"),
                [
                    sym("set!"),
                    sym("cur"),
                    [
                        sym("loadx"),
                        sym("i64"),
                        [
                            sym("i64->ptr"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                        ],
                        [sym("and"), sym("h"), 16383],
                        8,
                        0
                    ]
                ]
            ],
            [
                sym("portable"),
                [
                    sym("set!"),
                    sym("cur"),
                    [
                        sym("load-acq"),
                        sym("i64"),
                        [
                            sym("i64->ptr"),
                            [
                                sym("+"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0],
                                [sym("shl"), [sym("and"), sym("h"), 16383], 3]
                            ]
                        ],
                        0
                    ]
                ]
            ]
        ],
        [
            sym("while"),
            [sym("!="), sym("cur"), 0],
            [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], sym("h")],
                [
                    sym("let"),
                    [
                        [
                            sym("nvp"),
                            sym("ptr"),
                            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                        ]
                    ],
                    [sym("if"), match_, [sym("ret"), [sym("i64->val"), [sym("+"), sym("cur"), 3]]]]
                ]
            ],
            [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
        ],
        miss
    ]

# Miss statement of a class lookup: the case-folding lookups (fold) insert through rt_intern_buf_miss with length nlen;
# the raw lookups retry the name in their folding twin `twin` (rt_w2p_intern_fold or rt_w2p_intern_long_fold).
def xa_air_rt_w2p_cls_miss(fold, nlen, twin):
    if al_truthy(fold):
        return [
            sym("tailcall"),
            "rt_intern_buf_miss",
            [sym("ptr->i64"), sym("bp")],
            nlen,
            [sym("and"), sym("h"), 16383],
            sym("h")
        ]
    else:
        return [sym("tailcall"), twin, [sym("ptr->i64"), sym("bp")], sym("n")]

# One lookup of the word lw (bound last in `binds`, or outside when binds is nil): hash it with the keyed 128-bit
# wymix m = wymix(lw ^ seed, y), fold h = m ^ (m >> 32) so the bucket and HAMT low bits see every product bit, and
# probe for a name satisfying `match`, else run `miss`.
def xa_air_rt_w2p_sym_lookup(binds, y, match_, miss):
    return cons(
        sym("let*"),
        cons(
            xa_air_rt_w2p_append(binds, [
                [
                    sym("seed"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]], 0]
                ],
                [sym("x"), sym("i64"), [sym("xor"), sym("lw"), sym("seed")]],
                [sym("y"), sym("i64"), y],
                [
                    sym("hm"),
                    sym("i64"),
                    [sym("xor"), [sym("*"), sym("x"), sym("y")], [sym("umulh"), sym("x"), sym("y")]]
                ],
                [sym("h"), sym("i64"), [sym("xor"), sym("hm"), [sym("shr"), sym("hm"), 32]]],
                [sym("cur"), sym("i64"), 0]
            ]),
            xa_air_rt_w2p_sym_probe(match_, miss)
        )
    )

# Match test of the 1..7-byte classes: the stored name has length nlen and its word `sword` equals lw.
def xa_air_rt_w2p_sym_match(nlen, sword):
    return [
        sym("and"),
        [sym("=="), [sym("load"), sym("i64"), sym("nvp"), 6], nlen],
        [sym("=="), sword, sym("lw")]
    ]

# Alien-S dispatch over the length classes of the n-byte name at bp (0: rt_w2p_intern_empty; n >= 8: `long`). n in
# 1..7 hashes one word lw (1..4: little-endian bytes; 5..7: u32 pair at 0 and n-4) as m = wymix(lw ^ seed, seed + K +
# n), h = m ^ (m >> 32), and compares that word of the stored lowercase name (3 bytes: plus its NUL). With fold lw is
# lowercased first and a miss inserts; raw, a lowercase name (same hash) hits directly and a miss retries folded.
def xa_air_rt_w2p_intern_classes(fold, long):
    return [
        sym("if"),
        [sym("u<"), sym("n"), 4],
        [
            sym("if"),
            [sym("=="), sym("n"), 3],
            xa_air_rt_w2p_sym_lookup(xa_air_rt_w2p_cls_binds(fold, 3), [sym("+"), sym("seed"), 2135587864], xa_air_rt_w2p_sym_match(3, [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("nvp"), 14]]), xa_air_rt_w2p_cls_miss(fold, 3, "rt_w2p_intern_fold")),
            [
                sym("if"),
                [sym("=="), sym("n"), 2],
                xa_air_rt_w2p_sym_lookup(xa_air_rt_w2p_cls_binds(fold, 2), [sym("+"), sym("seed"), 2135587863], xa_air_rt_w2p_sym_match(2, [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("nvp"), 14]], 65535]), xa_air_rt_w2p_cls_miss(fold, 2, "rt_w2p_intern_fold")),
                [
                    sym("if"),
                    [sym("=="), sym("n"), 0],
                    [sym("tailcall"), "rt_w2p_intern_empty", [sym("ptr->i64"), sym("bp")]],
                    [
                        sym("let"),
                        [
                            [
                                sym("lw"),
                                sym("i64"),
                                (
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("loadx"),
                                            sym("i8"),
                                            [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w2p_lc256"]]],
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), 0]],
                                            1,
                                            0
                                        ]
                                    ]
                                    if al_truthy(fold)
                                    else [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("bp"), 0]]
                                )
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("lw"), 116],
                            [
                                sym("let"),
                                [[sym("tv"), sym("i64"), [sym("val->i64"), [sym("true")]]]],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("tv"), 0], [sym("!="), sym("tv"), 7]],
                                    [sym("ret"), [sym("i64->val"), sym("tv")]]
                                ]
                            ]
                        ],
                        xa_air_rt_w2p_sym_lookup(None, [sym("+"), sym("seed"), 2135587862], xa_air_rt_w2p_sym_match(1, [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("nvp"), 14]]), xa_air_rt_w2p_cls_miss(fold, 1, "rt_w2p_intern_fold"))
                    ]
                ]
            ]
        ],
        [
            sym("if"),
            [sym("u>="), sym("n"), 8],
            long,
            [
                sym("if"),
                [sym("=="), sym("n"), 4],
                xa_air_rt_w2p_sym_lookup(xa_air_rt_w2p_cls_binds(fold, 4), [sym("+"), sym("seed"), 2135587865], xa_air_rt_w2p_sym_match(4, [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("nvp"), 14]]), xa_air_rt_w2p_cls_miss(fold, 4, "rt_w2p_intern_fold")),
                xa_air_rt_w2p_sym_lookup((
                    cons(
                        [
                            sym("w"),
                            sym("i64"),
                            [
                                sym("or"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 0]],
                                [
                                    sym("shl"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("ptr+"), sym("bp"), sym("n")], -4]],
                                    32
                                ]
                            ]
                        ],
                        xa_air_rt_w2p_lc_binds(sym("w"), sym("t1"), sym("lw"))
                    )
                    if al_truthy(fold)
                    else [
                        [
                            sym("lw"),
                            sym("i64"),
                            [
                                sym("or"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("bp"), 0]],
                                [
                                    sym("shl"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("ptr+"), sym("bp"), sym("n")], -4]],
                                    32
                                ]
                            ]
                        ]
                    ]
                ), [sym("+"), [sym("+"), sym("seed"), sym("n")], 2135587861], xa_air_rt_w2p_sym_match(sym("n"), [
                    sym("or"),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("nvp"), 14]],
                    [
                        sym("shl"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("ptr+"), sym("nvp"), sym("n")], 10]],
                        32
                    ]
                ]), xa_air_rt_w2p_cls_miss(fold, sym("n"), "rt_w2p_intern_fold"))
            ]
        ]
    ]

# rt_intern_buf_ptr (fold nil), the zero-alloc lock-free lookup behind every interning entry, and its case-folding
# twin rt_w2p_intern_fold (fold t): the length classes, with n >= 8 going to rt_intern_buf_long (resp. its twin
# rt_w2p_intern_long_fold).
def xa_air_rt_w2p_intern_ptr_routine(fold):
    return [
        sym("routine"),
        ("rt_w2p_intern_fold" if al_truthy(fold) else "rt_intern_buf_ptr"),
        [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("buf")]]],
            xa_air_rt_w2p_intern_classes(fold, [
                sym("tailcall"),
                ("rt_w2p_intern_long_fold" if al_truthy(fold) else "rt_intern_buf_long"),
                [sym("ptr->i64"), sym("bp")],
                sym("n")
            ])
        ]
    ]

# rt_str_range_to_sym, the fused (sym (slice s i j)) entry (overrides W1): frameless checks for a string s and fixnums
# 0 <= i <= j <= len, j - i <= 512 (s + 14 is 8-aligned iff s is a string; j - i u> j iff i < 0 or i > j), then
# rt_intern_buf_ptr; slices, errors and longer ranges take rt_w2p_srsym_slow with the same three values.
def xa_air_rt_w2p_srsym_routine():
    return [
        sym("routine"),
        "rt_str_range_to_sym",
        [[sym("s"), sym("val")], [sym("i"), sym("val")], [sym("j"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("p"), sym("i64"), [sym("+"), [sym("val->i64"), sym("s")], 14]],
                [sym("wi"), sym("i64"), [sym("val->i64"), sym("i")]],
                [sym("wj"), sym("i64"), [sym("val->i64"), sym("j")]]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("or"), sym("p"), [sym("or"), sym("wi"), sym("wj")]], 7], 0],
                [
                    sym("tailcall"),
                    "rt_w2p_srsym_slow",
                    [sym("i64->val"), [sym("-"), sym("p"), 14]],
                    [sym("i64->val"), sym("wi")],
                    [sym("i64->val"), sym("wj")]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("si"), sym("i64"), [sym("sar"), sym("wi"), 3]],
                    [sym("sj"), sym("i64"), [sym("sar"), sym("wj"), 3]],
                    [sym("n"), sym("i64"), [sym("-"), sym("sj"), sym("si")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u>"), sym("sj"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], -8]],
                        [sym("u>"), sym("n"), sym("sj")],
                        [sym("u>"), sym("n"), 512]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w2p_srsym_slow",
                        [sym("i64->val"), [sym("-"), sym("p"), 14]],
                        [sym("i64->val"), [sym("shl"), sym("si"), 3]],
                        [sym("i64->val"), [sym("shl"), sym("sj"), 3]]
                    ]
                ],
                [sym("tailcall"), "rt_intern_buf_ptr", [sym("+"), sym("p"), sym("si")], sym("n")]
            ]
        ]
    ]

# rt_intern_buf_long (fold nil) and its case-folding twin rt_w2p_intern_long_fold (fold t), the 8..16-byte lookups
# (n >= 17: rt_w2p_intern_xlong, resp. its twin): qwords lw = q[0], b = q[n-8] (folded by the twin) hash as m =
# wymix(lw ^ seed, b ^ (seed + K + n)), h = m ^ (m >> 32); the twin inserts on a miss, the raw lookup retries folded.
def xa_air_rt_w2p_intern_long_routine(fold):
    return [
        sym("routine"),
        ("rt_w2p_intern_long_fold" if al_truthy(fold) else "rt_intern_buf_long"),
        [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("buf")]]],
            [
                sym("if"),
                [sym("u>"), sym("n"), 16],
                [
                    sym("tailcall"),
                    ("rt_w2p_intern_xlong_fold" if al_truthy(fold) else "rt_w2p_intern_xlong"),
                    [sym("ptr->i64"), sym("bp")],
                    sym("n")
                ]
            ],
            xa_air_rt_w2p_sym_lookup((
                cons(
                    [sym("wa"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 0]],
                    xa_air_rt_w2p_append(xa_air_rt_w2p_lc_binds(sym("wa"), sym("ta"), sym("lw")), cons(
                        [sym("wb"), sym("i64"), [sym("load"), sym("i64"), [sym("ptr+"), sym("bp"), sym("n")], -8]],
                        xa_air_rt_w2p_lc_binds(sym("wb"), sym("tb"), sym("b"))
                    ))
                )
                if al_truthy(fold)
                else [
                    [sym("lw"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 0]],
                    [sym("b"), sym("i64"), [sym("load"), sym("i64"), [sym("ptr+"), sym("bp"), sym("n")], -8]]
                ]
            ), [sym("xor"), sym("b"), [sym("+"), [sym("+"), sym("seed"), sym("n")], 2135587861]], [
                sym("and"),
                [sym("=="), [sym("load"), sym("i64"), sym("nvp"), 6], sym("n")],
                [sym("=="), [sym("load"), sym("i64"), sym("nvp"), 14], sym("lw")],
                [sym("=="), [sym("load"), sym("i64"), [sym("ptr+"), sym("nvp"), sym("n")], 6], sym("b")]
            ], xa_air_rt_w2p_cls_miss(fold, sym("n"), "rt_w2p_intern_long_fold"))
        ]
    ]

# Final let* bindings of the n >= 17-byte hash, from the last two qwords la and lb and the absorbed acc.
def xa_air_rt_w2p_sym_hash_tail():
    return [
        [sym("xa"), sym("i64"), [sym("xor"), sym("la"), sym("seed")]],
        [sym("yb"), sym("i64"), [sym("xor"), sym("lb"), sym("acc")]],
        [
            sym("hm"),
            sym("i64"),
            [sym("xor"), [sym("*"), sym("xa"), sym("yb")], [sym("umulh"), sym("xa"), sym("yb")]]
        ],
        [sym("h"), sym("i64"), [sym("xor"), sym("hm"), [sym("shr"), sym("hm"), 32]]]
    ]

# Alien-S let* binding h, the keyed wymix hash of the n >= 17-byte name at buf, around `body`: acc = seed + K + n
# absorbs each qword before the last 16 bytes as acc = wymix(acc, q ^ seed), then m = wymix(q[n-16] ^ seed, q[n-8] ^
# acc), h = m ^ (m >> 32). With fold each q is lowercased first (the stored hash a lowercase name also gets raw).
def xa_air_rt_w2p_sym_hash_let(fold, body):
    return [
        sym("let*"),
        [
            [
                sym("seed"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]], 0]
            ],
            [sym("acc"), sym("i64"), [sym("+"), [sym("+"), sym("seed"), sym("n")], 2135587861]],
            [sym("p"), sym("i64"), sym("buf")],
            [sym("e"), sym("i64"), [sym("+"), sym("buf"), [sym("-"), sym("n"), 16]]]
        ],
        [
            sym("while"),
            [sym("u<"), sym("p"), sym("e")],
            [
                sym("let*"),
                (
                    cons(
                        [sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0]],
                        xa_air_rt_w2p_append(xa_air_rt_w2p_lc_binds(sym("w"), sym("t1"), sym("lw")), [[sym("x"), sym("i64"), [sym("xor"), sym("lw"), sym("seed")]]])
                    )
                    if al_truthy(fold)
                    else [
                        [
                            sym("x"),
                            sym("i64"),
                            [sym("xor"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0], sym("seed")]
                        ]
                    ]
                ),
                [
                    sym("set!"),
                    sym("acc"),
                    [sym("xor"), [sym("*"), sym("acc"), sym("x")], [sym("umulh"), sym("acc"), sym("x")]]
                ],
                [sym("set!"), sym("p"), [sym("+"), sym("p"), 8]]
            ]
        ],
        cons(
            sym("let*"),
            cons(
                (
                    cons(
                        [sym("wa"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0]],
                        xa_air_rt_w2p_append(xa_air_rt_w2p_lc_binds(sym("wa"), sym("ta"), sym("la")), cons(
                            [sym("wb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 8]],
                            xa_air_rt_w2p_append(xa_air_rt_w2p_lc_binds(sym("wb"), sym("tb"), sym("lb")), xa_air_rt_w2p_sym_hash_tail())
                        ))
                    )
                    if al_truthy(fold)
                    else cons(
                        [sym("la"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0]],
                        cons(
                            [sym("lb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 8]],
                            xa_air_rt_w2p_sym_hash_tail()
                        )
                    )
                ),
                body
            )
        )
    ]

# rt_w2p_sym_hash, the case-folding n >= 17-byte name hash (rt_w2p_intern_xlong_fold and the cold string->symbol path).
def xa_air_rt_w2p_sym_hash_routine():
    return [
        sym("routine"),
        "rt_w2p_sym_hash",
        [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        xa_air_rt_w2p_sym_hash_let(True, [[sym("ret"), sym("h")]])
    ]

# rt_w2p_intern_xlong, the frameless n >= 17 lookup: the raw (unfolded) hash inline, then an exact qword compare
# against the first node whose hash and length match; a failed compare or no such node retries the name in the
# case-folding rt_w2p_intern_xlong_fold.
def xa_air_rt_w2p_intern_xlong_routine():
    return [
        sym("routine"),
        "rt_w2p_intern_xlong",
        [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        xa_air_rt_w2p_sym_hash_let(None, [
            [
                sym("let"),
                [[sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("buf")]], [sym("cur"), sym("i64"), 0]],
                [
                    sym("impl"),
                    [
                        sym("x86-64"),
                        [
                            sym("set!"),
                            sym("cur"),
                            [
                                sym("loadx"),
                                sym("i64"),
                                [
                                    sym("i64->ptr"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                                ],
                                [sym("and"), sym("h"), 16383],
                                8,
                                0
                            ]
                        ]
                    ],
                    [
                        sym("portable"),
                        [
                            sym("set!"),
                            sym("cur"),
                            [
                                sym("load-acq"),
                                sym("i64"),
                                [
                                    sym("i64->ptr"),
                                    [
                                        sym("+"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0],
                                        [sym("shl"), [sym("and"), sym("h"), 16383], 3]
                                    ]
                                ],
                                0
                            ]
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], sym("h")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("nvp"),
                                    sym("ptr"),
                                    [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), sym("nvp"), 6], sym("n")],
                                [
                                    sym("let"),
                                    [[sym("j"), sym("i64"), 0], [sym("jn"), sym("i64"), [sym("shr"), [sym("-"), sym("n"), 1], 3]]],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("j"), sym("jn")],
                                        [
                                            sym("if"),
                                            [
                                                sym("!="),
                                                [sym("loadx"), sym("i64"), sym("bp"), sym("j"), 8, 0],
                                                [sym("loadx"), sym("i64"), sym("nvp"), sym("j"), 8, 14]
                                            ],
                                            [sym("tailcall"), "rt_w2p_intern_xlong_fold", [sym("ptr->i64"), sym("bp")], sym("n")]
                                        ],
                                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("=="),
                                            [sym("load"), sym("i64"), [sym("ptr+"), sym("bp"), sym("n")], -8],
                                            [sym("load"), sym("i64"), [sym("ptr+"), sym("nvp"), sym("n")], 6]
                                        ],
                                        [sym("ret"), [sym("i64->val"), [sym("+"), sym("cur"), 3]]]
                                    ],
                                    [sym("tailcall"), "rt_w2p_intern_xlong_fold", [sym("ptr->i64"), sym("bp")], sym("n")]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                ],
                [sym("tailcall"), "rt_w2p_intern_xlong_fold", [sym("ptr->i64"), sym("bp")], sym("n")]
            ]
        ])
    ]

# Returns the symbol interning fast paths: rt_intern_buf_ptr, rt_intern_buf_long and rt_w2p_intern_xlong with their
# case-folding twins (rt_w2p_sym_hash, rt_w2p_intern_ci), rt_w2p_intern_empty, rt_intern_buf, string->symbol (with
# its cold and error paths) and the fused (sym (slice ...)) entry rt_str_range_to_sym with its slow path.
def xa_air_rt_w2p_sym_routines():
    return cons(
        xa_air_rt_w2p_sym_hash_routine(),
        xa_air_rt_w2p_append([
            [
                sym("routine"),
                "rt_w2p_intern_ci",
                [[sym("buf"), sym("i64")], [sym("n"), sym("i64")], [sym("h"), sym("i64")]],
                sym("->"),
                [sym("val")],
                [
                    sym("let"),
                    [
                        [
                            sym("found"),
                            sym("val"),
                            [
                                sym("call"),
                                "rt_w2p_sym_find_bucket",
                                [sym("and"), sym("h"), 16383],
                                sym("buf"),
                                sym("n"),
                                sym("h"),
                                1
                            ]
                        ]
                    ],
                    [sym("if"), [sym("!="), [sym("val->i64"), sym("found")], 7], [sym("ret"), sym("found")]],
                    [
                        sym("tailcall"),
                        "rt_intern_buf_miss",
                        sym("buf"),
                        sym("n"),
                        [sym("and"), sym("h"), 16383],
                        sym("h")
                    ]
                ]
            ],
            [
                sym("routine"),
                "rt_w2p_intern_xlong_fold",
                [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let*"),
                    [
                        [sym("h"), sym("i64"), [sym("call"), "rt_w2p_sym_hash", sym("buf"), sym("n")]],
                        [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("buf")]],
                        [sym("cur"), sym("i64"), 0]
                    ],
                    [
                        sym("impl"),
                        [
                            sym("x86-64"),
                            [
                                sym("set!"),
                                sym("cur"),
                                [
                                    sym("loadx"),
                                    sym("i64"),
                                    [
                                        sym("i64->ptr"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                                    ],
                                    [sym("and"), sym("h"), 16383],
                                    8,
                                    0
                                ]
                            ]
                        ],
                        [
                            sym("portable"),
                            [
                                sym("set!"),
                                sym("cur"),
                                [
                                    sym("load-acq"),
                                    sym("i64"),
                                    [
                                        sym("i64->ptr"),
                                        [
                                            sym("+"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0],
                                            [sym("shl"), [sym("and"), sym("h"), 16383], 3]
                                        ]
                                    ],
                                    0
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], sym("h")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("nvp"),
                                        sym("ptr"),
                                        [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), sym("nvp"), 6], sym("n")],
                                    [
                                        sym("let"),
                                        [[sym("j"), sym("i64"), 0], [sym("jn"), sym("i64"), [sym("shr"), [sym("-"), sym("n"), 1], 3]]],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("j"), sym("jn")],
                                            [
                                                sym("if"),
                                                [
                                                    sym("!="),
                                                    [sym("loadx"), sym("i64"), sym("bp"), sym("j"), 8, 0],
                                                    [sym("loadx"), sym("i64"), sym("nvp"), sym("j"), 8, 14]
                                                ],
                                                [sym("tailcall"), "rt_w2p_intern_ci", [sym("ptr->i64"), sym("bp")], sym("n"), sym("h")]
                                            ],
                                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("=="),
                                                [sym("load"), sym("i64"), [sym("ptr+"), sym("bp"), sym("n")], -8],
                                                [sym("load"), sym("i64"), [sym("ptr+"), sym("nvp"), sym("n")], 6]
                                            ],
                                            [sym("ret"), [sym("i64->val"), [sym("+"), sym("cur"), 3]]]
                                        ],
                                        [sym("tailcall"), "rt_w2p_intern_ci", [sym("ptr->i64"), sym("bp")], sym("n"), sym("h")]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                    ],
                    [
                        sym("tailcall"),
                        "rt_intern_buf_miss",
                        [sym("ptr->i64"), sym("bp")],
                        sym("n"),
                        [sym("and"), sym("h"), 16383],
                        sym("h")
                    ]
                ]
            ]
        ], cons(
            [
                sym("routine"),
                "rt_w2p_intern_empty",
                [[sym("buf"), sym("i64")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [[sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("buf")]], [sym("lw"), sym("i64"), 0]],
                    xa_air_rt_w2p_sym_lookup(None, [sym("+"), sym("seed"), 2135587861], [sym("=="), [sym("load"), sym("i64"), sym("nvp"), 6], 0], xa_air_rt_w2p_cls_miss(True, 0, None))
                ]
            ],
            cons(
                xa_air_rt_w2p_intern_xlong_routine(),
                cons(
                    xa_air_rt_w2p_intern_long_routine(True),
                    cons(
                        xa_air_rt_w2p_intern_long_routine(None),
                        cons(
                            xa_air_rt_w2p_intern_ptr_routine(True),
                            cons(
                                xa_air_rt_w2p_intern_ptr_routine(None),
                                cons(
                                    xa_air_rt_w2p_srsym_routine(),
                                    [
                                        [
                                            sym("routine"),
                                            "rt_intern_buf",
                                            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
                                            sym("->"),
                                            [sym("val")],
                                            [sym("tailcall"), "rt_intern_buf_ptr", sym("buf"), sym("n")]
                                        ],
                                        [
                                            sym("routine"),
                                            "rt_b_string_to_symbol",
                                            [[sym("s"), sym("val")]],
                                            sym("->"),
                                            [sym("val")],
                                            [sym("attrs"), sym("noguard")],
                                            [
                                                sym("let"),
                                                [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                                                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w2p_s2sym_bad"]],
                                                [
                                                    sym("let"),
                                                    [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("or"),
                                                            [sym("u<="), sym("slen"), 512],
                                                            [
                                                                sym("!="),
                                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0],
                                                                0
                                                            ],
                                                            [sym(">"), [sym("tc-load"), sym("arena-depth")], 0]
                                                        ],
                                                        [sym("tailcall"), "rt_intern_buf_ptr", [sym("+"), sym("ws"), 14], sym("slen")]
                                                    ],
                                                    [sym("tailcall"), "rt_w2p_s2sym_cold", sym("s"), sym("slen")]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("routine"),
                                            "rt_w2p_s2sym_bad",
                                            None,
                                            sym("->"),
                                            [sym("val")],
                                            [sym("call-void"), "rt_err_not_str"],
                                            [sym("ret"), [None]]
                                        ],
                                        [
                                            sym("routine"),
                                            "rt_w2p_s2sym_cold",
                                            [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
                                            sym("->"),
                                            [sym("val")],
                                            [
                                                sym("let*"),
                                                [
                                                    [
                                                        sym("h"),
                                                        sym("i64"),
                                                        [sym("call"), "rt_w2p_sym_hash", [sym("+"), [sym("val->i64"), sym("s")], 14], sym("slen")]
                                                    ],
                                                    [sym("bkt"), sym("i64"), [sym("and"), sym("h"), 16383]],
                                                    [
                                                        sym("found"),
                                                        sym("val"),
                                                        [
                                                            sym("call"),
                                                            "rt_w2p_sym_find_bucket",
                                                            sym("bkt"),
                                                            [sym("+"), [sym("val->i64"), sym("s")], 14],
                                                            sym("slen"),
                                                            sym("h"),
                                                            1
                                                        ]
                                                    ]
                                                ],
                                                [sym("if"), [sym("!="), [sym("val->i64"), sym("found")], 7], [sym("ret"), sym("found")]],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [sym("nm"), sym("val"), [sym("call"), "rt_b_string_downcase", sym("s")]],
                                                        [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32]],
                                                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                                                        [
                                                            sym("slot_a"),
                                                            sym("i64"),
                                                            [
                                                                sym("+"),
                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0],
                                                                [sym("shl"), sym("bkt"), 3]
                                                            ]
                                                        ],
                                                        [sym("head"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0]]
                                                    ],
                                                    [sym("store"), sym("i64"), sym("pp"), 0, 8216],
                                                    [sym("store"), sym("val"), sym("pp"), 8, sym("nm")],
                                                    [sym("store"), sym("i64"), sym("pp"), 16, sym("h")],
                                                    [sym("store"), sym("i64"), sym("pp"), 24, sym("head")],
                                                    [sym("call-void"), "rt_rem_slot", [sym("+"), sym("p"), 8], [sym("val->i64"), sym("nm")]],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0, sym("p")],
                                                    [sym("tc-store"), sym("weak-sym-dirty"), [sym("or"), [sym("tc-load"), sym("weak-sym-dirty")], 1]],
                                                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 3]]]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("routine"),
                                            "rt_w2p_srsym_slow",
                                            [[sym("s"), sym("val")], [sym("i"), sym("val")], [sym("j"), sym("val")]],
                                            sym("->"),
                                            [sym("val")],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("i")]],
                                                    [sym("wj"), sym("i64"), [sym("val->i64"), sym("j")]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("or"), [sym("!="), [sym("and"), sym("wi"), 7], 0], [sym("!="), [sym("and"), sym("wj"), 7], 0]],
                                                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                                                ],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [sym("si"), sym("i64"), [sym("sar"), sym("wi"), 3]],
                                                        [sym("sj"), sym("i64"), [sym("sar"), sym("wj"), 3]],
                                                        [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                                                        [sym("ts"), sym("i64"), [sym("and"), sym("ws"), 7]],
                                                        [sym("slen"), sym("i64"), 0],
                                                        [sym("is_slice"), sym("i64"), 0]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("ts"), 2],
                                                        [
                                                            sym("set!"),
                                                            sym("slen"),
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("and"),
                                                                [sym("=="), sym("ts"), 5],
                                                                [
                                                                    sym("=="),
                                                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5]], 0], 248],
                                                                    200
                                                                ]
                                                            ],
                                                            [
                                                                sym("progn"),
                                                                [
                                                                    sym("set!"),
                                                                    sym("slen"),
                                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5]], 24]
                                                                ],
                                                                [sym("set!"), sym("is_slice"), 1]
                                                            ],
                                                            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("or"),
                                                            [sym("<"), sym("si"), 0],
                                                            [sym(">"), sym("si"), sym("sj")],
                                                            [sym(">"), sym("sj"), sym("slen")]
                                                        ],
                                                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                                                    ],
                                                    [
                                                        sym("let"),
                                                        [[sym("rlen"), sym("i64"), [sym("-"), sym("sj"), sym("si")]]],
                                                        [
                                                            sym("if"),
                                                            [sym("<="), sym("rlen"), 512],
                                                            [
                                                                sym("let"),
                                                                [[sym("src"), sym("i64"), 0]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("is_slice"), 0],
                                                                    [
                                                                        sym("set!"),
                                                                        sym("src"),
                                                                        [sym("+"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16], sym("si")]
                                                                    ],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 5]]],
                                                                            [sym("bstr"), sym("val"), [sym("load"), sym("val"), sym("sp"), 8]],
                                                                            [sym("off"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 16]]
                                                                        ],
                                                                        [
                                                                            sym("set!"),
                                                                            sym("src"),
                                                                            [
                                                                                sym("+"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2], [sym("+"), 16, sym("off")]],
                                                                                sym("si")
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("tailcall"), "rt_intern_buf_ptr", sym("src"), sym("rlen")]
                                                            ],
                                                            [
                                                                sym("let"),
                                                                [[sym("tmp"), sym("val"), [sym("call"), "rt_str_range_to_str", sym("s"), sym("i"), sym("j")]]],
                                                                [sym("tailcall"), "rt_b_string_to_symbol", sym("tmp")]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                )
                            )
                        )
                    )
                )
            )
        ))
    )

# Returns Wave 2 Parallel work-stealing thread pool, task/future execution with catch barriers,
# parallel combinators (pmap, pmap-vec, pfold, par-run), and future/force routines.
def xa_air_rt_w2p_pool_routines():
    return [
        [
            sym("routine"),
            "rt_w2p_in_jit_call_p",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("node"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 400]], 0]
                    ]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("node"), 0],
                    [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554352]], 0], 2],
                        [sym("ret"), 1]
                    ],
                    [
                        sym("set!"),
                        sym("node"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424]], 0]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_call_clo_task",
            [[sym("clo"), sym("val")], [sym("argc"), sym("i64")], [sym("argv_i"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("saved_ct"), sym("i64"), [sym("tc-load"), sym("catch-top")]]],
                [
                    sym("if"),
                    [sym("=="), sym("saved_ct"), 0],
                    [sym("ret"), [sym("call-rt"), "rt_call_clo", sym("clo"), sym("argc"), sym("argv_i")]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [sym("rec"), sym("i64"), [sym("+"), sym("saved_ct"), 32]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("rec"), [sym("+"), sym("tc"), 63392]],
                        [sym("set!"), sym("rec"), [sym("+"), sym("tc"), 66624]],
                        [
                            sym("if"),
                            [sym("u>="), sym("rec"), [sym("+"), sym("tc"), 69632]],
                            [sym("progn"), [sym("call-void"), "rt_err_catch_depth"], [sym("ret"), [None]]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("rp"), sym("ptr"), [sym("i64->ptr"), sym("rec")]]],
                        [sym("store"), sym("i64"), sym("rp"), 0, sym("saved_ct")],
                        [sym("store"), sym("i64"), sym("rp"), 8, [sym("fp-get")]],
                        [sym("store"), sym("i64"), sym("rp"), 16, [sym("ptr->i64"), [sym("alloca"), 8]]],
                        [sym("store"), sym("i64"), sym("rp"), 24, [sym("sym-addr"), "rt_bad_ret"]],
                        [sym("tc-store"), sym("catch-top"), sym("rec")],
                        [
                            sym("let"),
                            [[sym("res"), sym("val"), [sym("call-rt"), "rt_call_clo", sym("clo"), sym("argc"), sym("argv_i")]]],
                            [sym("tc-store"), sym("catch-top"), sym("saved_ct")],
                            [sym("ret"), sym("res")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_call_clo_task_vec",
            [[sym("clo"), sym("val")], [sym("args_vec"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("saved_ct"), sym("i64"), [sym("tc-load"), sym("catch-top")]]],
                [
                    sym("if"),
                    [sym("=="), sym("saved_ct"), 0],
                    [sym("ret"), [sym("call-rt"), "rt_call_clo_vec", sym("clo"), sym("args_vec")]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [sym("rec"), sym("i64"), [sym("+"), sym("saved_ct"), 32]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("rec"), [sym("+"), sym("tc"), 63392]],
                        [sym("set!"), sym("rec"), [sym("+"), sym("tc"), 66624]],
                        [
                            sym("if"),
                            [sym("u>="), sym("rec"), [sym("+"), sym("tc"), 69632]],
                            [sym("progn"), [sym("call-void"), "rt_err_catch_depth"], [sym("ret"), [None]]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("rp"), sym("ptr"), [sym("i64->ptr"), sym("rec")]]],
                        [sym("store"), sym("i64"), sym("rp"), 0, sym("saved_ct")],
                        [sym("store"), sym("i64"), sym("rp"), 8, [sym("fp-get")]],
                        [sym("store"), sym("i64"), sym("rp"), 16, [sym("ptr->i64"), [sym("alloca"), 8]]],
                        [sym("store"), sym("i64"), sym("rp"), 24, [sym("sym-addr"), "rt_bad_ret"]],
                        [sym("tc-store"), sym("catch-top"), sym("rec")],
                        [
                            sym("let"),
                            [[sym("res"), sym("val"), [sym("call-rt"), "rt_call_clo_vec", sym("clo"), sym("args_vec")]]],
                            [sym("tc-store"), sym("catch-top"), sym("saved_ct")],
                            [sym("ret"), sym("res")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_apply1_entry",
            None,
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("self"), sym("val"), [sym("clo-self")]],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("self")], 4]]],
                    [sym("fn"), sym("val"), [sym("load"), sym("val"), sym("sp"), 40]],
                    [sym("arg"), sym("val"), [sym("load"), sym("val"), sym("sp"), 48]]
                ],
                [sym("ret"), [sym("call-clo"), sym("fn"), sym("arg")]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_actor_reclaim_heap",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_w2p_pool_reset_scratch"],
            [sym("tc-store"), sym("is-major"), 0],
            [
                sym("if"),
                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632]], 0], 0],
                [
                    sym("let"),
                    [
                        [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                        [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
                        [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                        [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]],
                        [sym("rb"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
                        [sym("rc"), sym("i64"), [sym("tc-load"), sym("remset-cap")]],
                        [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                        [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("os"), 0], [sym("u>"), sym("oe"), sym("os")]],
                        [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
                    ],
                    [sym("tc-store"), sym("old-start"), 0],
                    [sym("tc-store"), sym("old-end"), 0],
                    [sym("tc-store"), sym("old-bump"), 0],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("alt_s"), 0],
                            [sym("!="), sym("alt_s"), sym("os")],
                            [sym("!="), sym("alt_s"), sym("ns")],
                            [sym("u>"), sym("alt_e"), sym("alt_s")]
                        ],
                        [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]]
                    ],
                    [sym("tc-store"), sym("old-alt-start"), 0],
                    [sym("tc-store"), sym("old-alt-end"), 0],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("rb"), 0], [sym(">"), sym("rc"), 0]],
                        [sym("sys-void"), sym("munmap"), sym("rb"), [sym("shl"), sym("rc"), 3]]
                    ],
                    [sym("tc-store"), sym("remset-buf"), 0],
                    [sym("tc-store"), sym("remset-count"), 0],
                    [sym("tc-store"), sym("remset-cap"), 0],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("ns"), 0],
                            [sym("u>"), sym("ne"), sym("ns")],
                            [sym("u>"), [sym("-"), sym("ne"), sym("ns")], 65536]
                        ],
                        [
                            sym("let"),
                            [[sym("nend"), sym("i64"), [sym("+"), sym("ns"), 65536]]],
                            [sym("sys-void"), sym("munmap"), sym("nend"), [sym("-"), sym("ne"), sym("nend")]],
                            [sym("tc-store"), sym("nursery-end"), sym("nend")],
                            [sym("tc-store"), sym("nursery-size"), 65536],
                            [sym("hl-set"), sym("nend")]
                        ]
                    ],
                    [sym("tc-store"), sym("semi-size"), 65536]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_actor_catch",
            [[sym("msg"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("act"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264]], 0]
                    ],
                    [
                        sym("sv"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("act"), 0],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 96],
                            0
                        ]
                    ],
                    [sym("cur_msg"), sym("val"), sym("msg")]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 63392]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504]], 0, 0],
                [
                    sym("if"),
                    [sym("=="), sym("sv"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_err_pfx"]],
                        [sym("call-void"), "rt_write_cstr", 2, sym("cur_msg")],
                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_nl"]],
                        [sym("sys-void"), sym("exit_group"), 1],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 344]],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 352]],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 8]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 360]],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 16]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 376]],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 24]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 384]],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 32]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 392]],
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sv")], 40]
                ],
                [
                    sym("while"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632]], 0], 0],
                    [sym("call-void"), "rt_sb_unlock_locks", sym("cur_msg")],
                    [
                        sym("let*"),
                        [
                            [
                                sym("sb_ptr"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632]], 0]
                            ],
                            [sym("is_n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb_ptr")], 2376]],
                            [sym("in_sblim"), sym("i64"), [sym("tc-load"), sym("sb-stack-limit")]],
                            [sym("out_sblim"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb_ptr")], 216]],
                            [sym("mw"), sym("i64"), [sym("val->i64"), sym("cur_msg")]],
                            [sym("mobj"), sym("i64"), [sym("and"), sym("mw"), -8]],
                            [sym("ns0"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                            [sym("ne0"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                            [sym("os0"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                            [sym("oe0"), sym("i64"), [sym("tc-load"), sym("old-end")]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("in_sblim"), 0], [sym("!="), sym("in_sblim"), sym("out_sblim")]],
                            [
                                sym("progn"),
                                [sym("tc-store"), sym("sb-stack-limit"), 0],
                                [sym("sys-void"), sym("munmap"), [sym("-"), sym("in_sblim"), 131072], 16777216]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("ns0"), 0],
                                    [sym("u>="), sym("mobj"), sym("ns0")],
                                    [sym("u<"), sym("mobj"), sym("ne0")]
                                ],
                                [
                                    sym("and"),
                                    [sym("!="), sym("os0"), 0],
                                    [sym("u>="), sym("mobj"), sym("os0")],
                                    [sym("u<"), sym("mobj"), sym("oe0")]
                                ]
                            ],
                            [sym("set!"), sym("cur_msg"), [sym("data"), "rt_d_msg_user"]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("is_n"), 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("j0"),
                                        sym("i64"),
                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_job"]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("j0"), 0],
                                    [
                                        sym("let"),
                                        [
                                            [sym("jn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j0")], 8]],
                                            [
                                                sym("nw"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0]
                                            ],
                                            [sym("done_p"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_done"]]]
                                        ],
                                        [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("j0")], 16, sym("jn")],
                                        [
                                            sym("while"),
                                            [sym("=="), 1, 1],
                                            [
                                                sym("let"),
                                                [[sym("d"), sym("i64"), [sym("load-acq"), sym("i64"), sym("done_p"), 0]]],
                                                [sym("if"), [sym("u>="), sym("d"), sym("nw")], [sym("break")]],
                                                [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l0_done"], 128, sym("d"), 0, 0, 0]
                                            ]
                                        ],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_job"]], 0, 0],
                                        [
                                            sym("let"),
                                            [
                                                [sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j0")], 40]],
                                                [sym("mbytes"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j0")], 48]],
                                                [sym("k"), sym("i64"), 0]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("out_a"), 0],
                                                [
                                                    sym("while"),
                                                    [sym("<"), sym("k"), sym("jn")],
                                                    [
                                                        sym("let"),
                                                        [[sym("e"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("out_a")], sym("k"), 8, 0]]],
                                                        [
                                                            sym("if"),
                                                            [sym("or"), [sym("=="), [sym("and"), sym("e"), 7], 1], [sym("=="), [sym("and"), sym("e"), 7], 3]],
                                                            [sym("call-void"), "rt_w2p_msg_free", [sym("and"), sym("e"), -8]]
                                                        ]
                                                    ],
                                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("mbytes"), 0],
                                                [sym("sys-void"), sym("munmap"), sym("j0"), sym("mbytes")]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("j1"),
                                        sym("i64"),
                                        [sym("xchg"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_job"]], 0, 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("j1"), 0],
                                    [
                                        sym("xchg"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("j1")],
                                        16,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j1")], 8]
                                    ]
                                ],
                                [
                                    sym("while"),
                                    [sym("=="), 1, 1],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("h"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_helpers"]], 0]
                                            ]
                                        ],
                                        [sym("if"), [sym("=="), sym("h"), 0], [sym("break")]],
                                        [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l1_helpers"], 128, sym("h"), 0, 0, 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("j1"), 0],
                                    [
                                        sym("let"),
                                        [
                                            [sym("jn1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j1")], 8]],
                                            [sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j1")], 40]],
                                            [sym("k"), sym("i64"), 0]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("out_a"), 0],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("k"), sym("jn1")],
                                                [
                                                    sym("let"),
                                                    [[sym("e"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("out_a")], sym("k"), 8, 0]]],
                                                    [
                                                        sym("if"),
                                                        [sym("or"), [sym("=="), [sym("and"), sym("e"), 7], 1], [sym("=="), [sym("and"), sym("e"), 7], 3]],
                                                        [sym("call-void"), "rt_w2p_msg_free", [sym("and"), sym("e"), -8]]
                                                    ]
                                                ],
                                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_w2p_pool_exit_steal", sym("sb_ptr")]
                    ]
                ],
                [sym("call-void"), "rt_sb_unlock_locks", sym("cur_msg")],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("node"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("node"), 0], [sym("break")]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 400]],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424]], 0]
                        ],
                        [sym("sys-void"), sym("munmap"), sym("node"), 33554432]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488]], 0, 0],
                [
                    sym("let"),
                    [[sym("sblim"), sym("i64"), [sym("tc-load"), sym("sb-stack-limit")]]],
                    [
                        sym("if"),
                        [sym("!="), sym("sblim"), 0],
                        [
                            sym("progn"),
                            [sym("tc-store"), sym("sb-stack-limit"), 0],
                            [sym("sys-void"), sym("munmap"), [sym("-"), sym("sblim"), 131072], 16777216]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_w2p_actor_reclaim_heap", sym("tc")],
                [sym("call-void"), "rt_sb_longjmp", [None]],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_apply_list_entry",
            None,
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("act"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 264]], 0]
                    ],
                    [sym("sv"), sym("ptr"), [sym("alloca"), 48]]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 344]], 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    8,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 352]], 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    16,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 360]], 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    24,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 376]], 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    32,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 384]], 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("sv"),
                    40,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 392]], 0]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 96, [sym("ptr->i64"), sym("sv")]],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc0"), 63392]],
                    0,
                    [sym("sym-addr"), "rt_w2p_actor_catch"]
                ],
                [sym("tc-store"), sym("sandbox"), 0],
                [
                    sym("let*"),
                    [
                        [sym("fn"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("act")], 80]],
                        [sym("amsg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 88]]
                    ],
                    [sym("store"), sym("val"), [sym("i64->ptr"), sym("act")], 80, [None]],
                    [
                        sym("let"),
                        [[sym("args"), sym("val"), [None]]],
                        [
                            sym("if"),
                            [sym("!="), sym("amsg"), 0],
                            [
                                sym("let-mv"),
                                [[sym("dec"), sym("val")], [sym("ok"), sym("i64")]],
                                [sym("call"), "rt_wire_decode", sym("amsg")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 88, 0],
                                [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                                [sym("if"), [sym("!="), sym("ok"), 0], [sym("set!"), sym("args"), sym("dec")]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("_ign"), sym("val"), [sym("call-rt"), "rt_apply_list", sym("fn"), sym("args")]]],
                            [
                                sym("let*"),
                                [
                                    [sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]],
                                    [
                                        sym("act1"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 264]], 0]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 63392]], 0, 0],
                                [
                                    sym("if"),
                                    [sym("!="), sym("act1"), 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act1")], 96, 0]
                                ],
                                [sym("call-void"), "rt_w2p_actor_reclaim_heap", sym("tc1")]
                            ],
                            [sym("ret"), [None]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pmap_chunk_entry",
            None,
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("self"), sym("val"), [sym("clo-self")]],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("self")], 4]]],
                    [sym("fn"), sym("val"), [sym("load"), sym("val"), sym("sp"), 40]],
                    [sym("v"), sym("val"), [sym("load"), sym("val"), sym("sp"), 48]],
                    [
                        sym("lo"),
                        sym("i64"),
                        [sym("sar"), [sym("val->i64"), [sym("load"), sym("val"), sym("sp"), 56]], 3]
                    ],
                    [
                        sym("hi"),
                        sym("i64"),
                        [sym("sar"), [sym("val->i64"), [sym("load"), sym("val"), sym("sp"), 64]], 3]
                    ],
                    [sym("cnt"), sym("i64"), [sym("-"), sym("hi"), sym("lo")]],
                    [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("cnt")]],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("cnt")],
                    [
                        sym("let*"),
                        [
                            [
                                sym("el"),
                                sym("val"),
                                [
                                    sym("loadx"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                                    [sym("+"), sym("lo"), sym("i")],
                                    8,
                                    16
                                ]
                            ],
                            [sym("res"), sym("val"), [sym("call-clo"), sym("fn"), sym("el")]]
                        ],
                        [
                            sym("call-void"),
                            "rt_rem_slot",
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5], [sym("+"), 16, [sym("*"), sym("i"), 8]]],
                            [sym("val->i64"), sym("res")]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_coll_elem",
            [[sym("coll"), sym("val")], [sym("idx"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("coll")]],
                    [
                        sym("sub"),
                        sym("i64"),
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                    ],
                    [sym("iv"), sym("val"), [sym("fix-word"), [sym("shl"), sym("idx"), 3]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sub"), 104],
                    [
                        sym("ret"),
                        [sym("loadx"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], sym("idx"), 8, 16]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sub"), 136],
                    [sym("ret"), [sym("call"), "rt_b_i64_vec_ref", sym("coll"), sym("iv")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sub"), 56],
                    [sym("ret"), [sym("call"), "rt_b_f64_vec_ref", sym("coll"), sym("iv")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sub"), 88],
                    [sym("ret"), [sym("call"), "rt_b_f32_vec_ref", sym("coll"), sym("iv")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sub"), 184],
                    [sym("ret"), [sym("call"), "rt_b_i32_vec_ref", sym("coll"), sym("iv")]]
                ],
                [sym("ret"), [sym("call"), "rt_b_u8_vec_ref", sym("coll"), sym("iv")]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pfold_chunk_entry",
            None,
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("self"), sym("val"), [sym("clo-self")]],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("self")], 4]]],
                    [sym("map_fn"), sym("val"), [sym("load"), sym("val"), sym("sp"), 40]],
                    [sym("comb"), sym("val"), [sym("load"), sym("val"), sym("sp"), 48]],
                    [sym("acc"), sym("val"), [sym("load"), sym("val"), sym("sp"), 56]],
                    [sym("xs"), sym("val"), [sym("load"), sym("val"), sym("sp"), 64]],
                    [
                        sym("lo"),
                        sym("i64"),
                        [sym("sar"), [sym("val->i64"), [sym("load"), sym("val"), sym("sp"), 72]], 3]
                    ],
                    [
                        sym("hi"),
                        sym("i64"),
                        [sym("sar"), [sym("val->i64"), [sym("load"), sym("val"), sym("sp"), 80]], 3]
                    ],
                    [
                        sym("sub"),
                        sym("i64"),
                        [
                            sym("and"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("xs")], 5]], 0],
                            248
                        ]
                    ],
                    [sym("i"), sym("i64"), sym("lo")]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sub"), 104],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("hi")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("el"),
                                    sym("val"),
                                    [
                                        sym("loadx"),
                                        sym("val"),
                                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("xs")], 5]],
                                        sym("i"),
                                        8,
                                        16
                                    ]
                                ],
                                [sym("mv"), sym("val"), [sym("call-clo"), sym("map_fn"), sym("el")]]
                            ],
                            [sym("set!"), sym("acc"), [sym("call-clo"), sym("comb"), sym("acc"), sym("mv")]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("hi")],
                        [
                            sym("let*"),
                            [
                                [sym("el"), sym("val"), [sym("call"), "rt_w2p_coll_elem", sym("xs"), sym("i")]],
                                [sym("mv"), sym("val"), [sym("call-clo"), sym("map_fn"), sym("el")]]
                            ],
                            [sym("set!"), sym("acc"), [sym("call-clo"), sym("comb"), sym("acc"), sym("mv")]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), sym("acc")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_alloc_vec_nil",
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("or"), [sym("<"), sym("n"), 0], [sym(">"), sym("n"), 33554432]],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("totb"), sym("i64"), [sym("+"), 16, [sym("*"), sym("n"), 8]]],
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                    [sym("i"), sym("i64"), 0]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 104]],
                [sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [sym("storex"), sym("val"), sym("pp"), sym("i"), 8, 16, [None]],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_count_online_cpus",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("fd"),
                        sym("i64"),
                        [sym("sys"), sym("openat"), -100, [sym("val->i64"), [sym("data"), "rt_d_w2p_cpu_online"]], 0, 0]
                    ]
                ],
                [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), 4]],
                [
                    sym("let*"),
                    [
                        [sym("buf"), sym("ptr"), [sym("alloca"), 128]],
                        [sym("nr"), sym("i64"), [sym("sys"), sym("read"), sym("fd"), [sym("ptr->i64"), sym("buf")], 127]]
                    ],
                    [sym("sys-void"), sym("close"), sym("fd")],
                    [sym("if"), [sym("<="), sym("nr"), 0], [sym("ret"), 4]],
                    [
                        sym("let"),
                        [[sym("cnt"), sym("i64"), 0], [sym("i"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("nr")],
                            [
                                sym("let"),
                                [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]]]],
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">="), sym("c"), 48], [sym("<="), sym("c"), 57]],
                                    [
                                        sym("let"),
                                        [[sym("a"), sym("i64"), 0]],
                                        [
                                            sym("while"),
                                            [
                                                sym("and"),
                                                [sym("<"), sym("i"), sym("nr")],
                                                [sym(">="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]], 48],
                                                [sym("<="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]], 57]
                                            ],
                                            [
                                                sym("set!"),
                                                sym("a"),
                                                [
                                                    sym("+"),
                                                    [sym("*"), sym("a"), 10],
                                                    [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]], 48]
                                                ]
                                            ],
                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("<"), sym("i"), sym("nr")],
                                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]], 45]
                                            ],
                                            [
                                                sym("let"),
                                                [[sym("b"), sym("i64"), 0]],
                                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]],
                                                [
                                                    sym("while"),
                                                    [
                                                        sym("and"),
                                                        [sym("<"), sym("i"), sym("nr")],
                                                        [sym(">="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]], 48],
                                                        [sym("<="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]], 57]
                                                    ],
                                                    [
                                                        sym("set!"),
                                                        sym("b"),
                                                        [
                                                            sym("+"),
                                                            [sym("*"), sym("b"), 10],
                                                            [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), sym("i")]], 48]
                                                        ]
                                                    ],
                                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym(">="), sym("b"), sym("a")],
                                                    [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), [sym("+"), [sym("-"), sym("b"), sym("a")], 1]]]
                                                ]
                                            ],
                                            [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]]
                                        ]
                                    ],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ]
                            ]
                        ],
                        [sym("ret"), [sym("if"), [sym(">"), sym("cnt"), 0], sym("cnt"), 4]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_alloc_scratch",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("sc"), sym("i64"), [sym("call"), "rt_perm_alloc", 2128]]],
                [sym("if"), [sym("=="), sym("sc"), 0], [sym("ret"), 0]],
                [
                    sym("let*"),
                    [
                        [sym("semi"), sym("i64"), [sym("call"), "rt_w2p_semi_sz"]],
                        [sym("ssz"), sym("i64"), [sym("if"), [sym("u>"), sym("semi"), 16777216], 16777216, sym("semi")]],
                        [sym("ns"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("ssz"), 3, 34, -1, 0]]
                    ],
                    [sym("if"), [sym("or"), [sym("<="), sym("ns"), 0], [sym("u>"), sym("ns"), -4096]], [sym("ret"), 0]],
                    [
                        sym("let"),
                        [[sym("os"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("ssz"), 3, 34, -1, 0]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("os"), 0], [sym("u>"), sym("os"), -4096]],
                            [sym("progn"), [sym("sys-void"), sym("munmap"), sym("ns"), sym("ssz")], [sym("ret"), 0]]
                        ],
                        [
                            sym("let"),
                            [[sym("rb"), sym("i64"), [sym("sys"), sym("mmap"), 0, 16384, 3, 34, -1, 0]]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("rb"), 0], [sym("u>"), sym("rb"), -4096]],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("munmap"), sym("os"), sym("ssz")],
                                    [sym("sys-void"), sym("munmap"), sym("ns"), sym("ssz")],
                                    [sym("ret"), 0]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("sc")]]],
                                [sym("store"), sym("i64"), sym("sp"), 0, sym("ns")],
                                [sym("store"), sym("i64"), sym("sp"), 8, [sym("+"), sym("ns"), sym("ssz")]],
                                [sym("store"), sym("i64"), sym("sp"), 16, sym("ssz")],
                                [sym("store"), sym("i64"), sym("sp"), 24, sym("os")],
                                [sym("store"), sym("i64"), sym("sp"), 32, [sym("+"), sym("os"), sym("ssz")]],
                                [sym("store"), sym("i64"), sym("sp"), 40, sym("os")],
                                [sym("store"), sym("i64"), sym("sp"), 48, sym("rb")],
                                [sym("store"), sym("i64"), sym("sp"), 56, 2048],
                                [sym("store"), sym("i64"), sym("sp"), 64, sym("ssz")],
                                [sym("store"), sym("i64"), sym("sp"), 72, [sym("+"), sym("sc"), 80]],
                                [sym("ret"), sym("sc")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_reset_scratch",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0], 0],
                    [sym("call-void"), "rt_w2p_sbin_release_all", 0],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]], 0, 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0], 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
                        [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69752]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69760]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69768]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69776]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69784]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69792]], 0, 0]
            ],
            [
                sym("let"),
                [
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]]
                ],
                [sym("hp-set"), sym("ns")],
                [sym("hl-set"), sym("ne")],
                [sym("tc-store"), sym("old-bump"), sym("os")],
                [sym("tc-store"), sym("remset-count"), 0],
                [sym("tc-store"), sym("arena-depth"), 0],
                [sym("tc-store"), sym("arena-base"), 0],
                [sym("tc-store"), sym("mv-count"), 0],
                [sym("tc-store"), sym("mv-marker"), 0],
                [sym("tc-store"), sym("catch-top"), 0],
                [sym("tc-store"), sym("mv-roots"), 0, [None]],
                [sym("tc-store"), sym("mv-roots"), 1, [None]],
                [sym("tc-store"), sym("mv-roots"), 2, [None]],
                [sym("tc-store"), sym("mv-roots"), 3, [None]],
                [sym("tc-store"), sym("root-stash"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_enter_steal",
            [[sym("save_buf"), sym("i64")], [sym("is_nest"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("sc"), sym("i64"), 0], [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                [
                    sym("if"),
                    [sym("=="), sym("is_nest"), 0],
                    [
                        sym("let"),
                        [
                            [
                                sym("sc0"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]], 0]
                            ]
                        ],
                        [sym("set!"), sym("sc"), sym("sc0")],
                        [
                            sym("if"),
                            [sym("=="), sym("sc"), 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("sc"), [sym("call"), "rt_w2p_pool_alloc_scratch"]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sc"), 0],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]]
                                ],
                                [
                                    sym("store-rel"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_scratch"]],
                                    0,
                                    sym("sc")
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("set!"),
                            sym("sc"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69640]], 0]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sc"), 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("sc"), [sym("call"), "rt_w2p_pool_alloc_scratch"]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sc"), 0],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69640]], 0, sym("sc")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("sb"), sym("ptr"), [sym("i64->ptr"), sym("save_buf")]]],
                    [sym("store"), sym("i64"), sym("sb"), 0, [sym("hp-get")]],
                    [sym("store"), sym("i64"), sym("sb"), 8, [sym("hl-get")]],
                    [sym("store"), sym("i64"), sym("sb"), 16, [sym("tc-load"), sym("nursery-start")]],
                    [sym("store"), sym("i64"), sym("sb"), 24, [sym("tc-load"), sym("nursery-end")]],
                    [sym("store"), sym("i64"), sym("sb"), 32, [sym("tc-load"), sym("nursery-size")]],
                    [sym("store"), sym("i64"), sym("sb"), 40, [sym("tc-load"), sym("old-start")]],
                    [sym("store"), sym("i64"), sym("sb"), 48, [sym("tc-load"), sym("old-end")]],
                    [sym("store"), sym("i64"), sym("sb"), 56, [sym("tc-load"), sym("old-bump")]],
                    [sym("store"), sym("i64"), sym("sb"), 64, [sym("tc-load"), sym("old-alt-start")]],
                    [sym("store"), sym("i64"), sym("sb"), 72, [sym("tc-load"), sym("old-alt-end")]],
                    [sym("store"), sym("i64"), sym("sb"), 80, [sym("tc-load"), sym("semi-size")]],
                    [sym("store"), sym("i64"), sym("sb"), 88, [sym("tc-load"), sym("remset-buf")]],
                    [sym("store"), sym("i64"), sym("sb"), 96, [sym("tc-load"), sym("remset-count")]],
                    [sym("store"), sym("i64"), sym("sb"), 104, [sym("tc-load"), sym("remset-cap")]],
                    [sym("store"), sym("i64"), sym("sb"), 112, [sym("tc-load"), sym("arena-base")]],
                    [sym("store"), sym("i64"), sym("sb"), 120, [sym("tc-load"), sym("arena-depth")]],
                    [sym("store"), sym("i64"), sym("sb"), 128, [sym("tc-load"), sym("non-main")]],
                    [sym("store"), sym("val"), sym("sb"), 136, [sym("tc-load"), sym("mv-roots"), 0]],
                    [sym("store"), sym("val"), sym("sb"), 144, [sym("tc-load"), sym("mv-roots"), 1]],
                    [sym("store"), sym("val"), sym("sb"), 152, [sym("tc-load"), sym("mv-roots"), 2]],
                    [sym("store"), sym("val"), sym("sb"), 160, [sym("tc-load"), sym("mv-roots"), 3]],
                    [sym("store"), sym("val"), sym("sb"), 168, [sym("tc-load"), sym("root-stash")]],
                    [sym("store"), sym("i64"), sym("sb"), 176, [sym("tc-load"), sym("catch-top")]],
                    [sym("store"), sym("i64"), sym("sb"), 184, [sym("tc-load"), sym("mv-count")]],
                    [sym("store"), sym("i64"), sym("sb"), 192, [sym("tc-load"), sym("mv-marker")]],
                    [sym("store"), sym("i64"), sym("sb"), 200, sym("sc")],
                    [sym("store"), sym("i64"), sym("sb"), 208, [sym("tc-load"), sym("sandbox")]],
                    [sym("store"), sym("i64"), sym("sb"), 216, [sym("tc-load"), sym("sb-stack-limit")]],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("sb"),
                        224,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632]], 0]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("sb"),
                        232,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 432]], 0]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("sb"),
                        240,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("sb"),
                        248,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69696]], 0]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("sb"),
                        2304,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]], 0]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("sb"),
                        2312,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]], 0]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("sb"),
                        2320,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("sb"),
                        2328,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69752]], 0]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("sb"),
                        2336,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69760]], 0]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("sb"),
                        2344,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69768]], 0]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("sb"),
                        2352,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69776]], 0]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("sb"),
                        2360,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69784]], 0]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("sb"),
                        2368,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69792]], 0]
                    ],
                    [sym("store"), sym("i64"), sym("sb"), 2376, sym("is_nest")],
                    [
                        sym("let"),
                        [[sym("ad"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
                        [
                            sym("if"),
                            [sym(">"), sym("ad"), 0],
                            [
                                sym("let"),
                                [[sym("cad"), sym("i64"), [sym("if"), [sym(">"), sym("ad"), 64], 64, sym("ad")]]],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), sym("save_buf"), 256]],
                                    [sym("i64->ptr"), [sym("+"), sym("tc"), 63424]],
                                    [sym("shl"), sym("cad"), 5]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("scp"), sym("ptr"), [sym("i64->ptr"), sym("sc")]]],
                        [sym("hp-set"), [sym("load"), sym("i64"), sym("scp"), 0]],
                        [sym("hl-set"), [sym("load"), sym("i64"), sym("scp"), 8]],
                        [sym("tc-store"), sym("nursery-start"), [sym("load"), sym("i64"), sym("scp"), 0]],
                        [sym("tc-store"), sym("nursery-end"), [sym("load"), sym("i64"), sym("scp"), 8]],
                        [sym("tc-store"), sym("nursery-size"), [sym("load"), sym("i64"), sym("scp"), 16]],
                        [sym("tc-store"), sym("old-start"), [sym("load"), sym("i64"), sym("scp"), 24]],
                        [sym("tc-store"), sym("old-end"), [sym("load"), sym("i64"), sym("scp"), 32]],
                        [sym("tc-store"), sym("old-bump"), [sym("load"), sym("i64"), sym("scp"), 40]],
                        [sym("tc-store"), sym("old-alt-start"), 0],
                        [sym("tc-store"), sym("old-alt-end"), 0],
                        [sym("tc-store"), sym("remset-buf"), [sym("load"), sym("i64"), sym("scp"), 48]],
                        [sym("tc-store"), sym("remset-count"), 0],
                        [sym("tc-store"), sym("remset-cap"), [sym("load"), sym("i64"), sym("scp"), 56]],
                        [sym("tc-store"), sym("semi-size"), [sym("load"), sym("i64"), sym("scp"), 64]],
                        [sym("tc-store"), sym("arena-base"), 0],
                        [sym("tc-store"), sym("arena-depth"), 0],
                        [sym("tc-store"), sym("non-main"), 2],
                        [sym("tc-store"), sym("sandbox"), 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632]], 0, sym("save_buf")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 432]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69696]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69752]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69760]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69768]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69776]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69784]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69792]], 0, 0],
                        [sym("tc-store"), sym("catch-top"), 0],
                        [sym("tc-store"), sym("mv-count"), 0],
                        [sym("tc-store"), sym("mv-marker"), 0],
                        [sym("tc-store"), sym("mv-roots"), 0, [None]],
                        [sym("tc-store"), sym("mv-roots"), 1, [None]],
                        [sym("tc-store"), sym("mv-roots"), 2, [None]],
                        [sym("tc-store"), sym("mv-roots"), 3, [None]],
                        [sym("tc-store"), sym("root-stash"), [None]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_exit_steal",
            [[sym("save_buf"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("sb"), sym("ptr"), [sym("i64->ptr"), sym("save_buf")]],
                    [sym("sc"), sym("i64"), [sym("load"), sym("i64"), sym("sb"), 200]],
                    [sym("scp"), sym("ptr"), [sym("i64->ptr"), sym("sc")]],
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0], 0],
                    [sym("call-void"), "rt_w2p_sbin_release_all", 1],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]], 0, 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0], 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
                        [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                        [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")]
                    ]
                ],
                [sym("store"), sym("i64"), sym("scp"), 0, [sym("tc-load"), sym("nursery-start")]],
                [sym("store"), sym("i64"), sym("scp"), 8, [sym("tc-load"), sym("nursery-end")]],
                [sym("store"), sym("i64"), sym("scp"), 16, [sym("tc-load"), sym("nursery-size")]],
                [sym("store"), sym("i64"), sym("scp"), 24, [sym("tc-load"), sym("old-start")]],
                [sym("store"), sym("i64"), sym("scp"), 32, [sym("tc-load"), sym("old-end")]],
                [sym("store"), sym("i64"), sym("scp"), 40, [sym("tc-load"), sym("old-start")]],
                [sym("store"), sym("i64"), sym("scp"), 48, [sym("tc-load"), sym("remset-buf")]],
                [sym("store"), sym("i64"), sym("scp"), 56, [sym("tc-load"), sym("remset-cap")]],
                [sym("store"), sym("i64"), sym("scp"), 64, [sym("tc-load"), sym("semi-size")]],
                [
                    sym("let"),
                    [
                        [sym("sa"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                        [sym("se"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("sa"), 0],
                            [sym("u>"), sym("se"), sym("sa")],
                            [sym("!="), sym("sa"), [sym("tc-load"), sym("nursery-start")]],
                            [sym("!="), sym("sa"), [sym("tc-load"), sym("old-start")]]
                        ],
                        [sym("sys-void"), sym("munmap"), sym("sa"), [sym("-"), sym("se"), sym("sa")]]
                    ]
                ],
                [sym("hp-set"), [sym("load"), sym("i64"), sym("sb"), 0]],
                [sym("hl-set"), [sym("load"), sym("i64"), sym("sb"), 8]],
                [sym("tc-store"), sym("nursery-start"), [sym("load"), sym("i64"), sym("sb"), 16]],
                [sym("tc-store"), sym("nursery-end"), [sym("load"), sym("i64"), sym("sb"), 24]],
                [sym("tc-store"), sym("nursery-size"), [sym("load"), sym("i64"), sym("sb"), 32]],
                [sym("tc-store"), sym("old-start"), [sym("load"), sym("i64"), sym("sb"), 40]],
                [sym("tc-store"), sym("old-end"), [sym("load"), sym("i64"), sym("sb"), 48]],
                [sym("tc-store"), sym("old-bump"), [sym("load"), sym("i64"), sym("sb"), 56]],
                [sym("tc-store"), sym("old-alt-start"), [sym("load"), sym("i64"), sym("sb"), 64]],
                [sym("tc-store"), sym("old-alt-end"), [sym("load"), sym("i64"), sym("sb"), 72]],
                [sym("tc-store"), sym("semi-size"), [sym("load"), sym("i64"), sym("sb"), 80]],
                [sym("tc-store"), sym("remset-buf"), [sym("load"), sym("i64"), sym("sb"), 88]],
                [sym("tc-store"), sym("remset-count"), [sym("load"), sym("i64"), sym("sb"), 96]],
                [sym("tc-store"), sym("remset-cap"), [sym("load"), sym("i64"), sym("sb"), 104]],
                [sym("tc-store"), sym("arena-base"), [sym("load"), sym("i64"), sym("sb"), 112]],
                [
                    sym("let"),
                    [[sym("ad"), sym("i64"), [sym("load"), sym("i64"), sym("sb"), 120]]],
                    [sym("tc-store"), sym("arena-depth"), sym("ad")],
                    [
                        sym("if"),
                        [sym(">"), sym("ad"), 0],
                        [
                            sym("let"),
                            [[sym("cad"), sym("i64"), [sym("if"), [sym(">"), sym("ad"), 64], 64, sym("ad")]]],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), sym("tc"), 63424]],
                                [sym("i64->ptr"), [sym("+"), sym("save_buf"), 256]],
                                [sym("shl"), sym("cad"), 5]
                            ]
                        ]
                    ]
                ],
                [sym("tc-store"), sym("non-main"), [sym("load"), sym("i64"), sym("sb"), 128]],
                [sym("tc-store"), sym("mv-roots"), 0, [sym("load"), sym("val"), sym("sb"), 136]],
                [sym("tc-store"), sym("mv-roots"), 1, [sym("load"), sym("val"), sym("sb"), 144]],
                [sym("tc-store"), sym("mv-roots"), 2, [sym("load"), sym("val"), sym("sb"), 152]],
                [sym("tc-store"), sym("mv-roots"), 3, [sym("load"), sym("val"), sym("sb"), 160]],
                [sym("tc-store"), sym("root-stash"), [sym("load"), sym("val"), sym("sb"), 168]],
                [sym("tc-store"), sym("catch-top"), [sym("load"), sym("i64"), sym("sb"), 176]],
                [sym("tc-store"), sym("mv-count"), [sym("load"), sym("i64"), sym("sb"), 184]],
                [sym("tc-store"), sym("mv-marker"), [sym("load"), sym("i64"), sym("sb"), 192]],
                [sym("tc-store"), sym("sandbox"), [sym("load"), sym("i64"), sym("sb"), 208]],
                [sym("tc-store"), sym("sb-stack-limit"), [sym("load"), sym("i64"), sym("sb"), 216]],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 69632]],
                    0,
                    [sym("load"), sym("i64"), sym("sb"), 224]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 432]],
                    0,
                    [sym("load"), sym("i64"), sym("sb"), 232]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]],
                    0,
                    [sym("load"), sym("i64"), sym("sb"), 240]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 69696]],
                    0,
                    [sym("load"), sym("i64"), sym("sb"), 248]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]],
                    0,
                    [sym("load"), sym("i64"), sym("sb"), 2304]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]],
                    0,
                    [sym("load"), sym("i64"), sym("sb"), 2312]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]],
                    0,
                    [sym("load"), sym("i64"), sym("sb"), 2320]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 69752]],
                    0,
                    [sym("load"), sym("i64"), sym("sb"), 2328]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 69760]],
                    0,
                    [sym("load"), sym("i64"), sym("sb"), 2336]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 69768]],
                    0,
                    [sym("load"), sym("i64"), sym("sb"), 2344]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 69776]],
                    0,
                    [sym("load"), sym("i64"), sym("sb"), 2352]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 69784]],
                    0,
                    [sym("load"), sym("i64"), sym("sb"), 2360]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("tc"), 69792]],
                    0,
                    [sym("load"), sym("i64"), sym("sb"), 2368]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_enc_out",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), [sym("and"), sym("w"), 7], 0], [sym("=="), sym("w"), 7]],
                    [sym("ret"), sym("w")]
                ],
                [
                    sym("let-mv"),
                    [[sym("m"), sym("i64")], [sym("st"), sym("i64")]],
                    [sym("call"), "rt_w2p_xfer_pack", sym("v")],
                    [sym("if"), [sym("=="), sym("m"), 0], [sym("call-void"), "rt_w2p_xfer_raise", sym("st")]],
                    [sym("ret"), [sym("or"), sym("m"), 1]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_dec_out",
            [[sym("enc"), sym("i64")], [sym("keep"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("or"), [sym("=="), [sym("and"), sym("enc"), 7], 0], [sym("=="), sym("enc"), 7]],
                [sym("ret"), [sym("i64->val"), sym("enc")]]
            ],
            [
                sym("let*"),
                [
                    [sym("msg"), sym("i64"), [sym("and"), sym("enc"), -8]],
                    [sym("v"), sym("val"), [sym("call"), "rt_w2p_xfer_unpack", sym("msg")]]
                ],
                [sym("if"), [sym("=="), sym("keep"), 0], [sym("call-void"), "rt_w2p_msg_free", sym("msg")]],
                [sym("ret"), sym("v")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_check_traps",
            [
                [sym("out_arr"), sym("i64")],
                [sym("n"), sym("i64")],
                [sym("free_job"), sym("i64")],
                [sym("job"), sym("i64")],
                [sym("lock_addr"), sym("i64")]
            ],
            sym("->"),
            None,
            [
                sym("let"),
                [[sym("i"), sym("i64"), 0], [sym("found"), sym("i64"), -1]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                        sym("let"),
                        [
                            [
                                sym("e"),
                                sym("i64"),
                                [
                                    sym("load-acq"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("out_arr"), [sym("shl"), sym("i"), 3]]],
                                    0
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("e"), 7], 3],
                            [sym("progn"), [sym("set!"), sym("found"), sym("i")], [sym("break")]]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("if"), [sym("<"), sym("found"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [
                            sym("err_enc"),
                            sym("i64"),
                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("out_arr")], sym("found"), 8, 0]
                        ],
                        [sym("j"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), sym("n")],
                        [
                            sym("if"),
                            [sym("!="), sym("j"), sym("found")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("e"),
                                        sym("i64"),
                                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("out_arr")], sym("j"), 8, 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("=="), [sym("and"), sym("e"), 7], 1], [sym("=="), [sym("and"), sym("e"), 7], 3]],
                                    [sym("call-void"), "rt_w2p_msg_free", [sym("and"), sym("e"), -8]]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("free_job"), 0],
                        [
                            sym("sys-void"),
                            sym("munmap"),
                            sym("job"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("lock_addr"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w2p_tc_lock_clr", 12],
                            [sym("call-void"), "rt_spin_unlock", sym("lock_addr")]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("one"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                            [sym("tcr"), sym("i64"), [sym("tc-load"), sym("base")]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("one")], 0, sym("err_enc")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69656]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69664]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69672]], 0, sym("one")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69680]], 0, 1],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcr"), 69688]], 0, 0]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("err_msg"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", sym("err_enc"), 0]],
                            [sym("_clr"), sym("i64"), [sym("call"), "rt_w2p_pool_rec_clear"]],
                            [
                                sym("emsg"),
                                sym("val"),
                                [
                                    sym("if"),
                                    [sym("=="), [sym("and"), [sym("val->i64"), sym("err_msg")], 7], 2],
                                    sym("err_msg"),
                                    [sym("call"), "rt_b_format_sexp", sym("err_msg")]
                                ]
                            ],
                            [sym("av"), sym("ptr"), [sym("alloca"), 8]]
                        ],
                        [sym("store"), sym("val"), sym("av"), 0, sym("emsg")],
                        [sym("call-void"), "rt_b_error", 1, sym("av")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_rec_clear",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69656]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69664]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69672]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69680]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69688]], 0, 0],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_prep_job",
            [[sym("kind"), sym("i64")], [sym("n"), sym("i64")], [sym("lock_to_unlk"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("j"), sym("i64"), 0],
                    [sym("in_a"), sym("i64"), 0],
                    [sym("out_a"), sym("i64"), 0],
                    [sym("mbytes"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("<="), sym("n"), 126],
                    [
                        sym("progn"),
                        [sym("set!"), sym("j"), [sym("sym-addr"), "rt_pool_l0_inline_job"]],
                        [sym("set!"), sym("in_a"), [sym("+"), sym("j"), 64]],
                        [sym("set!"), sym("out_a"), [sym("+"), sym("j"), 1088]]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [sym("u>"), sym("n"), 1048576],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("!="), sym("lock_to_unlk"), 0],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                                        [sym("call-void"), "rt_spin_unlock", sym("lock_to_unlk")]
                                    ]
                                ],
                                [sym("call-void"), "rt_prim_oob"],
                                [sym("ret"), 0]
                            ]
                        ],
                        [sym("set!"), sym("mbytes"), [sym("and"), [sym("+"), [sym("shl"), sym("n"), 4], 4159], -4096]],
                        [sym("set!"), sym("j"), [sym("sys"), sym("mmap"), 0, sym("mbytes"), 3, 34, -1, 0]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("j"), 0], [sym("u>"), sym("j"), -4096]],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("!="), sym("lock_to_unlk"), 0],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                                        [sym("call-void"), "rt_spin_unlock", sym("lock_to_unlk")]
                                    ]
                                ],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                                [sym("ret"), 0]
                            ]
                        ],
                        [sym("set!"), sym("in_a"), [sym("+"), sym("j"), 64]],
                        [sym("set!"), sym("out_a"), [sym("+"), sym("in_a"), [sym("shl"), sym("n"), 3]]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("jp"), sym("ptr"), [sym("i64->ptr"), sym("j")]]],
                    [sym("store"), sym("i64"), sym("jp"), 0, sym("kind")],
                    [sym("store"), sym("i64"), sym("jp"), 8, sym("n")],
                    [sym("store"), sym("i64"), sym("jp"), 16, 0],
                    [sym("store"), sym("i64"), sym("jp"), 24, 0],
                    [sym("store"), sym("i64"), sym("jp"), 32, sym("in_a")],
                    [sym("store"), sym("i64"), sym("jp"), 40, sym("out_a")],
                    [sym("store"), sym("i64"), sym("jp"), 48, sym("mbytes")],
                    [sym("store"), sym("val"), sym("jp"), 56, [None]],
                    [
                        sym("memset"),
                        [sym("i64->ptr"), sym("out_a")],
                        [sym("trunc"), sym("i8"), 0],
                        [sym("shl"), sym("n"), 3]
                    ],
                    [sym("ret"), sym("j")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_enc_entry",
            None,
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("self"), sym("val"), [sym("clo-self")]],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("self")], 4]]],
                    [sym("payload"), sym("val"), [sym("load"), sym("val"), sym("sp"), 40]],
                    [
                        sym("is_err"),
                        sym("i64"),
                        [sym("sar"), [sym("val->i64"), [sym("load"), sym("val"), sym("sp"), 48]], 3]
                    ],
                    [sym("enc_box"), sym("val"), [sym("load"), sym("val"), sym("sp"), 56]],
                    [sym("enc"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("is_err"), 0],
                    [sym("set!"), sym("enc"), [sym("call"), "rt_w2p_pool_enc_out", sym("payload")]],
                    [
                        sym("let-mv"),
                        [[sym("e"), sym("i64")], [sym("eok"), sym("i64")]],
                        [sym("call"), "rt_w2p_pool_try_enc", sym("payload"), 1],
                        [sym("set!"), sym("enc"), sym("e")]
                    ]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("enc_box")], 5]],
                    16,
                    sym("enc")
                ],
                [sym("ret"), [sym("true")]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_is_ok_sym",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 3], [sym("ret"), 0]],
                [
                    sym("let*"),
                    [
                        [sym("sn"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 3]], 8]],
                        [sym("sw"), sym("i64"), [sym("val->i64"), sym("sn")]]
                    ],
                    [sym("if"), [sym("!="), [sym("and"), sym("sw"), 7], 2], [sym("ret"), 0]],
                    [
                        sym("let"),
                        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("sw"), 2]]]],
                        [sym("if"), [sym("!="), [sym("load"), sym("i64"), sym("sp"), 8], 2], [sym("ret"), 0]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), 16]], 111],
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), 17]], 107]
                            ],
                            [sym("ret"), 1],
                            [sym("ret"), 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_try_enc",
            [[sym("payload"), sym("val")], [sym("is_err"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64")],
            [
                sym("if"),
                [sym("=="), sym("is_err"), 0],
                [
                    sym("let"),
                    [[sym("pw"), sym("i64"), [sym("val->i64"), sym("payload")]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), [sym("and"), sym("pw"), 7], 0], [sym("=="), sym("pw"), 7]],
                        [sym("ret"), sym("pw"), 1]
                    ]
                ]
            ],
            [
                sym("let-mv"),
                [[sym("msg"), sym("i64")], [sym("st"), sym("i64")]],
                [sym("call"), "rt_w2p_xfer_pack", sym("payload")],
                [
                    sym("if"),
                    [sym("!="), sym("msg"), 0],
                    [sym("ret"), [sym("or"), sym("msg"), [sym("if"), [sym("=="), sym("is_err"), 0], 1, 3]], 1]
                ],
                [sym("if"), [sym("=="), sym("st"), 2], [sym("ret"), 3, 0]],
                [
                    sym("let"),
                    [[sym("why"), sym("val"), [sym("call"), "rt_w2p_xfer_fail_msg", sym("st")]]],
                    [
                        sym("let-mv"),
                        [[sym("fmsg"), sym("i64")], [sym("fst"), sym("i64")]],
                        [sym("call"), "rt_w2p_xfer_pack", sym("why")],
                        [sym("ret"), [sym("or"), sym("fmsg"), 3], 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pool_exec_task",
            [[sym("job"), sym("i64")], [sym("idx"), sym("i64")]],
            sym("->"),
            None,
            [
                sym("let*"),
                [
                    [sym("jp"), sym("ptr"), [sym("i64->ptr"), sym("job")]],
                    [sym("kind"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 0]],
                    [sym("in_a"), sym("i64"), [sym("load"), sym("i64"), sym("jp"), 32]],
                    [sym("wclo"), sym("val"), [None]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("kind"), 0],
                    [
                        sym("let"),
                        [
                            [sym("fn"), sym("val"), [sym("load"), sym("val"), sym("jp"), 56]],
                            [
                                sym("el"),
                                sym("val"),
                                [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("in_a")], sym("idx"), 8, 0]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("wclo"),
                            [sym("call"), "rt_alloc_clo", [sym("sym-addr"), "rt_w2p_apply1_entry"], 0, 2, [None]]
                        ],
                        [
                            sym("store"),
                            sym("val"),
                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4]],
                            40,
                            sym("fn")
                        ],
                        [
                            sym("store"),
                            sym("val"),
                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4]],
                            48,
                            sym("el")
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("kind"), 1],
                        [
                            sym("set!"),
                            sym("wclo"),
                            [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("in_a")], sym("idx"), 8, 0]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("kind"), 3],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("bounds"),
                                        sym("i64"),
                                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("in_a")], sym("idx"), 8, 0]
                                    ],
                                    [sym("lo"), sym("i64"), [sym("shr"), sym("bounds"), 32]],
                                    [sym("hi"), sym("i64"), [sym("and"), sym("bounds"), 4294967295]],
                                    [sym("fn"), sym("val"), [sym("load"), sym("val"), sym("jp"), 56]],
                                    [sym("vv"), sym("val"), [sym("load"), sym("val"), sym("jp"), 24]]
                                ],
                                [
                                    sym("set!"),
                                    sym("wclo"),
                                    [sym("call"), "rt_alloc_clo", [sym("sym-addr"), "rt_w2p_pmap_chunk_entry"], 0, 4, [None]]
                                ],
                                [
                                    sym("store"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4]],
                                    40,
                                    sym("fn")
                                ],
                                [
                                    sym("store"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4]],
                                    48,
                                    sym("vv")
                                ],
                                [
                                    sym("store"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4]],
                                    56,
                                    [sym("fix-word"), [sym("shl"), sym("lo"), 3]]
                                ],
                                [
                                    sym("store"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4]],
                                    64,
                                    [sym("fix-word"), [sym("shl"), sym("hi"), 3]]
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("bounds"),
                                        sym("i64"),
                                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("in_a")], sym("idx"), 8, 0]
                                    ],
                                    [sym("lo"), sym("i64"), [sym("shr"), sym("bounds"), 32]],
                                    [sym("hi"), sym("i64"), [sym("and"), sym("bounds"), 4294967295]],
                                    [sym("mfn"), sym("val"), [sym("load"), sym("val"), sym("jp"), 56]],
                                    [sym("ctxp"), sym("ptr"), [sym("i64->ptr"), [sym("load"), sym("i64"), sym("jp"), 24]]],
                                    [sym("xs"), sym("val"), [sym("load"), sym("val"), sym("ctxp"), 0]],
                                    [sym("comb"), sym("val"), [sym("load"), sym("val"), sym("ctxp"), 8]],
                                    [sym("init_v"), sym("val"), [sym("load"), sym("val"), sym("ctxp"), 16]]
                                ],
                                [
                                    sym("set!"),
                                    sym("wclo"),
                                    [sym("call"), "rt_alloc_clo", [sym("sym-addr"), "rt_w2p_pfold_chunk_entry"], 0, 6, [None]]
                                ],
                                [
                                    sym("store"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4]],
                                    40,
                                    sym("mfn")
                                ],
                                [
                                    sym("store"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4]],
                                    48,
                                    sym("comb")
                                ],
                                [
                                    sym("store"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4]],
                                    56,
                                    sym("init_v")
                                ],
                                [
                                    sym("store"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4]],
                                    64,
                                    sym("xs")
                                ],
                                [
                                    sym("store"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4]],
                                    72,
                                    [sym("fix-word"), [sym("shl"), sym("lo"), 3]]
                                ],
                                [
                                    sym("store"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4]],
                                    80,
                                    [sym("fix-word"), [sym("shl"), sym("hi"), 3]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("res"), sym("val"), [sym("call-rt"), "rt_b_xa_try", sym("wclo")]],
                        [sym("rp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("res")], 5]]],
                        [sym("tag"), sym("val"), [sym("load"), sym("val"), sym("rp"), 16]],
                        [sym("payload"), sym("val"), [sym("load"), sym("val"), sym("rp"), 24]],
                        [
                            sym("is_err"),
                            sym("i64"),
                            [sym("if"), [sym("!="), [sym("call"), "rt_w2p_is_ok_sym", sym("tag")], 0], 0, 1]
                        ],
                        [sym("pw"), sym("i64"), [sym("val->i64"), sym("payload")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), sym("is_err"), 0],
                            [sym("or"), [sym("=="), [sym("and"), sym("pw"), 7], 0], [sym("=="), sym("pw"), 7]]
                        ],
                        [
                            sym("let"),
                            [[sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40]]],
                            [
                                sym("store-rel"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("out_a"), [sym("shl"), sym("idx"), 3]]],
                                0,
                                sym("pw")
                            ],
                            [sym("call-void"), "rt_w2p_pool_reset_scratch"]
                        ],
                        [
                            sym("let-mv"),
                            [[sym("enc"), sym("i64")], [sym("eok"), sym("i64")]],
                            [sym("call"), "rt_w2p_pool_try_enc", sym("payload"), sym("is_err")],
                            [
                                sym("let"),
                                [[sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40]]],
                                [
                                    sym("store-rel"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("out_a"), [sym("shl"), sym("idx"), 3]]],
                                    0,
                                    sym("enc")
                                ]
                            ],
                            [sym("call-void"), "rt_w2p_pool_reset_scratch"]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_fut_release_blk",
            [[sym("blk"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("<="), sym("blk"), 2], [sym("ret")]],
            [
                sym("let"),
                [
                    [
                        sym("old"),
                        sym("i64"),
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 56]], 0, -1]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("old"), 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("enc"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 40]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), [sym("and"), sym("enc"), 7], 0], [sym("!="), sym("enc"), 7]],
                            [sym("call-void"), "rt_w2p_msg_free", [sym("and"), sym("enc"), -8]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 8, 4096],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 16, 0],
                        [sym("call-void"), "rt_w2p_msg_free", sym("blk")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_fut_build_clo",
            [[sym("blk"), sym("i64")], [sym("clear_env_first"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("blk")]],
                    [
                        sym("env_msg"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("clear_env_first"), 0],
                            [sym("xchg"), sym("i64"), sym("bp"), 32, 0],
                            [sym("load"), sym("i64"), sym("bp"), 32]
                        ]
                    ],
                    [sym("env_lst"), sym("val"), [None]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("env_msg"), 0],
                    [
                        sym("let"),
                        [[sym("ev"), sym("val"), [sym("call"), "rt_w2p_xfer_unpack", sym("env_msg")]]],
                        [
                            sym("if"),
                            [sym("=="), sym("clear_env_first"), 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 32, 0]
                        ],
                        [sym("call-void"), "rt_w2p_msg_free", sym("env_msg")],
                        [sym("set!"), sym("env_lst"), sym("ev")]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("bp2"), sym("ptr"), [sym("i64->ptr"), sym("blk")]],
                        [sym("fn_p"), sym("i64"), [sym("load"), sym("i64"), sym("bp2"), 8]],
                        [sym("ar"), sym("i64"), [sym("load"), sym("i64"), sym("bp2"), 16]],
                        [sym("nenv"), sym("i64"), [sym("load"), sym("i64"), sym("bp2"), 24]],
                        [
                            sym("sv"),
                            sym("val"),
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), [sym("val->i64"), sym("env_lst")], 7], 1],
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("env_lst")], 1]], 8],
                                [None]
                            ]
                        ],
                        [
                            sym("clo"),
                            sym("val"),
                            [sym("call"), "rt_alloc_clo", sym("fn_p"), sym("ar"), sym("nenv"), sym("sv")]
                        ],
                        [
                            sym("cur"),
                            sym("val"),
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), [sym("val->i64"), sym("env_lst")], 7], 1],
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("env_lst")], 1]], 16],
                                [None]
                            ]
                        ],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("nenv")],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("ev"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                                    ],
                                    [
                                        sym("nx"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                                    ]
                                ],
                                [
                                    sym("call-void"),
                                    "rt_rem_slot",
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("clo")], 4], [sym("+"), 40, [sym("*"), sym("i"), 8]]],
                                    [sym("val->i64"), sym("ev")]
                                ],
                                [sym("set!"), sym("cur"), sym("nx")]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("ret"), sym("clo")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_fut_run_entry",
            None,
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("self"), sym("val"), [sym("clo-self")]],
                    [
                        sym("blk"),
                        sym("i64"),
                        [
                            sym("val->i64"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("self")], 4]], 40]
                        ]
                    ],
                    [sym("clo"), sym("val"), [sym("call"), "rt_w2p_fut_build_clo", sym("blk"), 0]]
                ],
                [sym("ret"), [sym("call-rt"), "rt_call_clo", sym("clo"), 0, 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_pool_exec_future",
            [[sym("blk"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [
                        sym("wclo"),
                        sym("val"),
                        [sym("call"), "rt_alloc_clo", [sym("sym-addr"), "rt_w2p_fut_run_entry"], 0, 1, [None]]
                    ]
                ],
                [
                    sym("store"),
                    sym("val"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("wclo")], 4]],
                    40,
                    [sym("i64->val"), sym("blk")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("res"), sym("val"), [sym("call-rt"), "rt_b_xa_try", sym("wclo")]],
                        [sym("left"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("blk")], 32, 0]]
                    ],
                    [sym("if"), [sym("!="), sym("left"), 0], [sym("call-void"), "rt_w2p_msg_free", sym("left")]],
                    [
                        sym("let*"),
                        [
                            [sym("rp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("res")], 5]]],
                            [sym("tag"), sym("val"), [sym("load"), sym("val"), sym("rp"), 16]],
                            [sym("payload"), sym("val"), [sym("load"), sym("val"), sym("rp"), 24]],
                            [
                                sym("is_err"),
                                sym("i64"),
                                [sym("if"), [sym("!="), [sym("call"), "rt_w2p_is_ok_sym", sym("tag")], 0], 0, 1]
                            ]
                        ],
                        [
                            sym("let-mv"),
                            [[sym("enc"), sym("i64")], [sym("eok"), sym("i64")]],
                            [sym("call"), "rt_w2p_pool_try_enc", sym("payload"), sym("is_err")],
                            [
                                sym("if"),
                                [sym("and"), [sym("=="), sym("is_err"), 0], [sym("!="), sym("eok"), 0]],
                                [
                                    sym("progn"),
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40, sym("enc")],
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0, 2],
                                    [sym("sys-void"), sym("futex"), sym("blk"), 129, 2147483647, 0, 0, 0],
                                    [sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")],
                                    [sym("ret"), sym("payload")]
                                ],
                                [
                                    sym("progn"),
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40, sym("enc")],
                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0, 3],
                                    [sym("sys-void"), sym("futex"), sym("blk"), 129, 2147483647, 0, 0, 0],
                                    [sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")],
                                    [sym("ret"), sym("payload")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_exec_future_inline_try",
            [[sym("blk"), sym("i64")], [sym("prev_blk"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("clo"), sym("val"), [sym("call"), "rt_w2p_fut_build_clo", sym("blk"), 0]],
                    [sym("payload"), sym("val"), [sym("call"), "rt_call_clo_task", sym("clo"), 0, 0]]
                ],
                [
                    sym("let-mv"),
                    [[sym("enc"), sym("i64")], [sym("eok"), sym("i64")]],
                    [sym("call"), "rt_w2p_pool_try_enc", sym("payload"), 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69696]],
                        0,
                        sym("prev_blk")
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 72, 0],
                    [
                        sym("if"),
                        [sym("!="), sym("eok"), 0],
                        [
                            sym("progn"),
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40, sym("enc")],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0, 2],
                            [sym("sys-void"), sym("futex"), sym("blk"), 129, 2147483647, 0, 0, 0],
                            [sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")],
                            [sym("ret"), sym("payload")]
                        ],
                        [
                            sym("progn"),
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40, sym("enc")],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0, 3],
                            [sym("sys-void"), sym("futex"), sym("blk"), 129, 2147483647, 0, 0, 0],
                            [sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")],
                            [sym("ret"), sym("payload")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pool_worker_entry",
            [[sym("arg"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("l0_gen_seen"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("l0_gen"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_gen"]], 0]
                            ],
                            [sym("did_work"), sym("i64"), 0]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("l0_gen"), sym("l0_gen_seen")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("j0"),
                                        sym("i64"),
                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_job"]], 0]
                                    ]
                                ],
                                [sym("set!"), sym("l0_gen_seen"), sym("l0_gen")],
                                [
                                    sym("if"),
                                    [sym("!="), sym("j0"), 0],
                                    [
                                        sym("let"),
                                        [[sym("jn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j0")], 8]]],
                                        [
                                            sym("while"),
                                            [sym("=="), 1, 1],
                                            [
                                                sym("let"),
                                                [[sym("idx"), sym("i64"), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("j0")], 16, 1]]],
                                                [sym("if"), [sym("u>="), sym("idx"), sym("jn")], [sym("break")]],
                                                [sym("call-void"), "rt_pool_exec_task", sym("j0"), sym("idx")],
                                                [sym("set!"), sym("did_work"), 1]
                                            ]
                                        ],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("done_p"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_done"]]],
                                                [sym("prev"), sym("i64"), [sym("xadd"), sym("i64"), sym("done_p"), 0, 1]]
                                            ],
                                            [
                                                sym("if"),
                                                [
                                                    sym("u>="),
                                                    [sym("+"), sym("prev"), 1],
                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0]
                                                ],
                                                [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l0_done"], 129, 2147483647, 0, 0, 0]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("j1"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_job"]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("j1"), 0],
                                [
                                    sym("progn"),
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_helpers"]], 0, 1],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("j1b"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_job"]], 0]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("j1b"), 0],
                                            [
                                                sym("let"),
                                                [[sym("jn1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("j1b")], 8]]],
                                                [
                                                    sym("while"),
                                                    [sym("=="), 1, 1],
                                                    [
                                                        sym("let"),
                                                        [[sym("idx"), sym("i64"), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("j1b")], 16, 1]]],
                                                        [sym("if"), [sym("u>="), sym("idx"), sym("jn1")], [sym("break")]],
                                                        [sym("call-void"), "rt_pool_exec_task", sym("j1b"), sym("idx")],
                                                        [sym("set!"), sym("did_work"), 1],
                                                        [
                                                            sym("let"),
                                                            [
                                                                [
                                                                    sym("p1"),
                                                                    sym("i64"),
                                                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_done"]], 0, 1]
                                                                ]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [sym("u>="), [sym("+"), sym("p1"), 1], sym("jn1")],
                                                                [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l1_done"], 129, 2147483647, 0, 0, 0]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("hp"),
                                                sym("i64"),
                                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_helpers"]], 0, -1]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("hp"), 1],
                                            [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l1_helpers"], 129, 2147483647, 0, 0, 0]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("ring"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_ring"]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("ring"), 0],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("hd"),
                                            sym("i64"),
                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_head"]], 0]
                                        ],
                                        [
                                            sym("tl"),
                                            sym("i64"),
                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_tail"]], 0]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("hd"), sym("tl")],
                                        [
                                            sym("let"),
                                            [[sym("flk"), sym("i64"), [sym("sym-addr"), "rt_pool_fut_lock"]], [sym("blk"), sym("i64"), 0]],
                                            [sym("call-void"), "rt_spin_lock", sym("flk")],
                                            [sym("call-void"), "rt_w2p_tc_lock_set", 32],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("hd2"),
                                                        sym("i64"),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_head"]], 0]
                                                    ],
                                                    [
                                                        sym("tl2"),
                                                        sym("i64"),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_tail"]], 0]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("hd2"), sym("tl2")],
                                                    [
                                                        sym("progn"),
                                                        [
                                                            sym("set!"),
                                                            sym("blk"),
                                                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("ring")], [sym("and"), sym("hd2"), 255], 8, 0]
                                                        ],
                                                        [
                                                            sym("store-rel"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_head"]],
                                                            0,
                                                            [sym("+"), sym("hd2"), 1]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [sym("call-void"), "rt_w2p_tc_lock_clr", 32],
                                            [sym("call-void"), "rt_spin_unlock", sym("flk")],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("blk"), 0],
                                                [
                                                    sym("let-mv"),
                                                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                                    [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0, 0, 1],
                                                    [
                                                        sym("if"),
                                                        sym("ok"),
                                                        [
                                                            sym("progn"),
                                                            [sym("call"), "rt_pool_exec_future", sym("blk")],
                                                            [sym("call-void"), "rt_w2p_pool_reset_scratch"],
                                                            [sym("set!"), sym("did_work"), 1]
                                                        ],
                                                        [sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("did_work"), 0],
                            [
                                sym("let"),
                                [[sym("sp"), sym("i64"), 0], [sym("got_w"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("sp"), 64],
                                    [
                                        sym("if"),
                                        [
                                            sym("!="),
                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_gen"]], 0],
                                            sym("l0_gen_seen")
                                        ],
                                        [sym("progn"), [sym("set!"), sym("got_w"), 1], [sym("break")]]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("!="),
                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_job"]], 0],
                                            0
                                        ],
                                        [sym("progn"), [sym("set!"), sym("got_w"), 1], [sym("break")]]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("r2"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_ring"]], 0]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("r2"), 0],
                                                [
                                                    sym("!="),
                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_head"]], 0],
                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_tail"]], 0]
                                                ]
                                            ],
                                            [sym("progn"), [sym("set!"), sym("got_w"), 1], [sym("break")]]
                                        ]
                                    ],
                                    [sym("spin-hint")],
                                    [sym("set!"), sym("sp"), [sym("+"), sym("sp"), 1]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("got_w"), 0],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("ws2"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [
                                                    sym("=="),
                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_gen"]], 0],
                                                    sym("l0_gen_seen")
                                                ],
                                                [
                                                    sym("=="),
                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_job"]], 0],
                                                    0
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("r3"),
                                                        sym("i64"),
                                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_ring"]], 0]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("or"),
                                                        [sym("=="), sym("r3"), 0],
                                                        [
                                                            sym("=="),
                                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_head"]], 0],
                                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_tail"]], 0]
                                                        ]
                                                    ],
                                                    [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 128, sym("ws2"), 0, 0, 0]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pool_ensure_init",
            None,
            sym("->"),
            None,
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0],
                    0
                ],
                [sym("ret")]
            ],
            [
                sym("let"),
                [[sym("plk"), sym("i64"), [sym("sym-addr"), "rt_pool_lock"]]],
                [sym("call-void"), "rt_spin_lock", sym("plk")],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0],
                        0
                    ],
                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("plk")], [sym("ret")]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("ncpu"), sym("i64"), [sym("call"), "rt_w2p_count_online_cpus"]],
                        [sym("nw0"), sym("i64"), [sym("if"), [sym("<="), sym("ncpu"), 1], 1, [sym("-"), sym("ncpu"), 1]]],
                        [sym("nw"), sym("i64"), [sym("if"), [sym(">"), sym("nw0"), 7], 7, sym("nw0")]],
                        [sym("semi"), sym("i64"), [sym("call"), "rt_w2p_semi_sz"]],
                        [sym("wsz"), sym("i64"), [sym("if"), [sym("u>"), sym("semi"), 16777216], 16777216, sym("semi")]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]],
                        0,
                        sym("nw")
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("nw")],
                        [
                            sym("let"),
                            [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0, 2097152, 3, 34, -1, 0]]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("stk"), 0], [sym("u>"), sym("stk"), -4096]],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_spin_unlock", sym("plk")],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                                    [sym("ret")]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("<"), [sym("sys"), sym("mprotect"), sym("stk"), 4096, 0], 0],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                    [sym("call-void"), "rt_spin_unlock", sym("plk")],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                                    [sym("ret")]
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("lid"), sym("i64"), [sym("call"), "rt_w2p_alloc_local_id"]],
                                    [
                                        sym("tc"),
                                        sym("i64"),
                                        [
                                            sym("call"),
                                            "rt_w2p_alloc_thread_tc",
                                            sym("lid"),
                                            2,
                                            sym("wsz"),
                                            [sym("+"), sym("stk"), 131072],
                                            0,
                                            0,
                                            0
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("tc"), 0],
                                    [
                                        sym("progn"),
                                        [sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                        [sym("call-void"), "rt_spin_unlock", sym("plk")],
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                                        [sym("ret")]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("tid"),
                                            sym("i64"),
                                            [
                                                sym("call"),
                                                "rt_clone_thread",
                                                [sym("sym-addr"), "rt_pool_worker_entry"],
                                                0,
                                                [sym("+"), sym("stk"), 2097136],
                                                sym("tc")
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("tid"), 0],
                                        [
                                            sym("progn"),
                                            [
                                                sym("let"),
                                                [
                                                    [sym("ns0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16]],
                                                    [sym("nsz0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 32]],
                                                    [sym("os0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 40]],
                                                    [sym("oe0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 48]],
                                                    [sym("rb0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 120]],
                                                    [sym("rc0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 136]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym("!="), sym("ns0"), 0], [sym(">"), sym("nsz0"), 0]],
                                                    [sym("sys-void"), sym("munmap"), sym("ns0"), sym("nsz0")]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym("!="), sym("os0"), 0], [sym("u>"), sym("oe0"), sym("os0")]],
                                                    [sym("sys-void"), sym("munmap"), sym("os0"), [sym("-"), sym("oe0"), sym("os0")]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym("!="), sym("rb0"), 0], [sym(">"), sym("rc0"), 0]],
                                                    [sym("sys-void"), sym("munmap"), sym("rb0"), [sym("shl"), sym("rc0"), 3]]
                                                ]
                                            ],
                                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                            [sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                            [sym("call-void"), "rt_spin_unlock", sym("plk")],
                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                                            [sym("ret")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_inited"]], 0, 1],
                    [sym("call-void"), "rt_spin_unlock", sym("plk")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_pool_run_l0",
            [[sym("job"), sym("i64")]],
            sym("->"),
            None,
            [
                sym("let"),
                [
                    [sym("save_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2560]]],
                    [sym("jn"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 8]]
                ],
                [sym("call-void"), "rt_w2p_pool_enter_steal", sym("save_buf"), 0],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_done"]], 0, 0],
                [
                    sym("store-rel"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_job"]],
                    0,
                    sym("job")
                ],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_gen"]], 0, 1],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0, 1],
                [
                    sym("sys-void"),
                    sym("futex"),
                    [sym("sym-addr"), "rt_pool_wake_seq"],
                    129,
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0],
                    0,
                    0,
                    0
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [[sym("idx"), sym("i64"), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 1]]],
                        [sym("if"), [sym("u>="), sym("idx"), sym("jn")], [sym("break")]],
                        [sym("call-void"), "rt_pool_exec_task", sym("job"), sym("idx")]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("nw"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0]
                        ],
                        [sym("done_p"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_done"]]],
                        [sym("sp"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("sp"), 64],
                        [
                            sym("if"),
                            [sym("u>="), [sym("load-acq"), sym("i64"), sym("done_p"), 0], sym("nw")],
                            [sym("break")]
                        ],
                        [sym("spin-hint")],
                        [sym("set!"), sym("sp"), [sym("+"), sym("sp"), 1]]
                    ],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [
                            sym("let"),
                            [[sym("d"), sym("i64"), [sym("load-acq"), sym("i64"), sym("done_p"), 0]]],
                            [sym("if"), [sym("u>="), sym("d"), sym("nw")], [sym("break")]],
                            [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l0_done"], 128, sym("d"), 0, 0, 0]
                        ]
                    ]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_job"]], 0, 0],
                [sym("call-void"), "rt_w2p_pool_exit_steal", sym("save_buf")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_pmap",
            [[sym("fn"), sym("val")], [sym("xs"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("progn"), [sym("call-void"), "rt_sb_cap_err"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fn")], 7], 4],
                [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [None]]]
            ],
            [sym("if"), [sym("=="), [sym("val->i64"), sym("xs")], 7], [sym("ret"), [None]]],
            [
                sym("let"),
                [[sym("cur"), sym("val"), sym("xs")], [sym("cnt"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("!="), [sym("val->i64"), sym("cur")], 7],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                        [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [None]]]
                    ],
                    [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]],
                    [
                        sym("set!"),
                        sym("cur"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("cnt"), 1],
                    [
                        sym("let*"),
                        [
                            [
                                sym("el"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("xs")], 1]], 8]
                            ],
                            [sym("av"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1]]
                        ],
                        [
                            sym("call-void"),
                            "rt_rem_slot",
                            [sym("+"), [sym("-"), [sym("val->i64"), sym("av")], 5], 16],
                            [sym("val->i64"), sym("el")]
                        ],
                        [
                            sym("let"),
                            [[sym("r"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                            [sym("ret"), [sym("call"), "rt_b_cons", sym("r"), [None]]]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("use_pool"), sym("i64"), 0], [sym("l0lk"), sym("i64"), [sym("sym-addr"), "rt_pool_l0_lock"]]],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), [sym("tc-load"), sym("non-main")], 2],
                            [sym("=="), [sym("call"), "rt_w2p_in_jit_call_p"], 0]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w2p_enter_multicore"],
                            [sym("call-void"), "rt_pool_ensure_init"],
                            [
                                sym("let-mv"),
                                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                                [
                                    sym("if"),
                                    sym("ok"),
                                    [sym("progn"), [sym("call-void"), "rt_w2p_tc_lock_set", 4], [sym("set!"), sym("use_pool"), 1]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("use_pool"), 0],
                        [
                            sym("let*"),
                            [
                                [sym("job"), sym("i64"), [sym("call"), "rt_w2p_pool_prep_job", 0, sym("cnt"), sym("l0lk")]],
                                [sym("in_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32]],
                                [sym("c2"), sym("val"), sym("xs")],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [sym("store"), sym("val"), [sym("i64->ptr"), sym("job")], 56, sym("fn")],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("cnt")],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("hd"),
                                            sym("val"),
                                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1]], 8]
                                        ],
                                        [
                                            sym("tl"),
                                            sym("val"),
                                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1]], 16]
                                        ]
                                    ],
                                    [sym("storex"), sym("val"), [sym("i64->ptr"), sym("in_a")], sym("i"), 8, 0, sym("hd")],
                                    [sym("set!"), sym("c2"), sym("tl")],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ]
                            ],
                            [sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                            [
                                sym("let*"),
                                [
                                    [sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40]],
                                    [sym("mbytes"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48]],
                                    [sym("local_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1008]]],
                                    [sym("res_arr"), sym("i64"), sym("out_a")]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("mbytes"), 0],
                                    [
                                        sym("progn"),
                                        [
                                            sym("memcpy"),
                                            [sym("i64->ptr"), sym("local_out")],
                                            [sym("i64->ptr"), sym("out_a")],
                                            [sym("shl"), sym("cnt"), 3]
                                        ],
                                        [sym("set!"), sym("res_arr"), sym("local_out")]
                                    ]
                                ],
                                [sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                                [sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                                [
                                    sym("call-void"),
                                    "rt_w2p_pool_check_traps",
                                    sym("res_arr"),
                                    sym("cnt"),
                                    [sym("if"), [sym("!="), sym("mbytes"), 0], 1, 0],
                                    sym("job"),
                                    0
                                ],
                                [
                                    sym("let"),
                                    [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("tc0"), 69656]],
                                        0,
                                        [sym("if"), [sym("!="), sym("mbytes"), 0], sym("job"), 0]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69664]], 0, sym("mbytes")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69672]], 0, sym("res_arr")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69680]], 0, sym("cnt")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69688]], 0, 0]
                                ],
                                [
                                    sym("let"),
                                    [[sym("acc"), sym("val"), [None]], [sym("k"), sym("i64"), [sym("-"), sym("cnt"), 1]]],
                                    [
                                        sym("while"),
                                        [sym(">="), sym("k"), 0],
                                        [
                                            sym("let*"),
                                            [
                                                [
                                                    sym("enc"),
                                                    sym("i64"),
                                                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("k"), 8, 0]
                                                ],
                                                [sym("dv"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 0]]
                                            ],
                                            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("k"), 8, 0, 0],
                                            [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("dv"), sym("acc")]]
                                        ],
                                        [sym("set!"), sym("k"), [sym("-"), sym("k"), 1]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("mbytes"), 0],
                                        [sym("sys-void"), sym("munmap"), sym("job"), sym("mbytes")]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69656]], 0, 0],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69664]], 0, 0],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69672]], 0, 0],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69680]], 0, 0],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69688]], 0, 0]
                                    ],
                                    [sym("ret"), sym("acc")]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("racc"), sym("val"), [None]],
                            [sym("c3"), sym("val"), sym("xs")],
                            [sym("av"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1]]
                        ],
                        [
                            sym("while"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("c3")], 7], 1],
                            [sym("call-void"), "rt_w1s_sb_tick"],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("hd"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c3")], 1]], 8]
                                    ],
                                    [
                                        sym("tl"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c3")], 1]], 16]
                                    ]
                                ],
                                [sym("set!"), sym("c3"), sym("tl")],
                                [
                                    sym("call-void"),
                                    "rt_rem_slot",
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("av")], 5], 16],
                                    [sym("val->i64"), sym("hd")]
                                ],
                                [
                                    sym("let"),
                                    [[sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                                    [sym("set!"), sym("racc"), [sym("call"), "rt_b_cons", sym("rv"), sym("racc")]]
                                ]
                            ]
                        ],
                        [sym("ret"), [sym("call"), "rt_b_reverse", sym("racc")]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_pmap_vec",
            [[sym("fn"), sym("val")], [sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fn")], 7], 4],
                [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [None]]]
            ],
            [
                sym("let"),
                [[sym("wv"), sym("i64"), [sym("val->i64"), sym("v")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wv"), 7], 5],
                        [
                            sym("!="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], 0], 248],
                            104
                        ]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wv"), 5]], 8]]],
                    [sym("if"), [sym("=="), sym("n"), 0], [sym("ret"), [sym("call"), "rt_w2p_alloc_vec_nil", 0]]],
                    [
                        sym("let"),
                        [[sym("use_pool"), sym("i64"), 0], [sym("l0lk"), sym("i64"), [sym("sym-addr"), "rt_pool_l0_lock"]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("!="), [sym("tc-load"), sym("non-main")], 2],
                                [sym(">="), sym("n"), 4],
                                [sym("=="), [sym("call"), "rt_w2p_in_jit_call_p"], 0]
                            ],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w2p_enter_multicore"],
                                [sym("call-void"), "rt_pool_ensure_init"],
                                [
                                    sym("let-mv"),
                                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                    [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                                    [
                                        sym("if"),
                                        sym("ok"),
                                        [sym("progn"), [sym("call-void"), "rt_w2p_tc_lock_set", 4], [sym("set!"), sym("use_pool"), 1]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("use_pool"), 0],
                            [
                                sym("if"),
                                [sym("<="), sym("n"), 126],
                                [
                                    sym("let*"),
                                    [
                                        [sym("job"), sym("i64"), [sym("call"), "rt_w2p_pool_prep_job", 0, sym("n"), sym("l0lk")]],
                                        [sym("in_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32]],
                                        [sym("i"), sym("i64"), 0]
                                    ],
                                    [sym("store"), sym("val"), [sym("i64->ptr"), sym("job")], 56, sym("fn")],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("i"), sym("n")],
                                        [
                                            sym("storex"),
                                            sym("val"),
                                            [sym("i64->ptr"), sym("in_a")],
                                            sym("i"),
                                            8,
                                            0,
                                            [
                                                sym("loadx"),
                                                sym("val"),
                                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                                                sym("i"),
                                                8,
                                                16
                                            ]
                                        ],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                    ],
                                    [sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                                    [
                                        sym("let"),
                                        [
                                            [sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40]],
                                            [sym("local_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1008]]]
                                        ],
                                        [
                                            sym("memcpy"),
                                            [sym("i64->ptr"), sym("local_out")],
                                            [sym("i64->ptr"), sym("out_a")],
                                            [sym("shl"), sym("n"), 3]
                                        ],
                                        [sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                                        [sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                                        [sym("call-void"), "rt_w2p_pool_check_traps", sym("local_out"), sym("n"), 0, 0, 0],
                                        [
                                            sym("let"),
                                            [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69656]], 0, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69664]], 0, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69672]], 0, sym("local_out")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69680]], 0, sym("n")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69688]], 0, 0]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                                                [sym("k"), sym("i64"), 0]
                                            ],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("k"), sym("n")],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("dv"),
                                                            sym("val"),
                                                            [
                                                                sym("call"),
                                                                "rt_w2p_pool_dec_out",
                                                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("local_out")], sym("k"), 8, 0],
                                                                0
                                                            ]
                                                        ]
                                                    ],
                                                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("local_out")], sym("k"), 8, 0, 0],
                                                    [
                                                        sym("store"),
                                                        sym("i64"),
                                                        [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69688]],
                                                        0,
                                                        [sym("+"), sym("k"), 1]
                                                    ],
                                                    [
                                                        sym("call-void"),
                                                        "rt_rem_slot",
                                                        [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5], [sym("+"), 16, [sym("*"), sym("k"), 8]]],
                                                        [sym("val->i64"), sym("dv")]
                                                    ]
                                                ],
                                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                            ],
                                            [
                                                sym("let"),
                                                [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69672]], 0, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69680]], 0, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69688]], 0, 0]
                                            ],
                                            [sym("ret"), sym("out")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("nw"),
                                            sym("i64"),
                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0]
                                        ],
                                        [sym("nchunks"), sym("i64"), [sym("shl"), [sym("+"), sym("nw"), 1], 1]],
                                        [sym("job"), sym("i64"), [sym("call"), "rt_w2p_pool_prep_job", 3, sym("nchunks"), sym("l0lk")]],
                                        [sym("in_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32]],
                                        [sym("c"), sym("i64"), 0],
                                        [sym("prev"), sym("i64"), 0]
                                    ],
                                    [sym("store"), sym("val"), [sym("i64->ptr"), sym("job")], 56, sym("fn")],
                                    [sym("store"), sym("val"), [sym("i64->ptr"), sym("job")], 24, sym("v")],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("c"), sym("nchunks")],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("hi"),
                                                    sym("i64"),
                                                    [sym("udiv"), [sym("*"), [sym("+"), sym("c"), 1], sym("n")], sym("nchunks")]
                                                ]
                                            ],
                                            [
                                                sym("storex"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("in_a")],
                                                sym("c"),
                                                8,
                                                0,
                                                [sym("or"), [sym("shl"), sym("prev"), 32], sym("hi")]
                                            ],
                                            [sym("set!"), sym("prev"), sym("hi")]
                                        ],
                                        [sym("set!"), sym("c"), [sym("+"), sym("c"), 1]]
                                    ],
                                    [sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                                    [
                                        sym("let"),
                                        [
                                            [sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40]],
                                            [sym("local_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                                        ],
                                        [
                                            sym("memcpy"),
                                            [sym("i64->ptr"), sym("local_out")],
                                            [sym("i64->ptr"), sym("out_a")],
                                            [sym("shl"), sym("nchunks"), 3]
                                        ],
                                        [sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                                        [sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                                        [sym("call-void"), "rt_w2p_pool_check_traps", sym("local_out"), sym("nchunks"), 0, 0, 0],
                                        [
                                            sym("let"),
                                            [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69656]], 0, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69664]], 0, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69672]], 0, sym("local_out")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69680]], 0, sym("nchunks")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69688]], 0, 0]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                                                [sym("wp"), sym("i64"), 0],
                                                [sym("ci"), sym("i64"), 0]
                                            ],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("ci"), sym("nchunks")],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [
                                                            sym("subv"),
                                                            sym("val"),
                                                            [
                                                                sym("call"),
                                                                "rt_w2p_pool_dec_out",
                                                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("local_out")], sym("ci"), 8, 0],
                                                                0
                                                            ]
                                                        ],
                                                        [
                                                            sym("sn"),
                                                            sym("i64"),
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("subv")], 5]], 8]
                                                        ],
                                                        [sym("si"), sym("i64"), 0]
                                                    ],
                                                    [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("local_out")], sym("ci"), 8, 0, 0],
                                                    [
                                                        sym("store"),
                                                        sym("i64"),
                                                        [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69688]],
                                                        0,
                                                        [sym("+"), sym("ci"), 1]
                                                    ],
                                                    [
                                                        sym("while"),
                                                        [sym("<"), sym("si"), sym("sn")],
                                                        [
                                                            sym("let"),
                                                            [
                                                                [
                                                                    sym("el"),
                                                                    sym("val"),
                                                                    [
                                                                        sym("loadx"),
                                                                        sym("val"),
                                                                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("subv")], 5]],
                                                                        sym("si"),
                                                                        8,
                                                                        16
                                                                    ]
                                                                ]
                                                            ],
                                                            [
                                                                sym("call-void"),
                                                                "rt_rem_slot",
                                                                [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5], [sym("+"), 16, [sym("*"), sym("wp"), 8]]],
                                                                [sym("val->i64"), sym("el")]
                                                            ]
                                                        ],
                                                        [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 1]],
                                                        [sym("set!"), sym("si"), [sym("+"), sym("si"), 1]]
                                                    ]
                                                ],
                                                [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1]]
                                            ],
                                            [
                                                sym("let"),
                                                [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69672]], 0, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69680]], 0, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69688]], 0, 0]
                                            ],
                                            [sym("ret"), sym("out")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                                [sym("i"), sym("i64"), 0],
                                [sym("av"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1]]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("n")],
                                [sym("call-void"), "rt_w1s_sb_tick"],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("el"),
                                            sym("val"),
                                            [
                                                sym("loadx"),
                                                sym("val"),
                                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                                                sym("i"),
                                                8,
                                                16
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("call-void"),
                                        "rt_rem_slot",
                                        [sym("+"), [sym("-"), [sym("val->i64"), sym("av")], 5], 16],
                                        [sym("val->i64"), sym("el")]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("fn"), sym("av")]]],
                                        [
                                            sym("call-void"),
                                            "rt_rem_slot",
                                            [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5], [sym("+"), 16, [sym("*"), sym("i"), 8]]],
                                            [sym("val->i64"), sym("rv")]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_pfold",
            [
                [sym("map_fn"), sym("val")],
                [sym("combine"), sym("val")],
                [sym("init"), sym("val")],
                [sym("xs"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("map_fn")], 7], 4],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("combine")], 7], 4]
                ],
                [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [None]]]
            ],
            [sym("if"), [sym("=="), [sym("val->i64"), sym("xs")], 7], [sym("ret"), sym("init")]],
            [
                sym("let"),
                [
                    [sym("is_list"), sym("i64"), 0],
                    [sym("n"), sym("i64"), 0],
                    [sym("wx"), sym("i64"), [sym("val->i64"), sym("xs")]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("wx"), 7], 1],
                    [
                        sym("let"),
                        [[sym("cur"), sym("val"), sym("xs")]],
                        [sym("set!"), sym("is_list"), 1],
                        [
                            sym("while"),
                            [sym("!="), [sym("val->i64"), sym("cur")], 7],
                            [
                                sym("if"),
                                [sym("!="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                                [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [None]]]
                            ],
                            [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]],
                            [
                                sym("set!"),
                                sym("cur"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("and"), sym("wx"), 7], 5],
                        [
                            sym("let"),
                            [
                                [
                                    sym("sub"),
                                    sym("i64"),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wx"), 5]], 0], 248]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), sym("sub"), 104],
                                    [sym("=="), sym("sub"), 136],
                                    [sym("=="), sym("sub"), 56],
                                    [sym("=="), sym("sub"), 88],
                                    [sym("=="), sym("sub"), 184],
                                    [sym("=="), sym("sub"), 248]
                                ],
                                [sym("set!"), sym("n"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wx"), 5]], 8]],
                                [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [None]]]
                            ]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [None]]]
                    ]
                ],
                [sym("if"), [sym("=="), sym("n"), 0], [sym("ret"), sym("init")]],
                [
                    sym("let*"),
                    [
                        [sym("k0"), sym("i64"), [sym("shr"), sym("n"), 5]],
                        [
                            sym("nchunks"),
                            sym("i64"),
                            [sym("if"), [sym("<"), sym("k0"), 1], 1, [sym("if"), [sym(">"), sym("k0"), 4096], 4096, sym("k0")]]
                        ],
                        [sym("use_pool"), sym("i64"), 0],
                        [sym("l0lk"), sym("i64"), [sym("sym-addr"), "rt_pool_l0_lock"]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                            [sym("!="), [sym("tc-load"), sym("non-main")], 2],
                            [sym(">="), sym("nchunks"), 2],
                            [sym("=="), [sym("call"), "rt_w2p_in_jit_call_p"], 0]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w2p_enter_multicore"],
                            [sym("call-void"), "rt_pool_ensure_init"],
                            [
                                sym("let-mv"),
                                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                                [
                                    sym("if"),
                                    sym("ok"),
                                    [sym("progn"), [sym("call-void"), "rt_w2p_tc_lock_set", 4], [sym("set!"), sym("use_pool"), 1]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("use_pool"), 0],
                        [
                            sym("let"),
                            [[sym("coll"), sym("val"), sym("xs")]],
                            [
                                sym("if"),
                                [sym("!="), sym("is_list"), 0],
                                [
                                    sym("let"),
                                    [
                                        [sym("v"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                                        [sym("c2"), sym("val"), sym("xs")],
                                        [sym("i"), sym("i64"), 0]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("i"), sym("n")],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("hd"),
                                                    sym("val"),
                                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1]], 8]
                                                ],
                                                [
                                                    sym("tl"),
                                                    sym("val"),
                                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1]], 16]
                                                ]
                                            ],
                                            [
                                                sym("storex"),
                                                sym("val"),
                                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                                                sym("i"),
                                                8,
                                                16,
                                                sym("hd")
                                            ],
                                            [sym("set!"), sym("c2"), sym("tl")]
                                        ],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                    ],
                                    [sym("set!"), sym("coll"), sym("v")]
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("ctx"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24]]],
                                    [sym("job"), sym("i64"), [sym("call"), "rt_w2p_pool_prep_job", 4, sym("nchunks"), sym("l0lk")]],
                                    [sym("in_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32]],
                                    [sym("c"), sym("i64"), 0],
                                    [sym("prev"), sym("i64"), 0]
                                ],
                                [sym("store"), sym("val"), [sym("i64->ptr"), sym("ctx")], 0, sym("coll")],
                                [sym("store"), sym("val"), [sym("i64->ptr"), sym("ctx")], 8, sym("combine")],
                                [sym("store"), sym("val"), [sym("i64->ptr"), sym("ctx")], 16, sym("init")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("ctx")],
                                [sym("store"), sym("val"), [sym("i64->ptr"), sym("job")], 56, sym("map_fn")],
                                [
                                    sym("while"),
                                    [sym("<"), sym("c"), sym("nchunks")],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("hi"),
                                                sym("i64"),
                                                [sym("udiv"), [sym("*"), [sym("+"), sym("c"), 1], sym("n")], sym("nchunks")]
                                            ]
                                        ],
                                        [
                                            sym("storex"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("in_a")],
                                            sym("c"),
                                            8,
                                            0,
                                            [sym("or"), [sym("shl"), sym("prev"), 32], sym("hi")]
                                        ],
                                        [sym("set!"), sym("prev"), sym("hi")]
                                    ],
                                    [sym("set!"), sym("c"), [sym("+"), sym("c"), 1]]
                                ],
                                [sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40]],
                                        [sym("mbytes"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48]],
                                        [sym("local_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1008]]],
                                        [sym("res_arr"), sym("i64"), sym("out_a")]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("mbytes"), 0],
                                        [
                                            sym("progn"),
                                            [
                                                sym("memcpy"),
                                                [sym("i64->ptr"), sym("local_out")],
                                                [sym("i64->ptr"), sym("out_a")],
                                                [sym("shl"), sym("nchunks"), 3]
                                            ],
                                            [sym("set!"), sym("res_arr"), sym("local_out")]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                                    [sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                                    [
                                        sym("let"),
                                        [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("tc0"), 69656]],
                                            0,
                                            [sym("if"), [sym("!="), sym("mbytes"), 0], sym("job"), 0]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69664]], 0, sym("mbytes")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69672]], 0, sym("res_arr")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69680]], 0, sym("nchunks")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69688]], 0, 0]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [sym("cvec"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("nchunks")]],
                                            [sym("ci"), sym("i64"), 0],
                                            [sym("errj"), sym("i64"), -1]
                                        ],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("ci"), sym("nchunks")],
                                            [
                                                sym("if"),
                                                [
                                                    sym("=="),
                                                    [
                                                        sym("and"),
                                                        [
                                                            sym("load-acq"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), [sym("+"), sym("res_arr"), [sym("shl"), sym("ci"), 3]]],
                                                            0
                                                        ],
                                                        7
                                                    ],
                                                    3
                                                ],
                                                [sym("progn"), [sym("set!"), sym("errj"), sym("ci")], [sym("break")]]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("dv"),
                                                        sym("val"),
                                                        [
                                                            sym("call"),
                                                            "rt_w2p_pool_dec_out",
                                                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("ci"), 8, 0],
                                                            0
                                                        ]
                                                    ]
                                                ],
                                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("ci"), 8, 0, 0],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69688]],
                                                    0,
                                                    [sym("+"), sym("ci"), 1]
                                                ],
                                                [
                                                    sym("call-void"),
                                                    "rt_rem_slot",
                                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("cvec")], 5], [sym("+"), 16, [sym("*"), sym("ci"), 8]]],
                                                    [sym("val->i64"), sym("dv")]
                                                ]
                                            ],
                                            [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("errj"), 0],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("mbytes"), 0],
                                                    [sym("sys-void"), sym("munmap"), sym("job"), sym("mbytes")]
                                                ],
                                                [
                                                    sym("let"),
                                                    [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69656]], 0, 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69664]], 0, 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69672]], 0, 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69680]], 0, 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69688]], 0, 0]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("acc"),
                                                    sym("val"),
                                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cvec")], 5]], 16]
                                                ],
                                                [sym("av2"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 2]],
                                                [sym("k"), sym("i64"), 1],
                                                [sym("kend"), sym("i64"), [sym("if"), [sym("<"), sym("errj"), 0], sym("nchunks"), sym("errj")]]
                                            ],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("k"), sym("kend")],
                                                [
                                                    sym("call-void"),
                                                    "rt_rem_slot",
                                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5], 16],
                                                    [sym("val->i64"), sym("acc")]
                                                ],
                                                [
                                                    sym("call-void"),
                                                    "rt_rem_slot",
                                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5], 24],
                                                    [
                                                        sym("val->i64"),
                                                        [
                                                            sym("loadx"),
                                                            sym("val"),
                                                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cvec")], 5]],
                                                            sym("k"),
                                                            8,
                                                            16
                                                        ]
                                                    ]
                                                ],
                                                [sym("set!"), sym("acc"), [sym("call"), "rt_call_clo_task_vec", sym("combine"), sym("av2")]],
                                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym(">="), sym("errj"), 0],
                                                [
                                                    sym("let"),
                                                    [[sym("tc2"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 69656]], 0, 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 69664]], 0, 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 69672]], 0, 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 69680]], 0, 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc2"), 69688]], 0, 0],
                                                    [
                                                        sym("call-void"),
                                                        "rt_w2p_pool_check_traps",
                                                        sym("res_arr"),
                                                        sym("nchunks"),
                                                        [sym("if"), [sym("!="), sym("mbytes"), 0], 1, 0],
                                                        sym("job"),
                                                        0
                                                    ]
                                                ]
                                            ],
                                            [sym("ret"), sym("acc")]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("c"), sym("i64"), 0],
                            [sym("idx"), sym("i64"), 0],
                            [sym("cur"), sym("val"), sym("xs")],
                            [sym("total"), sym("val"), sym("init")],
                            [sym("av1"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 1]],
                            [sym("av2"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", 2]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("c"), sym("nchunks")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("hi"),
                                        sym("i64"),
                                        [sym("udiv"), [sym("*"), [sym("+"), sym("c"), 1], sym("n")], sym("nchunks")]
                                    ],
                                    [sym("cacc"), sym("val"), sym("init")]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("idx"), sym("hi")],
                                    [sym("call-void"), "rt_w1s_sb_tick"],
                                    [
                                        sym("let"),
                                        [[sym("el"), sym("val"), [None]]],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("is_list"), 0],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("set!"),
                                                    sym("el"),
                                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                                                ],
                                                [
                                                    sym("set!"),
                                                    sym("cur"),
                                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                                                ]
                                            ],
                                            [sym("set!"), sym("el"), [sym("call"), "rt_w2p_coll_elem", sym("xs"), sym("idx")]]
                                        ],
                                        [
                                            sym("call-void"),
                                            "rt_rem_slot",
                                            [sym("+"), [sym("-"), [sym("val->i64"), sym("av1")], 5], 16],
                                            [sym("val->i64"), sym("el")]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("mv"), sym("val"), [sym("call"), "rt_call_clo_task_vec", sym("map_fn"), sym("av1")]]],
                                            [
                                                sym("call-void"),
                                                "rt_rem_slot",
                                                [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5], 16],
                                                [sym("val->i64"), sym("cacc")]
                                            ],
                                            [
                                                sym("call-void"),
                                                "rt_rem_slot",
                                                [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5], 24],
                                                [sym("val->i64"), sym("mv")]
                                            ],
                                            [sym("set!"), sym("cacc"), [sym("call"), "rt_call_clo_task_vec", sym("combine"), sym("av2")]]
                                        ]
                                    ],
                                    [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("c"), 0],
                                    [sym("set!"), sym("total"), sym("cacc")],
                                    [
                                        sym("progn"),
                                        [
                                            sym("call-void"),
                                            "rt_rem_slot",
                                            [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5], 16],
                                            [sym("val->i64"), sym("total")]
                                        ],
                                        [
                                            sym("call-void"),
                                            "rt_rem_slot",
                                            [sym("+"), [sym("-"), [sym("val->i64"), sym("av2")], 5], 24],
                                            [sym("val->i64"), sym("cacc")]
                                        ],
                                        [sym("set!"), sym("total"), [sym("call"), "rt_call_clo_task_vec", sym("combine"), sym("av2")]]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("c"), [sym("+"), sym("c"), 1]]
                        ],
                        [sym("ret"), sym("total")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_par_run",
            [[sym("thunks"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("wt"), sym("i64"), [sym("val->i64"), sym("thunks")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wt"), 7], 5],
                        [
                            sym("!="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wt"), 5]], 0], 248],
                            104
                        ]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wt"), 5]], 8]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("n")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("th"),
                                    sym("val"),
                                    [
                                        sym("loadx"),
                                        sym("val"),
                                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5]],
                                        sym("i"),
                                        8,
                                        16
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("and"), [sym("val->i64"), sym("th")], 7], 4],
                                [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [None]]]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("if"), [sym("=="), sym("n"), 0], [sym("ret"), [sym("call"), "rt_w2p_alloc_vec_nil", 0]]],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                            [sym(">"), sym("n"), 1],
                            [sym("=="), [sym("call"), "rt_w2p_in_jit_call_p"], 0]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("tc-load"), sym("non-main")], 2],
                            [
                                sym("let"),
                                [[sym("l0lk"), sym("i64"), [sym("sym-addr"), "rt_pool_l0_lock"]]],
                                [sym("call-void"), "rt_w2p_enter_multicore"],
                                [sym("call-void"), "rt_pool_ensure_init"],
                                [
                                    sym("let-mv"),
                                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                    [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("l0lk")], 0, 0, 1],
                                    [
                                        sym("if"),
                                        sym("ok"),
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_w2p_tc_lock_set", 4],
                                            [
                                                sym("let*"),
                                                [
                                                    [sym("job"), sym("i64"), [sym("call"), "rt_w2p_pool_prep_job", 1, sym("n"), sym("l0lk")]],
                                                    [sym("in_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32]],
                                                    [sym("k"), sym("i64"), 0]
                                                ],
                                                [
                                                    sym("while"),
                                                    [sym("<"), sym("k"), sym("n")],
                                                    [
                                                        sym("storex"),
                                                        sym("val"),
                                                        [sym("i64->ptr"), sym("in_a")],
                                                        sym("k"),
                                                        8,
                                                        0,
                                                        [
                                                            sym("loadx"),
                                                            sym("val"),
                                                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5]],
                                                            sym("k"),
                                                            8,
                                                            16
                                                        ]
                                                    ],
                                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                ],
                                                [sym("call-void"), "rt_w2p_pool_run_l0", sym("job")],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [sym("out_a"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40]],
                                                        [sym("mbytes"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48]],
                                                        [sym("local_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 1008]]],
                                                        [sym("res_arr"), sym("i64"), sym("out_a")]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("mbytes"), 0],
                                                        [
                                                            sym("progn"),
                                                            [
                                                                sym("memcpy"),
                                                                [sym("i64->ptr"), sym("local_out")],
                                                                [sym("i64->ptr"), sym("out_a")],
                                                                [sym("shl"), sym("n"), 3]
                                                            ],
                                                            [sym("set!"), sym("res_arr"), sym("local_out")]
                                                        ]
                                                    ],
                                                    [sym("call-void"), "rt_w2p_tc_lock_clr", 4],
                                                    [sym("call-void"), "rt_spin_unlock", sym("l0lk")],
                                                    [
                                                        sym("call-void"),
                                                        "rt_w2p_pool_check_traps",
                                                        sym("res_arr"),
                                                        sym("n"),
                                                        [sym("if"), [sym("!="), sym("mbytes"), 0], 1, 0],
                                                        sym("job"),
                                                        0
                                                    ],
                                                    [
                                                        sym("let"),
                                                        [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                                        [
                                                            sym("store"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), [sym("+"), sym("tc0"), 69656]],
                                                            0,
                                                            [sym("if"), [sym("!="), sym("mbytes"), 0], sym("job"), 0]
                                                        ],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69664]], 0, sym("mbytes")],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69672]], 0, sym("res_arr")],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69680]], 0, sym("n")],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69688]], 0, 0]
                                                    ],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                                                            [sym("m"), sym("i64"), 0]
                                                        ],
                                                        [
                                                            sym("while"),
                                                            [sym("<"), sym("m"), sym("n")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [
                                                                        sym("dv"),
                                                                        sym("val"),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_w2p_pool_dec_out",
                                                                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("m"), 8, 0],
                                                                            0
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("res_arr")], sym("m"), 8, 0, 0],
                                                                [
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69688]],
                                                                    0,
                                                                    [sym("+"), sym("m"), 1]
                                                                ],
                                                                [
                                                                    sym("call-void"),
                                                                    "rt_rem_slot",
                                                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5], [sym("+"), 16, [sym("*"), sym("m"), 8]]],
                                                                    [sym("val->i64"), sym("dv")]
                                                                ]
                                                            ],
                                                            [sym("set!"), sym("m"), [sym("+"), sym("m"), 1]]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("!="), sym("mbytes"), 0],
                                                            [sym("sys-void"), sym("munmap"), sym("job"), sym("mbytes")]
                                                        ],
                                                        [
                                                            sym("let"),
                                                            [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69656]], 0, 0],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69664]], 0, 0],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69672]], 0, 0],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69680]], 0, 0],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69688]], 0, 0]
                                                        ],
                                                        [sym("ret"), sym("out")]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [
                                        sym("=="),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69632]], 0],
                                        0
                                    ],
                                    [sym("<="), sym("n"), 16]
                                ],
                                [
                                    sym("let"),
                                    [[sym("l1lk"), sym("i64"), [sym("sym-addr"), "rt_pool_l1_lock"]]],
                                    [
                                        sym("let-mv"),
                                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                        [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("l1lk")], 0, 0, 1],
                                        [
                                            sym("if"),
                                            sym("ok"),
                                            [
                                                sym("progn"),
                                                [sym("call-void"), "rt_w2p_tc_lock_set", 8],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [sym("j1"), sym("i64"), [sym("sym-addr"), "rt_pool_l1_inline_job"]],
                                                        [sym("j1p"), sym("ptr"), [sym("i64->ptr"), sym("j1")]],
                                                        [sym("in_a"), sym("i64"), [sym("+"), sym("j1"), 64]],
                                                        [sym("out_a"), sym("i64"), [sym("+"), sym("j1"), 192]],
                                                        [sym("save_buf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2560]]],
                                                        [sym("local_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]],
                                                        [sym("k"), sym("i64"), 0]
                                                    ],
                                                    [sym("store"), sym("i64"), sym("j1p"), 0, 1],
                                                    [sym("store"), sym("i64"), sym("j1p"), 8, sym("n")],
                                                    [sym("store"), sym("i64"), sym("j1p"), 16, 0],
                                                    [sym("store"), sym("i64"), sym("j1p"), 24, 0],
                                                    [sym("store"), sym("i64"), sym("j1p"), 32, sym("in_a")],
                                                    [sym("store"), sym("i64"), sym("j1p"), 40, sym("out_a")],
                                                    [sym("store"), sym("i64"), sym("j1p"), 48, 0],
                                                    [sym("store"), sym("val"), sym("j1p"), 56, [None]],
                                                    [
                                                        sym("memset"),
                                                        [sym("i64->ptr"), sym("out_a")],
                                                        [sym("trunc"), sym("i8"), 0],
                                                        [sym("shl"), sym("n"), 3]
                                                    ],
                                                    [
                                                        sym("while"),
                                                        [sym("<"), sym("k"), sym("n")],
                                                        [
                                                            sym("storex"),
                                                            sym("val"),
                                                            [sym("i64->ptr"), sym("in_a")],
                                                            sym("k"),
                                                            8,
                                                            0,
                                                            [
                                                                sym("loadx"),
                                                                sym("val"),
                                                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5]],
                                                                sym("k"),
                                                                8,
                                                                16
                                                            ]
                                                        ],
                                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                    ],
                                                    [sym("call-void"), "rt_w2p_pool_enter_steal", sym("save_buf"), 1],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_done"]], 0, 0],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_job"]], 0, sym("j1")],
                                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0, 1],
                                                    [
                                                        sym("sys-void"),
                                                        sym("futex"),
                                                        [sym("sym-addr"), "rt_pool_wake_seq"],
                                                        129,
                                                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_nworkers"]], 0],
                                                        0,
                                                        0,
                                                        0
                                                    ],
                                                    [
                                                        sym("while"),
                                                        [sym("=="), 1, 1],
                                                        [
                                                            sym("let"),
                                                            [[sym("idx"), sym("i64"), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("j1")], 16, 1]]],
                                                            [sym("if"), [sym("u>="), sym("idx"), sym("n")], [sym("break")]],
                                                            [sym("call-void"), "rt_pool_exec_task", sym("j1"), sym("idx")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [
                                                                        sym("p1"),
                                                                        sym("i64"),
                                                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_done"]], 0, 1]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("u>="), [sym("+"), sym("p1"), 1], sym("n")],
                                                                    [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l1_done"], 129, 2147483647, 0, 0, 0]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("while"),
                                                        [sym("=="), 1, 1],
                                                        [
                                                            sym("let"),
                                                            [
                                                                [
                                                                    sym("d"),
                                                                    sym("i64"),
                                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_done"]], 0]
                                                                ]
                                                            ],
                                                            [sym("if"), [sym("u>="), sym("d"), sym("n")], [sym("break")]],
                                                            [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l1_done"], 128, sym("d"), 0, 0, 0]
                                                        ]
                                                    ],
                                                    [sym("xchg"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_job"]], 0, 0],
                                                    [
                                                        sym("while"),
                                                        [sym("=="), 1, 1],
                                                        [
                                                            sym("let"),
                                                            [
                                                                [
                                                                    sym("h"),
                                                                    sym("i64"),
                                                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_helpers"]], 0]
                                                                ]
                                                            ],
                                                            [sym("if"), [sym("=="), sym("h"), 0], [sym("break")]],
                                                            [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_l1_helpers"], 128, sym("h"), 0, 0, 0]
                                                        ]
                                                    ],
                                                    [sym("call-void"), "rt_w2p_pool_exit_steal", sym("save_buf")],
                                                    [
                                                        sym("memcpy"),
                                                        [sym("i64->ptr"), sym("local_out")],
                                                        [sym("i64->ptr"), sym("out_a")],
                                                        [sym("shl"), sym("n"), 3]
                                                    ],
                                                    [sym("call-void"), "rt_w2p_tc_lock_clr", 8],
                                                    [sym("call-void"), "rt_spin_unlock", sym("l1lk")],
                                                    [sym("call-void"), "rt_w2p_pool_check_traps", sym("local_out"), sym("n"), 0, 0, 0],
                                                    [
                                                        sym("let"),
                                                        [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69656]], 0, 0],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69664]], 0, 0],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69672]], 0, sym("local_out")],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69680]], 0, sym("n")],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69688]], 0, 0]
                                                    ],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                                                            [sym("m"), sym("i64"), 0]
                                                        ],
                                                        [
                                                            sym("while"),
                                                            [sym("<"), sym("m"), sym("n")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [
                                                                        sym("dv"),
                                                                        sym("val"),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_w2p_pool_dec_out",
                                                                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("local_out")], sym("m"), 8, 0],
                                                                            0
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("local_out")], sym("m"), 8, 0, 0],
                                                                [
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69688]],
                                                                    0,
                                                                    [sym("+"), sym("m"), 1]
                                                                ],
                                                                [
                                                                    sym("call-void"),
                                                                    "rt_rem_slot",
                                                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5], [sym("+"), 16, [sym("*"), sym("m"), 8]]],
                                                                    [sym("val->i64"), sym("dv")]
                                                                ]
                                                            ],
                                                            [sym("set!"), sym("m"), [sym("+"), sym("m"), 1]]
                                                        ],
                                                        [
                                                            sym("let"),
                                                            [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69672]], 0, 0],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69680]], 0, 0],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69688]], 0, 0]
                                                        ],
                                                        [sym("ret"), sym("out")]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("out"), sym("val"), [sym("call"), "rt_w2p_alloc_vec_nil", sym("n")]],
                            [sym("k"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("n")],
                            [sym("call-void"), "rt_w1s_sb_tick"],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("th"),
                                        sym("val"),
                                        [
                                            sym("loadx"),
                                            sym("val"),
                                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunks")], 5]],
                                            sym("k"),
                                            8,
                                            16
                                        ]
                                    ],
                                    [sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task", sym("th"), 0, 0]]
                                ],
                                [
                                    sym("call-void"),
                                    "rt_rem_slot",
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 5], [sym("+"), 16, [sym("*"), sym("k"), 8]]],
                                    [sym("val->i64"), sym("rv")]
                                ]
                            ],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                        ],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_future",
            [[sym("thunk"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("thunk")], 7], 4],
                [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("!="), [sym("call"), "rt_w2p_in_jit_call_p"], 0]
                ],
                [
                    sym("let"),
                    [[sym("fp"), sym("i64"), [sym("call"), "rt_alloc", 24]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 0, 6320],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp")], 16, 1],
                    [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fp"), 8], [sym("val->i64"), sym("thunk")]],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("fp"), 5]]]
                ]
            ],
            [sym("call-void"), "rt_w2p_enter_multicore"],
            [sym("call-void"), "rt_pool_ensure_init"],
            [sym("call-void"), "rt_w2p_fut_drain_dead", [sym("tc-load"), sym("base")]],
            [
                sym("let*"),
                [
                    [sym("fp0"), sym("i64"), [sym("call"), "rt_alloc", 24]],
                    [sym("fval"), sym("val"), [sym("i64->val"), [sym("or"), sym("fp0"), 5]]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp0")], 0, 6320],
                [sym("store"), sym("val"), [sym("i64->ptr"), sym("fp0")], 8, [None]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fp0")], 16, 1],
                [
                    sym("let*"),
                    [
                        [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunk")], 4]]],
                        [sym("fn_p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]],
                        [sym("ar"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 16]],
                        [sym("nenv"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 24]],
                        [sym("sv"), sym("val"), [sym("load"), sym("val"), sym("cp"), 32]],
                        [sym("env_msg"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym(">"), sym("nenv"), 0], [sym("!="), [sym("val->i64"), sym("sv")], 7]],
                        [
                            sym("let"),
                            [[sym("acc"), sym("val"), [None]], [sym("i"), sym("i64"), [sym("-"), sym("nenv"), 1]]],
                            [
                                sym("while"),
                                [sym(">="), sym("i"), 0],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("ev"),
                                            sym("val"),
                                            [
                                                sym("loadx"),
                                                sym("val"),
                                                [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("thunk")], 4]],
                                                sym("i"),
                                                8,
                                                40
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("ev"), sym("acc")]]
                                ],
                                [sym("set!"), sym("i"), [sym("-"), sym("i"), 1]]
                            ],
                            [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("sv"), sym("acc")]],
                            [
                                sym("let-mv"),
                                [[sym("em"), sym("i64")], [sym("es"), sym("i64")]],
                                [sym("call"), "rt_w2p_xfer_pack", sym("acc")],
                                [sym("if"), [sym("=="), sym("em"), 0], [sym("call-void"), "rt_w2p_xfer_raise", sym("es")]],
                                [sym("set!"), sym("env_msg"), sym("em")]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("blk"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", 0]]],
                        [
                            sym("if"),
                            [sym("=="), sym("blk"), 0],
                            [
                                sym("progn"),
                                [sym("if"), [sym("!="), sym("env_msg"), 0], [sym("call-void"), "rt_w2p_msg_free", sym("env_msg")]],
                                [sym("call-void"), "rt_gc_oom"],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("blk")]]],
                            [sym("store"), sym("i64"), sym("bp"), 0, 0],
                            [sym("store"), sym("i64"), sym("bp"), 8, sym("fn_p")],
                            [sym("store"), sym("i64"), sym("bp"), 16, sym("ar")],
                            [sym("store"), sym("i64"), sym("bp"), 24, sym("nenv")],
                            [sym("store"), sym("i64"), sym("bp"), 32, sym("env_msg")],
                            [sym("store"), sym("i64"), sym("bp"), 40, 0],
                            [sym("store"), sym("i64"), sym("bp"), 48, [sym("tc-load"), sym("base")]],
                            [sym("store"), sym("i64"), sym("bp"), 56, 2],
                            [sym("store"), sym("i64"), sym("bp"), 64, 0],
                            [sym("store"), sym("i64"), sym("bp"), 72, 0]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("wreg"),
                                    sym("i64"),
                                    [sym("call"), "rt_w1s_fut_weak_reg", [sym("-"), [sym("val->i64"), sym("fval")], 5], sym("blk"), 0]
                                ],
                                [sym("flk"), sym("i64"), [sym("sym-addr"), "rt_pool_fut_lock"]],
                                [sym("pushed"), sym("i64"), 0]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("wreg"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_spin_lock", sym("flk")],
                                    [sym("call-void"), "rt_w2p_tc_lock_set", 32],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("ring"),
                                                sym("i64"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_ring"]], 0]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("ring"), 0],
                                            [
                                                sym("progn"),
                                                [sym("set!"), sym("ring"), [sym("call"), "rt_perm_alloc", 2048]],
                                                [
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_ring"]],
                                                    0,
                                                    sym("ring")
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("ring"), 0],
                                            [
                                                sym("let*"),
                                                [
                                                    [
                                                        sym("hd"),
                                                        sym("i64"),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_head"]], 0]
                                                    ],
                                                    [
                                                        sym("tl"),
                                                        sym("i64"),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_tail"]], 0]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("<"), [sym("-"), sym("tl"), sym("hd")], 256],
                                                    [
                                                        sym("progn"),
                                                        [
                                                            sym("storex"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), sym("ring")],
                                                            [sym("and"), sym("tl"), 255],
                                                            8,
                                                            0,
                                                            sym("blk")
                                                        ],
                                                        [
                                                            sym("store-rel"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_tail"]],
                                                            0,
                                                            [sym("+"), sym("tl"), 1]
                                                        ],
                                                        [sym("set!"), sym("pushed"), 1]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_w2p_tc_lock_clr", 32],
                                    [sym("call-void"), "rt_spin_unlock", sym("flk")]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("pushed"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("store-rel"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("fval")], 5]],
                                        16,
                                        sym("blk")
                                    ],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_wake_seq"]], 0, 1],
                                    [sym("sys-void"), sym("futex"), [sym("sym-addr"), "rt_pool_wake_seq"], 129, 1, 0, 0, 0],
                                    [sym("ret"), sym("fval")]
                                ],
                                [
                                    sym("progn"),
                                    [sym("if"), [sym("!="), sym("wreg"), 0], [sym("call-void"), "rt_w1s_fut_weak_unreg", sym("blk")]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 8, 4096],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 16, 0],
                                    [sym("call-void"), "rt_w2p_msg_free", sym("blk")],
                                    [sym("if"), [sym("!="), sym("env_msg"), 0], [sym("call-void"), "rt_w2p_msg_free", sym("env_msg")]],
                                    [
                                        sym("let"),
                                        [[sym("fp"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fval")], 5]]],
                                        [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fp"), 8], [sym("val->i64"), sym("thunk")]],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("fp")], 16, 1],
                                        [sym("ret"), sym("fval")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_futurep",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 5], [sym("ret"), [None]]],
                [
                    sym("if"),
                    [
                        sym("=="),
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                        176
                    ],
                    [sym("ret"), [sym("true")]]
                ],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_fut_can_cache",
            [[sym("fobj"), sym("i64")], [sym("blk"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                [sym("if"), [sym("!="), [sym("tc-load"), sym("arena-depth")], 0], [sym("ret"), 0]],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69632]], 0], 0],
                    [sym("ret"), 0]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("blk"), 0],
                        [
                            sym("or"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 48], sym("tc")],
                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 64]], 0], 0]
                        ]
                    ],
                    [sym("ret"), 0]
                ],
                [
                    sym("let"),
                    [
                        [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                        [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                        [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                        [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [
                                sym("and"),
                                [sym("!="), sym("ns"), 0],
                                [sym("u>="), sym("fobj"), sym("ns")],
                                [sym("u<"), sym("fobj"), sym("ne")]
                            ],
                            [
                                sym("and"),
                                [sym("!="), sym("os"), 0],
                                [sym("u>="), sym("fobj"), sym("os")],
                                [sym("u<"), sym("fobj"), sym("oe")]
                            ]
                        ],
                        [sym("ret"), 1]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_fut_cache_and_free",
            [
                [sym("fut"), sym("val")],
                [sym("res"), sym("val")],
                [sym("blk"), sym("i64")],
                [sym("is_err"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("fobj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5]]],
                [
                    sym("if"),
                    [sym("=="), [sym("call"), "rt_w2p_fut_can_cache", sym("fobj0"), sym("blk")], 0],
                    [sym("ret"), sym("res")]
                ],
                [
                    sym("let"),
                    [[sym("flk"), sym("i64"), [sym("sym-addr"), "rt_pool_fut_lock"]], [sym("freed"), sym("i64"), 0]],
                    [sym("call-void"), "rt_spin_lock", sym("flk")],
                    [sym("call-void"), "rt_w2p_tc_lock_set", 32],
                    [
                        sym("let"),
                        [[sym("fobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("fobj")], 16], sym("blk")],
                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 64]], 0], 0]
                            ],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fobj"), 8], [sym("val->i64"), sym("res")]],
                                [
                                    sym("store-rel"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("fobj")],
                                    16,
                                    [sym("if"), [sym("=="), sym("is_err"), 0], 0, 2]
                                ],
                                [sym("set!"), sym("freed"), 1]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_w2p_tc_lock_clr", 32],
                    [sym("call-void"), "rt_spin_unlock", sym("flk")],
                    [
                        sym("if"),
                        [sym("!="), sym("freed"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1s_fut_weak_unreg", sym("blk")],
                            [sym("call-void"), "rt_w2p_fut_release_blk", sym("blk")]
                        ]
                    ],
                    [sym("ret"), sym("res")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_force",
            [[sym("fut"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w2p_fut_drain_dead", [sym("tc-load"), sym("base")]],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("fut")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("w"), 7], 5],
                        [
                            sym("!="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                            176
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_not_fut"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("st"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 16]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("st"), 0],
                        [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("st"), 2],
                        [
                            sym("let"),
                            [[sym("av"), sym("ptr"), [sym("alloca"), 8]]],
                            [
                                sym("store"),
                                sym("val"),
                                sym("av"),
                                0,
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]
                            ],
                            [sym("call-void"), "rt_b_error", 1, sym("av")],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("st"), 1],
                        [
                            sym("let*"),
                            [
                                [sym("th"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]],
                                [sym("rv"), sym("val"), [sym("call"), "rt_call_clo_task", sym("th"), 0, 0]],
                                [sym("fobj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("call"), "rt_w2p_fut_can_cache", sym("fobj0"), 0], 0],
                                [
                                    sym("let"),
                                    [[sym("flk"), sym("i64"), [sym("sym-addr"), "rt_pool_fut_lock"]]],
                                    [sym("call-void"), "rt_spin_lock", sym("flk")],
                                    [sym("call-void"), "rt_w2p_tc_lock_set", 32],
                                    [
                                        sym("let"),
                                        [[sym("fobj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("fut")], 5]]],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("fobj")], 16], 1],
                                            [
                                                sym("progn"),
                                                [sym("call-void"), "rt_rem_slot", [sym("+"), sym("fobj"), 8], [sym("val->i64"), sym("rv")]],
                                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("fobj")], 16, 0]
                                            ]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_w2p_tc_lock_clr", 32],
                                    [sym("call-void"), "rt_spin_unlock", sym("flk")]
                                ]
                            ],
                            [sym("ret"), sym("rv")]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("blk"), sym("i64"), sym("st")],
                            [sym("bst"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("bst"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_sb_fut"]],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("let-mv"),
                                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                    [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0, 0, 1],
                                    [
                                        sym("if"),
                                        sym("ok"),
                                        [
                                            sym("let"),
                                            [[sym("saved_sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]], [sym("rv"), sym("val"), [None]]],
                                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 56]], 0, 1],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("saved_sb"), 3],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                                        [
                                                            sym("prev_blk"),
                                                            sym("i64"),
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69696]], 0]
                                                        ]
                                                    ],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("blk")], 72, sym("prev_blk")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69696]], 0, sym("blk")],
                                                    [
                                                        sym("set!"),
                                                        sym("rv"),
                                                        [sym("call"), "rt_w2p_exec_future_inline_try", sym("blk"), sym("prev_blk")]
                                                    ]
                                                ],
                                                [
                                                    sym("progn"),
                                                    [sym("tc-store"), sym("sandbox"), 0],
                                                    [sym("set!"), sym("rv"), [sym("call"), "rt_pool_exec_future", sym("blk")]],
                                                    [sym("tc-store"), sym("sandbox"), sym("saved_sb")]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0], 3],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [
                                                            sym("err_v"),
                                                            sym("val"),
                                                            [
                                                                sym("call"),
                                                                "rt_w2p_pool_dec_out",
                                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40],
                                                                1
                                                            ]
                                                        ],
                                                        [
                                                            sym("emsg"),
                                                            sym("val"),
                                                            [
                                                                sym("if"),
                                                                [sym("=="), [sym("and"), [sym("val->i64"), sym("err_v")], 7], 2],
                                                                sym("err_v"),
                                                                [sym("call"), "rt_b_format_sexp", sym("err_v")]
                                                            ]
                                                        ]
                                                    ],
                                                    [sym("call"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("emsg"), sym("blk"), 1],
                                                    [
                                                        sym("let"),
                                                        [[sym("av"), sym("ptr"), [sym("alloca"), 8]]],
                                                        [sym("store"), sym("val"), sym("av"), 0, sym("emsg")],
                                                        [sym("call-void"), "rt_b_error", 1, sym("av")],
                                                        [sym("ret"), [None]]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("dv"),
                                                        sym("val"),
                                                        [
                                                            sym("call"),
                                                            "rt_w2p_pool_dec_out",
                                                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40],
                                                            1
                                                        ]
                                                    ]
                                                ],
                                                [sym("tailcall"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("dv"), sym("blk"), 0]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [sym("set!"), sym("bst"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0]],
                            [sym("if"), [sym("or"), [sym("=="), sym("bst"), 2], [sym("=="), sym("bst"), 3]], [sym("break")]],
                            [
                                sym("if"),
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_sb_fut"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [sym("sys-void"), sym("futex"), sym("blk"), 128, sym("bst"), 0, 0, 0]
                        ],
                        [
                            sym("let"),
                            [[sym("enc"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40]]],
                            [
                                sym("if"),
                                [sym("=="), sym("bst"), 2],
                                [
                                    sym("let"),
                                    [[sym("dv"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 1]]],
                                    [sym("tailcall"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("dv"), sym("blk"), 0]
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("err_msg"), sym("val"), [sym("call"), "rt_w2p_pool_dec_out", sym("enc"), 1]],
                                    [
                                        sym("emsg"),
                                        sym("val"),
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("and"), [sym("val->i64"), sym("err_msg")], 7], 2],
                                            sym("err_msg"),
                                            [sym("call"), "rt_b_format_sexp", sym("err_msg")]
                                        ]
                                    ]
                                ],
                                [sym("call"), "rt_w2p_fut_cache_and_free", sym("fut"), sym("emsg"), sym("blk"), 1],
                                [
                                    sym("let"),
                                    [[sym("av"), sym("ptr"), [sym("alloca"), 8]]],
                                    [sym("store"), sym("val"), sym("av"), 0, sym("emsg")],
                                    [sym("call-void"), "rt_b_error", 1, sym("av")],
                                    [sym("ret"), [None]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Returns Wave 2 Parallel actor PID/mailbox/stash primitives, cell-free capture freezing,
# spawn/send/recv/recv-timeout, and actor exit monitor notification routines.
def xa_air_rt_w2p_actor_routines():
    return [
        [
            sym("routine"),
            "rt_w2p_mon_alloc",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_mon_fl_lock"]],
                    [sym("fl"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_mon_freelist"]]]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("let"),
                    [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("fl"), 0]]],
                    [
                        sym("if"),
                        [sym("!="), sym("n"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("fl"), 0, [sym("load"), sym("i64"), [sym("i64->ptr"), sym("n")], 8]],
                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                            [sym("ret"), sym("n")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [sym("ret"), [sym("call"), "rt_perm_alloc", 16]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_mon_free",
            [[sym("n"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("n"), 0], [sym("ret")]],
            [
                sym("let"),
                [
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "rt_mon_fl_lock"]],
                    [sym("fl"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_mon_freelist"]]]
                ],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("n")], 8, [sym("load"), sym("i64"), sym("fl"), 0]],
                [sym("store"), sym("i64"), sym("fl"), 0, sym("n")],
                [sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_actor_ensure_self",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("cur_act"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264]], 0]
                    ]
                ],
                [sym("if"), [sym("!="), sym("cur_act"), 0], [sym("ret"), sym("cur_act")]],
                [
                    sym("let"),
                    [
                        [sym("tk"), sym("i64"), [sym("tc-load"), sym("thread-kind")]],
                        [
                            sym("nid"),
                            sym("i64"),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                        ],
                        [sym("lid"), sym("i64"), 0]
                    ],
                    [sym("set!"), sym("lid"), [sym("and"), sym("tk"), 4294967295]],
                    [
                        sym("if"),
                        [sym("=="), sym("lid"), 0],
                        [
                            sym("progn"),
                            [sym("set!"), sym("lid"), 1],
                            [sym("tc-store"), sym("thread-kind"), [sym("or"), [sym("shl"), sym("nid"), 32], 1]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("act"), sym("i64"), [sym("call"), "rt_perm_alloc", 120]]],
                        [
                            sym("if"),
                            [sym("=="), sym("act"), 0],
                            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0]]
                        ],
                        [sym("memset"), [sym("i64->ptr"), sym("act")], [sym("trunc"), sym("i8"), 0], 120],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 0, sym("lid")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 40, 1],
                        [
                            sym("let"),
                            [
                                [sym("alk"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
                                [sym("bkt"), sym("i64"), [sym("and"), sym("lid"), 1023]],
                                [sym("bkts"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_actor_buckets"]]]
                            ],
                            [sym("call-void"), "rt_spin_lock", sym("alk")],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("act")],
                                8,
                                [sym("loadx"), sym("i64"), sym("bkts"), sym("bkt"), 8, 0]
                            ],
                            [sym("storex"), sym("i64"), sym("bkts"), sym("bkt"), 8, 0, sym("act")],
                            [sym("call-void"), "rt_spin_unlock", sym("alk")]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264]], 0, sym("act")],
                        [sym("ret"), sym("act")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_actor_lookup",
            [[sym("local_id"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("lid"), sym("i64"), [sym("and"), sym("local_id"), 4294967295]],
                    [sym("alk"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
                    [sym("bkt"), sym("i64"), [sym("and"), sym("lid"), 1023]],
                    [sym("bkts"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_actor_buckets"]]]
                ],
                [sym("call-void"), "rt_spin_lock", sym("alk")],
                [
                    sym("let"),
                    [[sym("cur"), sym("i64"), [sym("loadx"), sym("i64"), sym("bkts"), sym("bkt"), 8, 0]]],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], sym("lid")],
                            [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("alk")], [sym("ret"), sym("cur")]]
                        ],
                        [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("alk")],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_actor_unlink",
            [[sym("act"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [
                        sym("lid"),
                        sym("i64"),
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0], 4294967295]
                    ],
                    [sym("alk"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
                    [sym("bkt"), sym("i64"), [sym("and"), sym("lid"), 1023]],
                    [sym("bkts"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_actor_buckets"]]]
                ],
                [sym("call-void"), "rt_spin_lock", sym("alk")],
                [
                    sym("let"),
                    [
                        [sym("cur"), sym("i64"), [sym("loadx"), sym("i64"), sym("bkts"), sym("bkt"), 8, 0]],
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
                                [sym("=="), sym("cur"), sym("act")],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("prev"), 0],
                                        [sym("storex"), sym("i64"), sym("bkts"), sym("bkt"), 8, 0, sym("nxt")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 8, sym("nxt")]
                                    ],
                                    [sym("break")]
                                ]
                            ],
                            [sym("set!"), sym("prev"), sym("cur")],
                            [sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("alk")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_actor_push_msg",
            [[sym("act"), sym("i64")], [sym("msg"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]],
                    [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [[sym("hd"), sym("i64"), [sym("load-acq"), sym("i64"), sym("ap"), 16]]],
                        [sym("store"), sym("i64"), sym("mp"), 0, sym("hd")],
                        [
                            sym("let-mv"),
                            [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                            [sym("cas"), sym("i64"), sym("ap"), 16, sym("hd"), sym("msg")],
                            [sym("if"), sym("ok"), [sym("break")]]
                        ]
                    ]
                ],
                [sym("xadd"), sym("i64"), sym("ap"), 32, 1],
                [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 32], 129, 1, 0, 0, 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_actor_send_if_alive",
            [[sym("act"), sym("i64")], [sym("msg"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 48]]],
                [sym("call-void"), "rt_spin_lock", sym("mlk")],
                [
                    sym("if"),
                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 40], 0],
                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("mlk")], [sym("ret"), 0]]
                ],
                [
                    sym("let"),
                    [
                        [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]],
                        [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("msg")]]
                    ],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [
                            sym("let"),
                            [[sym("hd"), sym("i64"), [sym("load-acq"), sym("i64"), sym("ap"), 16]]],
                            [sym("store"), sym("i64"), sym("mp"), 0, sym("hd")],
                            [
                                sym("let-mv"),
                                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                [sym("cas"), sym("i64"), sym("ap"), 16, sym("hd"), sym("msg")],
                                [sym("if"), sym("ok"), [sym("break")]]
                            ]
                        ]
                    ],
                    [sym("xadd"), sym("i64"), sym("ap"), 32, 1],
                    [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                    [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 32], 129, 1, 0, 0, 0],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_actor_drain_lifo",
            [[sym("act"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]],
                    [sym("cur"), sym("i64"), [sym("xchg"), sym("i64"), sym("ap"), 16, 0]]
                ],
                [sym("if"), [sym("=="), sym("cur"), 0], [sym("ret"), 0]],
                [
                    sym("let"),
                    [[sym("rev"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("let"),
                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("rev")],
                            [sym("set!"), sym("rev"), sym("cur")],
                            [sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("ap"), 24, sym("rev")],
                    [sym("ret"), sym("rev")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_cap_copy_one",
            [
                [sym("vw"), sym("i64")],
                [sym("ns"), sym("i64")],
                [sym("hp"), sym("i64")],
                [sym("os"), sym("i64")],
                [sym("ob"), sym("i64")],
                [sym("n_used"), sym("i64")],
                [sym("memo_base"), sym("i64")],
                [sym("bump_slot"), sym("i64")],
                [sym("dst_tc"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), sym("vw"), 7]]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("vw"), 7]],
                    [sym("ret"), sym("vw")]
                ],
                [
                    sym("let"),
                    [[sym("obj"), sym("i64"), [sym("-"), sym("vw"), sym("tg")]], [sym("midx"), sym("i64"), -1]],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("ns"), 0],
                            [sym("u>="), sym("obj"), sym("ns")],
                            [sym("u<"), sym("obj"), sym("hp")]
                        ],
                        [sym("set!"), sym("midx"), [sym("shr"), [sym("-"), sym("obj"), sym("ns")], 3]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("os"), 0],
                                [sym("u>="), sym("obj"), sym("os")],
                                [sym("u<"), sym("obj"), sym("ob")]
                            ],
                            [
                                sym("set!"),
                                sym("midx"),
                                [sym("+"), [sym("shr"), sym("n_used"), 3], [sym("shr"), [sym("-"), sym("obj"), sym("os")], 3]]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("midx"), 0],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("tg"), 5],
                                    [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0], 248], 40]
                                ],
                                [sym("ret"), -1]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("tg"), 2],
                                    [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0], 248], 144]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("call"), "rt_w2p_sbin_register_tc", sym("dst_tc"), [sym("-"), sym("obj"), 16]], 0],
                                    [sym("ret"), -1]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("tg"), 5],
                                    [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0], 248], 176]
                                ],
                                [
                                    sym("let"),
                                    [[sym("pend"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16]]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("pend"), 0], [sym("!="), sym("pend"), 1], [sym("!="), sym("pend"), 2]],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 64]], 0, 1]
                                    ]
                                ]
                            ],
                            [sym("ret"), sym("vw")]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("mp"),
                                sym("ptr"),
                                [sym("i64->ptr"), [sym("+"), sym("memo_base"), [sym("shl"), sym("midx"), 3]]]
                            ],
                            [sym("cached"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 0]]
                        ],
                        [sym("if"), [sym("!="), sym("cached"), 0], [sym("ret"), sym("cached")]],
                        [
                            sym("let*"),
                            [
                                [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]],
                                [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]],
                                [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]]
                            ],
                            [sym("if"), [sym("and"), [sym("=="), sym("tg"), 5], [sym("=="), sym("sub"), 40]], [sym("ret"), -1]],
                            [
                                sym("if"),
                                [sym("and"), [sym("=="), sym("tg"), 5], [sym("=="), sym("sub"), 176]],
                                [
                                    sym("let"),
                                    [[sym("pend"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16]]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("pend"), 0], [sym("!="), sym("pend"), 1], [sym("!="), sym("pend"), 2]],
                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend"), 64]], 0, 1]
                                    ]
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("bump_slot")]],
                                    [sym("dst"), sym("i64"), [sym("load"), sym("i64"), sym("bp"), 0]],
                                    [sym("nv"), sym("i64"), [sym("or"), sym("dst"), sym("tg")]]
                                ],
                                [sym("store"), sym("i64"), sym("bp"), 0, [sym("+"), sym("dst"), sym("totb")]],
                                [sym("store"), sym("i64"), sym("mp"), 0, sym("nv")],
                                [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("obj")], sym("totb")],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("=="), sym("tg"), 5], [sym("=="), sym("sub"), 176]],
                                    [
                                        sym("let"),
                                        [[sym("pend2"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("dst")], 16]]],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("pend2"), 0],
                                                [sym("!="), sym("pend2"), 1],
                                                [sym("!="), sym("pend2"), 2]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("call"), "rt_w1s_fut_weak_reg_tc", sym("dst_tc"), sym("dst"), sym("pend2"), 0], 0],
                                                [sym("ret"), -1],
                                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("pend2"), 56]], 0, 1]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("ret"), sym("nv")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_copy_capture",
            [[sym("clo"), sym("val")], [sym("dst_tc"), sym("i64")]],
            sym("->"),
            [sym("val"), sym("i64"), sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("cw"), sym("i64"), [sym("val->i64"), sym("clo")]],
                    [sym("cobj"), sym("i64"), [sym("-"), sym("cw"), 4]],
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("hp"), sym("i64"), [sym("hp-get")]],
                    [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                    [sym("ob"), sym("i64"), [sym("tc-load"), sym("old-bump")]],
                    [
                        sym("in_n"),
                        sym("b1"),
                        [
                            sym("and"),
                            [sym("!="), sym("ns"), 0],
                            [sym("u>="), sym("cobj"), sym("ns")],
                            [sym("u<"), sym("cobj"), sym("hp")]
                        ]
                    ],
                    [
                        sym("in_o"),
                        sym("b1"),
                        [
                            sym("and"),
                            [sym("!="), sym("os"), 0],
                            [sym("u>="), sym("cobj"), sym("os")],
                            [sym("u<"), sym("cobj"), sym("ob")]
                        ]
                    ]
                ],
                [sym("if"), [sym("not"), [sym("or"), sym("in_n"), sym("in_o")]], [sym("ret"), sym("clo"), 0, 0, 0]],
                [
                    sym("let*"),
                    [
                        [
                            sym("n_used"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("ns"), 0], [sym("u>"), sym("hp"), sym("ns")]],
                                [sym("and"), [sym("+"), [sym("-"), sym("hp"), sym("ns")], 7], -8],
                                0
                            ]
                        ],
                        [
                            sym("o_used"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("os"), 0], [sym("u>"), sym("ob"), sym("os")]],
                                [sym("and"), [sym("+"), [sym("-"), sym("ob"), sym("os")], 7], -8],
                                0
                            ]
                        ],
                        [
                            sym("cap_sz0"),
                            sym("i64"),
                            [sym("and"), [sym("+"), [sym("+"), sym("n_used"), sym("o_used")], 4095], -4096]
                        ],
                        [sym("cap_sz"), sym("i64"), [sym("if"), [sym("u<"), sym("cap_sz0"), 4096], 4096, sym("cap_sz0")]],
                        [sym("tot_map"), sym("i64"), [sym("shl"), sym("cap_sz"), 1]],
                        [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("tot_map"), 3, 34, -1, 0]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                        [sym("ret"), [None], -1, 0, 0]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("memo_base"), sym("i64"), [sym("+"), sym("m"), sym("cap_sz")]],
                            [sym("bump_slot"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bump_slot")], 0, sym("m")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("ncw"),
                                    sym("i64"),
                                    [
                                        sym("call"),
                                        "rt_w2p_cap_copy_one",
                                        sym("cw"),
                                        sym("ns"),
                                        sym("hp"),
                                        sym("os"),
                                        sym("ob"),
                                        sym("n_used"),
                                        sym("memo_base"),
                                        sym("bump_slot"),
                                        sym("dst_tc")
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("ncw"), -1],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("munmap"), sym("m"), sym("tot_map")],
                                    [sym("ret"), [None], -1, 0, 0]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("scan"), sym("i64"), sym("m")]],
                                [
                                    sym("while"),
                                    [sym("u<"), sym("scan"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bump_slot")], 0]],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 0]],
                                            [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]],
                                            [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]],
                                            [sym("sbeg"), sym("i64"), 0],
                                            [sym("send"), sym("i64"), 0]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("sub"), 8],
                                            [
                                                sym("progn"),
                                                [sym("set!"), sym("sbeg"), [sym("+"), sym("scan"), 8]],
                                                [sym("set!"), sym("send"), [sym("+"), sym("scan"), 24]]
                                            ],
                                            [
                                                sym("if"),
                                                [
                                                    sym("or"),
                                                    [sym("=="), sym("sub"), 24],
                                                    [sym("=="), sym("sub"), 120],
                                                    [sym("=="), sym("sub"), 152],
                                                    [sym("=="), sym("sub"), 176],
                                                    [sym("=="), sym("sub"), 200]
                                                ],
                                                [
                                                    sym("progn"),
                                                    [sym("set!"), sym("sbeg"), [sym("+"), sym("scan"), 8]],
                                                    [sym("set!"), sym("send"), [sym("+"), sym("scan"), 16]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("sub"), 168],
                                                    [
                                                        sym("progn"),
                                                        [sym("set!"), sym("sbeg"), [sym("+"), sym("scan"), 16]],
                                                        [sym("set!"), sym("send"), [sym("+"), sym("scan"), 24]]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("sub"), 32],
                                                        [
                                                            sym("progn"),
                                                            [sym("set!"), sym("sbeg"), [sym("+"), sym("scan"), 32]],
                                                            [sym("set!"), sym("send"), [sym("+"), sym("scan"), sym("totb")]]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("or"), [sym("=="), sym("sub"), 104], [sym("=="), sym("sub"), 232]],
                                                            [
                                                                sym("progn"),
                                                                [sym("set!"), sym("sbeg"), [sym("+"), sym("scan"), 16]],
                                                                [sym("set!"), sym("send"), [sym("+"), sym("scan"), sym("totb")]]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("p"), sym("i64"), sym("sbeg")]],
                                            [
                                                sym("while"),
                                                [sym("u<"), sym("p"), sym("send")],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0]],
                                                        [
                                                            sym("nv"),
                                                            sym("i64"),
                                                            [
                                                                sym("call"),
                                                                "rt_w2p_cap_copy_one",
                                                                sym("ov"),
                                                                sym("ns"),
                                                                sym("hp"),
                                                                sym("os"),
                                                                sym("ob"),
                                                                sym("n_used"),
                                                                sym("memo_base"),
                                                                sym("bump_slot"),
                                                                sym("dst_tc")
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("nv"), -1],
                                                        [
                                                            sym("progn"),
                                                            [sym("sys-void"), sym("munmap"), sym("m"), sym("tot_map")],
                                                            [sym("ret"), [None], -1, 0, 0]
                                                        ]
                                                    ],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0, sym("nv")]
                                                ],
                                                [sym("set!"), sym("p"), [sym("+"), sym("p"), 8]]
                                            ]
                                        ],
                                        [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]]
                                    ]
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("final_bump"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bump_slot")], 0]],
                                    [sym("keep_end"), sym("i64"), [sym("and"), [sym("+"), sym("final_bump"), 4095], -4096]],
                                    [sym("unmap_beg"), sym("i64"), sym("keep_end")],
                                    [sym("unmap_sz"), sym("i64"), [sym("-"), [sym("+"), sym("m"), sym("tot_map")], sym("unmap_beg")]]
                                ],
                                [
                                    sym("if"),
                                    [sym(">"), sym("unmap_sz"), 0],
                                    [sym("sys-void"), sym("munmap"), sym("unmap_beg"), sym("unmap_sz")]
                                ],
                                [sym("ret"), [sym("i64->val"), sym("ncw")], sym("m"), sym("final_bump"), sym("keep_end")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_make_pid",
            [[sym("node"), sym("val")], [sym("local"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("let"),
                [
                    [sym("wn"), sym("i64"), [sym("val->i64"), sym("node")]],
                    [sym("wl"), sym("i64"), [sym("val->i64"), sym("local")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wn"), 7], 0], [sym("!="), [sym("and"), sym("wl"), 7], 0]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_pid_rng"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("ni"), sym("i64"), [sym("sar"), sym("wn"), 3]],
                        [sym("li"), sym("i64"), [sym("sar"), sym("wl"), 3]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("ni"), 0],
                            [sym("u>"), sym("ni"), 4294967295],
                            [sym("<"), sym("li"), 0],
                            [sym("u>"), sym("li"), 4294967295]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_pid_rng"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("raw"),
                                sym("i64"),
                                [sym("or"), [sym("shl"), sym("ni"), 32], [sym("and"), sym("li"), 4294967295]]
                            ],
                            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0, 4168],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8, sym("raw")],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_pidp",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 5], [sym("ret"), [None]]],
                [
                    sym("if"),
                    [
                        sym("=="),
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                        72
                    ],
                    [sym("ret"), [sym("true")]]
                ],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_self",
            None,
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [sym("call"), "rt_w2p_actor_ensure_self"],
            [
                sym("let*"),
                [
                    [
                        sym("nid"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                    ],
                    [sym("lid"), sym("i64"), [sym("and"), [sym("tc-load"), sym("thread-kind")], 4294967295]],
                    [sym("raw"), sym("i64"), [sym("or"), [sym("shl"), sym("nid"), 32], sym("lid")]],
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0, 4168],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8, sym("raw")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_actor_exit_cleanup",
            [[sym("act"), sym("i64")], [sym("err_flag"), sym("i64")]],
            sym("->"),
            None,
            [sym("call-void"), "rt_w2p_actor_unlink", sym("act")],
            [
                sym("let"),
                [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 48]], [sym("mons"), sym("i64"), 0]],
                [sym("call-void"), "rt_spin_lock", sym("mlk")],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 40, 0],
                [sym("set!"), sym("mons"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 56]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 56, 0],
                [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                [
                    sym("let"),
                    [[sym("pend_amsg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 88]]],
                    [
                        sym("if"),
                        [sym("!="), sym("pend_amsg"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 88, 0],
                            [sym("call-void"), "rt_w2p_msg_free", sym("pend_amsg")]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("fcur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 24, 0],
                    [
                        sym("while"),
                        [sym("!="), sym("fcur"), 0],
                        [
                            sym("let"),
                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fcur")], 0]]],
                            [sym("call-void"), "rt_w2p_msg_free", sym("fcur")],
                            [sym("set!"), sym("fcur"), sym("nxt")]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("lcur"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 0]]],
                    [
                        sym("while"),
                        [sym("!="), sym("lcur"), 0],
                        [
                            sym("let"),
                            [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("lcur")], 0]]],
                            [sym("call-void"), "rt_w2p_msg_free", sym("lcur")],
                            [sym("set!"), sym("lcur"), sym("nxt")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_w2p_sbin_release_all", 1],
                [
                    sym("let"),
                    [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                    [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
                    [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                    [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("mons"), 0],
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
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 0], 4294967295]
                            ],
                            [sym("raw_pid"), sym("i64"), [sym("or"), [sym("shl"), sym("nid"), 32], sym("lid")]],
                            [sym("mc"), sym("i64"), sym("mons")]
                        ],
                        [
                            sym("while"),
                            [sym("!="), sym("mc"), 0],
                            [
                                sym("let"),
                                [
                                    [sym("wid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mc")], 0]],
                                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("mc")], 8]]
                                ],
                                [sym("call-void"), "rt_w2p_mon_free", sym("mc")],
                                [
                                    sym("let"),
                                    [[sym("wact"), sym("i64"), [sym("call"), "rt_w2p_actor_lookup", sym("wid")]]],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("wact"), 0],
                                            [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("wact")], 40], 0]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("enc"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", 0]]],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("enc"), 0],
                                                [
                                                    sym("let"),
                                                    [
                                                        [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("enc"), 24]]],
                                                        [sym("plen"), sym("i64"), 33]
                                                    ],
                                                    [sym("store"), sym("i8"), sym("p"), 0, [sym("trunc"), sym("i8"), 5]],
                                                    [sym("store"), sym("i8"), sym("p"), 1, [sym("trunc"), sym("i8"), 4]],
                                                    [sym("store"), sym("i32"), sym("p"), 2, [sym("trunc"), sym("i32"), 4]],
                                                    [sym("store"), sym("i8"), sym("p"), 6, [sym("trunc"), sym("i8"), 100]],
                                                    [sym("store"), sym("i8"), sym("p"), 7, [sym("trunc"), sym("i8"), 111]],
                                                    [sym("store"), sym("i8"), sym("p"), 8, [sym("trunc"), sym("i8"), 119]],
                                                    [sym("store"), sym("i8"), sym("p"), 9, [sym("trunc"), sym("i8"), 110]],
                                                    [sym("store"), sym("i8"), sym("p"), 10, [sym("trunc"), sym("i8"), 5]],
                                                    [sym("store"), sym("i8"), sym("p"), 11, [sym("trunc"), sym("i8"), 8]],
                                                    [sym("store"), sym("i64"), sym("p"), 12, sym("raw_pid")],
                                                    [sym("store"), sym("i8"), sym("p"), 20, [sym("trunc"), sym("i8"), 5]],
                                                    [sym("store"), sym("i8"), sym("p"), 21, [sym("trunc"), sym("i8"), 4]],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("err_flag"), 0],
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
                                                    ],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("enc")], 16, sym("plen")],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), [sym("call"), "rt_w2p_actor_send_if_alive", sym("wact"), sym("enc")], 0],
                                                        [sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("mc"), sym("nxt")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_actor_child_entry",
            [[sym("act"), sym("i64")]],
            sym("->"),
            None,
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 264]], 0, sym("act")],
                [
                    sym("let*"),
                    [
                        [
                            sym("wclo"),
                            sym("val"),
                            [sym("call"), "rt_alloc_clo", [sym("sym-addr"), "rt_w2p_apply_list_entry"], 0, 0, [None]]
                        ],
                        [sym("res"), sym("val"), [sym("call-rt"), "rt_b_xa_try", sym("wclo")]]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 63392]],
                        0,
                        0
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("act")], 96, 0],
                    [
                        sym("let*"),
                        [
                            [
                                sym("tag"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("res")], 5]], 16]
                            ],
                            [
                                sym("is_err"),
                                sym("i64"),
                                [sym("if"), [sym("!="), [sym("call"), "rt_w2p_is_ok_sym", sym("tag")], 0], 0, 1]
                            ],
                            [sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69632]], 0], 0],
                            [
                                sym("let"),
                                [
                                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                                    [sym("nsz"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                                    [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                                    [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
                                    [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                                    [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]],
                                    [sym("rb"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
                                    [sym("rc"), sym("i64"), [sym("tc-load"), sym("remset-cap")]]
                                ],
                                [sym("hp-set"), 0],
                                [sym("hl-set"), 0],
                                [sym("tc-store"), sym("nursery-start"), 0],
                                [sym("tc-store"), sym("nursery-end"), 0],
                                [sym("tc-store"), sym("nursery-size"), 0],
                                [sym("tc-store"), sym("old-start"), 0],
                                [sym("tc-store"), sym("old-end"), 0],
                                [sym("tc-store"), sym("old-bump"), 0],
                                [sym("tc-store"), sym("old-alt-start"), 0],
                                [sym("tc-store"), sym("old-alt-end"), 0],
                                [sym("tc-store"), sym("remset-buf"), 0],
                                [sym("tc-store"), sym("remset-count"), 0],
                                [sym("tc-store"), sym("remset-cap"), 0],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("ns"), 0], [sym(">"), sym("nsz"), 0]],
                                    [sym("sys-void"), sym("munmap"), sym("ns"), sym("nsz")]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("os"), 0], [sym("u>"), sym("oe"), sym("os")]],
                                    [sym("sys-void"), sym("munmap"), sym("os"), [sym("-"), sym("oe"), sym("os")]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("alt_s"), 0],
                                        [sym("!="), sym("alt_s"), sym("os")],
                                        [sym("!="), sym("alt_s"), sym("ns")],
                                        [sym("u>"), sym("alt_e"), sym("alt_s")]
                                    ],
                                    [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("rb"), 0], [sym(">"), sym("rc"), 0]],
                                    [sym("sys-void"), sym("munmap"), sym("rb"), [sym("shl"), sym("rc"), 3]]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_w2p_actor_exit_cleanup", sym("act"), sym("is_err")]
                    ]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 64]],
                    [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 72]],
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("tid"), sym("i64"), [sym("sys"), sym("gettid")]]
                ],
                [sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_spawn",
            [[sym("fn"), sym("val")], [sym("args"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_w2p_in_jit_call_p"], 0],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_jit_spawn"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fn")], 7], 4],
                [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [None]]]
            ],
            [sym("call-void"), "rt_w2p_reap_dead_threads"],
            [sym("call-void"), "rt_w2p_enter_multicore"],
            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_ok"]],
            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_err"]],
            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_down"]],
            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_normal"]],
            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_error"]],
            [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_noproc"]],
            [sym("call"), "rt_w2p_actor_ensure_self"],
            [
                sym("let"),
                [[sym("amsg"), sym("i64"), [sym("call"), "rt_wire_encode", sym("args"), 256]]],
                [
                    sym("let"),
                    [
                        [sym("lid"), sym("i64"), [sym("call"), "rt_w2p_alloc_local_id"]],
                        [sym("act"), sym("i64"), [sym("call"), "rt_perm_alloc_try", 120]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("act"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                            [sym("call-void"), "rt_gc_oom"],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0, 2097152, 3, 34, -1, 0]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("stk"), 0], [sym("u>"), sym("stk"), -4096]],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), [sym("sys"), sym("mprotect"), sym("stk"), 4096, 0], 0],
                            [
                                sym("progn"),
                                [sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("semi"), sym("i64"), [sym("call"), "rt_w2p_semi_sz"]],
                                [sym("nsz"), sym("i64"), [sym("if"), [sym("u>"), sym("semi"), 2097152], 2097152, sym("semi")]],
                                [
                                    sym("tc"),
                                    sym("i64"),
                                    [
                                        sym("call"),
                                        "rt_w2p_alloc_thread_tc",
                                        sym("lid"),
                                        1,
                                        sym("nsz"),
                                        [sym("+"), sym("stk"), 131072],
                                        0,
                                        0,
                                        0
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("tc"), 0],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                    [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("let-mv"),
                                [
                                    [sym("c_fn"), sym("val")],
                                    [sym("cap_b"), sym("i64")],
                                    [sym("cap_bump"), sym("i64")],
                                    [sym("cap_e"), sym("i64")]
                                ],
                                [sym("call"), "rt_w2p_copy_capture", sym("fn"), sym("tc")],
                                [
                                    sym("if"),
                                    [sym("<"), sym("cap_b"), 0],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
                                        [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
                                        [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                                        [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                                        [
                                            sym("let"),
                                            [
                                                [sym("ns0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16]],
                                                [sym("rb0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 120]],
                                                [sym("rc0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 136]]
                                            ],
                                            [sym("if"), [sym("!="), sym("ns0"), 0], [sym("sys-void"), sym("munmap"), sym("ns0"), sym("nsz")]],
                                            [
                                                sym("if"),
                                                [sym("and"), [sym("!="), sym("rb0"), 0], [sym(">"), sym("rc0"), 0]],
                                                [sym("sys-void"), sym("munmap"), sym("rb0"), [sym("shl"), sym("rc0"), 3]]
                                            ]
                                        ],
                                        [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                        [sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                        [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_msg_err"]],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym(">"), sym("cap_b"), 0],
                                    [
                                        sym("let"),
                                        [[sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tc")]]],
                                        [sym("store"), sym("i64"), sym("tp"), 40, sym("cap_b")],
                                        [sym("store"), sym("i64"), sym("tp"), 48, sym("cap_e")],
                                        [sym("store"), sym("i64"), sym("tp"), 56, sym("cap_bump")],
                                        [sym("store"), sym("i64"), sym("tp"), 64, 0],
                                        [sym("store"), sym("i64"), sym("tp"), 72, 0]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("act")]]],
                                    [sym("memset"), sym("ap"), [sym("trunc"), sym("i8"), 0], 120],
                                    [sym("store"), sym("i64"), sym("ap"), 0, sym("lid")],
                                    [sym("store-rel"), sym("i64"), sym("ap"), 40, 1],
                                    [sym("store"), sym("i64"), sym("ap"), 64, sym("stk")],
                                    [sym("store"), sym("i64"), sym("ap"), 72, 2097152],
                                    [sym("store"), sym("val"), sym("ap"), 80, sym("c_fn")],
                                    [sym("store"), sym("i64"), sym("ap"), 88, sym("amsg")],
                                    [sym("store"), sym("i64"), sym("ap"), 96, sym("cap_b")],
                                    [sym("store"), sym("i64"), sym("ap"), 104, sym("cap_bump")],
                                    [sym("store"), sym("i64"), sym("ap"), 112, sym("cap_e")]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [sym("alk"), sym("i64"), [sym("sym-addr"), "rt_actor_lock"]],
                                        [sym("bkt"), sym("i64"), [sym("and"), sym("lid"), 1023]],
                                        [sym("bkts"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_actor_buckets"]]]
                                    ],
                                    [sym("call-void"), "rt_spin_lock", sym("alk")],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("act")],
                                        8,
                                        [sym("loadx"), sym("i64"), sym("bkts"), sym("bkt"), 8, 0]
                                    ],
                                    [sym("storex"), sym("i64"), sym("bkts"), sym("bkt"), 8, 0, sym("act")],
                                    [sym("call-void"), "rt_spin_unlock", sym("alk")]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("tid"),
                                            sym("i64"),
                                            [
                                                sym("call"),
                                                "rt_clone_thread",
                                                [sym("sym-addr"), "rt_w2p_actor_child_entry"],
                                                sym("act"),
                                                [sym("+"), sym("stk"), 2097136],
                                                sym("tc")
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("tid"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_w2p_actor_unlink", sym("act")],
                                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 40, 0],
                                            [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
                                            [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 0],
                                            [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc")],
                                            [sym("call-void"), "rt_w1s_fut_weak_unmap_tab", sym("tc")],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("ns0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 16]],
                                                    [sym("rb0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 120]],
                                                    [sym("rc0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 136]]
                                                ],
                                                [sym("if"), [sym("!="), sym("ns0"), 0], [sym("sys-void"), sym("munmap"), sym("ns0"), sym("nsz")]],
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym("!="), sym("rb0"), 0], [sym(">"), sym("rc0"), 0]],
                                                    [sym("sys-void"), sym("munmap"), sym("rb0"), [sym("shl"), sym("rc0"), 3]]
                                                ]
                                            ],
                                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                            [sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                            [
                                                sym("if"),
                                                [sym(">"), sym("cap_b"), 0],
                                                [sym("sys-void"), sym("munmap"), sym("cap_b"), [sym("-"), sym("cap_e"), sym("cap_b")]]
                                            ],
                                            [sym("call-void"), "rt_w2p_msg_free", sym("amsg")],
                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                                            [sym("ret"), [None]]
                                        ]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("nid"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0]
                                            ],
                                            [
                                                sym("raw"),
                                                sym("i64"),
                                                [sym("or"), [sym("shl"), sym("nid"), 32], [sym("and"), sym("lid"), 4294967295]]
                                            ],
                                            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16]]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0, 4168],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 8, sym("raw")],
                                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_send",
            [[sym("pid"), sym("val")], [sym("msg"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("wp"), sym("i64"), [sym("val->i64"), sym("pid")]]],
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
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_not_pid"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("raw_pid"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 5]], 8]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0],
                            0
                        ],
                        [sym("call-void"), "rt_w2p_enter_multicore"]
                    ],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 264]], 0],
                            0
                        ],
                        [sym("call"), "rt_w2p_actor_ensure_self"]
                    ],
                    [
                        sym("let"),
                        [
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
                                sym("let*"),
                                [
                                    [sym("mw"), sym("i64"), [sym("val->i64"), sym("msg")]],
                                    [sym("is_fx"), sym("b1"), [sym("=="), [sym("and"), sym("mw"), 7], 0]],
                                    [sym("is_nil"), sym("b1"), [sym("=="), sym("mw"), 7]],
                                    [sym("is_t"), sym("b1"), [sym("=="), sym("mw"), [sym("val->i64"), [sym("true")]]]],
                                    [sym("enc"), sym("i64"), 0]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), sym("is_fx"), sym("is_nil"), sym("is_t")],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("enc"), [sym("call"), "rt_w2p_msg_alloc", 0]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("enc"), 0],
                                            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [None]]]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("enc")],
                                            16,
                                            [sym("if"), sym("is_t"), [sym("or"), [sym("shl"), 1, 59], 1], [sym("shl"), 1, 59]]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("enc")],
                                            24,
                                            [sym("if"), sym("is_t"), 0, sym("mw")]
                                        ]
                                    ],
                                    [sym("set!"), sym("enc"), [sym("call"), "rt_wire_encode", sym("msg"), 256]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("act"), sym("i64"), [sym("call"), "rt_w2p_actor_lookup", sym("dst_local")]]],
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("=="), sym("act"), 0],
                                            [sym("=="), [sym("call"), "rt_w2p_actor_send_if_alive", sym("act"), sym("enc")], 0]
                                        ],
                                        [sym("call-void"), "rt_w2p_msg_free", sym("enc")]
                                    ]
                                ],
                                [sym("ret"), sym("msg")]
                            ],
                            [
                                sym("let"),
                                [[sym("peer"), sym("i64"), [sym("call"), "rt_w2p_peer_lookup", sym("dst_node")]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("peer"), 0],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("enc"), sym("i64"), [sym("call"), "rt_wire_encode", sym("msg"), 1]],
                                        [
                                            sym("plen"),
                                            sym("i64"),
                                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("enc")], 16], 4294967295]
                                        ],
                                        [sym("hdr"), sym("ptr"), [sym("alloca"), 16]],
                                        [sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("now"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                                            [sym("ret"), [None]]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("dl"), sym("i64"), [sym("+"), sym("now"), 999999999]]],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("call"), "rt_w2p_tcp_lock_until", [sym("+"), sym("peer"), 16], sym("dl")], 0],
                                            [
                                                sym("progn"),
                                                [sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                                                [sym("ret"), [None]]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("fd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8]]],
                                            [
                                                sym("if"),
                                                [sym("<"), sym("fd"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16]],
                                                    [sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                                                    [sym("ret"), [None]]
                                                ]
                                            ],
                                            [sym("store"), sym("i32"), sym("hdr"), 0, [sym("trunc"), sym("i32"), sym("plen")]],
                                            [sym("store"), sym("i64"), sym("hdr"), 4, sym("raw_pid")],
                                            [
                                                sym("let*"),
                                                [
                                                    [
                                                        sym("ok1"),
                                                        sym("i64"),
                                                        [sym("call"), "rt_w2p_tcp_write_until", sym("fd"), [sym("ptr->i64"), sym("hdr")], 12, sym("dl")]
                                                    ],
                                                    [
                                                        sym("ok2"),
                                                        sym("i64"),
                                                        [
                                                            sym("if"),
                                                            [sym("=="), sym("ok1"), 0],
                                                            [
                                                                sym("call"),
                                                                "rt_w2p_tcp_write_until",
                                                                sym("fd"),
                                                                [sym("+"), sym("enc"), 24],
                                                                sym("plen"),
                                                                sym("dl")
                                                            ],
                                                            -1
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("<"), sym("ok2"), 0],
                                                    [
                                                        sym("progn"),
                                                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("peer")], 8, -1],
                                                        [sym("sys-void"), sym("close"), sym("fd")],
                                                        [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16]],
                                                        [sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                                                        [sym("ret"), [None]]
                                                    ]
                                                ],
                                                [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("peer"), 16]],
                                                [sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                                                [sym("ret"), sym("msg")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_recv_mbox_impl",
            [[sym("dl_ns"), sym("i64")]],
            sym("->"),
            [sym("val"), sym("i64")],
            [
                sym("let"),
                [[sym("tc0"), sym("i64"), [sym("tc-load"), sym("base")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 69720]], 0], 0],
                    [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc0")]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("act"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc0"), 264]], 0]
                        ],
                        [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("act"), 0],
                        [sym("set!"), sym("act"), [sym("call"), "rt_w2p_actor_ensure_self"]]
                    ],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [
                            sym("let"),
                            [[sym("m"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 24]]],
                            [
                                sym("if"),
                                [sym("=="), sym("m"), 0],
                                [
                                    sym("let"),
                                    [[sym("seq"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 32]]],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 16], 0],
                                        [
                                            sym("let"),
                                            [[sym("raw"), sym("i64"), [sym("xchg"), sym("i64"), [sym("i64->ptr"), sym("act")], 16, 0]]],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("raw"), 0],
                                                [
                                                    sym("if"),
                                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("raw")], 0], 0],
                                                    [sym("set!"), sym("m"), sym("raw")],
                                                    [
                                                        sym("let"),
                                                        [[sym("rev"), sym("i64"), 0], [sym("c"), sym("i64"), sym("raw")]],
                                                        [
                                                            sym("while"),
                                                            [sym("!="), sym("c"), 0],
                                                            [
                                                                sym("let"),
                                                                [[sym("nx"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("c")], 0]]],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("c")], 0, sym("rev")],
                                                                [sym("set!"), sym("rev"), sym("c")],
                                                                [sym("set!"), sym("c"), sym("nx")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("store"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), sym("act")],
                                                            24,
                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rev")], 0]
                                                        ],
                                                        [sym("set!"), sym("m"), sym("rev")]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("m"), 0],
                                        [
                                            sym("progn"),
                                            [sym("if"), [sym("=="), sym("dl_ns"), 0], [sym("ret"), [None], 0]],
                                            [
                                                sym("if"),
                                                [sym(">"), sym("dl_ns"), 0],
                                                [
                                                    sym("let"),
                                                    [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                                    [
                                                        sym("if"),
                                                        [sym("or"), [sym("<"), sym("now"), 0], [sym(">="), sym("now"), sym("dl_ns")]],
                                                        [sym("ret"), [None], 0]
                                                    ],
                                                    [
                                                        sym("let*"),
                                                        [
                                                            [sym("rem"), sym("i64"), [sym("-"), sym("dl_ns"), sym("now")]],
                                                            [sym("sec"), sym("i64"), [sym("udiv"), sym("rem"), 1000000000]],
                                                            [sym("nsec"), sym("i64"), [sym("-"), sym("rem"), [sym("*"), sym("sec"), 1000000000]]],
                                                            [sym("tsp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]
                                                        ],
                                                        [sym("store"), sym("i64"), sym("tsp"), 0, sym("sec")],
                                                        [sym("store"), sym("i64"), sym("tsp"), 8, sym("nsec")],
                                                        [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 32], 128, sym("seq"), sym("ts_i"), 0, 0]
                                                    ]
                                                ],
                                                [sym("sys-void"), sym("futex"), [sym("+"), sym("act"), 32], 128, sym("seq"), 0, 0, 0]
                                            ],
                                            [sym("continue")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("act")],
                                    24,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 16]]],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("fl"), [sym("shl"), 1, 59]], 0],
                                    [
                                        sym("let"),
                                        [[sym("imm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 24]]],
                                        [sym("call-void"), "rt_w2p_msg_free", sym("m")],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), sym("fl"), 1], 0],
                                            [sym("ret"), [sym("true")], 1],
                                            [sym("ret"), [sym("i64->val"), sym("imm")], 1]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("let-mv"),
                                [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
                                [sym("call"), "rt_wire_decode", sym("m")],
                                [sym("call-void"), "rt_w2p_msg_free", sym("m")],
                                [
                                    sym("let"),
                                    [[sym("tc1"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc1"), 69720]], 0], 0],
                                        [sym("call-void"), "rt_w2p_fut_drain_dead", sym("tc1")]
                                    ]
                                ],
                                [sym("if"), [sym("!="), sym("ok"), 0], [sym("ret"), sym("mv"), 1]]
                            ]
                        ]
                    ],
                    [sym("ret"), [None], 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_recv",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("st"), sym("val"), [sym("tc-load"), sym("root-stash")]]],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("st")], 7], 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("hd"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1]], 8]
                            ],
                            [
                                sym("tl"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1]], 16]
                            ]
                        ],
                        [sym("tc-store"), sym("root-stash"), sym("tl")],
                        [sym("ret"), sym("hd")]
                    ]
                ]
            ],
            [
                sym("let-mv"),
                [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
                [sym("call"), "rt_w2p_recv_mbox_impl", -1],
                [sym("ret"), sym("mv")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_recv_timeout",
            [[sym("ms"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("wm"), sym("i64"), [sym("val->i64"), sym("ms")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wm"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("st"), sym("val"), [sym("tc-load"), sym("root-stash")]]],
                    [
                        sym("if"),
                        [sym("=="), [sym("and"), [sym("val->i64"), sym("st")], 7], 1],
                        [
                            sym("let"),
                            [
                                [
                                    sym("hd"),
                                    sym("val"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1]], 8]
                                ],
                                [
                                    sym("tl"),
                                    sym("val"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("st")], 1]], 16]
                                ]
                            ],
                            [sym("tc-store"), sym("root-stash"), sym("tl")],
                            [
                                sym("let"),
                                [[sym("ok_s"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_ok"]]]],
                                [sym("ret"), [sym("call"), "rt_b_cons", sym("ok_s"), sym("hd")]]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [[sym("m"), sym("i64"), [sym("sar"), sym("wm"), 3]], [sym("dl"), sym("i64"), 0]],
                    [
                        sym("if"),
                        [sym(">"), sym("m"), 0],
                        [
                            sym("let"),
                            [
                                [sym("mc"), sym("i64"), [sym("if"), [sym(">"), sym("m"), 4611686018427], 4611686018427, sym("m")]],
                                [sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]
                            ],
                            [
                                sym("if"),
                                [sym(">="), sym("now"), 0],
                                [sym("set!"), sym("dl"), [sym("+"), sym("now"), [sym("*"), sym("mc"), 1000000]]]
                            ]
                        ]
                    ],
                    [
                        sym("let-mv"),
                        [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
                        [sym("call"), "rt_w2p_recv_mbox_impl", sym("dl")],
                        [sym("if"), [sym("=="), sym("ok"), 0], [sym("ret"), [None]]],
                        [
                            sym("let"),
                            [
                                [sym("mv_keep"), sym("val"), sym("mv")],
                                [sym("ok_s"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_ok"]]]
                            ],
                            [sym("ret"), [sym("call"), "rt_b_cons", sym("ok_s"), sym("mv_keep")]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_recv_stash_take",
            None,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("st"), sym("val"), [sym("tc-load"), sym("root-stash")]]],
                [sym("tc-store"), sym("root-stash"), [None]],
                [sym("ret"), [sym("if"), [sym("=="), [sym("val->i64"), sym("st")], 0], [None], sym("st")]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_recv_stash_put",
            [[sym("lst"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("if"),
                [sym("!="), [sym("val->i64"), sym("lst")], 7],
                [
                    sym("let"),
                    [[sym("cur"), sym("val"), sym("lst")], [sym("cnt"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("!="), [sym("val->i64"), sym("cur")], 7],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                            [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [None]]]
                        ],
                        [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]],
                        [
                            sym("if"),
                            [sym("u>"), sym("cnt"), 33554432],
                            [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [None]]]
                        ],
                        [
                            sym("set!"),
                            sym("cur"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("ad"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
                        [
                            sym("if"),
                            [sym(">"), sym("ad"), 0],
                            [
                                sym("let"),
                                [
                                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                    [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("lst")], 1]],
                                    [
                                        sym("a0"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 63424]], 0]
                                    ],
                                    [sym("cur_hp"), sym("i64"), [sym("hp-get")]]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("u>="), sym("obj"), sym("a0")], [sym("u<"), sym("obj"), sym("cur_hp")]],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("top"),
                                                sym("ptr"),
                                                [
                                                    sym("i64->ptr"),
                                                    [sym("+"), [sym("+"), sym("tc"), 63424], [sym("shl"), [sym("-"), sym("ad"), 1], 5]]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            sym("top"),
                                            16,
                                            [sym("or"), [sym("load"), sym("i64"), sym("top"), 16], 1]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            [sym("tc-store"), sym("root-stash"), sym("lst")],
            [sym("ret"), [None]]
        ],
        [
            sym("routine"),
            "rt_b_recv_deadline",
            [[sym("ms"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("wm"), sym("i64"), [sym("val->i64"), sym("ms")]]],
                [sym("if"), [sym("=="), sym("wm"), 7], [sym("ret"), [sym("i64->val"), -8]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wm"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("m"), sym("i64"), [sym("sar"), sym("wm"), 3]]],
                    [sym("if"), [sym("<="), sym("m"), 0], [sym("ret"), [sym("i64->val"), 0]]],
                    [
                        sym("let"),
                        [
                            [sym("mc"), sym("i64"), [sym("if"), [sym(">"), sym("m"), 1000000000], 1000000000, sym("m")]],
                            [sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]
                        ],
                        [sym("if"), [sym("<"), sym("now"), 0], [sym("ret"), [sym("i64->val"), 0]]],
                        [
                            sym("let*"),
                            [
                                [sym("dl"), sym("i64"), [sym("+"), sym("now"), [sym("*"), sym("mc"), 1000000]]],
                                [sym("mx"), sym("i64"), 1152921504606846975],
                                [sym("clamped"), sym("i64"), [sym("if"), [sym("u>"), sym("dl"), sym("mx")], sym("mx"), sym("dl")]]
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("clamped"), 3]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_recv_mbox_raw",
            [[sym("dl"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("wd"), sym("i64"), [sym("val->i64"), sym("dl")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wd"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let-mv"),
                    [[sym("mv"), sym("val")], [sym("ok"), sym("i64")]],
                    [sym("call"), "rt_w2p_recv_mbox_impl", [sym("sar"), sym("wd"), 3]],
                    [sym("if"), [sym("=="), sym("ok"), 0], [sym("ret"), [None]]],
                    [
                        sym("let"),
                        [
                            [sym("mv_keep"), sym("val"), sym("mv")],
                            [sym("ok_s"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_ok"]]]
                        ],
                        [sym("ret"), [sym("call"), "rt_b_cons", sym("ok_s"), sym("mv_keep")]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_monitor",
            [[sym("pid"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 32],
            [
                sym("let"),
                [[sym("wp"), sym("i64"), [sym("val->i64"), sym("pid")]]],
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
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_not_pid"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [sym("call-void"), "rt_w2p_enter_multicore"],
                [
                    sym("let*"),
                    [
                        [sym("self_act"), sym("i64"), [sym("call"), "rt_w2p_actor_ensure_self"]],
                        [
                            sym("raw_pid"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pid")], 5]], 8]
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
                            [[sym("target"), sym("i64"), [sym("call"), "rt_w2p_actor_lookup", sym("dst_local")]]],
                            [
                                sym("if"),
                                [sym("!="), sym("target"), 0],
                                [
                                    sym("let"),
                                    [
                                        [sym("mn"), sym("i64"), [sym("call"), "rt_w2p_mon_alloc"]],
                                        [sym("mlk"), sym("i64"), [sym("+"), sym("target"), 48]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("mn"), 0],
                                        [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), [None]]]
                                    ],
                                    [sym("call-void"), "rt_spin_lock", sym("mlk")],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("target")], 40], 0],
                                        [
                                            sym("progn"),
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("mn")],
                                                0,
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("self_act")], 0]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("mn")],
                                                8,
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("target")], 56]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("target")], 56, sym("mn")],
                                            [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                            [sym("ret"), [sym("true")]]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                                    [sym("call-void"), "rt_w2p_mon_free", sym("mn")]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("np"),
                                sym("val"),
                                [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_noproc"]]
                            ],
                            [sym("dn"), sym("val"), [sym("call"), "rt_b_string_to_symbol", [sym("data"), "rt_d_w2p_sym_down"]]],
                            [
                                sym("msg_val"),
                                sym("val"),
                                [
                                    sym("call"),
                                    "rt_b_cons",
                                    sym("dn"),
                                    [sym("call"), "rt_b_cons", sym("pid"), [sym("call"), "rt_b_cons", sym("np"), [None]]]
                                ]
                            ],
                            [sym("enc"), sym("i64"), [sym("call"), "rt_wire_encode", sym("msg_val"), 0]]
                        ],
                        [sym("call-void"), "rt_w2p_actor_push_msg", sym("self_act"), sym("enc")],
                        [sym("ret"), [sym("true")]]
                    ]
                ]
            ]
        ]
    ]

# Returns Wave 2 Parallel distributed TCP actor transport: node-listen, node-connect,
# ALIEN_NODE_COOKIE ALNODE02 HMAC-SHA256 mutual auth handshake, and framed wire dispatch.
def xa_air_rt_w2p_tcp_routines():
    return [
        [
            sym("routine"),
            "rt_w2p_env_get",
            [[sym("key_ptr"), sym("i64")], [sym("key_len"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("ep"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("ep"), 0], [sym("ret"), 0, 0]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [[sym("ent"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], 0]]],
                        [sym("if"), [sym("=="), sym("ent"), 0], [sym("ret"), 0, 0]],
                        [
                            sym("let"),
                            [[sym("match"), sym("i64"), 1], [sym("i"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("key_len")],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("ce"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ent")], sym("i")]]
                                        ],
                                        [
                                            sym("ck"),
                                            sym("i64"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("key_ptr")], sym("i")]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("ce"), 0], [sym("!="), sym("ce"), sym("ck")]],
                                        [sym("progn"), [sym("set!"), sym("match"), 0], [sym("break")]]
                                    ]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("match"), 0],
                                [
                                    sym("let"),
                                    [[sym("vptr"), sym("i64"), [sym("+"), sym("ent"), sym("key_len")]], [sym("vlen"), sym("i64"), 0]],
                                    [
                                        sym("while"),
                                        [
                                            sym("!="),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("vptr")], sym("vlen")]],
                                            0
                                        ],
                                        [sym("set!"), sym("vlen"), [sym("+"), sym("vlen"), 1]]
                                    ],
                                    [sym("ret"), sym("vptr"), sym("vlen")]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("ep"), [sym("+"), sym("ep"), 8]]
                ],
                [sym("ret"), 0, 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_cookie_get",
            None,
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let-mv"),
                [[sym("vp"), sym("i64")], [sym("vl"), sym("i64")]],
                [sym("call"), "rt_w2p_env_get", [sym("val->i64"), [sym("data"), "rt_d_w2p_env_cookie"]], 18],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("vp"), 0], [sym("<"), sym("vl"), 16], [sym(">"), sym("vl"), 256]],
                    [sym("ret"), 0, 0]
                ],
                [sym("ret"), sym("vp"), sym("vl")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_parse_ipv4",
            [[sym("s_ptr"), sym("i64")], [sym("slen"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), sym("slen"), 9],
                [
                    sym("let"),
                    [
                        [sym("lc"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w2p_localhost"]]],
                        [sym("eq_p"), sym("i64"), 1],
                        [sym("k"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("k"), 9],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("k")]],
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("lc")], sym("k")]]
                            ],
                            [sym("progn"), [sym("set!"), sym("eq_p"), 0], [sym("break")]]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                    ],
                    [sym("if"), [sym("!="), sym("eq_p"), 0], [sym("ret"), 16777343]]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("out"), sym("i64"), 0],
                    [sym("shift"), sym("i64"), 0],
                    [sym("pos"), sym("i64"), 0],
                    [sym("oct"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("oct"), 4],
                    [sym("if"), [sym(">="), sym("pos"), sym("slen")], [sym("ret"), -1]],
                    [
                        sym("let"),
                        [
                            [
                                sym("d0"),
                                sym("i64"),
                                [
                                    sym("-"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]],
                                    48
                                ]
                            ]
                        ],
                        [sym("if"), [sym("or"), [sym("<"), sym("d0"), 0], [sym(">"), sym("d0"), 9]], [sym("ret"), -1]],
                        [
                            sym("let"),
                            [[sym("val_o"), sym("i64"), sym("d0")]],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]],
                            [
                                sym("while"),
                                [sym("<"), sym("pos"), sym("slen")],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("d"),
                                            sym("i64"),
                                            [
                                                sym("-"),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]],
                                                48
                                            ]
                                        ]
                                    ],
                                    [sym("if"), [sym("or"), [sym("<"), sym("d"), 0], [sym(">"), sym("d"), 9]], [sym("break")]],
                                    [sym("set!"), sym("val_o"), [sym("+"), [sym("*"), sym("val_o"), 10], sym("d")]],
                                    [sym("if"), [sym(">"), sym("val_o"), 255], [sym("ret"), -1]],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                                ]
                            ],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), [sym("shl"), sym("val_o"), sym("shift")]]],
                            [sym("set!"), sym("shift"), [sym("+"), sym("shift"), 8]],
                            [sym("set!"), sym("oct"), [sym("+"), sym("oct"), 1]],
                            [
                                sym("if"),
                                [sym("<"), sym("oct"), 4],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym(">="), sym("pos"), sym("slen")],
                                            [
                                                sym("!="),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("s_ptr")], sym("pos")]],
                                                46
                                            ]
                                        ],
                                        [sym("ret"), -1]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("if"), [sym("!="), sym("pos"), sym("slen")], [sym("ret"), -1]],
                [sym("ret"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_bind_addr",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let-mv"),
                [[sym("vp"), sym("i64")], [sym("vl"), sym("i64")]],
                [sym("call"), "rt_w2p_env_get", [sym("val->i64"), [sym("data"), "rt_d_w2p_env_bind"]], 16],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("vp"), 0], [sym("=="), sym("vl"), 0]],
                    [sym("ret"), 16777343]
                ],
                [
                    sym("let"),
                    [[sym("ip"), sym("i64"), [sym("call"), "rt_w2p_parse_ipv4", sym("vp"), sym("vl")]]],
                    [
                        sym("if"),
                        [sym("<"), sym("ip"), 0],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_bind"]]
                    ],
                    [sym("ret"), sym("ip")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_hmac_sha256_raw",
            [
                [sym("k_ptr"), sym("i64")],
                [sym("k_len"), sym("i64")],
                [sym("m_ptr"), sym("i64")],
                [sym("m_len"), sym("i64")],
                [sym("out32"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("scratch"), sym("ptr"), [sym("alloca"), 288]],
                    [sym("st"), sym("ptr"), sym("scratch")],
                    [sym("kpad"), sym("ptr"), [sym("ptr+"), sym("scratch"), 112]],
                    [sym("opad"), sym("ptr"), [sym("ptr+"), sym("scratch"), 176]],
                    [sym("inner"), sym("ptr"), [sym("ptr+"), sym("scratch"), 240]],
                    [sym("i"), sym("i64"), 0]
                ],
                [sym("memset"), sym("kpad"), [sym("trunc"), sym("i8"), 0], 64],
                [
                    sym("if"),
                    [sym(">"), sym("k_len"), 64],
                    [sym("call-void"), "rt_sha256_raw", sym("k_ptr"), sym("k_len"), [sym("ptr->i64"), sym("kpad")]],
                    [
                        sym("if"),
                        [sym(">"), sym("k_len"), 0],
                        [sym("memcpy"), sym("kpad"), [sym("i64->ptr"), sym("k_ptr")], sym("k_len")]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 8],
                    [
                        sym("let"),
                        [[sym("kw"), sym("i64"), [sym("loadx"), sym("i64"), sym("kpad"), sym("i"), 8, 0]]],
                        [
                            sym("storex"),
                            sym("i64"),
                            sym("kpad"),
                            sym("i"),
                            8,
                            0,
                            [sym("xor"), sym("kw"), 3906369333256140342]
                        ],
                        [
                            sym("storex"),
                            sym("i64"),
                            sym("opad"),
                            sym("i"),
                            8,
                            0,
                            [sym("xor"), sym("kw"), 6655295901103053916]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("call-void"), "rt_w1d_sha_init", sym("st")],
                [sym("call-void"), "rt_w1d_sha_update", sym("st"), [sym("ptr->i64"), sym("kpad")], 64],
                [
                    sym("if"),
                    [sym(">"), sym("m_len"), 0],
                    [sym("call-void"), "rt_w1d_sha_update", sym("st"), sym("m_ptr"), sym("m_len")]
                ],
                [sym("call-void"), "rt_w1d_sha_final", sym("st"), [sym("ptr->i64"), sym("inner")]],
                [sym("call-void"), "rt_w1d_sha_init", sym("st")],
                [sym("call-void"), "rt_w1d_sha_update", sym("st"), [sym("ptr->i64"), sym("opad")], 64],
                [sym("call-void"), "rt_w1d_sha_update", sym("st"), [sym("ptr->i64"), sym("inner")], 32],
                [sym("call-void"), "rt_w1d_sha_final", sym("st"), sym("out32")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_mac",
            [
                [sym("lbl8_ptr"), sym("i64")],
                [sym("n1_ptr"), sym("i64")],
                [sym("n2_ptr"), sym("i64")],
                [sym("out32"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let-mv"),
                [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
                [sym("call"), "rt_w2p_cookie_get"],
                [sym("if"), [sym("=="), sym("ck_p"), 0], [sym("ret"), 0]],
                [
                    sym("let"),
                    [[sym("buf"), sym("ptr"), [sym("alloca"), 72]]],
                    [sym("memcpy"), sym("buf"), [sym("i64->ptr"), sym("lbl8_ptr")], 8],
                    [sym("memcpy"), [sym("ptr+"), sym("buf"), 8], [sym("i64->ptr"), sym("n1_ptr")], 32],
                    [sym("memcpy"), [sym("ptr+"), sym("buf"), 40], [sym("i64->ptr"), sym("n2_ptr")], 32],
                    [
                        sym("call-void"),
                        "rt_w2p_hmac_sha256_raw",
                        sym("ck_p"),
                        sym("ck_l"),
                        [sym("ptr->i64"), sym("buf")],
                        72,
                        sym("out32")
                    ],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_ct_eq",
            [[sym("a"), sym("i64")], [sym("b"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("acc"), sym("i64"), 0], [sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                        sym("set!"),
                        sym("acc"),
                        [
                            sym("or"),
                            sym("acc"),
                            [
                                sym("xor"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("a")], sym("i")]],
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("b")], sym("i")]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), [sym("if"), [sym("=="), sym("acc"), 0], 1, 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_hs_reg",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
                    [sym("v"), sym("i64"), [sym("+"), sym("fd"), 1]],
                    [sym("e_bit"), sym("i64"), [sym("shl"), 1, 40]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [[sym("i"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 32],
                            [
                                sym("let"),
                                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3]]]]],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load-acq"), sym("i64"), sym("sp"), 0], 0],
                                    [
                                        sym("let-mv"),
                                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                        [sym("cas"), sym("i64"), sym("sp"), 0, 0, sym("v")],
                                        [sym("if"), sym("ok"), [sym("ret"), 1]]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("start"),
                                sym("i64"),
                                [
                                    sym("and"),
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_hs_next"]], 0, 1],
                                    31
                                ]
                            ],
                            [sym("d"), sym("i64"), 0],
                            [sym("ev_done"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("d"), 32],
                            [
                                sym("let*"),
                                [
                                    [sym("idx"), sym("i64"), [sym("and"), [sym("+"), sym("start"), sym("d")], 31]],
                                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("idx"), 3]]]],
                                    [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("cur"), 0], [sym("u<"), sym("cur"), sym("e_bit")]],
                                    [
                                        sym("let-mv"),
                                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                        [sym("cas"), sym("i64"), sym("sp"), 0, sym("cur"), [sym("or"), sym("cur"), sym("e_bit")]],
                                        [
                                            sym("if"),
                                            sym("ok"),
                                            [
                                                sym("progn"),
                                                [sym("sys-void"), sym("shutdown"), [sym("-"), sym("cur"), 1], 2],
                                                [sym("store-rel"), sym("i64"), sym("sp"), 0, [sym("or"), sym("cur"), [sym("shl"), 1, 41]]],
                                                [
                                                    sym("let"),
                                                    [[sym("wt"), sym("i64"), 0]],
                                                    [
                                                        sym("while"),
                                                        [
                                                            sym("and"),
                                                            [sym("<"), sym("wt"), 100000],
                                                            [sym("!="), [sym("load-acq"), sym("i64"), sym("sp"), 0], 0]
                                                        ],
                                                        [sym("sys-void"), sym("sched_yield")],
                                                        [sym("set!"), sym("wt"), [sym("+"), sym("wt"), 1]]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), [sym("load-acq"), sym("i64"), sym("sp"), 0], 0],
                                                    [
                                                        sym("let-mv"),
                                                        [[sym("o2"), sym("i64")], [sym("ok2"), sym("b1")]],
                                                        [sym("cas"), sym("i64"), sym("sp"), 0, 0, sym("v")],
                                                        [sym("if"), sym("ok2"), [sym("ret"), 1]]
                                                    ]
                                                ],
                                                [sym("set!"), sym("ev_done"), 1],
                                                [sym("break")]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("d"), [sym("+"), sym("d"), 1]]
                        ],
                        [sym("if"), [sym("=="), sym("ev_done"), 0], [sym("ret"), 0]]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_hs_rel",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("slots"), sym("i64"), [sym("sym-addr"), "rt_hs_slots"]],
                    [sym("v"), sym("i64"), [sym("+"), sym("fd"), 1]],
                    [sym("e_bit"), sym("i64"), [sym("shl"), 1, 40]],
                    [sym("d_bit"), sym("i64"), [sym("shl"), 1, 41]],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 32],
                    [
                        sym("let*"),
                        [
                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3]]]],
                            [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("=="), sym("cur"), sym("v")],
                                [sym("=="), sym("cur"), [sym("or"), sym("v"), sym("e_bit")]],
                                [sym("=="), sym("cur"), [sym("or"), sym("v"), sym("d_bit")]]
                            ],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [sym("set!"), sym("cur"), [sym("load-acq"), sym("i64"), sym("sp"), 0]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("cur"), sym("v")],
                                    [
                                        sym("let-mv"),
                                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                        [sym("cas"), sym("i64"), sym("sp"), 0, sym("v"), 0],
                                        [sym("if"), sym("ok"), [sym("ret"), 1]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("cur"), sym("e_bit")], 0],
                                    [sym("progn"), [sym("sys-void"), sym("sched_yield")], [sym("continue")]]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("cur"), sym("d_bit")], 0],
                                    [sym("progn"), [sym("store-rel"), sym("i64"), sym("sp"), 0, 0], [sym("ret"), 0]]
                                ],
                                [sym("ret"), 0]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_cpend_claim",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tbl"), sym("i64"), [sym("sym-addr"), "rt_conn_pend"]],
                    [
                        sym("s0"),
                        sym("i64"),
                        [
                            sym("and"),
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cpend_next"]], 0, 1],
                            255
                        ]
                    ],
                    [sym("idx"), sym("i64"), [sym("if"), [sym("=="), sym("s0"), 0], 1, sym("s0")]],
                    [sym("d"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("d"), 255],
                    [
                        sym("let*"),
                        [
                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), [sym("shl"), sym("idx"), 3]]]],
                            [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), [sym("shr"), sym("cur"), 62], 1], 0],
                            [
                                sym("let*"),
                                [
                                    [sym("ng"), sym("i64"), [sym("and"), [sym("+"), [sym("shr"), sym("cur"), 48], 1], 8191]],
                                    [sym("nv"), sym("i64"), [sym("or"), [sym("shl"), sym("ng"), 48], [sym("shl"), 1, 62]]]
                                ],
                                [
                                    sym("let-mv"),
                                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                    [sym("cas"), sym("i64"), sym("sp"), 0, sym("cur"), sym("nv")],
                                    [sym("if"), sym("ok"), [sym("ret"), [sym("or"), [sym("shl"), sym("ng"), 8], sym("idx")]]]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1]],
                    [sym("if"), [sym(">="), sym("idx"), 256], [sym("set!"), sym("idx"), 1]],
                    [sym("set!"), sym("d"), [sym("+"), sym("d"), 1]]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_read_exact",
            [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("off"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("off"), sym("n")],
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sys"),
                                    sym("read"),
                                    sym("fd"),
                                    [sym("+"), sym("buf"), sym("off")],
                                    [sym("-"), sym("n"), sym("off")]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                        [sym("if"), [sym("<="), sym("rc"), 0], [sym("ret"), 0]],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                [sym("ret"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_tcp_write_until",
            [
                [sym("fd"), sym("i64")],
                [sym("buf"), sym("i64")],
                [sym("cnt"), sym("i64")],
                [sym("dl_ns"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("off"), sym("i64"), 0],
                    [sym("pfd"), sym("ptr"), [sym("alloca"), 8]],
                    [sym("ts"), sym("ptr"), [sym("alloca"), 16]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("off"), sym("cnt")],
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sys"),
                                    sym("sendto"),
                                    sym("fd"),
                                    [sym("+"), sym("buf"), sym("off")],
                                    [sym("-"), sym("cnt"), sym("off")],
                                    16448,
                                    0,
                                    0
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("rc"), 0],
                            [sym("progn"), [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]], [sym("continue")]]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                        [sym("if"), [sym("!="), sym("rc"), -11], [sym("ret"), -1]],
                        [
                            sym("let"),
                            [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<"), sym("now"), 0], [sym(">="), sym("now"), sym("dl_ns")]],
                                [sym("ret"), -1]
                            ],
                            [
                                sym("let"),
                                [[sym("rem"), sym("i64"), [sym("-"), sym("dl_ns"), sym("now")]]],
                                [sym("store"), sym("i64"), sym("ts"), 0, [sym("udiv"), sym("rem"), 1000000000]],
                                [sym("store"), sym("i64"), sym("ts"), 8, [sym("urem"), sym("rem"), 1000000000]],
                                [sym("store"), sym("i32"), sym("pfd"), 0, [sym("trunc"), sym("i32"), sym("fd")]],
                                [sym("store"), sym("i16"), sym("pfd"), 4, [sym("trunc"), sym("i16"), 4]],
                                [sym("store"), sym("i16"), sym("pfd"), 6, [sym("trunc"), sym("i16"), 0]],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("prc"),
                                            sym("i64"),
                                            [sym("sys"), sym("ppoll"), [sym("ptr->i64"), sym("pfd")], 1, [sym("ptr->i64"), sym("ts")], 0, 8]
                                        ]
                                    ],
                                    [sym("if"), [sym("=="), sym("prc"), -4], [sym("continue")]],
                                    [sym("if"), [sym("<="), sym("prc"), 0], [sym("ret"), -1]],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("rev"),
                                                sym("i64"),
                                                [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("pfd"), 6]], 65535]
                                            ]
                                        ],
                                        [sym("if"), [sym("!="), [sym("and"), sym("rev"), 56], 0], [sym("ret"), -1]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_tcp_lock_until",
            [[sym("lock_ptr"), sym("i64")], [sym("dl_ns"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("lock_ptr")]],
                    [sym("ts"), sym("ptr"), [sym("alloca"), 16]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("if"),
                        [sym("=="), [sym("load-acq"), sym("i64"), sym("lp"), 0], 0],
                        [
                            sym("let-mv"),
                            [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                            [sym("cas"), sym("i64"), sym("lp"), 0, 0, 1],
                            [sym("if"), sym("ok"), [sym("ret"), 0]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("now"), 0], [sym(">="), sym("now"), sym("dl_ns")]],
                            [sym("ret"), -1]
                        ],
                        [sym("store"), sym("i64"), sym("ts"), 0, 0],
                        [sym("store"), sym("i64"), sym("ts"), 8, 100000],
                        [sym("sys-void"), sym("nanosleep"), [sym("ptr->i64"), sym("ts")], 0]
                    ]
                ],
                [sym("ret"), -1]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_nsec_server_hs",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tv"), sym("ptr"), [sym("alloca"), 16]]],
                [sym("store"), sym("i64"), sym("tv"), 0, 5],
                [sym("store"), sym("i64"), sym("tv"), 8, 0],
                [
                    sym("if"),
                    [sym("<"), [sym("sys"), sym("setsockopt"), sym("fd"), 1, 20, [sym("ptr->i64"), sym("tv")], 16], 0],
                    [sym("ret"), 0]
                ],
                [
                    sym("let-mv"),
                    [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
                    [sym("call"), "rt_w2p_cookie_get"],
                    [sym("if"), [sym("=="), sym("ck_p"), 0], [sym("ret"), 0]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("sbuf"), sym("ptr"), [sym("alloca"), 40]],
                        [sym("ns_p"), sym("i64"), [sym("+"), [sym("ptr->i64"), sym("sbuf")], 8]],
                        [sym("cbuf"), sym("ptr"), [sym("alloca"), 64]],
                        [sym("nc_p"), sym("i64"), [sym("ptr->i64"), sym("cbuf")]],
                        [sym("cmac_p"), sym("i64"), [sym("+"), sym("nc_p"), 32]],
                        [sym("exp_p"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]],
                        [sym("smac_p"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]]
                    ],
                    [
                        sym("memcpy"),
                        sym("sbuf"),
                        [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_magic"]]],
                        8
                    ],
                    [sym("if"), [sym("!="), [sym("sys"), sym("getrandom"), sym("ns_p"), 32, 0], 32], [sym("ret"), 0]],
                    [
                        sym("let"),
                        [[sym("wn1"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                        [sym("if"), [sym("<"), sym("wn1"), 0], [sym("ret"), 0]],
                        [
                            sym("if"),
                            [
                                sym("<"),
                                [
                                    sym("call"),
                                    "rt_w2p_tcp_write_until",
                                    sym("fd"),
                                    [sym("ptr->i64"), sym("sbuf")],
                                    40,
                                    [sym("+"), sym("wn1"), 5000000000]
                                ],
                                0
                            ],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("rrc"), sym("i64"), -4]],
                        [
                            sym("while"),
                            [sym("=="), sym("rrc"), -4],
                            [sym("set!"), sym("rrc"), [sym("sys"), sym("recvfrom"), sym("fd"), sym("nc_p"), 64, 256, 0, 0]]
                        ],
                        [sym("if"), [sym("!="), sym("rrc"), 64], [sym("ret"), 0]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [
                                sym("call"),
                                "rt_w2p_mac",
                                [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_lbl_c"]],
                                sym("ns_p"),
                                sym("nc_p"),
                                sym("exp_p")
                            ],
                            0
                        ],
                        [sym("ret"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_w2p_ct_eq", sym("exp_p"), sym("cmac_p"), 32], 0],
                        [sym("ret"), 0]
                    ],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [
                                sym("call"),
                                "rt_w2p_mac",
                                [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_lbl_s"]],
                                sym("nc_p"),
                                sym("ns_p"),
                                sym("smac_p")
                            ],
                            0
                        ],
                        [sym("ret"), 0]
                    ],
                    [sym("if"), [sym("=="), [sym("call"), "rt_w2p_hs_rel", sym("fd")], 0], [sym("ret"), 0]],
                    [
                        sym("let*"),
                        [
                            [sym("cnt_p"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_tcp_conn_cnt"]]],
                            [sym("prev"), sym("i64"), [sym("xadd"), sym("i64"), sym("cnt_p"), 0, 1]]
                        ],
                        [
                            sym("if"),
                            [sym("u>="), sym("prev"), 128],
                            [
                                sym("progn"),
                                [sym("xadd"), sym("i64"), sym("cnt_p"), 0, -1],
                                [
                                    sym("let"),
                                    [[sym("wn_c"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                    [
                                        sym("if"),
                                        [sym(">="), sym("wn_c"), 0],
                                        [
                                            sym("call"),
                                            "rt_w2p_tcp_write_until",
                                            sym("fd"),
                                            [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_magic"]],
                                            8,
                                            [sym("+"), sym("wn_c"), 5000000000]
                                        ]
                                    ]
                                ],
                                [sym("ret"), 0]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("wn2"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("<"), sym("wn2"), 0],
                                    [
                                        sym("<"),
                                        [
                                            sym("call"),
                                            "rt_w2p_tcp_write_until",
                                            sym("fd"),
                                            sym("smac_p"),
                                            32,
                                            [sym("+"), sym("wn2"), 5000000000]
                                        ],
                                        0
                                    ]
                                ],
                                [sym("progn"), [sym("xadd"), sym("i64"), sym("cnt_p"), 0, -1], [sym("ret"), 0]]
                            ]
                        ],
                        [sym("store"), sym("i64"), sym("tv"), 0, 30],
                        [sym("store"), sym("i64"), sym("tv"), 8, 0],
                        [
                            sym("if"),
                            [sym("<"), [sym("sys"), sym("setsockopt"), sym("fd"), 1, 20, [sym("ptr->i64"), sym("tv")], 16], 0],
                            [sym("progn"), [sym("xadd"), sym("i64"), sym("cnt_p"), 0, -1], [sym("ret"), 0]]
                        ],
                        [sym("ret"), 1]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_nsec_client_hs",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tv"), sym("ptr"), [sym("alloca"), 16]]],
                [sym("store"), sym("i64"), sym("tv"), 0, 5],
                [sym("store"), sym("i64"), sym("tv"), 8, 0],
                [
                    sym("if"),
                    [sym("<"), [sym("sys"), sym("setsockopt"), sym("fd"), 1, 20, [sym("ptr->i64"), sym("tv")], 16], 0],
                    [sym("ret"), 0]
                ],
                [
                    sym("let-mv"),
                    [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
                    [sym("call"), "rt_w2p_cookie_get"],
                    [sym("if"), [sym("=="), sym("ck_p"), 0], [sym("ret"), 0]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("sbuf"), sym("ptr"), [sym("alloca"), 40]],
                        [sym("ns_p"), sym("i64"), [sym("+"), [sym("ptr->i64"), sym("sbuf")], 8]],
                        [sym("cbuf"), sym("ptr"), [sym("alloca"), 64]],
                        [sym("nc_p"), sym("i64"), [sym("ptr->i64"), sym("cbuf")]],
                        [sym("cmac_p"), sym("i64"), [sym("+"), sym("nc_p"), 32]],
                        [sym("smac_rx"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]],
                        [sym("smac_exp"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 32]]]
                    ],
                    [
                        sym("let"),
                        [[sym("r1"), sym("i64"), -4]],
                        [
                            sym("while"),
                            [sym("=="), sym("r1"), -4],
                            [
                                sym("set!"),
                                sym("r1"),
                                [sym("sys"), sym("recvfrom"), sym("fd"), [sym("ptr->i64"), sym("sbuf")], 40, 256, 0, 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("r1"), 40],
                            [
                                sym("progn"),
                                [sym("if"), [sym("=="), sym("r1"), 0], [sym("ret"), 2]],
                                [sym("if"), [sym(">"), sym("r1"), 0], [sym("ret"), 4]],
                                [sym("if"), [sym("=="), sym("r1"), -11], [sym("ret"), 3]],
                                [sym("ret"), 5]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load"), sym("i64"), sym("sbuf"), 0],
                            [
                                sym("load"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_magic"]]],
                                0
                            ]
                        ],
                        [sym("ret"), 0]
                    ],
                    [sym("if"), [sym("!="), [sym("sys"), sym("getrandom"), sym("nc_p"), 32, 0], 32], [sym("ret"), 0]],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [
                                sym("call"),
                                "rt_w2p_mac",
                                [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_lbl_c"]],
                                sym("ns_p"),
                                sym("nc_p"),
                                sym("cmac_p")
                            ],
                            0
                        ],
                        [sym("ret"), 0]
                    ],
                    [
                        sym("let"),
                        [[sym("wn3"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                        [sym("if"), [sym("<"), sym("wn3"), 0], [sym("ret"), 0]],
                        [
                            sym("if"),
                            [
                                sym("<"),
                                [
                                    sym("call"),
                                    "rt_w2p_tcp_write_until",
                                    sym("fd"),
                                    sym("nc_p"),
                                    64,
                                    [sym("+"), sym("wn3"), 5000000000]
                                ],
                                0
                            ],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("r2"), sym("i64"), -4]],
                        [
                            sym("while"),
                            [sym("=="), sym("r2"), -4],
                            [sym("set!"), sym("r2"), [sym("sys"), sym("recvfrom"), sym("fd"), sym("smac_rx"), 32, 256, 0, 0]]
                        ],
                        [sym("if"), [sym("!="), sym("r2"), 32], [sym("ret"), [sym("if"), [sym(">"), sym("r2"), 0], 2, 0]]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [
                                sym("call"),
                                "rt_w2p_mac",
                                [sym("val->i64"), [sym("data"), "rt_d_w2p_nsec_lbl_s"]],
                                sym("nc_p"),
                                sym("ns_p"),
                                sym("smac_exp")
                            ],
                            0
                        ],
                        [sym("ret"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_w2p_ct_eq", sym("smac_exp"), sym("smac_rx"), 32], 0],
                        [sym("ret"), 0]
                    ],
                    [sym("store"), sym("i64"), sym("tv"), 0, 0],
                    [sym("store"), sym("i64"), sym("tv"), 8, 0],
                    [
                        sym("if"),
                        [sym("<"), [sym("sys"), sym("setsockopt"), sym("fd"), 1, 20, [sym("ptr->i64"), sym("tv")], 16], 0],
                        [sym("ret"), 0]
                    ],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_peer_lookup",
            [[sym("nid"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("plk"), sym("i64"), [sym("sym-addr"), "rt_peer_lock"]],
                    [sym("bkt"), sym("i64"), [sym("and"), sym("nid"), 255]],
                    [sym("bkts"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_peer_buckets"]]]
                ],
                [sym("call-void"), "rt_spin_lock", sym("plk")],
                [
                    sym("let"),
                    [[sym("cur"), sym("i64"), [sym("loadx"), sym("i64"), sym("bkts"), sym("bkt"), 8, 0]]],
                    [
                        sym("while"),
                        [sym("!="), sym("cur"), 0],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], sym("nid")],
                            [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("plk")], [sym("ret"), sym("cur")]]
                        ],
                        [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("plk")],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_validate_wire",
            [
                [sym("cur"), sym("i64")],
                [sym("end"), sym("i64")],
                [sym("depth"), sym("i64")],
                [sym("sym_bgt_ptr"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("or"), [sym(">="), sym("depth"), 256], [sym("u>="), sym("cur"), sym("end")]],
                [sym("ret"), 0]
            ],
            [
                sym("let"),
                [
                    [
                        sym("nb"),
                        sym("i64"),
                        [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 8], 1]
                    ]
                ],
                [sym("if"), [sym("<"), sym("nb"), 0], [sym("ret"), 0]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 8, sym("nb")]
            ],
            [
                sym("let"),
                [
                    [
                        sym("op"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cur")], 0]]
                    ]
                ],
                [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 1]],
                [sym("if"), [sym("=="), sym("op"), 0], [sym("ret"), sym("cur")]],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 1],
                    [
                        sym("progn"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [[sym("xv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                            [sym("if"), [sym("!="), [sym("sar"), [sym("shl"), sym("xv"), 3], 3], sym("xv")], [sym("ret"), 0]],
                            [sym("ret"), [sym("+"), sym("cur"), 8]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 8], [sym("=="), sym("op"), 11]],
                    [
                        sym("ret"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 8], sym("end")], 0, [sym("+"), sym("cur"), 8]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 3],
                    [
                        sym("progn"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("n"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                ],
                                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4]]
                            ],
                            [
                                sym("ret"),
                                [
                                    sym("if"),
                                    [sym("u>"), sym("n"), [sym("-"), sym("end"), sym("p0")]],
                                    0,
                                    [sym("+"), sym("p0"), sym("n")]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 4],
                    [
                        sym("progn"),
                        [
                            sym("let"),
                            [[sym("bgt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 0]]],
                            [sym("if"), [sym("<="), sym("bgt"), 0], [sym("ret"), 0]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 0, [sym("-"), sym("bgt"), 1]]
                        ],
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("n"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                ],
                                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4]]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("u>"), sym("n"), 4096], [sym("u>"), sym("n"), [sym("-"), sym("end"), sym("p0")]]],
                                [sym("ret"), 0]
                            ],
                            [sym("ret"), [sym("+"), sym("p0"), sym("n")]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 2],
                    [
                        sym("progn"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 12], sym("end")], [sym("ret"), 0]],
                        [
                            sym("let*"),
                            [
                                [sym("sg"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                [
                                    sym("nl"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 12]],
                                [sym("lb"), sym("i64"), [sym("shl"), sym("nl"), 2]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("and"), [sym("!="), sym("sg"), 1], [sym("!="), sym("sg"), -1]],
                                    [sym("=="), sym("nl"), 0],
                                    [sym("u>"), sym("nl"), 65536],
                                    [sym("u>"), sym("lb"), [sym("-"), sym("end"), sym("p0")]]
                                ],
                                [sym("ret"), 0]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("p0")], [sym("-"), sym("nl"), 1], 4, 0],
                                    0
                                ],
                                [sym("ret"), 0]
                            ],
                            [sym("ret"), [sym("+"), sym("p0"), sym("lb")]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 5],
                    [
                        sym("let"),
                        [[sym("c"), sym("i64"), sym("cur")]],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("set!"),
                                sym("c"),
                                [
                                    sym("call"),
                                    "rt_w2p_validate_wire",
                                    sym("c"),
                                    sym("end"),
                                    [sym("+"), sym("depth"), 1],
                                    sym("sym_bgt_ptr")
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("c"), 0], [sym("u>="), sym("c"), sym("end")]],
                                [sym("ret"), 0]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("c")], 0]], 5],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("nb2"),
                                            sym("i64"),
                                            [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 8], 1]
                                        ]
                                    ],
                                    [sym("if"), [sym("<"), sym("nb2"), 0], [sym("ret"), 0]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 8, sym("nb2")],
                                    [sym("set!"), sym("c"), [sym("+"), sym("c"), 1]]
                                ],
                                [
                                    sym("ret"),
                                    [
                                        sym("call"),
                                        "rt_w2p_validate_wire",
                                        sym("c"),
                                        sym("end"),
                                        [sym("+"), sym("depth"), 1],
                                        sym("sym_bgt_ptr")
                                    ]
                                ]
                            ]
                        ],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 6], [sym("=="), sym("op"), 7]],
                    [
                        sym("progn"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")], [sym("ret"), 0]],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("cnt0"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                ],
                                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4]],
                                [sym("rem"), sym("i64"), [sym("-"), sym("end"), sym("p0")]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("op"), 7],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("mb"),
                                            sym("i64"),
                                            [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 16], sym("cnt0")]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<"), sym("mb"), 0], [sym("u>"), sym("cnt0"), [sym("shr"), sym("rem"), 1]]],
                                        [sym("ret"), 0]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 16, sym("mb")],
                                    [sym("set!"), sym("cnt0"), [sym("shl"), sym("cnt0"), 1]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("u>"), sym("cnt0"), sym("rem")],
                                        [sym("u>"), sym("cnt0"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sym_bgt_ptr")], 8]]
                                    ],
                                    [sym("ret"), 0]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("c"), sym("i64"), sym("p0")], [sym("i"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("cnt0")],
                                    [
                                        sym("set!"),
                                        sym("c"),
                                        [
                                            sym("call"),
                                            "rt_w2p_validate_wire",
                                            sym("c"),
                                            sym("end"),
                                            [sym("+"), sym("depth"), 1],
                                            sym("sym_bgt_ptr")
                                        ]
                                    ],
                                    [sym("if"), [sym("=="), sym("c"), 0], [sym("ret"), 0]],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ],
                                [sym("ret"), sym("c")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("op"), 12],
                        [sym("=="), sym("op"), 21],
                        [sym("=="), sym("op"), 15],
                        [sym("=="), sym("op"), 16],
                        [sym("=="), sym("op"), 17],
                        [sym("=="), sym("op"), 18]
                    ],
                    [
                        sym("progn"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")], [sym("ret"), 0]],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("cnt"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                ],
                                [sym("p0"), sym("i64"), [sym("+"), sym("cur"), 4]],
                                [
                                    sym("eb"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("op"), 12], [sym("=="), sym("op"), 21]],
                                        8,
                                        [sym("if"), [sym("or"), [sym("=="), sym("op"), 16], [sym("=="), sym("op"), 17]], 4, 1]
                                    ]
                                ],
                                [
                                    sym("maxc"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("op"), 12], [sym("=="), sym("op"), 21]],
                                        33554430,
                                        [
                                            sym("if"),
                                            [sym("or"), [sym("=="), sym("op"), 16], [sym("=="), sym("op"), 17]],
                                            134217724,
                                            [sym("if"), [sym("=="), sym("op"), 15], 67108864, 268435456]
                                        ]
                                    ]
                                ],
                                [sym("db"), sym("i64"), [sym("*"), sym("cnt"), sym("eb")]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("u>"), sym("cnt"), sym("maxc")],
                                    [sym("u>"), sym("db"), [sym("-"), sym("end"), sym("p0")]]
                                ],
                                [sym("ret"), 0]
                            ],
                            [sym("ret"), [sym("+"), sym("p0"), sym("db")]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 13], [sym("=="), sym("op"), 14]],
                    [
                        sym("progn"),
                        [sym("if"), [sym("u>"), [sym("+"), sym("cur"), 4], sym("end")], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("nf"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("cur")], 0]]
                                ]
                            ],
                            [sym("if"), [sym("u>"), sym("nf"), 33554432], [sym("ret"), 0]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("c"),
                                        sym("i64"),
                                        [
                                            sym("call"),
                                            "rt_w2p_validate_wire",
                                            [sym("+"), sym("cur"), 4],
                                            sym("end"),
                                            [sym("+"), sym("depth"), 1],
                                            sym("sym_bgt_ptr")
                                        ]
                                    ],
                                    [sym("db"), sym("i64"), [sym("shl"), sym("nf"), 3]]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("=="), sym("c"), 0], [sym("u>"), sym("db"), [sym("-"), sym("end"), sym("c")]]],
                                    [sym("ret"), 0]
                                ],
                                [sym("ret"), [sym("+"), sym("c"), sym("db")]]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_tcl_reserve",
            [[sym("fd"), sym("i64")], [sym("tok"), sym("i64")], [sym("plen"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("ab"), sym("i64"), [sym("and"), [sym("+"), sym("plen"), 4119], -4096]],
                    [sym("idx"), sym("i64"), [sym("and"), sym("tok"), 255]],
                    [sym("gen"), sym("i64"), [sym("shr"), sym("tok"), 8]],
                    [
                        sym("cslot"),
                        sym("ptr"),
                        [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("idx"), 3]]]
                    ],
                    [sym("gptr"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_remote_pend"]]],
                    [sym("bms"), sym("i64"), 1],
                    [sym("waited"), sym("i64"), 0],
                    [sym("t0"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]],
                    [sym("pfd"), sym("ptr"), [sym("alloca"), 8]],
                    [sym("ts"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("avail"), sym("ptr"), [sym("alloca"), 8]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [[sym("c_ok"), sym("i64"), 0], [sym("after_c"), sym("i64"), 0]],
                        [
                            sym("if"),
                            [sym("=="), sym("idx"), 0],
                            [sym("set!"), sym("c_ok"), 1],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [
                                    sym("let*"),
                                    [
                                        [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("cslot"), 0]],
                                        [sym("cgen"), sym("i64"), [sym("and"), [sym("shr"), sym("cur"), 48], 8191]],
                                        [sym("cnt"), sym("i64"), [sym("and"), sym("cur"), 1099511627775]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("cgen"), sym("gen")],
                                        [sym("progn"), [sym("set!"), sym("c_ok"), 1], [sym("break")]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("cnt"), 0], [sym("u>"), [sym("+"), sym("cnt"), sym("ab")], 16777216]],
                                        [sym("break")]
                                    ],
                                    [
                                        sym("let-mv"),
                                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                        [sym("cas"), sym("i64"), sym("cslot"), 0, sym("cur"), [sym("+"), sym("cur"), sym("ab")]],
                                        [
                                            sym("if"),
                                            sym("ok"),
                                            [
                                                sym("progn"),
                                                [sym("set!"), sym("c_ok"), 1],
                                                [sym("set!"), sym("after_c"), [sym("+"), sym("cnt"), sym("ab")]],
                                                [sym("break")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("c_ok"), 0],
                            [
                                sym("let*"),
                                [
                                    [sym("gp"), sym("i64"), [sym("xadd"), sym("i64"), sym("gptr"), 0, sym("ab")]],
                                    [sym("gtot"), sym("i64"), [sym("+"), sym("gp"), sym("ab")]],
                                    [
                                        sym("cap"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("!="), sym("idx"), 0], [sym("u<="), sym("after_c"), 262144]],
                                            301989888,
                                            268435456
                                        ]
                                    ]
                                ],
                                [sym("if"), [sym("u<="), sym("gtot"), sym("cap")], [sym("ret"), 1]],
                                [sym("xadd"), sym("i64"), sym("gptr"), 0, [sym("-"), 0, sym("ab")]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("idx"), 0],
                                    [
                                        sym("while"),
                                        [sym("=="), 1, 1],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("cslot"), 0]],
                                                [sym("cgen"), sym("i64"), [sym("and"), [sym("shr"), sym("cur"), 48], 8191]],
                                                [sym("cnt"), sym("i64"), [sym("and"), sym("cur"), 1099511627775]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("or"), [sym("!="), sym("cgen"), sym("gen")], [sym("u<"), sym("cnt"), sym("ab")]],
                                                [sym("break")]
                                            ],
                                            [
                                                sym("let-mv"),
                                                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                                [sym("cas"), sym("i64"), sym("cslot"), 0, sym("cur"), [sym("-"), sym("cur"), sym("ab")]],
                                                [sym("if"), sym("ok"), [sym("break")]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                            [
                                sym("if"),
                                [sym("and"), [sym(">="), sym("t0"), 0], [sym(">="), sym("now"), 0]],
                                [sym("if"), [sym(">="), [sym("-"), sym("now"), sym("t0")], 30000000000], [sym("ret"), 0]],
                                [sym("if"), [sym(">="), sym("waited"), 30000], [sym("ret"), 0]]
                            ]
                        ],
                        [sym("store"), sym("i32"), sym("pfd"), 0, [sym("trunc"), sym("i32"), sym("fd")]],
                        [sym("store"), sym("i16"), sym("pfd"), 4, [sym("trunc"), sym("i16"), 8192]],
                        [sym("store"), sym("i16"), sym("pfd"), 6, [sym("trunc"), sym("i16"), 0]],
                        [sym("store"), sym("i64"), sym("ts"), 0, 0],
                        [sym("store"), sym("i64"), sym("ts"), 8, [sym("*"), sym("bms"), 1000000]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("prc"),
                                    sym("i64"),
                                    [sym("sys"), sym("ppoll"), [sym("ptr->i64"), sym("pfd")], 1, [sym("ptr->i64"), sym("ts")], 0, 8]
                                ]
                            ],
                            [sym("if"), [sym("=="), sym("prc"), -4], [sym("continue")]],
                            [sym("if"), [sym("<"), sym("prc"), 0], [sym("ret"), 0]],
                            [
                                sym("if"),
                                [sym(">"), sym("prc"), 0],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("rev"),
                                            sym("i64"),
                                            [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("pfd"), 6]], 65535]
                                        ]
                                    ],
                                    [sym("if"), [sym("!="), [sym("and"), sym("rev"), 56], 0], [sym("ret"), 0]],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("and"), sym("rev"), 8192], 0],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), sym("avail"), 0, 0],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("irc"),
                                                        sym("i64"),
                                                        [sym("sys"), sym("ioctl"), sym("fd"), 21531, [sym("ptr->i64"), sym("avail")]]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("and"),
                                                        [sym(">="), sym("irc"), 0],
                                                        [sym("u<"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("avail"), 0]], sym("plen")]
                                                    ],
                                                    [sym("ret"), 0]
                                                ]
                                            ],
                                            [sym("store"), sym("i64"), sym("ts"), 0, 0],
                                            [sym("store"), sym("i64"), sym("ts"), 8, [sym("*"), sym("bms"), 1000000]],
                                            [sym("sys-void"), sym("nanosleep"), [sym("ptr->i64"), sym("ts")], 0]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("waited"), [sym("+"), sym("waited"), sym("bms")]],
                        [sym("set!"), sym("bms"), [sym("shl"), sym("bms"), 1]],
                        [sym("if"), [sym(">"), sym("bms"), 50], [sym("set!"), sym("bms"), 50]]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_tcp_conn_loop",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("cnt_a_i"), sym("i64"), [sym("sym-addr"), "rt_tcp_conn_cnt"]],
                    [sym("hs_ok"), sym("i64"), 0],
                    [sym("tok"), sym("i64"), 0],
                    [sym("claimed"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("u<"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cnt_a_i")], 0], 128],
                    [sym("set!"), sym("hs_ok"), [sym("call"), "rt_w2p_nsec_server_hs", sym("fd")]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("hs_ok"), 1],
                    [sym("call"), "rt_w2p_hs_rel", sym("fd")],
                    [
                        sym("progn"),
                        [sym("set!"), sym("tok"), [sym("call"), "rt_w2p_cpend_claim"]],
                        [sym("set!"), sym("claimed"), 1],
                        [
                            sym("let"),
                            [
                                [sym("hdr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                [sym("bgt_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24]]]
                            ],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("call"), "rt_w2p_read_exact", sym("fd"), sym("hdr_i"), 12], 0],
                                    [sym("break")]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("hp"), sym("ptr"), [sym("i64->ptr"), sym("hdr_i")]],
                                        [sym("plen"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("hp"), 0]]],
                                        [sym("dst_pid"), sym("i64"), [sym("load"), sym("i64"), sym("hp"), 4]]
                                    ],
                                    [sym("if"), [sym("u>"), sym("plen"), 16777216], [sym("break")]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("call"), "rt_w2p_tcl_reserve", sym("fd"), sym("tok"), sym("plen")], 0],
                                        [sym("break")]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("msg"), sym("i64"), [sym("call"), "rt_w2p_msg_alloc", sym("plen")]]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("msg"), 0],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("ab"), sym("i64"), [sym("and"), [sym("+"), sym("plen"), 4119], -4096]],
                                                    [sym("cidx"), sym("i64"), [sym("and"), sym("tok"), 255]],
                                                    [sym("cgen0"), sym("i64"), [sym("shr"), sym("tok"), 8]]
                                                ],
                                                [
                                                    sym("xadd"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), [sym("sym-addr"), "rt_remote_pend"]],
                                                    0,
                                                    [sym("-"), 0, sym("ab")]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("cidx"), 0],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("csp"),
                                                                sym("ptr"),
                                                                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("cidx"), 3]]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("while"),
                                                            [sym("=="), 1, 1],
                                                            [
                                                                sym("let*"),
                                                                [
                                                                    [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("csp"), 0]],
                                                                    [sym("cg"), sym("i64"), [sym("and"), [sym("shr"), sym("cur"), 48], 8191]],
                                                                    [sym("cnt"), sym("i64"), [sym("and"), sym("cur"), 1099511627775]]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("or"), [sym("!="), sym("cg"), sym("cgen0")], [sym("u<"), sym("cnt"), sym("ab")]],
                                                                    [sym("break")]
                                                                ],
                                                                [
                                                                    sym("let-mv"),
                                                                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                                                    [sym("cas"), sym("i64"), sym("csp"), 0, sym("cur"), [sym("-"), sym("cur"), sym("ab")]],
                                                                    [sym("if"), sym("ok"), [sym("break")]]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                [sym("break")]
                                            ]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("msg")],
                                            16,
                                            [sym("or"), [sym("shl"), 1, 62], [sym("shl"), 1, 61], [sym("shl"), sym("tok"), 32], sym("plen")]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym(">"), sym("plen"), 0],
                                                [
                                                    sym("=="),
                                                    [sym("call"), "rt_w2p_read_exact", sym("fd"), [sym("+"), sym("msg"), 24], sym("plen")],
                                                    0
                                                ]
                                            ],
                                            [sym("progn"), [sym("call-void"), "rt_w2p_msg_free", sym("msg")], [sym("break")]]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bgt_i")], 0, 1024],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bgt_i")], 8, 262144],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("bgt_i")], 16, 65536],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("vend"),
                                                    sym("i64"),
                                                    [
                                                        sym("call"),
                                                        "rt_w2p_validate_wire",
                                                        [sym("+"), sym("msg"), 24],
                                                        [sym("+"), [sym("+"), sym("msg"), 24], sym("plen")],
                                                        0,
                                                        sym("bgt_i")
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("vend"), [sym("+"), [sym("+"), sym("msg"), 24], sym("plen")]],
                                                [sym("progn"), [sym("call-void"), "rt_w2p_msg_free", sym("msg")], [sym("break")]]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [sym("dst_node"), sym("i64"), [sym("shr"), sym("dst_pid"), 32]],
                                                [sym("dst_local"), sym("i64"), [sym("and"), sym("dst_pid"), 4294967295]],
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
                                                    [[sym("act"), sym("i64"), [sym("call"), "rt_w2p_actor_lookup", sym("dst_local")]]],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("or"),
                                                            [sym("=="), sym("act"), 0],
                                                            [sym("=="), [sym("call"), "rt_w2p_actor_send_if_alive", sym("act"), sym("msg")], 0]
                                                        ],
                                                        [sym("call-void"), "rt_w2p_msg_free", sym("msg")]
                                                    ]
                                                ],
                                                [sym("call-void"), "rt_w2p_msg_free", sym("msg")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("claimed"), 0], [sym("!="), [sym("and"), sym("tok"), 255], 0]],
                    [
                        sym("let*"),
                        [
                            [sym("idx"), sym("i64"), [sym("and"), sym("tok"), 255]],
                            [
                                sym("sp"),
                                sym("ptr"),
                                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_conn_pend"], [sym("shl"), sym("idx"), 3]]]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("let"),
                                [[sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0]]],
                                [
                                    sym("let-mv"),
                                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                    [
                                        sym("cas"),
                                        sym("i64"),
                                        sym("sp"),
                                        0,
                                        sym("cur"),
                                        [sym("and"), sym("cur"), [sym("xor"), -1, [sym("shl"), 1, 62]]]
                                    ],
                                    [sym("if"), sym("ok"), [sym("break")]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("hs_ok"), 1],
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("cnt_a_i")], 0, -1]
                ],
                [sym("sys-void"), sym("close"), sym("fd")],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [sym("sb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584]],
                        [sym("ssz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592]],
                        [sym("tid"), sym("i64"), [sym("sys"), sym("gettid")]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("sb"), 0], [sym(">"), sym("tid"), 0]],
                        [sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2p_tcp_accept_loop",
            [[sym("lfd"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4]]],
                    [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
                ],
                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0, [sym("trunc"), sym("i32"), 1]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts_i")], 8, 50000000],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [sym("call-void"), "rt_w2p_reap_dead_threads"],
                    [
                        sym("let"),
                        [[sym("cfd"), sym("i64"), [sym("sys"), sym("accept4"), sym("lfd"), 0, 0, 524288]]],
                        [sym("if"), [sym("=="), sym("cfd"), -4], [sym("continue")]],
                        [
                            sym("if"),
                            [sym("<"), sym("cfd"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("or"), [sym("=="), sym("cfd"), -9], [sym("=="), sym("cfd"), -22], [sym("=="), sym("cfd"), -88]],
                                    [sym("break")]
                                ],
                                [sym("sys-void"), sym("nanosleep"), sym("ts_i"), 0],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("call"), "rt_w2p_hs_reg", sym("cfd")], 0],
                            [sym("progn"), [sym("sys-void"), sym("close"), sym("cfd")], [sym("continue")]]
                        ],
                        [sym("sys-void"), sym("setsockopt"), sym("cfd"), 6, 1, sym("one_i"), 4],
                        [
                            sym("let"),
                            [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0, 2097152, 3, 34, -1, 0]]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("stk"), 0], [sym("u>"), sym("stk"), -4096]],
                                [
                                    sym("progn"),
                                    [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                                    [sym("sys-void"), sym("close"), sym("cfd")],
                                    [sym("continue")]
                                ]
                            ],
                            [sym("sys-void"), sym("mprotect"), sym("stk"), 4096, 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("tc"),
                                        sym("i64"),
                                        [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, [sym("+"), sym("stk"), 131072], 0, 0, 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("tc"), 0],
                                    [
                                        sym("progn"),
                                        [sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                        [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                                        [sym("sys-void"), sym("close"), sym("cfd")],
                                        [sym("continue")]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 584, sym("stk")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 592, 2097152],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("tid"),
                                            sym("i64"),
                                            [
                                                sym("call"),
                                                "rt_clone_thread",
                                                [sym("sym-addr"), "rt_w2p_tcp_conn_loop"],
                                                sym("cfd"),
                                                [sym("+"), sym("stk"), 2097136],
                                                sym("tc")
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("tid"), 0],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                            [sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                            [sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                                            [sym("sys-void"), sym("close"), sym("cfd")]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_node_listen",
            [[sym("node_id"), sym("val")], [sym("port"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("wn"), sym("i64"), [sym("val->i64"), sym("node_id")]],
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("port")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wn"), 7], 0], [sym("!="), [sym("and"), sym("wp"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("ni"), sym("i64"), [sym("sar"), sym("wn"), 3]],
                        [sym("pi"), sym("i64"), [sym("sar"), sym("wp"), 3]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("ni"), 0],
                            [sym("u>"), sym("ni"), 4294967295],
                            [sym("<"), sym("pi"), 0],
                            [sym(">"), sym("pi"), 65535]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let-mv"),
                        [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
                        [sym("call"), "rt_w2p_cookie_get"],
                        [
                            sym("if"),
                            [sym("=="), sym("ck_p"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_cookie"]],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("baddr"), sym("i64"), [sym("call"), "rt_w2p_bind_addr"]]],
                        [sym("call-void"), "rt_w2p_enter_multicore"],
                        [sym("call"), "rt_w2p_actor_ensure_self"],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_node_id"]], 0, sym("ni")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_port"]], 0, sym("pi")],
                        [
                            sym("let"),
                            [[sym("lid"), sym("i64"), [sym("and"), [sym("tc-load"), sym("thread-kind")], 4294967295]]],
                            [sym("tc-store"), sym("thread-kind"), [sym("or"), [sym("shl"), sym("ni"), 32], sym("lid")]]
                        ],
                        [
                            sym("let"),
                            [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 2, 524289, 0]]],
                            [
                                sym("if"),
                                [sym("<"), sym("fd"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("one"), sym("ptr"), [sym("alloca"), 4]], [sym("sa"), sym("ptr"), [sym("alloca"), 16]]],
                                [sym("store"), sym("i32"), sym("one"), 0, [sym("trunc"), sym("i32"), 1]],
                                [sym("sys-void"), sym("setsockopt"), sym("fd"), 1, 2, [sym("ptr->i64"), sym("one")], 4],
                                [sym("memset"), sym("sa"), [sym("trunc"), sym("i8"), 0], 16],
                                [sym("store"), sym("i16"), sym("sa"), 0, [sym("trunc"), sym("i16"), 2]],
                                [sym("store"), sym("i8"), sym("sa"), 2, [sym("trunc"), sym("i8"), [sym("shr"), sym("pi"), 8]]],
                                [sym("store"), sym("i8"), sym("sa"), 3, [sym("trunc"), sym("i8"), sym("pi")]],
                                [sym("store"), sym("i32"), sym("sa"), 4, [sym("trunc"), sym("i32"), sym("baddr")]],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("sys"), sym("bind"), sym("fd"), [sym("ptr->i64"), sym("sa")], 16], 0],
                                    [
                                        sym("progn"),
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("sys"), sym("listen"), sym("fd"), 64], 0],
                                    [
                                        sym("progn"),
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_listen_fd"]], 0, sym("fd")],
                                [
                                    sym("let"),
                                    [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0, 2097152, 3, 34, -1, 0]]],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<="), sym("stk"), 0], [sym("u>"), sym("stk"), -4096]],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("close"), sym("fd")],
                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                                            [sym("ret"), [None]]
                                        ]
                                    ],
                                    [sym("sys-void"), sym("mprotect"), sym("stk"), 4096, 0],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("tc"),
                                                sym("i64"),
                                                [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, [sym("+"), sym("stk"), 131072], 0, 0, 0]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("tc"), 0],
                                            [
                                                sym("progn"),
                                                [sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                                [sym("sys-void"), sym("close"), sym("fd")],
                                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                                                [sym("ret"), [None]]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("tid"),
                                                    sym("i64"),
                                                    [
                                                        sym("call"),
                                                        "rt_clone_thread",
                                                        [sym("sym-addr"), "rt_w2p_tcp_accept_loop"],
                                                        sym("fd"),
                                                        [sym("+"), sym("stk"), 2097136],
                                                        sym("tc")
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("<"), sym("tid"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                    [sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                                    [sym("sys-void"), sym("close"), sym("fd")],
                                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                                                    [sym("ret"), [None]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("ret"), [sym("true")]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_node_connect",
            [[sym("node_id"), sym("val")], [sym("host"), sym("val")], [sym("port"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 8],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_clone_err"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("wn"), sym("i64"), [sym("val->i64"), sym("node_id")]],
                    [sym("wh"), sym("i64"), [sym("val->i64"), sym("host")]],
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("port")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wn"), 7], 0], [sym("!="), [sym("and"), sym("wp"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wh"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("ni"), sym("i64"), [sym("sar"), sym("wn"), 3]],
                        [sym("pi"), sym("i64"), [sym("sar"), sym("wp"), 3]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("ni"), 0],
                            [sym("u>"), sym("ni"), 4294967295],
                            [sym("<"), sym("pi"), 1],
                            [sym(">"), sym("pi"), 65535]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let-mv"),
                        [[sym("ck_p"), sym("i64")], [sym("ck_l"), sym("i64")]],
                        [sym("call"), "rt_w2p_cookie_get"],
                        [
                            sym("if"),
                            [sym("=="), sym("ck_p"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_cookie"]],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_w2p_enter_multicore"],
                    [sym("call"), "rt_w2p_actor_ensure_self"],
                    [
                        sym("let*"),
                        [
                            [sym("ho"), sym("i64"), [sym("-"), [sym("val->i64"), sym("host")], 2]],
                            [sym("hlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ho")], 8]],
                            [sym("ip"), sym("i64"), [sym("call"), "rt_w2p_parse_ipv4", [sym("+"), sym("ho"), 16], sym("hlen")]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("ip"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("fd"), sym("i64"), [sym("sys"), sym("socket"), 2, 524289, 0]]],
                            [
                                sym("if"),
                                [sym("<"), sym("fd"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("one"), sym("ptr"), [sym("alloca"), 4]], [sym("sa"), sym("ptr"), [sym("alloca"), 16]]],
                                [sym("store"), sym("i32"), sym("one"), 0, [sym("trunc"), sym("i32"), 1]],
                                [sym("sys-void"), sym("setsockopt"), sym("fd"), 6, 1, [sym("ptr->i64"), sym("one")], 4],
                                [sym("memset"), sym("sa"), [sym("trunc"), sym("i8"), 0], 16],
                                [sym("store"), sym("i16"), sym("sa"), 0, [sym("trunc"), sym("i16"), 2]],
                                [sym("store"), sym("i8"), sym("sa"), 2, [sym("trunc"), sym("i8"), [sym("shr"), sym("pi"), 8]]],
                                [sym("store"), sym("i8"), sym("sa"), 3, [sym("trunc"), sym("i8"), sym("pi")]],
                                [sym("store"), sym("i32"), sym("sa"), 4, [sym("trunc"), sym("i32"), sym("ip")]],
                                [
                                    sym("while"),
                                    [sym("=="), 1, 1],
                                    [
                                        sym("let"),
                                        [[sym("crc"), sym("i64"), [sym("sys"), sym("connect"), sym("fd"), [sym("ptr->i64"), sym("sa")], 16]]],
                                        [sym("if"), [sym("=="), sym("crc"), -4], [sym("continue")]],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("crc"), 0],
                                            [
                                                sym("progn"),
                                                [sym("sys-void"), sym("close"), sym("fd")],
                                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2p_msg_net_err"]],
                                                [sym("ret"), [None]]
                                            ]
                                        ],
                                        [sym("break")]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("hrc"), sym("i64"), [sym("call"), "rt_w2p_nsec_client_hs", sym("fd")]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("hrc"), 1],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("close"), sym("fd")],
                                            [
                                                sym("let"),
                                                [[sym("emsg"), sym("val"), [sym("data"), "rt_d_w2p_msg_auth"]]],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("hrc"), 2],
                                                    [sym("set!"), sym("emsg"), [sym("data"), "rt_d_w2p_msg_nc_cap"]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("hrc"), 3],
                                                    [sym("set!"), sym("emsg"), [sym("data"), "rt_d_w2p_msg_nc_to"]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("hrc"), 4],
                                                    [sym("set!"), sym("emsg"), [sym("data"), "rt_d_w2p_msg_nc_sh"]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("hrc"), 5],
                                                    [sym("set!"), sym("emsg"), [sym("data"), "rt_d_w2p_msg_nc_rst"]]
                                                ],
                                                [sym("call-void"), "rt_fatal_str", sym("emsg")]
                                            ],
                                            [sym("ret"), [None]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("plk"), sym("i64"), [sym("sym-addr"), "rt_peer_lock"]],
                                        [sym("bkt"), sym("i64"), [sym("and"), sym("ni"), 255]],
                                        [sym("bkts_i"), sym("i64"), [sym("sym-addr"), "rt_peer_buckets"]],
                                        [sym("new_p"), sym("i64"), 0]
                                    ],
                                    [sym("call-void"), "rt_spin_lock", sym("plk")],
                                    [sym("call-void"), "rt_w2p_tc_lock_set", 64],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("cur"),
                                                sym("i64"),
                                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8, 0]
                                            ]
                                        ],
                                        [
                                            sym("while"),
                                            [sym("!="), sym("cur"), 0],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], sym("ni")],
                                                [sym("break")]
                                            ],
                                            [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("cur"), 0],
                                            [
                                                sym("progn"),
                                                [sym("call-void"), "rt_w2p_tc_lock_clr", 64],
                                                [sym("call-void"), "rt_spin_unlock", sym("plk")],
                                                [sym("call-void"), "rt_spin_lock", [sym("+"), sym("cur"), 16]],
                                                [
                                                    sym("let"),
                                                    [[sym("old_fd"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]],
                                                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8, sym("fd")],
                                                    [sym("if"), [sym(">="), sym("old_fd"), 0], [sym("sys-void"), sym("close"), sym("old_fd")]]
                                                ],
                                                [sym("call-void"), "rt_spin_unlock", [sym("+"), sym("cur"), 16]],
                                                [sym("ret"), [sym("true")]]
                                            ]
                                        ],
                                        [sym("set!"), sym("new_p"), [sym("call"), "rt_perm_alloc_try", 32]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("new_p"), 0],
                                            [
                                                sym("progn"),
                                                [sym("call-void"), "rt_w2p_tc_lock_clr", 64],
                                                [sym("call-void"), "rt_spin_unlock", sym("plk")],
                                                [sym("sys-void"), sym("close"), sym("fd")],
                                                [sym("call-void"), "rt_gc_oom"],
                                                [sym("ret"), [None]]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("np"), sym("ptr"), [sym("i64->ptr"), sym("new_p")]]],
                                            [sym("store"), sym("i64"), sym("np"), 0, sym("ni")],
                                            [sym("store-rel"), sym("i64"), sym("np"), 8, sym("fd")],
                                            [sym("store"), sym("i64"), sym("np"), 16, 0],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                sym("np"),
                                                24,
                                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8, 0]
                                            ],
                                            [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8, 0, sym("new_p")]
                                        ],
                                        [sym("call-void"), "rt_w2p_tc_lock_clr", 64],
                                        [sym("call-void"), "rt_spin_unlock", sym("plk")],
                                        [sym("ret"), [sym("true")]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Public export concatenating all Wave 2 Parallel Alien-S v2 routine groups for AIR runtime assembly.
def xa_air_rt_w2p_routines():
    return xa_air_rt_w2p_concat([
        xa_air_rt_w2p_lock_codec_routines(),
        xa_air_rt_w2p_sym_routines(),
        xa_air_rt_w2p_pool_routines(),
        xa_air_rt_w2p_actor_routines(),
        xa_air_rt_w2p_tcp_routines()
    ])

