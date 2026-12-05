# [Alien pure view (python) | 11 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Stage-0 tail-recursive reverse-prepend helper for assembling Wave 2 Sandbox routine lists.
def xa_air_rt_w2s_rev_prepend(xs, acc):
    if (xs is None):
        return acc
    else:
        return xa_air_rt_w2s_rev_prepend(tail(xs), cons(head(xs), acc))

# Tail-recursively flattens reversed routine-group lists while preserving routine order.
def xa_air_rt_w2s_concat_rev(rev_lists, acc):
    if (rev_lists is None):
        return acc
    else:
        return xa_air_rt_w2s_concat_rev(tail(rev_lists), xa_air_rt_w2s_rev_prepend(reverse(head(rev_lists)), acc))

# Public export returning Wave 2 Sandbox static (data ...) forms: fuel/mem/stack/capability traps,
# isolated-sandbox diagnostics, worker exec flags, and ok/err result tags.
def xa_air_rt_w2s_data():
    return [
        [sym("data"), "rt_d_w2s_ok", "string", "ok"],
        [sym("data"), "rt_d_w2s_err", "string", "err"],
        [sym("data"), "rt_d_w2s_jit_comp", "string", "xa-jit-compile"],
        [sym("data"), "rt_d_w2s_jit_dem", "string", "xa-jit-compile-demand"],
        [sym("data"), "rt_d_w2s_jit_sb", "string", "xa-jit-compile-sandbox"],
        [sym("data"), "rt_d_w2s_msg_sb_fuel", "string", "Sandbox fuel limit exceeded"],
        [sym("data"), "rt_d_w2s_msg_sb_mem", "string", "Sandbox memory limit exceeded"],
        [sym("data"), "rt_d_w2s_msg_sb_stack", "string", "Sandbox stack limit exceeded"],
        [sym("data"), "rt_d_w2s_msg_sb_cap", "string", "Capability violation"],
        [sym("data"), "rt_d_w2s_msg_sb_lim", "string", "Sandbox invalid limits"],
        [sym("data"), "rt_d_w2s_msg_sb_arity", "string", "xa-jit-sandbox expects 6 arguments"],
        [sym("data"), "rt_d_w2s_msg_sb_err", "string", "Sandbox runtime error"],
        [sym("data"), "rt_d_w2s_msg_sb_jitcall", "string", "xa-jit-call is not allowed inside a sandbox"],
        [
            sym("data"),
            "rt_d_w2s_msg_sb_nested",
            "string",
            "xa-jit-sandbox cannot be nested inside a sandbox or xa-try"
        ],
        [sym("data"), "rt_d_w2s_msg_sb_try", "string", "xa-try is not available inside a sandbox"],
        [sym("data"), "rt_d_w2s_msg_jit_oom", "string", "JIT compilation or mmap failed"],
        [sym("data"), "rt_d_w2s_msg_notfound", "string", "Function not found"],
        [
            sym("data"),
            "rt_d_w2s_msg_nojit",
            "string",
            "JIT compiler is not available in this binary (JIT needs the embedded compiler)"
        ],
        [sym("data"), "rt_d_w2s_msg_clo_jit", "string", "JIT function cannot return closure"],
        [sym("data"), "rt_d_w2s_msg_depth", "string", "Maximum recursion depth exceeded\n"],
        [sym("data"), "rt_d_w2s_iso_self_exe", "string", "/proc/self/exe"],
        [sym("data"), "rt_d_w2s_iso_worker_flag", "string", "--sandbox-worker"],
        [sym("data"), "rt_d_w2s_iso_notc_flag", "string", "--no-typecheck"],
        [sym("data"), "rt_d_w2s_iso_strict_flag", "string", "--strict-types"],
        [sym("data"), "rt_d_w2s_iso_dashdash", "string", "--"],
        [sym("data"), "rt_d_w2s_iso_f_call", "string", "--call"],
        [sym("data"), "rt_d_w2s_iso_f_args", "string", "--args"],
        [sym("data"), "rt_d_w2s_iso_f_arg", "string", "--arg"],
        [sym("data"), "rt_d_w2s_iso_f_intarg", "string", "--int-arg"],
        [sym("data"), "rt_d_w2s_iso_f_farg", "string", "--file-arg"],
        [sym("data"), "rt_d_w2s_iso_f_farg2", "string", "--file-arg2"],
        [sym("data"), "rt_d_w2s_iso_f_larg", "string", "--aln-file-arg"],
        [sym("data"), "rt_d_w2s_iso_f_lman", "string", "--aln-manifest"],
        [sym("data"), "rt_d_w2s_iso_f_out", "string", "--out"],
        [sym("data"), "rt_d_w2s_iso_f_oelf", "string", "--out-elf"],
        [sym("data"), "rt_d_w2s_iso_f_ohex", "string", "--out-elf-hex"],
        [sym("data"), "rt_d_w2s_iso_f_jit", "string", "--jit-aln"],
        [sym("data"), "rt_d_w2s_iso_f_gcsz", "string", "--gc-size"],
        [sym("data"), "rt_d_w2s_iso_f_gcth", "string", "--gc-thresh"],
        [sym("data"), "rt_d_w2s_iso_f_bench", "string", "--bench"],
        [sym("data"), "rt_d_w2s_iso_f_rinit", "string", "--repl-init"],
        [sym("data"), "rt_d_w2s_iso_f_rstep", "string", "--repl-step"],
        [sym("data"), "rt_d_w2s_iso_f_rrep", "string", "--repl-reply"],
        [sym("data"), "rt_d_w2s_iso_f_tsep", "string", "--turn-sep"],
        [sym("data"), "rt_d_w2s_iso_f_sfile", "string", "--script-file"],
        [sym("data"), "rt_d_w2s_iso_f_s", "string", "-s"],
        [sym("data"), "rt_d_w2s_iso_none", "string", "none"],
        [sym("data"), "rt_d_w2s_iso_arity", "string", "xa-jit-sandbox-isolated expects 6 or 7 arguments"],
        [sym("data"), "rt_d_w2s_iso_fn", "string", "Isolated sandbox invalid fn-name"],
        [sym("data"), "rt_d_w2s_iso_args", "string", "Isolated sandbox invalid args"],
        [sym("data"), "rt_d_w2s_iso_caps", "string", "Isolated sandbox requires caps=none"],
        [sym("data"), "rt_d_w2s_iso_limits", "string", "Isolated sandbox invalid limits"],
        [sym("data"), "rt_d_w2s_iso_enc", "string", "Isolated sandbox request encode failed"],
        [sym("data"), "rt_d_w2s_iso_pipe", "string", "Isolated sandbox pipe failed"],
        [sym("data"), "rt_d_w2s_iso_fork", "string", "Isolated sandbox fork failed"],
        [sym("data"), "rt_d_w2s_iso_timeout", "string", "Isolated sandbox timeout"],
        [sym("data"), "rt_d_w2s_iso_seccomp", "string", "Isolated sandbox seccomp violation"],
        [sym("data"), "rt_d_w2s_iso_xcpu", "string", "Isolated sandbox CPU limit exceeded"],
        [sym("data"), "rt_d_w2s_iso_segv", "string", "Isolated sandbox memory/stack fault"],
        [sym("data"), "rt_d_w2s_iso_term", "string", "Isolated sandbox terminated"],
        [sym("data"), "rt_d_w2s_iso_inv_rep", "string", "Isolated sandbox invalid reply"],
        [sym("data"), "rt_d_w2s_iso_mal_rep", "string", "Isolated sandbox malformed reply"],
        [sym("data"), "rt_d_w2s_iso_rep_big", "string", "Isolated sandbox reply too large"],
        [sym("data"), "rt_d_w2s_iso_forms", "string", "Isolated sandbox invalid forms"],
        [
            sym("data"),
            "rt_d_w2s_jit_cache",
            "bytes",
            [
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0,
                0
            ]
        ]
    ]

# Returns Wave 2 Sandbox abort/unwind guards (lock cleanup, rt_fatal_str, rt_b_error),
# fuel/stack/memory-budget traps, capability checks, and sandbox-aware rt_alloc_slow.
def xa_air_rt_w2s_guard_routines():
    return [
        [
            sym("routine"),
            "rt_sb_unlock_locks",
            [[sym("msg"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("locks"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 432]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("locks"), 0],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("locks"), 1], 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_lock"]], 0, 0]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("locks"), 2], 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_lock"]], 0, 0]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("locks"), 4], 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l0_lock"]], 0, 0]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("locks"), 8], 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_l1_lock"]], 0, 0]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("locks"), 16], 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_ux_fd_lock"]], 0, 0]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("locks"), 32], 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_pool_fut_lock"]], 0, 0]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("locks"), 64], 0],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_peer_lock"]], 0, 0]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 432]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 440]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 456]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 464]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 472]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 496]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 63400]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65528]], 0, 0],
                [
                    sym("let"),
                    [
                        [
                            sym("jht"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728]], 0]
                        ],
                        [
                            sym("jhsz"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69736]], 0]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728]], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69736]], 0, 0],
                    [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69744]], 0, [None]],
                    [sym("if"), [sym("!="), sym("jht"), 0], [sym("sys-void"), sym("munmap"), sym("jht"), sym("jhsz")]]
                ],
                [sym("tc-store"), sym("is-major"), 0],
                [sym("tc-store"), sym("mv-count"), 0],
                [
                    sym("let"),
                    [[sym("mv"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 232]]]],
                    [sym("store"), sym("val"), sym("mv"), 0, [None]],
                    [sym("store"), sym("val"), sym("mv"), 8, [None]],
                    [sym("store"), sym("val"), sym("mv"), 16, [None]],
                    [sym("store"), sym("val"), sym("mv"), 24, [None]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 3],
                    [
                        sym("let"),
                        [
                            [
                                sym("stop_node"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 63408]], 0]
                            ]
                        ],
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
                                [
                                    sym("if"),
                                    [sym("or"), [sym("=="), sym("node"), 0], [sym("=="), sym("node"), sym("stop_node")]],
                                    [sym("break")]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554352]], 0], 1],
                                    [sym("break")]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("tc"), 280]],
                                    0,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554360]], 0]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("tc"), 288]],
                                    0,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554368]], 0]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("tc"), 296]],
                                    0,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554376]], 0]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("tc"), 304]],
                                    0,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554384]], 0]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("tc"), 480]],
                                    0,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554392]], 0]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("tc"), 488]],
                                    0,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554400]], 0]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("nxt"),
                                            sym("i64"),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424]], 0]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0, sym("nxt")],
                                    [sym("sys-void"), sym("munmap"), sym("node"), 33554432]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("maddr"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0]
                        ],
                        [
                            sym("msz"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("maddr"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                            [sym("sys-void"), sym("munmap"), sym("maddr"), sym("msz")]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("ebuf"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504]], 0]
                        ],
                        [
                            sym("esz"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65512]], 0]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504]], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65512]], 0, 0],
                    [sym("if"), [sym("!="), sym("ebuf"), 0], [sym("sys-void"), sym("munmap"), sym("ebuf"), sym("esz")]]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("fdp1"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("fdp1"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                            [sym("sys-void"), sym("close"), [sym("-"), sym("fdp1"), 1]]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("pjob"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69656]], 0]
                        ],
                        [
                            sym("pmbytes"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69664]], 0]
                        ],
                        [
                            sym("pout"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69672]], 0]
                        ],
                        [
                            sym("pcnt"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69680]], 0]
                        ],
                        [
                            sym("pidx"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69688]], 0]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69656]], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69664]], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69672]], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69680]], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69688]], 0, 0],
                    [
                        sym("if"),
                        [sym("!="), sym("pout"), 0],
                        [
                            sym("let"),
                            [[sym("i"), sym("i64"), sym("pidx")]],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("pcnt")],
                                [
                                    sym("let"),
                                    [[sym("e"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("pout")], sym("i"), 8, 0]]],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), [sym("and"), sym("e"), 7], 1], [sym("=="), [sym("and"), sym("e"), 7], 3]],
                                        [sym("call-void"), "rt_w2p_msg_free", [sym("and"), sym("e"), -8]]
                                    ]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("pjob"), 0], [sym("!="), sym("pmbytes"), 0]],
                        [sym("sys-void"), sym("munmap"), sym("pjob"), sym("pmbytes")]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("fblk"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69696]], 0]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69696]], 0, 0],
                    [
                        sym("while"),
                        [sym("!="), sym("fblk"), 0],
                        [
                            sym("let"),
                            [
                                [sym("nxt_fblk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fblk")], 72]],
                                [sym("fenv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fblk")], 32]]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fblk")], 72, 0],
                            [
                                sym("if"),
                                [sym("!="), sym("fenv"), 0],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("fblk")], 32, 0],
                                    [sym("call-void"), "rt_w2p_msg_free", sym("fenv")]
                                ]
                            ],
                            [
                                sym("let-mv"),
                                [[sym("fenc"), sym("i64")], [sym("fok"), sym("i64")]],
                                [sym("call"), "rt_w2p_pool_try_enc", sym("msg"), 1],
                                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("fblk")], 40, sym("fenc")]
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("fblk")], 0, 3],
                            [sym("sys-void"), sym("futex"), sym("fblk"), 129, 2147483647, 0, 0, 0],
                            [sym("call-void"), "rt_w2p_fut_release_blk", sym("fblk")],
                            [sym("set!"), sym("fblk"), sym("nxt_fblk")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_unwind_try_jit",
            [[sym("msg_in"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_w2s_jev_memo_end"],
            [
                sym("let"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("stop_node"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 3],
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 63408]], 0],
                            0
                        ]
                    ],
                    [sym("msg"), sym("val"), sym("msg_in")]
                ],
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
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("node"), 0], [sym("=="), sym("node"), sym("stop_node")]],
                            [sym("break")]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554352]], 0], 1],
                            [sym("break")]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 280]],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554360]], 0]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 288]],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554368]], 0]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 296]],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554376]], 0]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 304]],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554384]], 0]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 480]],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554392]], 0]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 488]],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554400]], 0]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("nxt"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424]], 0]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0, sym("nxt")]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("maddr"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0]
                                ],
                                [
                                    sym("msz"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("maddr"), 0],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                                    [sym("sys-void"), sym("munmap"), sym("maddr"), sym("msz")]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("ebuf"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504]], 0]
                                ],
                                [
                                    sym("esz"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65512]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("ebuf"), 0],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65504]], 0, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65512]], 0, 0],
                                    [sym("sys-void"), sym("munmap"), sym("ebuf"), sym("esz")]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("fdp1"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("fdp1"), 0],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                    [sym("sys-void"), sym("close"), [sym("-"), sym("fdp1"), 1]]
                                ]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, sym("node")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 33554432],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 472]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65528]], 0, 0],
                        [
                            sym("let"),
                            [[sym("stash0"), sym("val"), [sym("tc-load"), sym("root-stash")]]],
                            [sym("tc-store"), sym("root-stash"), [None]],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), [sym("val->i64"), sym("msg")], 7], 4],
                                [sym("set!"), sym("msg"), [sym("data"), "rt_d_w2s_msg_clo_jit"]]
                            ],
                            [
                                sym("set!"),
                                sym("msg"),
                                [sym("call"), "rt_jit_evacuate_val", sym("msg"), sym("node"), [sym("+"), sym("node"), 33554432]]
                            ],
                            [
                                sym("let"),
                                [[sym("sw"), sym("i64"), [sym("val->i64"), sym("stash0")]]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("sw"), 7],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("and"), sym("sw"), 7], 0],
                                        [sym("tc-store"), sym("root-stash"), sym("stash0")],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), sym("sw"), 7], 4],
                                            [
                                                sym("tc-store"),
                                                sym("root-stash"),
                                                [sym("call"), "rt_jit_evacuate_val", sym("stash0"), sym("node"), [sym("+"), sym("node"), 33554432]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                        [sym("sys-void"), sym("munmap"), sym("node"), 33554432]
                    ]
                ],
                [sym("ret"), sym("msg")]
            ]
        ],
        [
            sym("routine"),
            "rt_fatal_str",
            [[sym("msg"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("let"),
                [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
                [
                    sym("if"),
                    [sym("!="), sym("sb"), 0],
                    [
                        sym("let"),
                        [[sym("tc"), sym("ptr"), [sym("i64->ptr"), [sym("tc-load"), sym("base")]]]],
                        [sym("tc-store"), sym("stack-limit"), 0],
                        [
                            sym("if"),
                            [sym("=="), sym("sb"), 2],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), sym("tc"), 416, [sym("hp-get")]],
                                [
                                    sym("let"),
                                    [[sym("orig_hl"), sym("i64"), [sym("load"), sym("i64"), sym("tc"), 368]]],
                                    [sym("if"), [sym("!="), sym("orig_hl"), 0], [sym("hl-set"), sym("orig_hl")]]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sb"), 3],
                            [
                                sym("let"),
                                [[sym("node"), sym("i64"), [sym("val->i64"), [sym("tc-load"), sym("jit-chain")]]]],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("node"), 0],
                                        [sym("!="), sym("node"), [sym("load"), sym("i64"), sym("tc"), 63408]]
                                    ],
                                    [sym("set!"), sym("msg"), [sym("call"), "rt_w2s_unwind_try_jit", sym("msg")]]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_sb_unlock_locks", sym("msg")],
                        [sym("call-void"), "rt_sb_longjmp", sym("msg")],
                        [sym("ret")]
                    ]
                ]
            ],
            [
                sym("let"),
                [
                    [
                        sym("act_catch"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("tc-load"), sym("base")]], 63392]
                    ]
                ],
                [sym("call-void"), "rt_w2s_jev_memo_end"],
                [
                    sym("if"),
                    [sym("!="), sym("act_catch"), 0],
                    [
                        sym("let"),
                        [[sym("av"), sym("ptr"), [sym("alloca"), 8]]],
                        [sym("store"), sym("val"), sym("av"), 0, sym("msg")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("_ign"),
                                    sym("val"),
                                    [
                                        sym("call-rt"),
                                        "rt_jit_invoke_tramp",
                                        sym("act_catch"),
                                        1,
                                        [sym("ptr->i64"), sym("av")],
                                        0,
                                        0,
                                        0,
                                        0
                                    ]
                                ]
                            ],
                            [sym("sys-void"), sym("exit_group"), 1],
                            [sym("ret")]
                        ]
                    ]
                ]
            ],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_err_pfx"]],
            [sym("call-void"), "rt_write_cstr", 2, sym("msg")],
            [sym("call-void"), "rt_fatal_nl", sym("msg")],
            [sym("call-void"), "rt_print_backtrace"],
            [sym("sys-void"), sym("exit_group"), 1],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_b_error",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("let"),
                [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
                [
                    sym("if"),
                    [sym("=="), sym("sb"), 0],
                    [sym("tailcall"), "rt_w2s_error_uncaught", sym("argc"), sym("argv")]
                ],
                [
                    sym("if"),
                    [sym("<="), sym("argc"), 0],
                    [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_error"]]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("argc"), 1],
                    [sym("tailcall"), "rt_w2s_error_join_fatal", sym("argc"), sym("argv")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("msg"), sym("val"), [sym("load"), sym("val"), sym("argv"), 0]],
                        [sym("tg"), sym("i64"), [sym("and"), [sym("val->i64"), sym("msg")], 7]]
                    ],
                    [sym("if"), [sym("=="), sym("tg"), 2], [sym("tailcall"), "rt_fatal_str", sym("msg")]],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), sym("sb"), 2],
                            [sym("!="), sym("tg"), 0],
                            [sym("!="), sym("tg"), 3],
                            [sym("!="), sym("tg"), 7]
                        ],
                        [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_err"]]
                    ],
                    [sym("tailcall"), "rt_w2s_error_format", sym("msg")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_error_format",
            [[sym("msg"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("let"),
                [[sym("s"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("msg")]]],
                [sym("tailcall"), "rt_fatal_str", sym("s")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_error_join_fatal",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("let"),
                [[sym("s"), sym("val"), [sym("call"), "rt_w2s_error_join", sym("argc"), sym("argv")]]],
                [sym("tailcall"), "rt_fatal_str", sym("s")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_error_join",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("if"), [sym("<="), sym("argc"), 0], [sym("ret"), [sym("data"), "rt_d_msg_error"]]],
            [
                sym("let"),
                [[sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]], [sym("i"), sym("i64"), 0]],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("argc")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("tg"),
                                    sym("i64"),
                                    [
                                        sym("and"),
                                        [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8, 0]],
                                        7
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("tg"), 0],
                                    [sym("!="), sym("tg"), 2],
                                    [sym("!="), sym("tg"), 3],
                                    [sym("!="), sym("tg"), 7]
                                ],
                                [sym("ret"), [sym("data"), "rt_d_w2s_msg_sb_err"]]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("acc"),
                            sym("val"),
                            [sym("call"), "rt_w2s_error_part", [sym("load"), sym("val"), [sym("i64->ptr"), sym("av")], 0]]
                        ],
                        [sym("j"), sym("i64"), 1]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), sym("argc")],
                        [
                            sym("let*"),
                            [
                                [sym("sp"), sym("val"), [sym("call"), "rt_str_append2", sym("acc"), [sym("data"), "rt_d_sp"]]],
                                [
                                    sym("part"),
                                    sym("val"),
                                    [
                                        sym("call"),
                                        "rt_w2s_error_part",
                                        [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("j"), 8, 0]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("acc"), [sym("call"), "rt_str_append2", sym("sp"), sym("part")]]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                    ],
                    [sym("ret"), sym("acc")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_error_part",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("if"), [sym("=="), [sym("and"), [sym("val->i64"), sym("x")], 7], 2], [sym("ret"), sym("x")]],
            [sym("tailcall"), "rt_b_format_sexp", sym("x")]
        ],
        [
            sym("routine"),
            "rt_w2s_error_uncaught",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("let"),
                [
                    [
                        sym("act_catch"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("tc-load"), sym("base")]], 63392]
                    ]
                ],
                [sym("call-void"), "rt_w2s_jev_memo_end"],
                [
                    sym("if"),
                    [sym("!="), sym("act_catch"), 0],
                    [
                        sym("let"),
                        [[sym("msg"), sym("val"), [sym("call"), "rt_w2s_error_join", sym("argc"), sym("argv")]]],
                        [
                            sym("let"),
                            [[sym("av"), sym("ptr"), [sym("alloca"), 8]]],
                            [sym("store"), sym("val"), sym("av"), 0, sym("msg")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("_ign"),
                                        sym("val"),
                                        [
                                            sym("call-rt"),
                                            "rt_jit_invoke_tramp",
                                            sym("act_catch"),
                                            1,
                                            [sym("ptr->i64"), sym("av")],
                                            0,
                                            0,
                                            0,
                                            0
                                        ]
                                    ]
                                ],
                                [sym("sys-void"), sym("exit_group"), 1],
                                [sym("ret")]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("let"),
                [[sym("av_i"), sym("i64"), [sym("ptr->i64"), sym("argv")]], [sym("i"), sym("i64"), 0]],
                [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_err_pfx"]],
                [
                    sym("if"),
                    [sym("<="), sym("argc"), 0],
                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_msg_error"]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("if"),
                        [sym(">"), sym("i"), 0],
                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_sp"]]
                    ],
                    [
                        sym("let"),
                        [[sym("arg"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av_i")], sym("i"), 8, 0]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("arg")], 7], 2],
                            [sym("call-void"), "rt_write_cstr", 2, sym("arg")],
                            [
                                sym("let"),
                                [[sym("s"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("arg")]]],
                                [sym("call-void"), "rt_write_cstr", 2, sym("s")]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_nl"]],
                [sym("call-void"), "rt_print_backtrace"],
                [sym("sys-void"), sym("exit_group"), 1],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_sb_stack_err",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_stack"]]
            ],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_msg_stk_ovf"]]
        ],
        [
            sym("routine"),
            "rt_sandbox_stack_err",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_stack"]]
        ],
        [
            sym("routine"),
            "rt_sandbox_fuel_err",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_fuel"]]
        ],
        [
            sym("routine"),
            "rt_sandbox_mem_err",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 424]], 0, 1]
            ],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_mem"]]
        ],
        [
            sym("routine"),
            "rt_sandbox_tick",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("ptr"), [sym("i64->ptr"), [sym("tc-load"), sym("base")]]],
                        [sym("f"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("tc"), 328], 1]]
                    ],
                    [sym("store"), sym("i64"), sym("tc"), 328, sym("f")],
                    [sym("if"), [sym("<"), sym("f"), 0], [sym("tailcall"), "rt_sandbox_fuel_err"]]
                ]
            ],
            [
                sym("let"),
                [[sym("slim"), sym("i64"), [sym("tc-load"), sym("stack-limit")]]],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("slim"), 0], [sym("u<="), [sym("fp-get")], sym("slim")]],
                    [sym("call-void"), "rt_sb_stack_err"]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_sb_chk_cap",
            [[sym("need"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("need"), 0],
                        [sym("!="), [sym("and"), [sym("tc-load"), sym("caps-mask")], sym("need")], sym("need")]
                    ],
                    [sym("call-void"), "rt_sb_cap_err"]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_alloc_slow",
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
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [
                        sym("let*"),
                        [
                            [sym("tc_p"), sym("ptr"), [sym("i64->ptr"), sym("tc")]],
                            [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                            [sym("sbhp"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 408]],
                            [sym("used"), sym("i64"), [sym("-"), sym("cur_hp"), sym("sbhp")]],
                            [sym("mlft"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 336]]
                        ],
                        [
                            sym("if"),
                            [sym("u>"), sym("used"), sym("mlft")],
                            [sym("progn"), [sym("call-void"), "rt_sandbox_mem_err"], [sym("ret"), 0]]
                        ],
                        [
                            sym("let"),
                            [[sym("rem"), sym("i64"), [sym("-"), sym("mlft"), sym("used")]]],
                            [
                                sym("if"),
                                [sym("u>"), sym("sz"), sym("rem")],
                                [sym("progn"), [sym("call-void"), "rt_sandbox_mem_err"], [sym("ret"), 0]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("nrem"), sym("i64"), [sym("-"), sym("rem"), sym("sz")]],
                                    [sym("orig_hl"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 368]],
                                    [sym("avail"), sym("i64"), [sym("-"), sym("orig_hl"), sym("cur_hp")]]
                                ],
                                [sym("store"), sym("i64"), sym("tc_p"), 336, sym("nrem")],
                                [
                                    sym("if"),
                                    [sym("u<="), sym("sz"), sym("avail")],
                                    [
                                        sym("let"),
                                        [[sym("nhp"), sym("i64"), [sym("+"), sym("cur_hp"), sym("sz")]]],
                                        [sym("hp-set"), sym("nhp")],
                                        [sym("store"), sym("i64"), sym("tc_p"), 408, sym("nhp")],
                                        [sym("store"), sym("i64"), sym("tc_p"), 416, sym("nhp")],
                                        [
                                            sym("hl-set"),
                                            [
                                                sym("if"),
                                                [sym("u<"), sym("nrem"), [sym("-"), sym("avail"), sym("sz")]],
                                                [sym("+"), sym("nhp"), sym("nrem")],
                                                sym("orig_hl")
                                            ]
                                        ],
                                        [sym("ret"), sym("cur_hp")]
                                    ]
                                ],
                                [sym("hl-set"), sym("orig_hl")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("c0"), sym("i64"), [sym("hp-get")]],
                        [sym("l0"), sym("i64"), [sym("hl-get")]],
                        [sym("n0"), sym("i64"), [sym("+"), sym("c0"), sym("sz")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("not"), [sym("and"), [sym("u>="), sym("n0"), sym("c0")], [sym("u<="), sym("n0"), sym("l0")]]],
                            [
                                sym("or"),
                                [sym("u<"), sym("n0"), sym("c0")],
                                [sym("=="), [sym("call"), "rt_w1s_arena_grow", sym("n0")], 0]
                            ]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("!="), [sym("call"), "rt_w2s_large_old_p", sym("sz")], 0],
                                [
                                    sym("let"),
                                    [[sym("sbm"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("sbm"), 2],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 408, [sym("hp-get")]]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("lp"), sym("i64"), [sym("call"), "rt_w2s_alloc_old_large", sym("sz")]]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("sbm"), 2],
                                            [
                                                sym("let*"),
                                                [
                                                    [sym("tc_p"), sym("ptr"), [sym("i64->ptr"), sym("tc")]],
                                                    [sym("lhp"), sym("i64"), [sym("hp-get")]],
                                                    [sym("lhl0"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 368]],
                                                    [sym("lhl"), sym("i64"), [sym("if"), [sym("=="), sym("lhl0"), 0], [sym("hl-get")], sym("lhl0")]],
                                                    [sym("lmlft"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 336]],
                                                    [
                                                        sym("lavail"),
                                                        sym("i64"),
                                                        [sym("if"), [sym("u>="), sym("lhl"), sym("lhp")], [sym("-"), sym("lhl"), sym("lhp")], 0]
                                                    ]
                                                ],
                                                [sym("store"), sym("i64"), sym("tc_p"), 368, sym("lhl")],
                                                [sym("store"), sym("i64"), sym("tc_p"), 408, sym("lhp")],
                                                [sym("store"), sym("i64"), sym("tc_p"), 416, sym("lhp")],
                                                [
                                                    sym("hl-set"),
                                                    [
                                                        sym("if"),
                                                        [sym("u<"), sym("lmlft"), sym("lavail")],
                                                        [sym("+"), sym("lhp"), sym("lmlft")],
                                                        sym("lhl")
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [sym("ret"), sym("lp")]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_gc_entry"],
                            [
                                sym("let*"),
                                [
                                    [sym("c1"), sym("i64"), [sym("hp-get")]],
                                    [sym("l1"), sym("i64"), [sym("hl-get")]],
                                    [sym("n1"), sym("i64"), [sym("+"), sym("c1"), sym("sz")]]
                                ],
                                [
                                    sym("if"),
                                    [sym("not"), [sym("and"), [sym("u>="), sym("n1"), sym("c1")], [sym("u<="), sym("n1"), sym("l1")]]],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_gc_grow_for", sym("sz")],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("c2"), sym("i64"), [sym("hp-get")]],
                                                [sym("l2"), sym("i64"), [sym("hl-get")]],
                                                [sym("n2"), sym("i64"), [sym("+"), sym("c2"), sym("sz")]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("not"), [sym("and"), [sym("u>="), sym("n2"), sym("c2")], [sym("u<="), sym("n2"), sym("l2")]]],
                                                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [[sym("p"), sym("i64"), [sym("hp-get")]], [sym("np"), sym("i64"), [sym("+"), sym("p"), sym("sz")]]],
                    [sym("hp-set"), sym("np")],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("let*"),
                            [
                                [sym("tc_p"), sym("ptr"), [sym("i64->ptr"), sym("tc")]],
                                [sym("nhl"), sym("i64"), [sym("hl-get")]],
                                [sym("mlft2"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 336]],
                                [sym("avail2"), sym("i64"), [sym("-"), sym("nhl"), sym("np")]]
                            ],
                            [sym("store"), sym("i64"), sym("tc_p"), 368, sym("nhl")],
                            [sym("store"), sym("i64"), sym("tc_p"), 408, sym("np")],
                            [sym("store"), sym("i64"), sym("tc_p"), 416, sym("np")],
                            [
                                sym("if"),
                                [sym("u<"), sym("mlft2"), sym("avail2")],
                                [sym("hl-set"), [sym("+"), sym("np"), sym("mlft2")]]
                            ]
                        ]
                    ],
                    [sym("ret"), sym("p")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_large_old_p",
            [[sym("sz"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("nsz"), sym("i64"), [sym("tc-load"), sym("nursery-size")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("nsz"), 0],
                        [sym("=="), [sym("tc-load"), sym("nursery-start")], 0],
                        [sym("u<="), sym("sz"), [sym("shr"), sym("nsz"), 1]]
                    ],
                    [sym("ret"), 0]
                ],
                [
                    sym("ret"),
                    [
                        sym("if"),
                        [sym("or"), [sym("u<"), sym("nsz"), 4194304], [sym("u>"), sym("sz"), [sym("shl"), sym("nsz"), 2]]],
                        1,
                        0
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_alloc_old_large",
            [[sym("sz"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("p"), sym("i64"), [sym("call"), "rt_old_alloc", sym("sz")]]],
                [sym("if"), [sym("=="), sym("p"), 0], [sym("ret"), 0]],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("non-main")], 2],
                    [sym("memset"), [sym("i64->ptr"), sym("p")], [sym("trunc"), sym("i8"), 0], sym("sz")]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("p")],
                    0,
                    [sym("or"), [sym("shl"), sym("sz"), 8], 16]
                ],
                [sym("call-void"), "rt_w2s_rem_push_obj", sym("p")],
                [
                    sym("let"),
                    [[sym("ad"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
                    [
                        sym("if"),
                        [sym(">"), sym("ad"), 0],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("ent"),
                                    sym("i64"),
                                    [
                                        sym("+"),
                                        [sym("+"), [sym("tc-load"), sym("base")], 63424],
                                        [sym("shl"), [sym("-"), sym("ad"), 1], 5]
                                    ]
                                ],
                                [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16]]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16, [sym("or"), sym("fl"), 2]]
                        ]
                    ]
                ],
                [sym("ret"), sym("p")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_rem_push_obj",
            [[sym("obj"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("cnt"), sym("i64"), [sym("tc-load"), sym("remset-count")]],
                    [sym("cap"), sym("i64"), [sym("tc-load"), sym("remset-cap")]],
                    [sym("buf"), sym("i64"), [sym("tc-load"), sym("remset-buf")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("buf"), 0], [sym(">="), sym("cnt"), sym("cap")]],
                    [
                        sym("let*"),
                        [
                            [sym("ncap"), sym("i64"), [sym("if"), [sym("<="), sym("cap"), 0], 512, [sym("shl"), sym("cap"), 1]]],
                            [sym("nbytes"), sym("i64"), [sym("shl"), sym("ncap"), 3]],
                            [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("nbytes"), 3, 34, -1, 0]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("buf"), 0], [sym(">"), sym("cnt"), 0]],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), sym("m")],
                                [sym("i64->ptr"), sym("buf")],
                                [sym("shl"), sym("cnt"), 3]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("buf"), 0], [sym(">"), sym("cap"), 0]],
                            [sym("sys-void"), sym("munmap"), sym("buf"), [sym("shl"), sym("cap"), 3]]
                        ],
                        [sym("set!"), sym("buf"), sym("m")],
                        [sym("tc-store"), sym("remset-buf"), sym("m")],
                        [sym("tc-store"), sym("remset-cap"), sym("ncap")]
                    ]
                ],
                [
                    sym("storex"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("buf")],
                    sym("cnt"),
                    8,
                    0,
                    [sym("or"), sym("obj"), 1]
                ],
                [sym("tc-store"), sym("remset-count"), [sym("+"), sym("cnt"), 1]]
            ]
        ]
    ]

# Returns Wave 2 Sandbox JIT export/symbol-table lookup, NUL-safe string builders,
# code-chunk unpacking, W^X mmap helpers, and monotonic timestamp utilities.
def xa_air_rt_w2s_jit_helpers():
    return [
        [
            sym("routine"),
            "rt_w2s_cstr_len",
            [[sym("p"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("n"), sym("i64"), 0]],
                [
                    sym("while"),
                    [
                        sym("!="),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], sym("n")]],
                        0
                    ],
                    [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                ],
                [sym("ret"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_cstr_eq",
            [[sym("a"), sym("i64")], [sym("b"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("ca"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("a")], sym("i")]]
                            ],
                            [
                                sym("cb"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("b")], sym("i")]]
                            ]
                        ],
                        [sym("if"), [sym("!="), sym("ca"), sym("cb")], [sym("ret"), 0]],
                        [sym("if"), [sym("=="), sym("ca"), 0], [sym("ret"), 1]],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_str_has_nul",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("slen")],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [
                                sym("zext"),
                                sym("i64"),
                                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("obj"), 16]], sym("i")]
                            ],
                            0
                        ],
                        [sym("ret"), 1]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_check_no_nul",
            [[sym("s"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("call"), "rt_w2s_str_has_nul", sym("s")], 0],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_str_from_buf",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("if"), [sym("<="), sym("n"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
            [
                sym("let"),
                [[sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("n")]]],
                [
                    sym("memcpy"),
                    [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                    [sym("i64->ptr"), sym("buf")],
                    sym("n")
                ],
                [sym("ret"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_str_from_cstr",
            [[sym("p"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("n"), sym("i64"), [sym("call"), "rt_w2s_cstr_len", sym("p")]]],
                [sym("tailcall"), "rt_w2s_str_from_buf", sym("p"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_find_export",
            [[sym("tbl"), sym("i64")], [sym("name_cstr"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("cur"), sym("ptr"), [sym("i64->ptr"), sym("tbl")]],
                    [sym("name_p"), sym("ptr"), [sym("i64->ptr"), sym("name_cstr")]]
                ],
                [sym("if"), [sym("=="), sym("tbl"), 0], [sym("ret"), [sym("i64->val"), 0]]],
                [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), sym("cur"), 0], 0],
                    [sym("ret"), [sym("i64->val"), 0]]
                ],
                [
                    sym("let"),
                    [[sym("first"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("name_p"), 0]]]],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [
                            sym("let"),
                            [[sym("nm"), sym("i64"), [sym("load"), sym("i64"), sym("cur"), 0]]],
                            [sym("if"), [sym("=="), sym("nm"), 0], [sym("ret"), [sym("i64->val"), 0]]],
                            [
                                sym("let"),
                                [[sym("nm_p"), sym("ptr"), [sym("i64->ptr"), sym("nm")]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("first"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("nm_p"), 0]]],
                                    [
                                        sym("let"),
                                        [[sym("i"), sym("i64"), 1]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("first"), 0],
                                            [sym("ret"), [sym("i64->val"), [sym("+"), [sym("load"), sym("i64"), sym("cur"), 8], 4]]]
                                        ],
                                        [
                                            sym("while"),
                                            [sym("=="), 1, 1],
                                            [
                                                sym("let"),
                                                [[sym("ch"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("nm_p"), sym("i")]]]],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("ch"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("name_p"), sym("i")]]],
                                                    [sym("break")]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("ch"), 0],
                                                    [sym("ret"), [sym("i64->val"), [sym("+"), [sym("load"), sym("i64"), sym("cur"), 8], 4]]]
                                                ],
                                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("cur"), [sym("i64->ptr"), [sym("+"), [sym("ptr->i64"), sym("cur")], 24]]]
                        ]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jit_cache_cells",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_jit_cache"]], 2], 16]]
        ],
        [
            sym("routine"),
            "rt_w2s_host_export_cached",
            [[sym("cell"), sym("i64")], [sym("name_cstr"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("slot"), sym("i64"), [sym("+"), [sym("call"), "rt_w2s_jit_cache_cells"], sym("cell")]],
                    [sym("c"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0]]
                ],
                [sym("if"), [sym("!="), sym("c"), 0], [sym("ret"), [sym("i64->val"), sym("c")]]],
                [
                    sym("let"),
                    [
                        [
                            sym("clo"),
                            sym("val"),
                            [sym("call"), "rt_find_export", [sym("sym-addr"), "xa_exports_table"], sym("name_cstr")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("val->i64"), sym("clo")], 0],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0, [sym("val->i64"), sym("clo")]]
                    ],
                    [sym("ret"), sym("clo")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_jit_lookup_sym",
            [[sym("symtab"), sym("i64")], [sym("name_cstr"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), sym("symtab")]],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let"),
                        [[sym("nm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                        [sym("if"), [sym("=="), sym("nm"), 0], [sym("ret"), 0]],
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_w2s_cstr_eq", sym("nm"), sym("name_cstr")], 0],
                            [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                        ],
                        [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 16]]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_build_jit_symalist",
            None,
            sym("->"),
            [sym("val")],
            [
                sym("impl"),
                [
                    sym("static"),
                    [
                        sym("let*"),
                        [
                            [sym("slot"), sym("i64"), [sym("call"), "rt_w2s_jit_cache_cells"]],
                            [sym("c"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0]]
                        ],
                        [sym("if"), [sym("!="), sym("c"), 0], [sym("ret"), [sym("i64->val"), sym("c")]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                            [sym("tailcall"), "rt_w2s_symalist_heap"]
                        ],
                        [
                            sym("let"),
                            [[sym("p"), sym("i64"), [sym("call"), "rt_w2s_symalist_perm"]]],
                            [sym("if"), [sym("=="), sym("p"), 0], [sym("tailcall"), "rt_w2s_symalist_heap"]],
                            [
                                sym("let-mv"),
                                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0, 0, sym("p")],
                                [sym("if"), sym("ok"), [sym("ret"), [sym("i64->val"), sym("p")]]],
                                [sym("ret"), [sym("i64->val"), sym("old")]]
                            ]
                        ]
                    ]
                ],
                [sym("portable"), [sym("tailcall"), "rt_w2s_symalist_heap"]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_symalist_perm",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), [sym("sym-addr"), "rt_jit_symtab"]], [sym("total"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], 0],
                    [
                        sym("let"),
                        [
                            [
                                sym("n"),
                                sym("i64"),
                                [sym("call"), "rt_w2s_cstr_len", [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]
                            ]
                        ],
                        [sym("if"), [sym("u>"), [sym("-"), sym("n"), 1], 67108863], [sym("ret"), 0]],
                        [
                            sym("set!"),
                            sym("total"),
                            [sym("+"), sym("total"), [sym("+"), [sym("and"), [sym("+"), sym("n"), 24], -8], 48]]
                        ]
                    ],
                    [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 16]]
                ],
                [sym("if"), [sym("=="), sym("total"), 0], [sym("ret"), 7]],
                [
                    sym("let"),
                    [
                        [sym("p"), sym("i64"), [sym("call"), "rt_perm_alloc_try", sym("total")]],
                        [sym("acc"), sym("i64"), 7]
                    ],
                    [sym("if"), [sym("=="), sym("p"), 0], [sym("ret"), 0]],
                    [sym("set!"), sym("cur"), [sym("sym-addr"), "rt_jit_symtab"]],
                    [
                        sym("while"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0], 0],
                        [
                            sym("let*"),
                            [
                                [sym("nm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                [sym("n"), sym("i64"), [sym("call"), "rt_w2s_cstr_len", sym("nm")]],
                                [sym("sbytes"), sym("i64"), [sym("and"), [sym("+"), sym("n"), 24], -8]],
                                [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                                [sym("pair"), sym("i64"), [sym("+"), sym("p"), sym("sbytes")]],
                                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("pair")]]
                            ],
                            [sym("store"), sym("i64"), sym("sp"), 0, [sym("or"), [sym("shl"), sym("sbytes"), 8], 16]],
                            [sym("store"), sym("i64"), sym("sp"), 8, sym("n")],
                            [sym("store"), sym("i64"), sym("sp"), [sym("-"), sym("sbytes"), 8], 0],
                            [sym("memcpy"), [sym("i64->ptr"), [sym("+"), sym("p"), 16]], [sym("i64->ptr"), sym("nm")], sym("n")],
                            [sym("store"), sym("i64"), sym("pp"), 0, 6152],
                            [sym("store"), sym("i64"), sym("pp"), 8, [sym("or"), sym("p"), 2]],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("pp"),
                                16,
                                [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8], 3]
                            ],
                            [sym("store"), sym("i64"), sym("pp"), 24, 6152],
                            [sym("store"), sym("i64"), sym("pp"), 32, [sym("or"), sym("pair"), 1]],
                            [sym("store"), sym("i64"), sym("pp"), 40, sym("acc")],
                            [sym("set!"), sym("acc"), [sym("or"), [sym("+"), sym("pair"), 24], 1]],
                            [sym("set!"), sym("p"), [sym("+"), sym("pair"), 48]]
                        ],
                        [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 16]]
                    ],
                    [sym("ret"), sym("acc")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_symalist_heap",
            None,
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("acc"), sym("val"), [None]], [sym("cur"), sym("i64"), [sym("sym-addr"), "rt_jit_symtab"]]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [[sym("nm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                        [sym("if"), [sym("=="), sym("nm"), 0], [sym("ret"), sym("acc")]],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("addr"),
                                    sym("val"),
                                    [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8], 3]]
                                ],
                                [sym("n"), sym("i64"), [sym("call"), "rt_w2s_cstr_len", sym("nm")]],
                                [sym("sbytes"), sym("i64"), [sym("and"), [sym("+"), sym("n"), 24], -8]],
                                [sym("hp"), sym("i64"), [sym("hp-get")]],
                                [sym("next"), sym("i64"), [sym("+"), [sym("+"), sym("hp"), sym("sbytes")], 48]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("u<="), [sym("-"), sym("n"), 1], 67108863],
                                    [sym("u<="), sym("next"), [sym("hl-get")]]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("hp")]],
                                        [sym("pair"), sym("i64"), [sym("+"), sym("hp"), sym("sbytes")]],
                                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("pair")]]
                                    ],
                                    [sym("hp-set"), sym("next")],
                                    [sym("store"), sym("i64"), sym("sp"), 0, [sym("or"), [sym("shl"), sym("sbytes"), 8], 16]],
                                    [sym("store"), sym("i64"), sym("sp"), 8, sym("n")],
                                    [sym("store"), sym("i64"), sym("sp"), [sym("-"), sym("sbytes"), 8], 0],
                                    [
                                        sym("memcpy"),
                                        [sym("i64->ptr"), [sym("+"), sym("hp"), 16]],
                                        [sym("i64->ptr"), sym("nm")],
                                        sym("n")
                                    ],
                                    [sym("store"), sym("i64"), sym("pp"), 0, 6152],
                                    [sym("store"), sym("val"), sym("pp"), 8, [sym("i64->val"), [sym("or"), sym("hp"), 2]]],
                                    [sym("store"), sym("val"), sym("pp"), 16, sym("addr")],
                                    [sym("store"), sym("i64"), sym("pp"), 24, 6152],
                                    [sym("store"), sym("val"), sym("pp"), 32, [sym("i64->val"), [sym("or"), sym("pair"), 1]]],
                                    [sym("store"), sym("val"), sym("pp"), 40, sym("acc")],
                                    [sym("set!"), sym("acc"), [sym("i64->val"), [sym("or"), [sym("+"), sym("pair"), 24], 1]]]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("s"), sym("val"), [sym("call"), "rt_w2s_str_from_buf", sym("nm"), sym("n")]],
                                        [sym("entry"), sym("val"), [sym("call"), "rt_b_cons", sym("s"), sym("addr")]]
                                    ],
                                    [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("entry"), sym("acc")]]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 16]]
                    ]
                ],
                [sym("ret"), sym("acc")]
            ]
        ],
        [
            sym("routine"),
            "rt_apply_list",
            [[sym("clo"), sym("val")], [sym("args"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("clo")], 7], 4],
                [sym("progn"), [sym("call-void"), "rt_err_notfn"], [sym("ret"), [None]]]
            ],
            [sym("tailcall"), "rt_w1s_apply", sym("clo"), sym("args"), 0, 0, 0]
        ],
        [
            sym("routine"),
            "rt_w2s_unpack_chunks",
            [[sym("dst_start"), sym("i64")], [sym("chunks"), sym("val")], [sym("dst_end"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("p"), sym("i64"), sym("dst_start")],
                    [sym("cur"), sym("i64"), [sym("val->i64"), sym("chunks")]]
                ],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), sym("cur"), 7], 1],
                    [
                        sym("let"),
                        [[sym("el"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 8]]],
                        [
                            sym("set!"),
                            sym("cur"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 16]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("el"), 7], 0],
                            [
                                sym("let"),
                                [[sym("v"), sym("i64"), [sym("sar"), sym("el"), 3]]],
                                [
                                    sym("if"),
                                    [sym("<"), sym("v"), 0],
                                    [
                                        sym("let"),
                                        [[sym("zc"), sym("i64"), [sym("-"), 0, sym("v")]]],
                                        [sym("if"), [sym("u>"), sym("zc"), [sym("-"), sym("dst_end"), sym("p")]], [sym("ret"), -1]],
                                        [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("zc")]]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("cnt"), sym("i64"), [sym("shr"), sym("v"), 56]]],
                                        [
                                            sym("if"),
                                            [
                                                sym("or"),
                                                [sym("u>"), sym("cnt"), 7],
                                                [sym("u>"), sym("cnt"), [sym("-"), sym("dst_end"), sym("p")]]
                                            ],
                                            [sym("ret"), -1]
                                        ],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("wide"), sym("i64"), [sym("and"), sym("cnt"), 4]],
                                                [sym("mid"), sym("i64"), [sym("and"), sym("cnt"), 2]],
                                                [sym("tail"), sym("i64"), [sym("+"), sym("wide"), sym("mid")]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("wide"), 0],
                                                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("p")], 0, [sym("trunc"), sym("i32"), sym("v")]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), sym("mid"), 0],
                                                [
                                                    sym("store"),
                                                    sym("i16"),
                                                    [sym("i64->ptr"), [sym("+"), sym("p"), sym("wide")]],
                                                    0,
                                                    [sym("trunc"), sym("i16"), [sym("shr"), sym("v"), [sym("shl"), sym("wide"), 3]]]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), [sym("and"), sym("cnt"), 1], 0],
                                                [
                                                    sym("store"),
                                                    sym("i8"),
                                                    [sym("i64->ptr"), [sym("+"), sym("p"), sym("tail")]],
                                                    0,
                                                    [sym("trunc"), sym("i8"), [sym("shr"), sym("v"), [sym("shl"), sym("tail"), 3]]]
                                                ]
                                            ],
                                            [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("cnt")]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("el"), 7], 2],
                                [
                                    sym("let*"),
                                    [
                                        [sym("sobj"), sym("i64"), [sym("-"), sym("el"), 2]],
                                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sobj")], 8]]
                                    ],
                                    [sym("if"), [sym("u>"), sym("slen"), [sym("-"), sym("dst_end"), sym("p")]], [sym("ret"), -1]],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("slen"), 0],
                                        [
                                            sym("memcpy"),
                                            [sym("i64->ptr"), sym("p")],
                                            [sym("i64->ptr"), [sym("+"), sym("sobj"), 16]],
                                            sym("slen")
                                        ]
                                    ],
                                    [sym("set!"), sym("p"), [sym("+"), sym("p"), sym("slen")]]
                                ],
                                [sym("ret"), -1]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), sym("cur"), 7], [sym("!="), sym("p"), sym("dst_end")]],
                    [sym("ret"), -1]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_install_jit",
            [[sym("base"), sym("i64")], [sym("pkg"), sym("val")]],
            sym("->"),
            [sym("i64"), sym("i64"), sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("cur"), sym("i64"), [sym("val->i64"), sym("pkg")]],
                    [sym("fields"), sym("ptr"), [sym("alloca"), 48]],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 6],
                    [sym("if"), [sym("!="), [sym("and"), sym("cur"), 7], 1], [sym("ret"), 0, 0, 0, 0]],
                    [
                        sym("let*"),
                        [
                            [sym("cell"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]]],
                            [sym("w"), sym("i64"), [sym("load"), sym("i64"), sym("cell"), 8]]
                        ],
                        [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 0], [sym("ret"), 0, 0, 0, 0]],
                        [sym("storex"), sym("i64"), sym("fields"), sym("i"), 8, 0, [sym("sar"), sym("w"), 3]],
                        [sym("set!"), sym("cur"), [sym("load"), sym("i64"), sym("cell"), 16]]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("cur"), 7], 1],
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 16], 7]
                    ],
                    [sym("ret"), 0, 0, 0, 0]
                ],
                [
                    sym("let*"),
                    [
                        [sym("total"), sym("i64"), [sym("load"), sym("i64"), sym("fields"), 0]],
                        [sym("code"), sym("i64"), [sym("load"), sym("i64"), sym("fields"), 8]],
                        [sym("entry"), sym("i64"), [sym("load"), sym("i64"), sym("fields"), 16]],
                        [sym("exports"), sym("i64"), [sym("load"), sym("i64"), sym("fields"), 24]],
                        [sym("roots_lo"), sym("i64"), [sym("load"), sym("i64"), sym("fields"), 32]],
                        [sym("roots_hi"), sym("i64"), [sym("load"), sym("i64"), sym("fields"), 40]],
                        [sym("align_mask"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 65535, 4095]],
                        [sym("data_lo"), sym("i64"), [sym("+"), sym("base"), sym("code")]],
                        [sym("end"), sym("i64"), [sym("+"), sym("base"), sym("total")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<="), sym("code"), 0],
                            [sym("u>"), sym("code"), 33488896],
                            [sym("u>"), sym("total"), 33554344],
                            [sym("u>"), sym("code"), sym("total")],
                            [sym("!="), [sym("and"), sym("code"), sym("align_mask")], 0],
                            [sym("u>="), [sym("-"), sym("entry"), sym("base")], sym("code")],
                            [sym("and"), [sym("=="), [sym("arch-id")], 1], [sym("!="), [sym("and"), sym("entry"), 3], 0]],
                            [
                                sym("and"),
                                [sym("!="), sym("exports"), 0],
                                [
                                    sym("or"),
                                    [sym("u<"), sym("exports"), sym("data_lo")],
                                    [sym("u>"), sym("exports"), sym("end")],
                                    [sym("u<"), [sym("-"), sym("end"), sym("exports")], 24],
                                    [sym("!="), [sym("and"), sym("exports"), 7], 0]
                                ]
                            ],
                            [
                                sym("and"),
                                [sym("or"), [sym("!="), sym("roots_lo"), 0], [sym("!="), sym("roots_hi"), 0]],
                                [
                                    sym("or"),
                                    [sym("u<"), sym("roots_lo"), sym("data_lo")],
                                    [sym("u>"), sym("roots_lo"), sym("roots_hi")],
                                    [sym("u>"), sym("roots_hi"), sym("end")],
                                    [sym("!="), [sym("and"), [sym("or"), sym("roots_lo"), sym("roots_hi")], 7], 0]
                                ]
                            ]
                        ],
                        [sym("ret"), 0, 0, 0, 0]
                    ],
                    [
                        sym("impl"),
                        [
                            sym("darwin"),
                            [
                                sym("let"),
                                [
                                    [sym("mj"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("base")], 33554344]],
                                    [
                                        sym("chunks"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 8]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("mj"), 0], [sym("u<"), sym("code"), 33488896]],
                                    [
                                        sym("if"),
                                        [
                                            sym("!="),
                                            [
                                                sym("sys"),
                                                sym("mmap"),
                                                [sym("+"), sym("base"), sym("code")],
                                                [sym("-"), 33488896, sym("code")],
                                                3,
                                                50,
                                                -1,
                                                0
                                            ],
                                            [sym("+"), sym("base"), sym("code")]
                                        ],
                                        [sym("ret"), 0, 0, 0, 0]
                                    ]
                                ],
                                [sym("call-void"), "rt_pal_jit_write_protect", 1],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("urc"),
                                            sym("i64"),
                                            [sym("call"), "rt_w2s_unpack_chunks", sym("base"), sym("chunks"), sym("end")]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_pal_jit_write_protect", 0],
                                    [sym("if"), [sym("!="), sym("urc"), 0], [sym("ret"), 0, 0, 0, 0]]
                                ],
                                [sym("call-void"), "rt_pal_jit_icache_invalidate", sym("base"), sym("code")],
                                [
                                    sym("if"),
                                    [sym("=="), sym("mj"), 0],
                                    [
                                        sym("if"),
                                        [sym("<"), [sym("sys"), sym("mprotect"), sym("base"), sym("code"), 5], 0],
                                        [sym("ret"), 0, 0, 0, 0]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("portable"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("base")], 33554344, sym("total")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("chunks"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 8]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("call"), "rt_w2s_unpack_chunks", sym("base"), sym("chunks"), sym("end")], 0],
                                    [sym("ret"), 0, 0, 0, 0]
                                ]
                            ],
                            [sym("icache-flush"), sym("base"), sym("code")],
                            [
                                sym("if"),
                                [sym("<"), [sym("sys"), sym("mprotect"), sym("base"), sym("code"), 5], 0],
                                [sym("ret"), 0, 0, 0, 0]
                            ]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("base")], 33554408, sym("roots_lo")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("base")], 33554416, sym("roots_hi")],
                    [sym("ret"), sym("entry"), sym("exports"), sym("roots_lo"), sym("roots_hi")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jit_mmap",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("darwin"),
                    [
                        sym("let"),
                        [[sym("mj"), sym("i64"), [sym("call"), "rt_pal_jit_alloc", 33554432]]],
                        [
                            sym("if"),
                            [sym("and"), [sym(">"), sym("mj"), 0], [sym("u<="), sym("mj"), -4096]],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [
                                        sym("=="),
                                        [sym("sys"), sym("mmap"), [sym("+"), sym("mj"), 33488896], 65536, 3, 50, -1, 0],
                                        [sym("+"), sym("mj"), 33488896]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mj")], 33554344, 1],
                                        [sym("ret"), sym("mj")]
                                    ]
                                ],
                                [sym("sys-void"), sym("munmap"), sym("mj"), 33554432]
                            ]
                        ]
                    ]
                ],
                [sym("portable")]
            ],
            [
                sym("if"),
                [sym("=="), [sym("arch-id")], 0],
                [
                    sym("let"),
                    [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, 33554432, 3, 98, -1, 0]]],
                    [
                        sym("if"),
                        [sym("and"), [sym(">"), sym("m"), 0], [sym("u<="), sym("m"), -4096]],
                        [sym("ret"), sym("m")]
                    ]
                ]
            ],
            [
                sym("let"),
                [[sym("m2"), sym("i64"), [sym("sys"), sym("mmap"), 0, 33554432, 3, 34, -1, 0]]],
                [sym("if"), [sym("or"), [sym("<="), sym("m2"), 0], [sym("u>"), sym("m2"), -4096]], [sym("ret"), -1]],
                [sym("ret"), sym("m2")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_now_ns",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("ts"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("rc"), sym("i64"), [sym("sys"), sym("clock_gettime"), 1, [sym("ptr->i64"), sym("ts")]]]
                ],
                [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), 0]],
                [
                    sym("let"),
                    [
                        [sym("sec"), sym("i64"), [sym("load"), sym("i64"), sym("ts"), 0]],
                        [sym("nsec"), sym("i64"), [sym("load"), sym("i64"), sym("ts"), 8]]
                    ],
                    [sym("ret"), [sym("+"), [sym("*"), sym("sec"), 1000000000], sym("nsec")]]
                ]
            ]
        ]
    ]

# Returns Wave 2 Sandbox GC-safe JIT result evacuation (cycle/sharing memoization, closure rejection)
# and JIT mapping-chain cleanup routines so sandbox results survive code unmapping.
def xa_air_rt_w2s_jev_routines():
    return [
        [
            sym("routine"),
            "rt_w2s_jev_charge",
            [[sym("nbytes"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("left"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65528]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("left"), 0],
                    [
                        sym("if"),
                        [sym("u>="), sym("nbytes"), sym("left")],
                        [sym("progn"), [sym("call-void"), "rt_w2s_jev_memo_end"], [sym("call-void"), "rt_sandbox_mem_err"]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 65528]],
                            0,
                            [sym("-"), sym("left"), sym("nbytes")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_depth_inc",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("d"),
                        sym("i64"),
                        [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448]], 0], 1]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("d"), 256],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448]], 0, 0],
                        [sym("call-void"), "rt_w2s_jev_memo_end"],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_depth"]],
                        [sym("ret")]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448]], 0, sym("d")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_depth_dec",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("d"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448]], 0]]
                ],
                [
                    sym("if"),
                    [sym(">"), sym("d"), 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 448]],
                        0,
                        [sym("-"), sym("d"), 1]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_memo_end",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("ht"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728]], 0]
                    ],
                    [
                        sym("hbytes"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69736]], 0]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728]], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69736]], 0, 0],
                [sym("store"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69744]], 0, [None]],
                [sym("if"), [sym("!="), sym("ht"), 0], [sym("sys-void"), sym("munmap"), sym("ht"), sym("hbytes")]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_memo_sync",
            [[sym("ht"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("ep"),
                        sym("i64"),
                        [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("ep"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 32]],
                    [sym("ret")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 0]],
                        [sym("vlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 16]],
                        [sym("slots"), sym("i64"), [sym("+"), sym("ht"), 48]],
                        [sym("mask"), sym("i64"), [sym("-"), sym("cap"), 1]],
                        [
                            sym("vv"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69744]], 0]
                        ],
                        [sym("vv_p"), sym("i64"), [sym("-"), [sym("val->i64"), sym("vv")], 5]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [sym("memset"), [sym("i64->ptr"), sym("slots")], 0, [sym("shl"), sym("cap"), 4]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("vlen")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("orig"),
                                    sym("val"),
                                    [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("vv_p")], [sym("shl"), sym("i"), 1], 8, 16]
                                ],
                                [sym("ek"), sym("i64"), [sym("val->i64"), sym("orig")]],
                                [sym("k"), sym("i64"), [sym("shr"), sym("ek"), 3]],
                                [
                                    sym("j"),
                                    sym("i64"),
                                    [
                                        sym("and"),
                                        [sym("*"), [sym("xor"), sym("k"), [sym("shr"), sym("k"), 30]], -7046029254386353131],
                                        sym("mask")
                                    ]
                                ]
                            ],
                            [
                                sym("while"),
                                [
                                    sym("!="),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slots")], [sym("shl"), sym("j"), 4]],
                                    0
                                ],
                                [sym("set!"), sym("j"), [sym("and"), [sym("+"), sym("j"), 1], sym("mask")]]
                            ],
                            [
                                sym("let"),
                                [[sym("off"), sym("i64"), [sym("shl"), sym("j"), 4]]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slots")], sym("off"), sym("ek")],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("slots")],
                                    [sym("+"), sym("off"), 8],
                                    [sym("+"), sym("i"), 1]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ht")], 32, sym("ep")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_memo_get",
            [[sym("src_val"), sym("val")]],
            sym("->"),
            [sym("val"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("ht"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("ht"), 0], [sym("ret"), [None], 0]],
                [sym("call-void"), "rt_w2s_jev_memo_sync", sym("ht")],
                [
                    sym("let*"),
                    [
                        [sym("key"), sym("i64"), [sym("val->i64"), sym("src_val")]],
                        [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 0]],
                        [sym("mask"), sym("i64"), [sym("-"), sym("cap"), 1]],
                        [sym("k"), sym("i64"), [sym("shr"), sym("key"), 3]],
                        [
                            sym("idx"),
                            sym("i64"),
                            [
                                sym("and"),
                                [sym("*"), [sym("xor"), sym("k"), [sym("shr"), sym("k"), 30]], -7046029254386353131],
                                sym("mask")
                            ]
                        ],
                        [sym("slots"), sym("i64"), [sym("+"), sym("ht"), 48]]
                    ],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [
                            sym("let*"),
                            [
                                [sym("off"), sym("i64"), [sym("shl"), sym("idx"), 4]],
                                [sym("ek"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slots")], sym("off")]]
                            ],
                            [sym("if"), [sym("=="), sym("ek"), 0], [sym("ret"), [None], 0]],
                            [
                                sym("if"),
                                [sym("=="), sym("ek"), sym("key")],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("sidx"),
                                            sym("i64"),
                                            [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slots")], [sym("+"), sym("off"), 8]], 1]
                                        ],
                                        [
                                            sym("vv"),
                                            sym("val"),
                                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69744]], 0]
                                        ]
                                    ],
                                    [
                                        sym("ret"),
                                        [
                                            sym("loadx"),
                                            sym("val"),
                                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("vv")], 5]],
                                            [sym("+"), [sym("shl"), sym("sidx"), 1], 1],
                                            8,
                                            16
                                        ],
                                        1
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("idx"), [sym("and"), [sym("+"), sym("idx"), 1], sym("mask")]]
                        ]
                    ],
                    [sym("ret"), [None], 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_memo_put",
            [[sym("src_val"), sym("val")], [sym("ev_val"), sym("val")]],
            sym("->"),
            None,
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("ht"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("ht"), 0],
                    [
                        sym("let"),
                        [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, 4096, 3, 34, -1, 0]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 0, 128],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 8, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 16, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 24, 64],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("m")],
                            32,
                            [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 40, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728]], 0, sym("m")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69736]], 0, 4096],
                        [sym("set!"), sym("ht"), sym("m")],
                        [
                            sym("let*"),
                            [
                                [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", 1040]],
                                [sym("vpp"), sym("ptr"), [sym("i64->ptr"), sym("vp")]],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [sym("store"), sym("i64"), sym("vpp"), 0, [sym("or"), [sym("shl"), 1040, 8], 104]],
                            [sym("store"), sym("i64"), sym("vpp"), 8, 128],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), 128],
                                [sym("storex"), sym("val"), sym("vpp"), sym("i"), 8, 16, [None]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [
                                sym("store"),
                                sym("val"),
                                [sym("i64->ptr"), [sym("+"), sym("tc"), 69744]],
                                0,
                                [sym("i64->val"), [sym("or"), sym("vp"), 5]]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 0]],
                        [sym("cnt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 8]],
                        [sym("vlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 16]],
                        [sym("vcap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 24]]
                    ],
                    [
                        sym("if"),
                        [sym(">="), sym("vlen"), sym("vcap")],
                        [
                            sym("let*"),
                            [
                                [sym("nvcap"), sym("i64"), [sym("shl"), sym("vcap"), 1]],
                                [sym("nlen"), sym("i64"), [sym("shl"), sym("nvcap"), 1]],
                                [sym("ntot"), sym("i64"), [sym("+"), 16, [sym("shl"), sym("nvcap"), 4]]],
                                [sym("nvp"), sym("i64"), [sym("call"), "rt_alloc", sym("ntot")]],
                                [sym("nvpp"), sym("ptr"), [sym("i64->ptr"), sym("nvp")]],
                                [
                                    sym("old_vv"),
                                    sym("val"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69744]], 0]
                                ],
                                [sym("old_p"), sym("i64"), [sym("-"), [sym("val->i64"), sym("old_vv")], 5]],
                                [sym("copy_cnt"), sym("i64"), [sym("shl"), sym("vlen"), 1]],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [sym("store"), sym("i64"), sym("nvpp"), 0, [sym("or"), [sym("shl"), sym("ntot"), 8], 104]],
                            [sym("store"), sym("i64"), sym("nvpp"), 8, sym("nlen")],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("nlen")],
                                [sym("storex"), sym("val"), sym("nvpp"), sym("i"), 8, 16, [None]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("set!"), sym("i"), 0],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("copy_cnt")],
                                [
                                    sym("call-void"),
                                    "rt_rem_slot",
                                    [sym("+"), sym("nvp"), [sym("+"), 16, [sym("shl"), sym("i"), 3]]],
                                    [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("old_p")], sym("i"), 8, 16]]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [
                                sym("store"),
                                sym("val"),
                                [sym("i64->ptr"), [sym("+"), sym("tc"), 69744]],
                                0,
                                [sym("i64->val"), [sym("or"), sym("nvp"), 5]]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ht")], 24, sym("nvcap")]
                        ]
                    ],
                    [sym("call-void"), "rt_w2s_jev_memo_sync", sym("ht")],
                    [
                        sym("if"),
                        [sym(">="), [sym("shl"), sym("cnt"), 1], sym("cap")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("old_bytes"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69736]], 0]
                                ],
                                [sym("new_bytes"), sym("i64"), [sym("shl"), sym("old_bytes"), 1]],
                                [sym("new_cap"), sym("i64"), [sym("shl"), sym("cap"), 1]],
                                [sym("nmask"), sym("i64"), [sym("-"), sym("new_cap"), 1]],
                                [sym("nht"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("new_bytes"), 3, 34, -1, 0]]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("nht"), 0], [sym("u>"), sym("nht"), -4096]],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_w2s_jev_memo_end"],
                                    [sym("call-void"), "rt_gc_oom"],
                                    [sym("ret")]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nht")], 0, sym("new_cap")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nht")], 8, sym("cnt")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nht")], 16, sym("vlen")],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("nht")],
                                24,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 24]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("nht")],
                                32,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ht")], 32]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nht")], 40, 0],
                            [
                                sym("let"),
                                [
                                    [sym("oslots"), sym("i64"), [sym("+"), sym("ht"), 48]],
                                    [sym("nslots"), sym("i64"), [sym("+"), sym("nht"), 48]],
                                    [sym("i"), sym("i64"), 0]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("cap")],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("off"), sym("i64"), [sym("shl"), sym("i"), 4]],
                                            [sym("ek"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oslots")], sym("off")]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("ek"), 0],
                                            [
                                                sym("let*"),
                                                [
                                                    [
                                                        sym("ev"),
                                                        sym("i64"),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("oslots")], [sym("+"), sym("off"), 8]]
                                                    ],
                                                    [sym("k"), sym("i64"), [sym("shr"), sym("ek"), 3]],
                                                    [
                                                        sym("j"),
                                                        sym("i64"),
                                                        [
                                                            sym("and"),
                                                            [sym("*"), [sym("xor"), sym("k"), [sym("shr"), sym("k"), 30]], -7046029254386353131],
                                                            sym("nmask")
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("while"),
                                                    [
                                                        sym("!="),
                                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("nslots")], [sym("shl"), sym("j"), 4]],
                                                        0
                                                    ],
                                                    [sym("set!"), sym("j"), [sym("and"), [sym("+"), sym("j"), 1], sym("nmask")]]
                                                ],
                                                [
                                                    sym("let"),
                                                    [[sym("noff"), sym("i64"), [sym("shl"), sym("j"), 4]]],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nslots")], sym("noff"), sym("ek")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nslots")], [sym("+"), sym("noff"), 8], sym("ev")]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ]
                            ],
                            [sym("sys-void"), sym("munmap"), sym("ht"), sym("old_bytes")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69728]], 0, sym("nht")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69736]], 0, sym("new_bytes")],
                            [sym("set!"), sym("ht"), sym("nht")],
                            [sym("set!"), sym("cap"), sym("new_cap")]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("sk"), sym("i64"), [sym("val->i64"), sym("src_val")]],
                            [sym("mask"), sym("i64"), [sym("-"), sym("cap"), 1]],
                            [sym("k"), sym("i64"), [sym("shr"), sym("sk"), 3]],
                            [
                                sym("idx"),
                                sym("i64"),
                                [
                                    sym("and"),
                                    [sym("*"), [sym("xor"), sym("k"), [sym("shr"), sym("k"), 30]], -7046029254386353131],
                                    sym("mask")
                                ]
                            ],
                            [sym("slots"), sym("i64"), [sym("+"), sym("ht"), 48]],
                            [
                                sym("vv"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69744]], 0]
                            ],
                            [sym("vp"), sym("i64"), [sym("-"), [sym("val->i64"), sym("vv")], 5]]
                        ],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("let*"),
                                [
                                    [sym("off"), sym("i64"), [sym("shl"), sym("idx"), 4]],
                                    [sym("ek"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slots")], sym("off")]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("ek"), sym("sk")],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("sidx"),
                                                sym("i64"),
                                                [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slots")], [sym("+"), sym("off"), 8]], 1]
                                            ]
                                        ],
                                        [
                                            sym("call-void"),
                                            "rt_rem_slot",
                                            [sym("+"), sym("vp"), [sym("+"), 24, [sym("shl"), sym("sidx"), 4]]],
                                            [sym("val->i64"), sym("ev_val")]
                                        ],
                                        [sym("ret")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("ek"), 0],
                                    [
                                        sym("progn"),
                                        [
                                            sym("call-void"),
                                            "rt_rem_slot",
                                            [sym("+"), sym("vp"), [sym("+"), 16, [sym("shl"), sym("vlen"), 4]]],
                                            sym("sk")
                                        ],
                                        [
                                            sym("call-void"),
                                            "rt_rem_slot",
                                            [sym("+"), sym("vp"), [sym("+"), 24, [sym("shl"), sym("vlen"), 4]]],
                                            [sym("val->i64"), sym("ev_val")]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ht")], 16, [sym("+"), sym("vlen"), 1]],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slots")], sym("off"), sym("sk")],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("slots")],
                                            [sym("+"), sym("off"), 8],
                                            [sym("+"), sym("vlen"), 1]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ht")], 8, [sym("+"), sym("cnt"), 1]],
                                        [sym("ret")]
                                    ]
                                ],
                                [sym("set!"), sym("idx"), [sym("and"), [sym("+"), sym("idx"), 1], sym("mask")]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_rawbox",
            [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]],
                    [sym("obj"), sym("i64"), [sym("-"), sym("w"), sym("tg")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("u<"), sym("obj"), sym("lo")], [sym("u>="), sym("obj"), sym("hi")]],
                    [sym("ret"), sym("v")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]],
                        [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]]
                    ],
                    [sym("call-void"), "rt_w2s_jev_charge", sym("totb")],
                    [
                        sym("let*"),
                        [
                            [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                            [sym("src"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], sym("tg")]]
                        ],
                        [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("src")], sym("totb")],
                        [
                            sym("let"),
                            [[sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("dst"), sym("tg")]]]],
                            [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("res")],
                            [sym("ret"), sym("res")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_tagbox1",
            [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w2s_jev_depth_inc"],
            [
                sym("let*"),
                [
                    [sym("w0"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("obj0"), sym("i64"), [sym("-"), sym("w0"), 5]],
                    [
                        sym("in_jit"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("and"), [sym("u>="), sym("obj0"), sym("lo")], [sym("u<"), sym("obj0"), sym("hi")]],
                            1,
                            0
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("in_jit"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("hdr0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj0")], 0]],
                            [sym("totb"), sym("i64"), [sym("shr"), sym("hdr0"), 8]]
                        ],
                        [sym("call-void"), "rt_w2s_jev_charge", sym("totb")],
                        [
                            sym("let*"),
                            [
                                [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                [sym("dv"), sym("val"), [sym("i64->val"), [sym("or"), sym("dst"), 5]]]
                            ],
                            [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("obj0")], sym("totb")],
                            [sym("store"), sym("val"), [sym("i64->ptr"), sym("dst")], 8, [None]],
                            [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("dv")],
                            [
                                sym("let*"),
                                [
                                    [sym("f0"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj0")], 8]],
                                    [sym("f1"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("f0"), sym("lo"), sym("hi")]]
                                ],
                                [
                                    sym("call-void"),
                                    "rt_rem_slot",
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("dv")], 5], 8],
                                    [sym("val->i64"), sym("f1")]
                                ],
                                [sym("call-void"), "rt_w2s_jev_depth_dec"],
                                [sym("ret"), sym("dv")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("f0"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj0")], 8]],
                        [sym("f1"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("f0"), sym("lo"), sym("hi")]],
                        [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("val->i64"), sym("f1")],
                            [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 8]]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("v")],
                            [sym("call-void"), "rt_w2s_jev_depth_dec"],
                            [sym("ret"), sym("v")]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("totb"),
                                sym("i64"),
                                [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0], 8]
                            ]
                        ],
                        [sym("call-void"), "rt_w2s_jev_charge", sym("totb")],
                        [
                            sym("let*"),
                            [
                                [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                [sym("src"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]]
                            ],
                            [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("src")], sym("totb")],
                            [sym("call-void"), "rt_rem_slot", [sym("+"), sym("dst"), 8], [sym("val->i64"), sym("f1")]],
                            [
                                sym("let"),
                                [[sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("dst"), 5]]]],
                                [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("res")],
                                [sym("call-void"), "rt_w2s_jev_depth_dec"],
                                [sym("ret"), sym("res")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_map",
            [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w2s_jev_depth_inc"],
            [
                sym("let*"),
                [
                    [sym("obj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                    [
                        sym("in_jit"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("and"), [sym("u>="), sym("obj0"), sym("lo")], [sym("u<"), sym("obj0"), sym("hi")]],
                            1,
                            0
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("in_jit"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w2s_jev_charge", 24],
                        [
                            sym("let*"),
                            [
                                [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", 24]],
                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                                [sym("dv"), sym("val"), [sym("i64->val"), [sym("or"), sym("dst"), 5]]]
                            ],
                            [sym("store"), sym("i64"), sym("dp"), 0, 6312],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("dp"),
                                8,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj0")], 8]
                            ],
                            [sym("store"), sym("val"), sym("dp"), 16, [None]],
                            [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("dv")],
                            [
                                sym("let*"),
                                [
                                    [sym("r0"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj0")], 16]],
                                    [sym("r1"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("r0"), sym("lo"), sym("hi")]]
                                ],
                                [
                                    sym("call-void"),
                                    "rt_rem_slot",
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("dv")], 5], 16],
                                    [sym("val->i64"), sym("r1")]
                                ],
                                [sym("call-void"), "rt_w2s_jev_depth_dec"],
                                [sym("ret"), sym("dv")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("r0"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj0")], 16]],
                        [sym("r1"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("r0"), sym("lo"), sym("hi")]],
                        [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("val->i64"), sym("r1")],
                            [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 16]]
                        ],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("v")],
                            [sym("call-void"), "rt_w2s_jev_depth_dec"],
                            [sym("ret"), sym("v")]
                        ]
                    ],
                    [sym("call-void"), "rt_w2s_jev_charge", 24],
                    [
                        sym("let*"),
                        [
                            [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", 24]],
                            [sym("src"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                            [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]]
                        ],
                        [sym("store"), sym("i64"), sym("dp"), 0, 6312],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("dp"),
                            8,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("src")], 8]
                        ],
                        [sym("call-void"), "rt_rem_slot", [sym("+"), sym("dst"), 16], [sym("val->i64"), sym("r1")]],
                        [
                            sym("let"),
                            [[sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("dst"), 5]]]],
                            [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("res")],
                            [sym("call-void"), "rt_w2s_jev_depth_dec"],
                            [sym("ret"), sym("res")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_hnode",
            [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w2s_jev_depth_inc"],
            [
                sym("let*"),
                [
                    [sym("obj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                    [sym("hdr0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj0")], 0]],
                    [sym("totb"), sym("i64"), [sym("shr"), sym("hdr0"), 8]],
                    [sym("nslots"), sym("i64"), [sym("shr"), [sym("-"), sym("totb"), 16], 3]],
                    [
                        sym("in_jit"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("and"), [sym("u>="), sym("obj0"), sym("lo")], [sym("u<"), sym("obj0"), sym("hi")]],
                            1,
                            0
                        ]
                    ],
                    [sym("dv"), sym("val"), sym("v")],
                    [sym("cloned"), sym("i64"), 0],
                    [sym("k"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("in_jit"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w2s_jev_charge", sym("totb")],
                        [
                            sym("let*"),
                            [
                                [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("dp"),
                                0,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("dp"),
                                8,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("nslots")],
                                [sym("storex"), sym("val"), sym("dp"), sym("i"), 8, 16, [None]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("set!"), sym("dv"), [sym("i64->val"), [sym("or"), sym("dst"), 5]]],
                            [sym("set!"), sym("cloned"), 1],
                            [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("dv")]
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("k"), sym("nslots")],
                    [
                        sym("let*"),
                        [
                            [sym("src_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                            [
                                sym("ov"),
                                sym("val"),
                                [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("src_i")], sym("k"), 8, 16]
                            ],
                            [sym("nv"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("ov"), sym("lo"), sym("hi")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("cloned"), 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("ov2"),
                                        sym("val"),
                                        [
                                            sym("loadx"),
                                            sym("val"),
                                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                                            sym("k"),
                                            8,
                                            16
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("val->i64"), sym("nv")], [sym("val->i64"), sym("ov2")]],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_w2s_jev_charge", sym("totb")],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                                [sym("src2"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                                                [sym("j"), sym("i64"), 0]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                sym("dp"),
                                                0,
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("src2")], 0]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                sym("dp"),
                                                8,
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("src2")], 8]
                                            ],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("j"), sym("nslots")],
                                                [sym("storex"), sym("val"), sym("dp"), sym("j"), 8, 16, [None]],
                                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                            ],
                                            [sym("set!"), sym("dv"), [sym("i64->val"), [sym("or"), sym("dst"), 5]]],
                                            [sym("set!"), sym("cloned"), 1],
                                            [sym("set!"), sym("j"), 0],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("j"), sym("k")],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("el_j"),
                                                            sym("val"),
                                                            [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("src2")], sym("j"), 8, 16]
                                                        ],
                                                        [sym("dst_j"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dv")], 5]]
                                                    ],
                                                    [
                                                        sym("call-void"),
                                                        "rt_rem_slot",
                                                        [sym("+"), sym("dst_j"), 16, [sym("*"), sym("j"), 8]],
                                                        [sym("val->i64"), sym("el_j")]
                                                    ]
                                                ],
                                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("cloned"), 0],
                            [
                                sym("let"),
                                [[sym("dst_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dv")], 5]]],
                                [
                                    sym("call-void"),
                                    "rt_rem_slot",
                                    [sym("+"), sym("dst_i"), 16, [sym("*"), sym("k"), 8]],
                                    [sym("val->i64"), sym("nv")]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("in_jit"), 0],
                    [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("dv")]
                ],
                [sym("call-void"), "rt_w2s_jev_depth_dec"],
                [sym("ret"), sym("dv")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_vec",
            [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w2s_jev_depth_inc"],
            [
                sym("let*"),
                [
                    [sym("obj0"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj0")], 8]],
                    [sym("totb"), sym("i64"), [sym("+"), 16, [sym("*"), sym("n"), 8]]],
                    [
                        sym("in_jit"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("and"), [sym("u>="), sym("obj0"), sym("lo")], [sym("u<"), sym("obj0"), sym("hi")]],
                            1,
                            0
                        ]
                    ],
                    [sym("dv"), sym("val"), sym("v")],
                    [sym("cloned"), sym("i64"), 0],
                    [sym("k"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("in_jit"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w2s_jev_charge", sym("totb")],
                        [
                            sym("let*"),
                            [
                                [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [sym("store"), sym("i64"), sym("dp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 104]],
                            [sym("store"), sym("i64"), sym("dp"), 8, sym("n")],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("n")],
                                [sym("storex"), sym("val"), sym("dp"), sym("i"), 8, 16, [None]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [sym("set!"), sym("dv"), [sym("i64->val"), [sym("or"), sym("dst"), 5]]],
                            [sym("set!"), sym("cloned"), 1],
                            [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("dv")]
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("k"), sym("n")],
                    [
                        sym("let*"),
                        [
                            [sym("src_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                            [
                                sym("ov"),
                                sym("val"),
                                [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("src_i")], sym("k"), 8, 16]
                            ],
                            [sym("nv"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("ov"), sym("lo"), sym("hi")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("cloned"), 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("ov2"),
                                        sym("val"),
                                        [
                                            sym("loadx"),
                                            sym("val"),
                                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                                            sym("k"),
                                            8,
                                            16
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("val->i64"), sym("nv")], [sym("val->i64"), sym("ov2")]],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_w2s_jev_charge", sym("totb")],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("dst"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                                [sym("src2"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]],
                                                [sym("j"), sym("i64"), 0]
                                            ],
                                            [sym("store"), sym("i64"), sym("dp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 104]],
                                            [sym("store"), sym("i64"), sym("dp"), 8, sym("n")],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("j"), sym("n")],
                                                [sym("storex"), sym("val"), sym("dp"), sym("j"), 8, 16, [None]],
                                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                            ],
                                            [sym("set!"), sym("dv"), [sym("i64->val"), [sym("or"), sym("dst"), 5]]],
                                            [sym("set!"), sym("cloned"), 1],
                                            [sym("set!"), sym("j"), 0],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("j"), sym("k")],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("el_j"),
                                                            sym("val"),
                                                            [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("src2")], sym("j"), 8, 16]
                                                        ],
                                                        [sym("dst_j"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dv")], 5]]
                                                    ],
                                                    [
                                                        sym("call-void"),
                                                        "rt_rem_slot",
                                                        [sym("+"), sym("dst_j"), 16, [sym("*"), sym("j"), 8]],
                                                        [sym("val->i64"), sym("el_j")]
                                                    ]
                                                ],
                                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("cloned"), 0],
                            [
                                sym("let"),
                                [[sym("dst_i"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dv")], 5]]],
                                [
                                    sym("call-void"),
                                    "rt_rem_slot",
                                    [sym("+"), sym("dst_i"), 16, [sym("*"), sym("k"), 8]],
                                    [sym("val->i64"), sym("nv")]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("in_jit"), 0],
                    [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("dv")]
                ],
                [sym("call-void"), "rt_w2s_jev_depth_dec"],
                [sym("ret"), sym("dv")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_pair_mark_clean",
            [[sym("v"), sym("val")], [sym("clean_cnt"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("p"), sym("val"), sym("v")], [sym("i"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("clean_cnt")],
                    [sym("call-void"), "rt_w2s_jev_memo_put", sym("p"), sym("p")],
                    [
                        sym("set!"),
                        sym("p"),
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("p")], 1]], 16]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ]
            ],
            [sym("call-void"), "rt_w2s_jev_depth_dec"],
            [sym("ret"), sym("v")]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_pair_copy_prefix",
            [[sym("v"), sym("val")], [sym("clean_cnt"), sym("i64")]],
            sym("->"),
            [sym("val"), sym("val")],
            [
                sym("let"),
                [
                    [sym("head_res"), sym("val"), [None]],
                    [sym("prev"), sym("val"), [None]],
                    [sym("p"), sym("val"), sym("v")],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("clean_cnt")],
                    [sym("call-void"), "rt_w2s_jev_charge", 24],
                    [
                        sym("let*"),
                        [
                            [
                                sym("hd"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("p")], 1]], 8]
                            ],
                            [sym("nc"), sym("val"), [sym("call"), "rt_b_cons", sym("hd"), [None]]]
                        ],
                        [sym("call-void"), "rt_w2s_jev_memo_put", sym("p"), sym("nc")],
                        [
                            sym("set!"),
                            sym("p"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("p")], 1]], 16]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("val->i64"), sym("prev")], 7],
                            [sym("set!"), sym("head_res"), sym("nc")],
                            [
                                sym("call-void"),
                                "rt_rem_slot",
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("prev")], 1], 16],
                                [sym("val->i64"), sym("nc")]
                            ]
                        ],
                        [sym("set!"), sym("prev"), sym("nc")]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), sym("head_res"), sym("prev")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_pair_finish_prefix",
            [[sym("v"), sym("val")], [sym("clean_cnt"), sym("i64")], [sym("tail"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("head_res"), sym("val"), [None]], [sym("prev"), sym("val"), [None]]],
                [
                    sym("let-mv"),
                    [[sym("hp"), sym("val")], [sym("pv"), sym("val")]],
                    [sym("call"), "rt_w2s_jev_pair_copy_prefix", sym("v"), sym("clean_cnt")],
                    [sym("set!"), sym("head_res"), sym("hp")],
                    [sym("set!"), sym("prev"), sym("pv")]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("val->i64"), sym("prev")], 7],
                    [sym("set!"), sym("head_res"), sym("tail")],
                    [
                        sym("call-void"),
                        "rt_rem_slot",
                        [sym("+"), [sym("-"), [sym("val->i64"), sym("prev")], 1], 16],
                        [sym("val->i64"), sym("tail")]
                    ]
                ],
                [sym("call-void"), "rt_w2s_jev_depth_dec"],
                [sym("ret"), sym("head_res")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_pair",
            [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w2s_jev_depth_inc"],
            [
                sym("let"),
                [
                    [sym("cur"), sym("val"), sym("v")],
                    [sym("clean_cnt"), sym("i64"), 0],
                    [sym("dirty_has_eh"), sym("i64"), 0],
                    [sym("first_eh"), sym("val"), [None]]
                ],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                    [
                        sym("let"),
                        [[sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("cur")], 1]]],
                        [
                            sym("if"),
                            [sym("and"), [sym("u>="), sym("obj"), sym("lo")], [sym("u<"), sym("obj"), sym("hi")]],
                            [sym("break")]
                        ],
                        [
                            sym("let-mv"),
                            [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
                            [sym("call"), "rt_w2s_jev_memo_get", sym("cur")],
                            [
                                sym("if"),
                                [sym("!="), sym("hit"), 0],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("val->i64"), sym("cached")], [sym("val->i64"), sym("cur")]],
                                    [sym("tailcall"), "rt_w2s_jev_pair_mark_clean", sym("v"), sym("clean_cnt")],
                                    [sym("tailcall"), "rt_w2s_jev_pair_finish_prefix", sym("v"), sym("clean_cnt"), sym("cached")]
                                ]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("hd"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 8]],
                                [sym("eh"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("hd"), sym("lo"), sym("hi")]],
                                [
                                    sym("hd2"),
                                    sym("val"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("val->i64"), sym("eh")], [sym("val->i64"), sym("hd2")]],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("first_eh"), sym("eh")],
                                    [sym("set!"), sym("dirty_has_eh"), 1],
                                    [sym("break")]
                                ]
                            ],
                            [sym("set!"), sym("clean_cnt"), [sym("+"), sym("clean_cnt"), 1]],
                            [
                                sym("set!"),
                                sym("cur"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                    [
                        sym("let"),
                        [[sym("acc"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("cur"), sym("lo"), sym("hi")]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("val->i64"), sym("acc")], [sym("val->i64"), sym("cur")]],
                            [sym("tailcall"), "rt_w2s_jev_pair_mark_clean", sym("v"), sym("clean_cnt")],
                            [sym("tailcall"), "rt_w2s_jev_pair_finish_prefix", sym("v"), sym("clean_cnt"), sym("acc")]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("head_res"), sym("val"), [None]], [sym("prev"), sym("val"), [None]]],
                    [
                        sym("let-mv"),
                        [[sym("hp"), sym("val")], [sym("pv"), sym("val")]],
                        [sym("call"), "rt_w2s_jev_pair_copy_prefix", sym("v"), sym("clean_cnt")],
                        [sym("set!"), sym("head_res"), sym("hp")],
                        [sym("set!"), sym("prev"), sym("pv")]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("dirty_has_eh"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w2s_jev_charge", 24],
                            [
                                sym("let"),
                                [[sym("nc"), sym("val"), [sym("call"), "rt_b_cons", sym("first_eh"), [None]]]],
                                [sym("call-void"), "rt_w2s_jev_memo_put", sym("cur"), sym("nc")],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("val->i64"), sym("prev")], 7],
                                    [sym("set!"), sym("head_res"), sym("nc")],
                                    [
                                        sym("call-void"),
                                        "rt_rem_slot",
                                        [sym("+"), [sym("-"), [sym("val->i64"), sym("prev")], 1], 16],
                                        [sym("val->i64"), sym("nc")]
                                    ]
                                ],
                                [sym("set!"), sym("prev"), sym("nc")],
                                [
                                    sym("set!"),
                                    sym("cur"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                        [
                            sym("let-mv"),
                            [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
                            [sym("call"), "rt_w2s_jev_memo_get", sym("cur")],
                            [
                                sym("if"),
                                [sym("!="), sym("hit"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("val->i64"), sym("prev")], 7],
                                        [sym("set!"), sym("head_res"), sym("cached")],
                                        [
                                            sym("call-void"),
                                            "rt_rem_slot",
                                            [sym("+"), [sym("-"), [sym("val->i64"), sym("prev")], 1], 16],
                                            [sym("val->i64"), sym("cached")]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_w2s_jev_depth_dec"],
                                    [sym("ret"), sym("head_res")]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_w2s_jev_charge", 24],
                        [
                            sym("let"),
                            [[sym("nc"), sym("val"), [sym("call"), "rt_b_cons", [None], [None]]]],
                            [sym("call-void"), "rt_w2s_jev_memo_put", sym("cur"), sym("nc")],
                            [
                                sym("if"),
                                [sym("=="), [sym("val->i64"), sym("prev")], 7],
                                [sym("set!"), sym("head_res"), sym("nc")],
                                [
                                    sym("call-void"),
                                    "rt_rem_slot",
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("prev")], 1], 16],
                                    [sym("val->i64"), sym("nc")]
                                ]
                            ],
                            [sym("set!"), sym("prev"), sym("nc")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("hd"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                                    ],
                                    [sym("eh"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("hd"), sym("lo"), sym("hi")]]
                                ],
                                [
                                    sym("call-void"),
                                    "rt_rem_slot",
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("nc")], 1], 8],
                                    [sym("val->i64"), sym("eh")]
                                ],
                                [
                                    sym("set!"),
                                    sym("cur"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("acc"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("cur"), sym("lo"), sym("hi")]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("val->i64"), sym("prev")], 7],
                            [sym("set!"), sym("head_res"), sym("acc")],
                            [
                                sym("call-void"),
                                "rt_rem_slot",
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("prev")], 1], 16],
                                [sym("val->i64"), sym("acc")]
                            ]
                        ],
                        [sym("call-void"), "rt_w2s_jev_depth_dec"],
                        [sym("ret"), sym("head_res")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jev_rec",
            [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("w"), 7]],
                    [sym("ret"), sym("v")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [
                            sym("bud"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 472]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("bud"), 0],
                        [
                            sym("let"),
                            [[sym("nb"), sym("i64"), [sym("-"), sym("bud"), 1]]],
                            [
                                sym("if"),
                                [sym("<="), sym("nb"), 0],
                                [sym("progn"), [sym("call-void"), "rt_w2s_jev_memo_end"], [sym("call-void"), "rt_sandbox_mem_err"]]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 472]], 0, sym("nb")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 4],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w2s_jev_memo_end"],
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_clo_jit"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("obj"), sym("i64"), [sym("-"), sym("w"), sym("tg")]],
                        [
                            sym("in_jit"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("and"), [sym("u>="), sym("obj"), sym("lo")], [sym("u<"), sym("obj"), sym("hi")]],
                                1,
                                0
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("tg"), 3],
                        [
                            sym("let*"),
                            [
                                [sym("sv"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 8]],
                                [sym("so"), sym("i64"), [sym("-"), [sym("val->i64"), sym("sv")], 2]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("!="), sym("in_jit"), 0],
                                    [sym("and"), [sym("u>="), sym("so"), sym("lo")], [sym("u<"), sym("so"), sym("hi")]]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("let-mv"),
                                        [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
                                        [sym("call"), "rt_w2s_jev_memo_get", sym("v")],
                                        [sym("if"), [sym("!="), sym("hit"), 0], [sym("ret"), sym("cached")]]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8]],
                                            [sym("chgb"), sym("i64"), [sym("+"), 32, [sym("and"), [sym("+"), sym("slen"), 24], -8]]]
                                        ],
                                        [sym("call-void"), "rt_w2s_jev_charge", sym("chgb")],
                                        [
                                            sym("let"),
                                            [[sym("res"), sym("val"), [sym("call"), "rt_b_string_to_symbol", sym("sv")]]],
                                            [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("res")],
                                            [sym("ret"), sym("res")]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("ret"), sym("v")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("tg"), 6],
                        [
                            sym("progn"),
                            [sym("if"), [sym("=="), sym("in_jit"), 0], [sym("ret"), sym("v")]],
                            [
                                sym("let-mv"),
                                [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
                                [sym("call"), "rt_w2s_jev_memo_get", sym("v")],
                                [sym("if"), [sym("!="), sym("hit"), 0], [sym("ret"), sym("cached")]]
                            ],
                            [sym("tailcall"), "rt_w2s_jev_rawbox", sym("v"), sym("lo"), sym("hi")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("tg"), 2],
                        [
                            sym("progn"),
                            [sym("if"), [sym("=="), sym("in_jit"), 0], [sym("ret"), sym("v")]],
                            [
                                sym("let-mv"),
                                [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
                                [sym("call"), "rt_w2s_jev_memo_get", sym("v")],
                                [sym("if"), [sym("!="), sym("hit"), 0], [sym("ret"), sym("cached")]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]],
                                    [sym("chgb"), sym("i64"), [sym("and"), [sym("+"), sym("slen"), 24], -8]]
                                ],
                                [sym("call-void"), "rt_w2s_jev_charge", sym("chgb")],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("res"),
                                            sym("val"),
                                            [sym("call"), "rt_w2s_str_from_buf", [sym("+"), sym("obj"), 16], sym("slen")]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_w2s_jev_memo_put", sym("v"), sym("res")],
                                    [sym("ret"), sym("res")]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("tg"), 1],
                        [
                            sym("progn"),
                            [
                                sym("let-mv"),
                                [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
                                [sym("call"), "rt_w2s_jev_memo_get", sym("v")],
                                [sym("if"), [sym("!="), sym("hit"), 0], [sym("ret"), sym("cached")]]
                            ],
                            [sym("tailcall"), "rt_w2s_jev_pair", sym("v"), sym("lo"), sym("hi")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("tg"), 5],
                        [
                            sym("let"),
                            [
                                [
                                    sym("sub"),
                                    sym("i64"),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0], 248]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), sym("sub"), 56],
                                    [sym("=="), sym("sub"), 72],
                                    [sym("=="), sym("sub"), 88],
                                    [sym("=="), sym("sub"), 136],
                                    [sym("=="), sym("sub"), 184],
                                    [sym("=="), sym("sub"), 208],
                                    [sym("=="), sym("sub"), 216],
                                    [sym("=="), sym("sub"), 248]
                                ],
                                [
                                    sym("progn"),
                                    [sym("if"), [sym("=="), sym("in_jit"), 0], [sym("ret"), sym("v")]],
                                    [
                                        sym("let-mv"),
                                        [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
                                        [sym("call"), "rt_w2s_jev_memo_get", sym("v")],
                                        [sym("if"), [sym("!="), sym("hit"), 0], [sym("ret"), sym("cached")]]
                                    ],
                                    [sym("tailcall"), "rt_w2s_jev_rawbox", sym("v"), sym("lo"), sym("hi")]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), sym("sub"), 104],
                                    [sym("=="), sym("sub"), 232],
                                    [sym("=="), sym("sub"), 168],
                                    [sym("=="), sym("sub"), 40],
                                    [sym("=="), sym("sub"), 120],
                                    [sym("=="), sym("sub"), 152],
                                    [sym("=="), sym("sub"), 176],
                                    [sym("=="), sym("sub"), 200]
                                ],
                                [
                                    sym("progn"),
                                    [
                                        sym("let-mv"),
                                        [[sym("cached"), sym("val")], [sym("hit"), sym("i64")]],
                                        [sym("call"), "rt_w2s_jev_memo_get", sym("v")],
                                        [sym("if"), [sym("!="), sym("hit"), 0], [sym("ret"), sym("cached")]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("sub"), 104],
                                        [sym("tailcall"), "rt_w2s_jev_vec", sym("v"), sym("lo"), sym("hi")]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("sub"), 232],
                                        [sym("tailcall"), "rt_w2s_jev_hnode", sym("v"), sym("lo"), sym("hi")]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("sub"), 168],
                                        [sym("tailcall"), "rt_w2s_jev_map", sym("v"), sym("lo"), sym("hi")]
                                    ],
                                    [sym("tailcall"), "rt_w2s_jev_tagbox1", sym("v"), sym("lo"), sym("hi")]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret"), sym("v")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_jit_evacuate_val",
            [[sym("v"), sym("val")], [sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("w"), 7]],
                    [sym("ret"), sym("v")]
                ],
                [
                    sym("let"),
                    [[sym("res"), sym("val"), [sym("call"), "rt_w2s_jev_rec", sym("v"), sym("lo"), sym("hi")]]],
                    [sym("call-void"), "rt_w2s_jev_memo_end"],
                    [sym("ret"), sym("res")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_cleanup_jit_chain",
            [[sym("stop_node"), sym("i64")], [sym("kept_in"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]], [sym("kept"), sym("val"), sym("kept_in")]],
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
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("node"), 0], [sym("=="), sym("node"), sym("stop_node")]],
                            [sym("break")]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 472]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65528]], 0, 0],
                        [
                            sym("set!"),
                            sym("kept"),
                            [sym("call"), "rt_jit_evacuate_val", sym("kept"), sym("node"), [sym("+"), sym("node"), 33554432]]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("nxt"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424]], 0]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0, sym("nxt")],
                            [sym("sys-void"), sym("munmap"), sym("node"), 33554432]
                        ]
                    ]
                ],
                [sym("ret"), sym("kept")]
            ]
        ]
    ]

# Returns Wave 2 Sandbox capability CSV parsing, W^X xa-jit-call, in-process xa-jit-sandbox
# execution, CLI JIT runner, and xa-jit-sandbox-stats reporting routines.
def xa_air_rt_w2s_sb_routines():
    return [
        [
            sym("routine"),
            "rt_sb_parse_cap_tok",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("buf")]]],
                [
                    sym("if"),
                    [sym("=="), sym("n"), 2],
                    [
                        sym("let"),
                        [
                            [sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0]]],
                            [sym("c1"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 1]]]
                        ],
                        [sym("if"), [sym("and"), [sym("=="), sym("c0"), 105], [sym("=="), sym("c1"), 111]], [sym("ret"), 1]],
                        [sym("if"), [sym("and"), [sym("=="), sym("c0"), 102], [sym("=="), sym("c1"), 115]], [sym("ret"), 6]],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("n"), 3],
                    [
                        sym("let"),
                        [
                            [sym("c0"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0]]],
                            [sym("c1"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 1]]],
                            [sym("c2"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 2]]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("c0"), 110], [sym("=="), sym("c1"), 101], [sym("=="), sym("c2"), 116]],
                            [sym("ret"), 8]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("c0"), 106], [sym("=="), sym("c1"), 105], [sym("=="), sym("c2"), 116]],
                            [sym("ret"), 0]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("c0"), 102], [sym("=="), sym("c1"), 102], [sym("=="), sym("c2"), 105]],
                            [sym("ret"), 0]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("c0"), 116], [sym("=="), sym("c1"), 114], [sym("=="), sym("c2"), 121]],
                            [sym("ret"), 128]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("c0"), 100], [sym("=="), sym("c1"), 121], [sym("=="), sym("c2"), 110]],
                            [sym("ret"), 256]
                        ],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("n"), 4],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0]], 101],
                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 1]], 120],
                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 2]], 101],
                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 3]], 99]
                        ],
                        [sym("ret"), 16],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("n"), 5],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0]], 102],
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 1]], 115],
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 2]], 45],
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 3]], 114]
                            ],
                            [
                                sym("let"),
                                [[sym("c4"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 4]]]],
                                [sym("if"), [sym("=="), sym("c4"), 111], [sym("ret"), 2]],
                                [sym("if"), [sym("=="), sym("c4"), 119], [sym("ret"), 6]]
                            ]
                        ],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("n"), 6],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 0]], 97],
                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 1]], 99],
                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 2]], 116],
                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 3]], 111],
                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 4]], 114],
                            [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 5]], 115]
                        ],
                        [sym("ret"), 32]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_sb_is_all_str",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), sym("slen"), 1],
                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), 16]], 42]
                    ],
                    [sym("ret"), 191]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), sym("slen"), 3],
                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), 16]], 97],
                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), 17]], 108],
                        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), 18]], 108]
                    ],
                    [sym("ret"), 191]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_sb_parse_str_csv",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("s")], 2]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]],
                    [sym("base_p"), sym("i64"), [sym("+"), sym("obj"), 16]],
                    [sym("i"), sym("i64"), 0],
                    [sym("mask"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("slen")],
                    [
                        sym("let"),
                        [[sym("start"), sym("i64"), sym("i")]],
                        [
                            sym("while"),
                            [
                                sym("and"),
                                [sym("<"), sym("i"), sym("slen")],
                                [
                                    sym("!="),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base_p")], sym("i")]],
                                    44
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [
                            sym("set!"),
                            sym("mask"),
                            [
                                sym("or"),
                                sym("mask"),
                                [
                                    sym("call"),
                                    "rt_sb_parse_cap_tok",
                                    [sym("+"), sym("base_p"), sym("start")],
                                    [sym("-"), sym("i"), sym("start")]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), sym("mask")]
            ]
        ],
        [
            sym("routine"),
            "rt_sb_parse_caps",
            [[sym("caps"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("caps")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [sym("if"), [sym("=="), sym("w"), 7], [sym("ret"), 0]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tg"), 2], [sym("=="), sym("tg"), 3]],
                    [
                        sym("let*"),
                        [
                            [
                                sym("sv"),
                                sym("val"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("tg"), 2],
                                    sym("caps"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 3]], 8]
                                ]
                            ],
                            [sym("allm"), sym("i64"), [sym("call"), "rt_w2s_sb_is_all_str", sym("sv")]]
                        ],
                        [sym("if"), [sym("!="), sym("allm"), 0], [sym("ret"), sym("allm")]],
                        [sym("tailcall"), "rt_w2s_sb_parse_str_csv", sym("sv")]
                    ]
                ],
                [sym("if"), [sym("!="), sym("tg"), 1], [sym("ret"), 0]],
                [
                    sym("let"),
                    [
                        [sym("hd"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1]], 8]],
                        [sym("tl"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 1]], 16]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("val->i64"), sym("tl")], 7],
                        [
                            sym("let*"),
                            [
                                [sym("hw"), sym("i64"), [sym("val->i64"), sym("hd")]],
                                [sym("htg"), sym("i64"), [sym("and"), sym("hw"), 7]]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("htg"), 2], [sym("=="), sym("htg"), 3]],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("sv"),
                                            sym("val"),
                                            [
                                                sym("if"),
                                                [sym("=="), sym("htg"), 2],
                                                sym("hd"),
                                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("hw"), 3]], 8]
                                            ]
                                        ],
                                        [sym("allm"), sym("i64"), [sym("call"), "rt_w2s_sb_is_all_str", sym("sv")]]
                                    ],
                                    [sym("if"), [sym("!="), sym("allm"), 0], [sym("ret"), sym("allm")]],
                                    [
                                        sym("ret"),
                                        [
                                            sym("call"),
                                            "rt_sb_parse_cap_tok",
                                            [sym("+"), [sym("-"), [sym("val->i64"), sym("sv")], 2], 16],
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("sv")], 2]], 8]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("cur"), sym("val"), sym("caps")], [sym("mask"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("el"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                                    ],
                                    [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]],
                                    [sym("etg"), sym("i64"), [sym("and"), sym("ew"), 7]]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("=="), sym("etg"), 2], [sym("=="), sym("etg"), 3]],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("sv"),
                                                sym("val"),
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("etg"), 2],
                                                    sym("el"),
                                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("ew"), 3]], 8]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("set!"),
                                            sym("mask"),
                                            [
                                                sym("or"),
                                                sym("mask"),
                                                [
                                                    sym("call"),
                                                    "rt_sb_parse_cap_tok",
                                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("sv")], 2], 16],
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("sv")], 2]], 8]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("cur"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                            ]
                        ],
                        [sym("ret"), sym("mask")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_xa_jit_call",
            [[sym("forms"), sym("val")], [sym("fn_name"), sym("val")], [sym("args"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_jitcall"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fn_name")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [sym("call-void"), "rt_w2s_check_no_nul", sym("fn_name")],
            [
                sym("let"),
                [
                    [
                        sym("comp_clo"),
                        sym("val"),
                        [
                            sym("call"),
                            "rt_w2s_host_export_cached",
                            8,
                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_jit_comp"]], 2], 16]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("val->i64"), sym("comp_clo")], 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_nojit"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [sym("sb0"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                        [
                            sym("saved_jrs"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0]
                        ],
                        [
                            sym("saved_jre"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0]
                        ],
                        [
                            sym("saved_exp"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296]], 0]
                        ],
                        [
                            sym("saved_ini"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304]], 0]
                        ],
                        [
                            sym("saved_480"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480]], 0]
                        ],
                        [
                            sym("saved_488"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488]], 0]
                        ],
                        [
                            sym("saved_chain"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0]
                        ],
                        [sym("jit_buf"), sym("i64"), [sym("call"), "rt_w2s_jit_acquire"]]
                    ],
                    [
                        sym("if"),
                        [sym("<="), sym("jit_buf"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554352]],
                        0,
                        [sym("if"), [sym("=="), sym("sb0"), 3], 1, 0]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554360]],
                        0,
                        sym("saved_jrs")
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554368]],
                        0,
                        sym("saved_jre")
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554376]],
                        0,
                        sym("saved_exp")
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554384]],
                        0,
                        sym("saved_ini")
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554392]],
                        0,
                        sym("saved_480")
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554400]],
                        0,
                        sym("saved_488")
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554408]], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554416]], 0, 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554424]],
                        0,
                        sym("saved_chain")
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0, sym("jit_buf")],
                    [
                        sym("let*"),
                        [
                            [sym("symalist"), sym("val"), [sym("call"), "rt_build_jit_symalist"]],
                            [
                                sym("cargs"),
                                sym("val"),
                                [
                                    sym("call"),
                                    "rt_b_cons",
                                    sym("forms"),
                                    [
                                        sym("call"),
                                        "rt_b_cons",
                                        sym("symalist"),
                                        [sym("call"), "rt_b_cons", [sym("i64->val"), [sym("shl"), sym("jit_buf"), 3]], [None]]
                                    ]
                                ]
                            ],
                            [sym("pkg"), sym("val"), [sym("call"), "rt_apply_list", sym("comp_clo"), sym("cargs")]]
                        ],
                        [
                            sym("let-mv"),
                            [
                                [sym("init_fn"), sym("i64")],
                                [sym("jit_exp"), sym("i64")],
                                [sym("r_start"), sym("i64")],
                                [sym("r_end"), sym("i64")]
                            ],
                            [sym("call"), "rt_w2s_install_jit", sym("jit_buf"), sym("pkg")],
                            [
                                sym("if"),
                                [sym("=="), sym("init_fn"), 0],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0, sym("saved_chain")],
                                    [sym("call-void"), "rt_w2s_jit_release", sym("jit_buf")],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("saved_ct"), sym("i64"), [sym("tc-load"), sym("catch-top")]],
                                    [
                                        sym("saved_224"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 224]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("saved_ct"), 0],
                                    [
                                        sym("let"),
                                        [[sym("rec"), sym("i64"), [sym("+"), sym("saved_ct"), 32]]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("rec"), [sym("+"), sym("tc"), 63392]],
                                            [sym("set!"), sym("rec"), [sym("+"), sym("tc"), 66624]],
                                            [
                                                sym("if"),
                                                [sym("u>="), sym("rec"), [sym("+"), sym("tc"), 69632]],
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0, sym("saved_chain")],
                                                    [sym("call-void"), "rt_w2s_jit_release", sym("jit_buf")],
                                                    [sym("call-void"), "rt_err_catch_depth"],
                                                    [sym("ret"), [None]]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("rp"), sym("ptr"), [sym("i64->ptr"), sym("rec")]]],
                                            [sym("store"), sym("i64"), sym("rp"), 0, sym("saved_ct")],
                                            [sym("store"), sym("i64"), sym("rp"), 8, [sym("fp-get")]],
                                            [sym("store"), sym("i64"), sym("rp"), 16, [sym("ptr->i64"), [sym("alloca"), 8]]],
                                            [sym("store"), sym("i64"), sym("rp"), 24, [sym("sym-addr"), "rt_bad_ret"]],
                                            [sym("tc-store"), sym("catch-top"), sym("rec")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("saved_480"), 0],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480]], 0, sym("saved_jrs")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488]], 0, sym("saved_jre")]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0, sym("r_start")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0, sym("r_end")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296]], 0, sym("jit_exp")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304]], 0, sym("init_fn")],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("_init_ign"),
                                            sym("val"),
                                            [sym("call-rt"), "rt_jit_invoke_tramp", sym("init_fn"), 0, 0, 0, 0, 0, 0]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("fn_clo"),
                                                sym("val"),
                                                [
                                                    sym("call"),
                                                    "rt_find_export",
                                                    sym("jit_exp"),
                                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("fn_name")], 2], 16]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("val->i64"), sym("fn_clo")], 0],
                                            [
                                                sym("progn"),
                                                [sym("tc-store"), sym("catch-top"), sym("saved_ct")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 224]], 0, sym("saved_224")],
                                                [sym("tc-store"), sym("mv-count"), 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0, sym("saved_jrs")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0, sym("saved_jre")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296]], 0, sym("saved_exp")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304]], 0, sym("saved_ini")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480]], 0, sym("saved_480")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488]], 0, sym("saved_488")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0, sym("saved_chain")],
                                                [sym("call-void"), "rt_w2s_jit_release", sym("jit_buf")],
                                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_notfound"]],
                                                [sym("ret"), [None]]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("raw_res"), sym("val"), [sym("call"), "rt_apply_list", sym("fn_clo"), sym("args")]]],
                                            [sym("tc-store"), sym("catch-top"), sym("saved_ct")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 224]], 0, sym("saved_224")],
                                            [sym("tc-store"), sym("mv-count"), 0],
                                            [
                                                sym("let*"),
                                                [
                                                    [
                                                        sym("ev_res"),
                                                        sym("val"),
                                                        [
                                                            sym("call"),
                                                            "rt_jit_evacuate_val",
                                                            sym("raw_res"),
                                                            sym("jit_buf"),
                                                            [sym("+"), sym("jit_buf"), 33554432]
                                                        ]
                                                    ],
                                                    [sym("stash0"), sym("val"), [sym("tc-load"), sym("root-stash")]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), [sym("val->i64"), sym("stash0")], 7],
                                                    [
                                                        sym("tc-store"),
                                                        sym("root-stash"),
                                                        [
                                                            sym("call"),
                                                            "rt_jit_evacuate_val",
                                                            sym("stash0"),
                                                            sym("jit_buf"),
                                                            [sym("+"), sym("jit_buf"), 33554432]
                                                        ]
                                                    ]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0, sym("saved_jrs")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0, sym("saved_jre")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296]], 0, sym("saved_exp")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304]], 0, sym("saved_ini")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480]], 0, sym("saved_480")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488]], 0, sym("saved_488")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0, sym("saved_chain")],
                                                [sym("call-void"), "rt_w2s_jit_release", sym("jit_buf")],
                                                [sym("ret"), sym("ev_res")]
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
            "rt_w2s_jit_cli_cleanup",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("node"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("node"), 0],
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554352]], 0], 2]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 280]],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554360]], 0]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 288]],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554368]], 0]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 296]],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554376]], 0]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 304]],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554384]], 0]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 480]],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554392]], 0]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 488]],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554400]], 0]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("nxt"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424]], 0]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0, sym("nxt")],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0],
                                    0
                                ],
                                [sym("sys-void"), sym("munmap"), sym("node"), 33554432]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jit_cli_exec",
            [[sym("forms"), sym("val")], [sym("call_name_cstr"), sym("i64")], [sym("call_args"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [
                        sym("comp_clo"),
                        sym("val"),
                        [
                            sym("call"),
                            "rt_w2s_host_export_cached",
                            8,
                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_jit_comp"]], 2], 16]
                        ]
                    ],
                    [sym("dem_clo"), sym("val"), [sym("i64->val"), 0]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("val->i64"), sym("comp_clo")], 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_nojit"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("call_name_cstr"), 0],
                    [
                        sym("set!"),
                        sym("dem_clo"),
                        [
                            sym("call"),
                            "rt_find_export",
                            [sym("sym-addr"), "xa_exports_table"],
                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_jit_dem"]], 2], 16]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [
                            sym("saved_jrs"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0]
                        ],
                        [
                            sym("saved_jre"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0]
                        ],
                        [
                            sym("saved_exp"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296]], 0]
                        ],
                        [
                            sym("saved_ini"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304]], 0]
                        ],
                        [
                            sym("saved_480"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480]], 0]
                        ],
                        [
                            sym("saved_488"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488]], 0]
                        ],
                        [
                            sym("saved_chain"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0]
                        ],
                        [sym("jit_buf"), sym("i64"), [sym("call"), "rt_w2s_jit_mmap"]]
                    ],
                    [
                        sym("if"),
                        [sym("<="), sym("jit_buf"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554352]], 0, 2],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554360]],
                        0,
                        sym("saved_jrs")
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554368]],
                        0,
                        sym("saved_jre")
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554376]],
                        0,
                        sym("saved_exp")
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554384]],
                        0,
                        sym("saved_ini")
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554392]],
                        0,
                        sym("saved_480")
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554400]],
                        0,
                        sym("saved_488")
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554408]], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554416]], 0, 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554424]],
                        0,
                        sym("saved_chain")
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0, sym("jit_buf")],
                    [
                        sym("let*"),
                        [
                            [sym("symalist"), sym("val"), [sym("call"), "rt_build_jit_symalist"]],
                            [sym("pkg"), sym("val"), [None]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("val->i64"), sym("dem_clo")], 0],
                            [
                                sym("set!"),
                                sym("pkg"),
                                [
                                    sym("call"),
                                    "rt_apply_list",
                                    sym("dem_clo"),
                                    [
                                        sym("call"),
                                        "rt_b_cons",
                                        sym("forms"),
                                        [
                                            sym("call"),
                                            "rt_b_cons",
                                            sym("symalist"),
                                            [
                                                sym("call"),
                                                "rt_b_cons",
                                                [sym("i64->val"), [sym("shl"), sym("jit_buf"), 3]],
                                                [sym("call"), "rt_b_cons", [sym("call"), "rt_w1s_str_from_cstr", sym("call_name_cstr")], [None]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("pkg"),
                                [
                                    sym("call"),
                                    "rt_apply_list",
                                    sym("comp_clo"),
                                    [
                                        sym("call"),
                                        "rt_b_cons",
                                        sym("forms"),
                                        [
                                            sym("call"),
                                            "rt_b_cons",
                                            sym("symalist"),
                                            [sym("call"), "rt_b_cons", [sym("i64->val"), [sym("shl"), sym("jit_buf"), 3]], [None]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let-mv"),
                            [
                                [sym("init_fn"), sym("i64")],
                                [sym("jit_exp"), sym("i64")],
                                [sym("r_start"), sym("i64")],
                                [sym("r_end"), sym("i64")]
                            ],
                            [sym("call"), "rt_w2s_install_jit", sym("jit_buf"), sym("pkg")],
                            [
                                sym("if"),
                                [sym("=="), sym("init_fn"), 0],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0, sym("saved_chain")],
                                    [sym("sys-void"), sym("munmap"), sym("jit_buf"), 33554432],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("saved_480"), 0],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480]], 0, sym("saved_jrs")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488]], 0, sym("saved_jre")]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0, sym("r_start")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0, sym("r_end")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296]], 0, sym("jit_exp")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304]], 0, sym("init_fn")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("_init_ign"),
                                        sym("val"),
                                        [sym("call-rt"), "rt_jit_invoke_tramp", sym("init_fn"), 0, 0, 0, 0, 0, 0]
                                    ]
                                ],
                                [sym("call-void"), "rt_w2s_cli_freeze", 1],
                                [
                                    sym("if"),
                                    [sym("=="), sym("call_name_cstr"), 0],
                                    [sym("progn"), [sym("call-void"), "rt_w2s_jit_cli_cleanup"], [sym("ret"), [None]]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("fn_clo"), sym("val"), [sym("call"), "rt_find_export", sym("jit_exp"), sym("call_name_cstr")]]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("val->i64"), sym("fn_clo")], 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_w2s_jit_cli_cleanup"],
                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_notfound"]],
                                            [sym("ret"), [None]]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("raw_res"), sym("val"), [sym("call"), "rt_apply_list", sym("fn_clo"), sym("call_args")]]],
                                        [sym("ret"), sym("raw_res")]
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
            "rt_w2s_capture_sb_stats",
            [[sym("stats_ptr"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("stats_ptr")]],
                    [sym("now"), sym("i64"), [sym("call"), "rt_w2s_now_ns"]],
                    [sym("t0"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 0]],
                    [sym("ns_el"), sym("i64"), [sym("-"), sym("now"), sym("t0")]]
                ],
                [sym("if"), [sym("<"), sym("ns_el"), 0], [sym("set!"), sym("ns_el"), 0]],
                [sym("store"), sym("i64"), sym("sp"), 40, sym("ns_el")],
                [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), sym("sp"), 8], 0],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("sp"), 24, 0],
                        [sym("store"), sym("i64"), sym("sp"), 32, 0],
                        [sym("store"), sym("i64"), sym("sp"), 16, 1],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [sym("max_s"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 56]],
                        [
                            sym("rem_s"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0]
                        ],
                        [sym("st_used"), sym("i64"), [sym("-"), sym("max_s"), sym("rem_s")]]
                    ],
                    [sym("if"), [sym("<"), sym("st_used"), 0], [sym("set!"), sym("st_used"), 0]],
                    [sym("if"), [sym(">"), sym("st_used"), sym("max_s")], [sym("set!"), sym("st_used"), sym("max_s")]],
                    [sym("store"), sym("i64"), sym("sp"), 24, sym("st_used")],
                    [
                        sym("let"),
                        [
                            [sym("mem_b"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 64]],
                            [
                                sym("oom_f"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 424]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("oom_f"), 0],
                            [sym("store"), sym("i64"), sym("sp"), 32, sym("mem_b")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("hwm"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416]], 0]
                                    ],
                                    [
                                        sym("sbhp"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                                    ],
                                    [
                                        sym("rem_m"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                                    ],
                                    [
                                        sym("cur_used"),
                                        sym("i64"),
                                        [sym("if"), [sym("u>"), sym("hwm"), sym("sbhp")], [sym("-"), sym("hwm"), sym("sbhp")], 0]
                                    ],
                                    [sym("m_used"), sym("i64"), [sym("-"), sym("mem_b"), [sym("-"), sym("rem_m"), sym("cur_used")]]]
                                ],
                                [sym("if"), [sym("<"), sym("m_used"), 0], [sym("set!"), sym("m_used"), 0]],
                                [sym("if"), [sym(">"), sym("m_used"), sym("mem_b")], [sym("set!"), sym("m_used"), sym("mem_b")]],
                                [sym("store"), sym("i64"), sym("sp"), 32, sym("m_used")]
                            ]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("sp"), 16, 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_sb_runner",
            [[sym("req"), sym("val")], [sym("stats_ptr"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("rp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("req")], 5]]],
                    [sym("forms"), sym("val"), [sym("load"), sym("val"), sym("rp"), 16]],
                    [sym("fn_name"), sym("val"), [sym("load"), sym("val"), sym("rp"), 24]],
                    [sym("fn_args"), sym("val"), [sym("load"), sym("val"), sym("rp"), 32]],
                    [sym("caps"), sym("val"), [sym("load"), sym("val"), sym("rp"), 40]],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("stats_ptr")]],
                    [sym("want_stats"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 48]],
                    [sym("max_steps"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 56]],
                    [sym("mem_bytes"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 64]],
                    [sym("caps_mask"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 72]],
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("saved_chain"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("want_stats"), 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_ptr")], 0, [sym("call"), "rt_w2s_now_ns"]]
                ],
                [
                    sym("let"),
                    [[sym("jit_buf"), sym("i64"), [sym("call"), "rt_w2s_jit_mmap"]]],
                    [
                        sym("if"),
                        [sym("<="), sym("jit_buf"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554376]],
                        0,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296]], 0]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554408]], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554416]], 0, 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("jit_buf"), 33554424]],
                        0,
                        sym("saved_chain")
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0, sym("jit_buf")],
                    [
                        sym("let*"),
                        [
                            [sym("symalist"), sym("val"), [sym("call"), "rt_build_jit_symalist"]],
                            [
                                sym("cargs"),
                                sym("val"),
                                [
                                    sym("call"),
                                    "rt_b_cons",
                                    sym("forms"),
                                    [
                                        sym("call"),
                                        "rt_b_cons",
                                        sym("symalist"),
                                        [
                                            sym("call"),
                                            "rt_b_cons",
                                            [sym("i64->val"), [sym("shl"), sym("jit_buf"), 3]],
                                            [sym("call"), "rt_b_cons", sym("caps"), [None]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("comp_clo"),
                                sym("val"),
                                [
                                    sym("call"),
                                    "rt_w2s_host_export_cached",
                                    16,
                                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_jit_sb"]], 2], 16]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("val->i64"), sym("comp_clo")], 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_nojit"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("pkg"), sym("val"), [sym("call"), "rt_apply_list", sym("comp_clo"), sym("cargs")]]],
                            [
                                sym("let-mv"),
                                [
                                    [sym("init_fn"), sym("i64")],
                                    [sym("jit_exp"), sym("i64")],
                                    [sym("r_start"), sym("i64")],
                                    [sym("r_end"), sym("i64")]
                                ],
                                [sym("call"), "rt_w2s_install_jit", sym("jit_buf"), sym("pkg")],
                                [
                                    sym("if"),
                                    [sym("=="), sym("init_fn"), 0],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480]], 0], 0],
                                    [
                                        sym("progn"),
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("tc"), 480]],
                                            0,
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("tc"), 488]],
                                            0,
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0]
                                        ]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0, sym("r_start")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0, sym("r_end")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296]], 0, sym("jit_exp")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304]], 0, sym("init_fn")],
                                [
                                    sym("let"),
                                    [[sym("cur_hp"), sym("i64"), [sym("hp-get")]], [sym("cur_hl"), sym("i64"), [sym("hl-get")]]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0, sym("max_steps")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0, sym("mem_bytes")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0, sym("cur_hl")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("cur_hp")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416]], 0, sym("cur_hp")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 424]], 0, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 496]], 0, sym("caps_mask")],
                                    [
                                        sym("if"),
                                        [sym("u<"), sym("mem_bytes"), [sym("-"), sym("cur_hl"), sym("cur_hp")]],
                                        [sym("hl-set"), [sym("+"), sym("cur_hp"), sym("mem_bytes")]]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_ptr")], 8, 1],
                                [
                                    sym("if"),
                                    [sym("!="), sym("want_stats"), 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_ptr")], 0, [sym("call"), "rt_w2s_now_ns"]]
                                ],
                                [sym("tc-store"), sym("sandbox"), 2],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("_init_ign"),
                                            sym("val"),
                                            [sym("call-rt"), "rt_jit_invoke_tramp", sym("init_fn"), 0, 0, 0, 0, 0, 0]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("fn_clo"),
                                                sym("val"),
                                                [
                                                    sym("call"),
                                                    "rt_find_export",
                                                    sym("jit_exp"),
                                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("fn_name")], 2], 16]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("val->i64"), sym("fn_clo")], 0],
                                            [
                                                sym("progn"),
                                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_notfound"]],
                                                [sym("ret"), [None]]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("raw_res"), sym("val"), [sym("call"), "rt_apply_list", sym("fn_clo"), sym("fn_args")]]],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416]], 0, [sym("hp-get")]],
                                            [sym("hl-set"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0]],
                                            [sym("tc-store"), sym("caps-mask"), 0],
                                            [sym("tc-store"), sym("sandbox"), 1],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_ptr")], 16, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 448]], 0, 0],
                                            [
                                                sym("let*"),
                                                [
                                                    [sym("bud0"), sym("i64"), [sym("shr"), sym("mem_bytes"), 3]],
                                                    [sym("bud1"), sym("i64"), [sym("if"), [sym("u<"), sym("bud0"), 65536], 65536, sym("bud0")]],
                                                    [sym("bud2"), sym("i64"), [sym("if"), [sym("u>"), sym("bud1"), 4194304], 4194304, sym("bud1")]]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 472]], 0, sym("bud2")]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("cap_b"),
                                                        sym("i64"),
                                                        [sym("if"), [sym("u<"), sym("mem_bytes"), 16777216], sym("mem_bytes"), 16777216]
                                                    ]
                                                ],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), [sym("+"), sym("tc"), 65528]],
                                                    0,
                                                    [sym("+"), sym("cap_b"), 1]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("ev_res"),
                                                        sym("val"),
                                                        [
                                                            sym("call"),
                                                            "rt_jit_evacuate_val",
                                                            sym("raw_res"),
                                                            sym("jit_buf"),
                                                            [sym("+"), sym("jit_buf"), 33554432]
                                                        ]
                                                    ]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 472]], 0, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65528]], 0, 0],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("want_stats"), 0],
                                                    [sym("call-void"), "rt_w2s_capture_sb_stats", sym("stats_ptr")]
                                                ],
                                                [sym("ret"), sym("ev_res")]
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
            "rt_w2s_sb_early_err",
            [[sym("msg"), sym("val")], [sym("want_stats"), sym("i64")], [sym("t0"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [
                        sym("esym"),
                        sym("val"),
                        [
                            sym("call"),
                            "rt_intern_buf",
                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_err"]], 2], 16],
                            3
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("want_stats"), 0],
                    [sym("tailcall"), "rt_w2s_iso_mk_pair", sym("esym"), sym("msg")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("el0"), sym("i64"), [sym("-"), [sym("call"), "rt_w2s_now_ns"], sym("t0")]],
                        [sym("el"), sym("i64"), [sym("if"), [sym("<"), sym("el0"), 0], 0, sym("el0")]],
                        [sym("nv"), sym("val"), [sym("call-rt"), "rt_u64_to_val", sym("el")]],
                        [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", 56]],
                        [sym("vpp"), sym("ptr"), [sym("i64->ptr"), sym("vp")]]
                    ],
                    [sym("store"), sym("i64"), sym("vpp"), 0, 14440],
                    [sym("store"), sym("i64"), sym("vpp"), 8, 5],
                    [sym("storex"), sym("val"), sym("vpp"), 0, 8, 16, sym("esym")],
                    [sym("storex"), sym("val"), sym("vpp"), 1, 8, 16, sym("msg")],
                    [sym("storex"), sym("val"), sym("vpp"), 2, 8, 16, [sym("i64->val"), 0]],
                    [sym("storex"), sym("val"), sym("vpp"), 3, 8, 16, [sym("i64->val"), 0]],
                    [sym("storex"), sym("val"), sym("vpp"), 4, 8, 16, sym("nv")],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("vp"), 5]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_sb_common",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")], [sym("want_stats"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("!="), sym("argc"), 6],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_arity"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("if"),
                [sym("!="), [sym("tc-load"), sym("sandbox")], 0],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_sb_nested"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]],
                    [
                        sym("t0"),
                        sym("i64"),
                        [sym("if"), [sym("!="), sym("want_stats"), 0], [sym("call"), "rt_w2s_now_ns"], 0]
                    ],
                    [sym("forms"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 0, 8, 0]],
                    [sym("fn_name"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 1, 8, 0]],
                    [sym("fn_args"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 2, 8, 0]],
                    [sym("caps"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 3, 8, 0]],
                    [sym("mem_v"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 4, 8, 0]],
                    [sym("steps_v"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 5, 8, 0]],
                    [sym("mw"), sym("i64"), [sym("val->i64"), sym("mem_v")]],
                    [sym("sw"), sym("i64"), [sym("val->i64"), sym("steps_v")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("mw"), 7], 0],
                    [
                        sym("ret"),
                        [
                            sym("call"),
                            "rt_w2s_sb_early_err",
                            [sym("data"), "rt_d_msg_not_num"],
                            sym("want_stats"),
                            sym("t0")
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<="), sym("mw"), 0],
                    [
                        sym("ret"),
                        [
                            sym("call"),
                            "rt_w2s_sb_early_err",
                            [sym("data"), "rt_d_w2s_msg_sb_lim"],
                            sym("want_stats"),
                            sym("t0")
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("sw"), 7], 0],
                    [
                        sym("ret"),
                        [
                            sym("call"),
                            "rt_w2s_sb_early_err",
                            [sym("data"), "rt_d_msg_not_num"],
                            sym("want_stats"),
                            sym("t0")
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<="), sym("sw"), 0],
                    [
                        sym("ret"),
                        [
                            sym("call"),
                            "rt_w2s_sb_early_err",
                            [sym("data"), "rt_d_w2s_msg_sb_lim"],
                            sym("want_stats"),
                            sym("t0")
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("fn_name")], 7], 2],
                    [
                        sym("ret"),
                        [
                            sym("call"),
                            "rt_w2s_sb_early_err",
                            [sym("data"), "rt_d_msg_not_str"],
                            sym("want_stats"),
                            sym("t0")
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("call"), "rt_w2s_str_has_nul", sym("fn_name")], 0],
                    [
                        sym("ret"),
                        [sym("call"), "rt_w2s_sb_early_err", [sym("data"), "rt_d_w1s_io"], sym("want_stats"), sym("t0")]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("mem_b0"), sym("i64"), [sym("sar"), sym("mw"), 3]],
                        [sym("steps0"), sym("i64"), [sym("sar"), sym("sw"), 3]]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("mem_bytes"),
                                sym("i64"),
                                [sym("if"), [sym(">"), sym("mem_b0"), 67108864], 67108864, sym("mem_b0")]
                            ],
                            [
                                sym("max_steps"),
                                sym("i64"),
                                [sym("if"), [sym(">"), sym("steps0"), 1000000000], 1000000000, sym("steps0")]
                            ],
                            [sym("caps_mask"), sym("i64"), [sym("call"), "rt_sb_parse_caps", sym("caps")]],
                            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                            [
                                sym("saved_jrs"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0]
                            ],
                            [
                                sym("saved_jre"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0]
                            ],
                            [
                                sym("saved_exp"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296]], 0]
                            ],
                            [
                                sym("saved_ini"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304]], 0]
                            ],
                            [
                                sym("saved_480"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480]], 0]
                            ],
                            [
                                sym("saved_488"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488]], 0]
                            ],
                            [
                                sym("saved_chain"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0]
                            ],
                            [sym("saved_stash"), sym("val"), [sym("tc-load"), sym("root-stash")]],
                            [sym("stats_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 96]]],
                            [sym("sb_stk"), sym("i64"), [sym("sys"), sym("mmap"), 0, 16777216, 3, 16418, -1, 0]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("sb_stk"), 0], [sym("u>"), sym("sb_stk"), -4096]],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), [sym("sys"), sym("mprotect"), sym("sb_stk"), 65536, 0], 0],
                            [
                                sym("progn"),
                                [sym("sys-void"), sym("munmap"), sym("sb_stk"), 16777216],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w2s_msg_jit_oom"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [sym("tc-store"), sym("root-stash"), [None]],
                        [sym("tc-store"), sym("sb-stack-limit"), [sym("+"), sym("sb_stk"), 131072]],
                        [sym("memset"), [sym("i64->ptr"), sym("stats_i")], 0, 96],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 48, sym("want_stats")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 56, sym("max_steps")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 64, sym("mem_bytes")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 72, sym("caps_mask")],
                        [
                            sym("let*"),
                            [
                                [sym("req_p"), sym("i64"), [sym("call"), "rt_alloc", 48]],
                                [sym("req_pp"), sym("ptr"), [sym("i64->ptr"), sym("req_p")]]
                            ],
                            [sym("store"), sym("i64"), sym("req_pp"), 0, 12392],
                            [sym("store"), sym("i64"), sym("req_pp"), 8, 4],
                            [sym("storex"), sym("val"), sym("req_pp"), 0, 8, 16, sym("forms")],
                            [sym("storex"), sym("val"), sym("req_pp"), 1, 8, 16, sym("fn_name")],
                            [sym("storex"), sym("val"), sym("req_pp"), 2, 8, 16, sym("fn_args")],
                            [sym("storex"), sym("val"), sym("req_pp"), 3, 8, 16, sym("caps")],
                            [
                                sym("let*"),
                                [
                                    [sym("req"), sym("val"), [sym("i64->val"), [sym("or"), sym("req_p"), 5]]],
                                    [sym("rav"), sym("ptr"), [sym("alloca"), 16]]
                                ],
                                [sym("store"), sym("val"), sym("rav"), 0, sym("req")],
                                [sym("store"), sym("i64"), sym("rav"), 8, sym("stats_i")],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("res_pair"),
                                            sym("val"),
                                            [
                                                sym("call-rt"),
                                                "rt_jit_invoke_tramp",
                                                [sym("sym-addr"), "rt_w2s_sb_runner"],
                                                2,
                                                [sym("ptr->i64"), sym("rav")],
                                                1,
                                                sym("max_steps"),
                                                sym("mem_bytes"),
                                                sym("caps_mask")
                                            ]
                                        ]
                                    ],
                                    [sym("tc-store"), sym("sb-stack-limit"), 0],
                                    [sym("sys-void"), sym("munmap"), sym("sb_stk"), 16777216],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("want_stats"), 0],
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 16], 0]
                                        ],
                                        [sym("call-void"), "rt_w2s_capture_sb_stats", sym("stats_i")]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("rp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("res_pair")], 5]]],
                                            [sym("tag_s"), sym("val"), [sym("load"), sym("val"), sym("rp"), 16]],
                                            [sym("payload"), sym("val"), [sym("load"), sym("val"), sym("rp"), 24]],
                                            [
                                                sym("ev_pl"),
                                                sym("val"),
                                                [sym("call"), "rt_w2s_cleanup_jit_chain", sym("saved_chain"), sym("payload")]
                                            ]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 280]], 0, sym("saved_jrs")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 288]], 0, sym("saved_jre")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 296]], 0, sym("saved_exp")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 304]], 0, sym("saved_ini")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 480]], 0, sym("saved_480")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 488]], 0, sym("saved_488")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 400]], 0, sym("saved_chain")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 424]], 0, 0],
                                        [sym("tc-store"), sym("root-stash"), sym("saved_stash")],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("want_stats"), 0],
                                            [sym("tailcall"), "rt_w2s_iso_mk_pair", sym("tag_s"), sym("ev_pl")]
                                        ],
                                        [
                                            sym("let*"),
                                            [
                                                [
                                                    sym("sv"),
                                                    sym("val"),
                                                    [sym("call-rt"), "rt_u64_to_val", [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 24]]
                                                ],
                                                [
                                                    sym("mv"),
                                                    sym("val"),
                                                    [sym("call-rt"), "rt_u64_to_val", [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 32]]
                                                ],
                                                [
                                                    sym("nv"),
                                                    sym("val"),
                                                    [sym("call-rt"), "rt_u64_to_val", [sym("load"), sym("i64"), [sym("i64->ptr"), sym("stats_i")], 40]]
                                                ],
                                                [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", 56]],
                                                [sym("vpp"), sym("ptr"), [sym("i64->ptr"), sym("vp")]]
                                            ],
                                            [sym("store"), sym("i64"), sym("vpp"), 0, 14440],
                                            [sym("store"), sym("i64"), sym("vpp"), 8, 5],
                                            [sym("storex"), sym("val"), sym("vpp"), 0, 8, 16, sym("tag_s")],
                                            [sym("storex"), sym("val"), sym("vpp"), 1, 8, 16, sym("ev_pl")],
                                            [sym("storex"), sym("val"), sym("vpp"), 2, 8, 16, sym("sv")],
                                            [sym("storex"), sym("val"), sym("vpp"), 3, 8, 16, sym("mv")],
                                            [sym("storex"), sym("val"), sym("vpp"), 4, 8, 16, sym("nv")],
                                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("vp"), 5]]]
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
            "rt_b_xa_jit_sandbox",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_w2s_sb_common", sym("argc"), sym("argv"), 0]
        ],
        [
            sym("routine"),
            "rt_b_xa_jit_sandbox_stats",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_w2s_sb_common", sym("argc"), sym("argv"), 1]
        ]
    ]

# Returns Wave 2 Sandbox self-contained bounded binary IPC codec (encode/decode over cursor structs)
# used to serialize requests and replies across the isolated sandbox pipe.
def xa_air_rt_w2s_iso_codec_routines():
    return [
        [
            sym("routine"),
            "rt_w2s_iso_enc_u8",
            [[sym("cur_ptr"), sym("i64")], [sym("b"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                    [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]],
                    [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]]
                ],
                [sym("if"), [sym("u>="), sym("p"), sym("e")], [sym("ret"), -1]],
                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("p")], 0, [sym("trunc"), sym("i8"), sym("b")]],
                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p"), 1]],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_enc_u32",
            [[sym("cur_ptr"), sym("i64")], [sym("v"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                    [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]],
                    [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]]
                ],
                [sym("if"), [sym("u>"), [sym("+"), sym("p"), 4], sym("e")], [sym("ret"), -1]],
                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("p")], 0, [sym("trunc"), sym("i32"), sym("v")]],
                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p"), 4]],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_enc_i64",
            [[sym("cur_ptr"), sym("i64")], [sym("v"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                    [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]],
                    [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]]
                ],
                [sym("if"), [sym("u>"), [sym("+"), sym("p"), 8], sym("e")], [sym("ret"), -1]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("p")], 0, sym("v")],
                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p"), 8]],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_enc_bytes",
            [[sym("cur_ptr"), sym("i64")], [sym("src"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("<"), sym("n"), 0], [sym("ret"), -1]],
            [
                sym("let*"),
                [
                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                    [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]],
                    [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]]
                ],
                [sym("if"), [sym("u>"), sym("n"), [sym("-"), sym("e"), sym("p")]], [sym("ret"), -1]],
                [
                    sym("if"),
                    [sym(">"), sym("n"), 0],
                    [sym("memcpy"), [sym("i64->ptr"), sym("p")], [sym("i64->ptr"), sym("src")], sym("n")]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p"), sym("n")]],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_count_hnode",
            [[sym("hn"), sym("val")], [sym("d"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym(">"), sym("d"), 64], [sym("ret"), -1]],
            [
                sym("let*"),
                [
                    [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5]]],
                    [sym("totb"), sym("i64"), [sym("shr"), [sym("load"), sym("i64"), sym("op"), 0], 8]],
                    [sym("nslots"), sym("i64"), [sym("shr"), [sym("-"), sym("totb"), 16], 3]],
                    [sym("cnt"), sym("i64"), 0],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("nslots")],
                    [
                        sym("let*"),
                        [
                            [sym("el"), sym("val"), [sym("loadx"), sym("val"), sym("op"), sym("i"), 8, 16]],
                            [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("ew"), 7], 1],
                            [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("ew"), 7], 5],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("sub"),
                                            sym("i64"),
                                            [sym("call"), "rt_w2s_iso_count_hnode", sym("el"), [sym("+"), sym("d"), 1]]
                                        ]
                                    ],
                                    [sym("if"), [sym("<"), sym("sub"), 0], [sym("ret"), -1]],
                                    [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), sym("sub")]]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), sym("cnt")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_enc_hnode",
            [[sym("cur_ptr"), sym("i64")], [sym("hn"), sym("val")], [sym("d"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym(">"), sym("d"), 64], [sym("ret"), -1]],
            [
                sym("let*"),
                [
                    [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("hn")], 5]]],
                    [sym("totb"), sym("i64"), [sym("shr"), [sym("load"), sym("i64"), sym("op"), 0], 8]],
                    [sym("nslots"), sym("i64"), [sym("shr"), [sym("-"), sym("totb"), 16], 3]],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("nslots")],
                    [
                        sym("let*"),
                        [
                            [sym("el"), sym("val"), [sym("loadx"), sym("val"), sym("op"), sym("i"), 8, 16]],
                            [sym("ew"), sym("i64"), [sym("val->i64"), sym("el")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), sym("ew"), 7], 1],
                            [
                                sym("let*"),
                                [
                                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ew"), 1]]],
                                    [sym("k"), sym("val"), [sym("load"), sym("val"), sym("pp"), 8]],
                                    [sym("v"), sym("val"), [sym("load"), sym("val"), sym("pp"), 16]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("<"),
                                        [sym("call"), "rt_w2s_iso_enc_val", sym("cur_ptr"), sym("k"), [sym("+"), sym("d"), 1]],
                                        0
                                    ],
                                    [sym("ret"), -1]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("<"),
                                        [sym("call"), "rt_w2s_iso_enc_val", sym("cur_ptr"), sym("v"), [sym("+"), sym("d"), 1]],
                                        0
                                    ],
                                    [sym("ret"), -1]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("ew"), 7], 5],
                                [
                                    sym("if"),
                                    [
                                        sym("<"),
                                        [sym("call"), "rt_w2s_iso_enc_hnode", sym("cur_ptr"), sym("el"), [sym("+"), sym("d"), 1]],
                                        0
                                    ],
                                    [sym("ret"), -1]
                                ]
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
            "rt_w2s_iso_enc_val",
            [[sym("cur_ptr"), sym("i64")], [sym("v"), sym("val")], [sym("d"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym(">"), sym("d"), 256], [sym("ret"), -1]],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [sym("if"), [sym("=="), sym("w"), 7], [sym("tailcall"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 0]],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 0],
                    [
                        sym("progn"),
                        [sym("if"), [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 1], 0], [sym("ret"), -1]],
                        [sym("tailcall"), "rt_w2s_iso_enc_i64", sym("cur_ptr"), [sym("sar"), sym("w"), 3]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 2],
                    [
                        sym("let*"),
                        [
                            [sym("so"), sym("i64"), [sym("-"), sym("w"), 2]],
                            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("slen"), 0], [sym("u>"), sym("slen"), 4194304]],
                            [sym("ret"), -1]
                        ],
                        [sym("if"), [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 3], 0], [sym("ret"), -1]],
                        [
                            sym("if"),
                            [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("slen")], 0],
                            [sym("ret"), -1]
                        ],
                        [sym("tailcall"), "rt_w2s_iso_enc_bytes", sym("cur_ptr"), [sym("+"), sym("so"), 16], sym("slen")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 3],
                    [
                        sym("let*"),
                        [
                            [sym("sv"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 3]], 8]],
                            [sym("so"), sym("i64"), [sym("-"), [sym("val->i64"), sym("sv")], 2]],
                            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("slen"), 0], [sym("u>"), sym("slen"), 4096]],
                            [sym("ret"), -1]
                        ],
                        [sym("if"), [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 4], 0], [sym("ret"), -1]],
                        [
                            sym("if"),
                            [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("slen")], 0],
                            [sym("ret"), -1]
                        ],
                        [sym("tailcall"), "rt_w2s_iso_enc_bytes", sym("cur_ptr"), [sym("+"), sym("so"), 16], sym("slen")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 6],
                    [
                        sym("let*"),
                        [
                            [sym("bo"), sym("i64"), [sym("-"), sym("w"), 6]],
                            [sym("sign"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bo")], 8]],
                            [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bo")], 16]]
                        ],
                        [sym("if"), [sym("or"), [sym("<="), sym("nl"), 0], [sym("u>"), sym("nl"), 65536]], [sym("ret"), -1]],
                        [sym("if"), [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 2], 0], [sym("ret"), -1]],
                        [
                            sym("if"),
                            [sym("<"), [sym("call"), "rt_w2s_iso_enc_i64", sym("cur_ptr"), sym("sign")], 0],
                            [sym("ret"), -1]
                        ],
                        [
                            sym("if"),
                            [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("nl")], 0],
                            [sym("ret"), -1]
                        ],
                        [
                            sym("tailcall"),
                            "rt_w2s_iso_enc_bytes",
                            sym("cur_ptr"),
                            [sym("+"), sym("bo"), 24],
                            [sym("shl"), sym("nl"), 2]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 1],
                    [
                        sym("let"),
                        [[sym("cur"), sym("val"), sym("v")], [sym("n_el"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                            [sym("set!"), sym("n_el"), [sym("+"), sym("n_el"), 1]],
                            [sym("if"), [sym(">"), sym("n_el"), 65536], [sym("ret"), -1]],
                            [sym("if"), [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 5], 0], [sym("ret"), -1]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("hd"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("<"),
                                        [sym("call"), "rt_w2s_iso_enc_val", sym("cur_ptr"), sym("hd"), [sym("+"), sym("d"), 1]],
                                        0
                                    ],
                                    [sym("ret"), -1]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("cur"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 16]
                            ]
                        ],
                        [sym("tailcall"), "rt_w2s_iso_enc_val", sym("cur_ptr"), sym("cur"), [sym("+"), sym("d"), 1]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    [
                        sym("let*"),
                        [
                            [sym("obj"), sym("i64"), [sym("-"), sym("w"), 5]],
                            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]],
                            [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 216],
                            [
                                sym("progn"),
                                [sym("if"), [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 11], 0], [sym("ret"), -1]],
                                [
                                    sym("tailcall"),
                                    "rt_w2s_iso_enc_i64",
                                    sym("cur_ptr"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("sub"), 120], [sym("=="), sym("sub"), 152]],
                            [
                                sym("let*"),
                                [
                                    [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]],
                                    [sym("nf"), sym("i64"), [sym("shr"), [sym("-"), sym("totb"), 16], 3]],
                                    [sym("tcode"), sym("i64"), [sym("if"), [sym("=="), sym("sub"), 120], 13, 14]],
                                    [sym("tval"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 8]]
                                ],
                                [sym("if"), [sym("or"), [sym("<"), sym("nf"), 0], [sym("u>"), sym("nf"), 65536]], [sym("ret"), -1]],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), sym("tcode")], 0],
                                    [sym("ret"), -1]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("nf")], 0],
                                    [sym("ret"), -1]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("<"),
                                        [sym("call"), "rt_w2s_iso_enc_val", sym("cur_ptr"), sym("tval"), [sym("+"), sym("d"), 1]],
                                        0
                                    ],
                                    [sym("ret"), -1]
                                ],
                                [
                                    sym("tailcall"),
                                    "rt_w2s_iso_enc_bytes",
                                    sym("cur_ptr"),
                                    [sym("+"), sym("obj"), 16],
                                    [sym("shl"), sym("nf"), 3]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 104],
                            [
                                sym("let"),
                                [
                                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]],
                                    [sym("i"), sym("i64"), 0]
                                ],
                                [sym("if"), [sym("or"), [sym("<"), sym("n"), 0], [sym("u>"), sym("n"), 65536]], [sym("ret"), -1]],
                                [sym("if"), [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 6], 0], [sym("ret"), -1]],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("n")], 0],
                                    [sym("ret"), -1]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("n")],
                                    [
                                        sym("let"),
                                        [[sym("el"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("obj")], sym("i"), 8, 16]]],
                                        [
                                            sym("if"),
                                            [
                                                sym("<"),
                                                [sym("call"), "rt_w2s_iso_enc_val", sym("cur_ptr"), sym("el"), [sym("+"), sym("d"), 1]],
                                                0
                                            ],
                                            [sym("ret"), -1]
                                        ]
                                    ],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ],
                                [sym("ret"), 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 168],
                            [
                                sym("let"),
                                [[sym("root"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 16]]],
                                [sym("if"), [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 7], 0], [sym("ret"), -1]],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("val->i64"), sym("root")], 7],
                                    [sym("tailcall"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), 0]
                                ],
                                [
                                    sym("let"),
                                    [[sym("cnt"), sym("i64"), [sym("call"), "rt_w2s_iso_count_hnode", sym("root"), 0]]],
                                    [sym("if"), [sym("<"), sym("cnt"), 0], [sym("ret"), -1]],
                                    [
                                        sym("if"),
                                        [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("cnt")], 0],
                                        [sym("ret"), -1]
                                    ],
                                    [sym("tailcall"), "rt_w2s_iso_enc_hnode", sym("cur_ptr"), sym("root"), 0]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("sub"), 136], [sym("=="), sym("sub"), 56]],
                            [
                                sym("let"),
                                [
                                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]],
                                    [sym("tcode"), sym("i64"), [sym("if"), [sym("=="), sym("sub"), 136], 12, 21]]
                                ],
                                [sym("if"), [sym("or"), [sym("<"), sym("n"), 0], [sym("u>"), sym("n"), 524288]], [sym("ret"), -1]],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), sym("tcode")], 0],
                                    [sym("ret"), -1]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("n")], 0],
                                    [sym("ret"), -1]
                                ],
                                [
                                    sym("tailcall"),
                                    "rt_w2s_iso_enc_bytes",
                                    sym("cur_ptr"),
                                    [sym("+"), sym("obj"), 16],
                                    [sym("shl"), sym("n"), 3]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("sub"), 88], [sym("=="), sym("sub"), 184]],
                            [
                                sym("let"),
                                [
                                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]],
                                    [sym("tcode"), sym("i64"), [sym("if"), [sym("=="), sym("sub"), 88], 16, 17]]
                                ],
                                [sym("if"), [sym("or"), [sym("<"), sym("n"), 0], [sym("u>"), sym("n"), 1048576]], [sym("ret"), -1]],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), sym("tcode")], 0],
                                    [sym("ret"), -1]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("n")], 0],
                                    [sym("ret"), -1]
                                ],
                                [
                                    sym("tailcall"),
                                    "rt_w2s_iso_enc_bytes",
                                    sym("cur_ptr"),
                                    [sym("+"), sym("obj"), 16],
                                    [sym("shl"), sym("n"), 2]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 248],
                            [
                                sym("let"),
                                [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]]],
                                [sym("if"), [sym("or"), [sym("<"), sym("n"), 0], [sym("u>"), sym("n"), 4194304]], [sym("ret"), -1]],
                                [sym("if"), [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 18], 0], [sym("ret"), -1]],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("n")], 0],
                                    [sym("ret"), -1]
                                ],
                                [sym("tailcall"), "rt_w2s_iso_enc_bytes", sym("cur_ptr"), [sym("+"), sym("obj"), 16], sym("n")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 200],
                            [
                                sym("let*"),
                                [
                                    [sym("bk"), sym("val"), [sym("load"), sym("val"), [sym("i64->ptr"), sym("obj")], 8]],
                                    [sym("off"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16]],
                                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 24]],
                                    [sym("bko"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bk")], 2]]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<"), sym("slen"), 0], [sym("u>"), sym("slen"), 4194304]],
                                    [sym("ret"), -1]
                                ],
                                [sym("if"), [sym("<"), [sym("call"), "rt_w2s_iso_enc_u8", sym("cur_ptr"), 3], 0], [sym("ret"), -1]],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("call"), "rt_w2s_iso_enc_u32", sym("cur_ptr"), sym("slen")], 0],
                                    [sym("ret"), -1]
                                ],
                                [
                                    sym("tailcall"),
                                    "rt_w2s_iso_enc_bytes",
                                    sym("cur_ptr"),
                                    [sym("+"), sym("bko"), 16, sym("off")],
                                    sym("slen")
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), -1]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_encode_into",
            [[sym("v"), sym("val")], [sym("buf"), sym("i64")], [sym("max_len"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cp"), sym("ptr"), [sym("alloca"), 16]]],
                [sym("store"), sym("i64"), sym("cp"), 0, sym("buf")],
                [sym("store"), sym("i64"), sym("cp"), 8, [sym("+"), sym("buf"), sym("max_len")]],
                [
                    sym("if"),
                    [sym("<"), [sym("call"), "rt_w2s_iso_enc_val", [sym("ptr->i64"), sym("cp")], sym("v"), 0], 0],
                    [sym("ret"), -1]
                ],
                [sym("ret"), [sym("-"), [sym("load"), sym("i64"), sym("cp"), 0], sym("buf")]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_dec_u8",
            [[sym("cur_ptr"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                    [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]],
                    [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("p"), sym("e")],
                    [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16, 0], [sym("ret"), 0]]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("b"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0]]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p"), 1]],
                    [sym("ret"), sym("b")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_dec_u32",
            [[sym("cur_ptr"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                    [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]],
                    [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]]
                ],
                [
                    sym("if"),
                    [sym("u>"), [sym("+"), sym("p"), 4], sym("e")],
                    [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16, 0], [sym("ret"), 0]]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("v"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0]]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p"), 4]],
                    [sym("ret"), sym("v")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_dec_i64",
            [[sym("cur_ptr"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                    [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]],
                    [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]]
                ],
                [
                    sym("if"),
                    [sym("u>"), [sym("+"), sym("p"), 8], sym("e")],
                    [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16, 0], [sym("ret"), 0]]
                ],
                [
                    sym("let"),
                    [[sym("v"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0]]],
                    [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p"), 8]],
                    [sym("ret"), sym("v")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_dec_val",
            [[sym("cur_ptr"), sym("i64")], [sym("d"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("cp0"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]]],
                [sym("if"), [sym("=="), [sym("load"), sym("i64"), sym("cp0"), 16], 0], [sym("ret"), [None]]],
                [
                    sym("if"),
                    [sym(">"), sym("d"), 256],
                    [sym("progn"), [sym("store"), sym("i64"), sym("cp0"), 16, 0], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("tag"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u8", sym("cur_ptr")]]],
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16], 0],
                        [sym("ret"), [None]]
                    ],
                    [sym("if"), [sym("=="), sym("tag"), 0], [sym("ret"), [None]]],
                    [
                        sym("if"),
                        [sym("=="), sym("tag"), 1],
                        [
                            sym("let"),
                            [[sym("x"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_i64", sym("cur_ptr")]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16], 0],
                                [sym("ret"), [None]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("sar"), [sym("shl"), sym("x"), 3], 3], sym("x")],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16, 0],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [sym("ret"), [sym("i64->val"), [sym("shl"), sym("x"), 3]]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("tag"), 11],
                        [
                            sym("let"),
                            [[sym("bits"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_i64", sym("cur_ptr")]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16], 0],
                                [sym("ret"), [None]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 16]],
                                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                                ],
                                [sym("store"), sym("i64"), sym("pp"), 0, 4312],
                                [sym("store"), sym("i64"), sym("pp"), 8, sym("bits")],
                                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("tag"), 13], [sym("=="), sym("tag"), 14]],
                        [
                            sym("let*"),
                            [
                                [sym("nf"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u32", sym("cur_ptr")]],
                                [sym("sub"), sym("i64"), [sym("if"), [sym("=="), sym("tag"), 13], 120, 152]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16], 0],
                                    [sym("u>"), sym("nf"), 65536]
                                ],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16, 0],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("tval"),
                                        sym("val"),
                                        [sym("call"), "rt_w2s_iso_dec_val", sym("cur_ptr"), [sym("+"), sym("d"), 1]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16], 0],
                                        [sym("!="), [sym("and"), [sym("val->i64"), sym("tval")], 7], 3]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16, 0],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                                        [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]],
                                        [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]],
                                        [sym("dbytes"), sym("i64"), [sym("shl"), sym("nf"), 3]]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("u>"), sym("dbytes"), [sym("-"), sym("e"), sym("p")]],
                                            [sym("u>"), sym("dbytes"), 4194304]
                                        ],
                                        [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16, 0], [sym("ret"), [None]]]
                                    ],
                                    [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p"), sym("dbytes")]],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("totb"), sym("i64"), [sym("+"), 16, sym("dbytes")]],
                                            [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("vp")],
                                            0,
                                            [sym("or"), [sym("shl"), sym("totb"), 8], sym("sub")]
                                        ],
                                        [sym("store"), sym("val"), [sym("i64->ptr"), sym("vp")], 8, sym("tval")],
                                        [
                                            sym("if"),
                                            [sym(">"), sym("dbytes"), 0],
                                            [
                                                sym("memcpy"),
                                                [sym("i64->ptr"), [sym("+"), sym("vp"), 16]],
                                                [sym("i64->ptr"), sym("p")],
                                                sym("dbytes")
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
                        [sym("=="), sym("tag"), 3],
                        [
                            sym("let*"),
                            [
                                [sym("slen"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u32", sym("cur_ptr")]],
                                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                                [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]],
                                [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 16], 0],
                                    [sym("u>"), sym("slen"), [sym("-"), sym("e"), sym("p")]],
                                    [sym("u>"), sym("slen"), 4194304]
                                ],
                                [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16, 0], [sym("ret"), [None]]]
                            ],
                            [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p"), sym("slen")]],
                            [sym("ret"), [sym("call"), "rt_w2s_str_from_buf", sym("p"), sym("slen")]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("tag"), 4],
                        [
                            sym("let*"),
                            [
                                [sym("slen"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u32", sym("cur_ptr")]],
                                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                                [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]],
                                [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 16], 0],
                                    [sym("u>"), sym("slen"), [sym("-"), sym("e"), sym("p")]],
                                    [sym("u>"), sym("slen"), 4096]
                                ],
                                [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16, 0], [sym("ret"), [None]]]
                            ],
                            [
                                sym("let"),
                                [[sym("k"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("k"), sym("slen")],
                                    [
                                        sym("if"),
                                        [
                                            sym("=="),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], sym("k")]],
                                            0
                                        ],
                                        [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16, 0], [sym("ret"), [None]]]
                                    ],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                ]
                            ],
                            [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p"), sym("slen")]],
                            [sym("ret"), [sym("call"), "rt_intern_buf", sym("p"), sym("slen")]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("tag"), 2],
                        [
                            sym("let*"),
                            [
                                [sym("sign"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_i64", sym("cur_ptr")]],
                                [sym("nl"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u32", sym("cur_ptr")]],
                                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                                [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]],
                                [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]],
                                [sym("nbytes"), sym("i64"), [sym("shl"), sym("nl"), 2]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 16], 0],
                                    [sym("and"), [sym("!="), sym("sign"), 1], [sym("!="), sym("sign"), -1]],
                                    [sym("<="), sym("nl"), 0],
                                    [sym("u>"), sym("nl"), 65536],
                                    [sym("u>"), sym("nbytes"), [sym("-"), sym("e"), sym("p")]]
                                ],
                                [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16, 0], [sym("ret"), [None]]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], [sym("*"), [sym("-"), sym("nl"), 1], 4]]
                                    ],
                                    0
                                ],
                                [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16, 0], [sym("ret"), [None]]]
                            ],
                            [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p"), sym("nbytes")]],
                            [
                                sym("let*"),
                                [
                                    [sym("totb"), sym("i64"), [sym("and"), [sym("+"), 24, sym("nbytes"), 7], -8]],
                                    [sym("bp"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                    [sym("bpp"), sym("ptr"), [sym("i64->ptr"), sym("bp")]]
                                ],
                                [sym("store"), sym("i64"), sym("bpp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 48]],
                                [sym("store"), sym("i64"), sym("bpp"), 8, sym("sign")],
                                [sym("store"), sym("i64"), sym("bpp"), 16, sym("nl")],
                                [sym("store"), sym("i64"), sym("bpp"), [sym("-"), sym("totb"), 8], 0],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), sym("bp"), 24]],
                                    [sym("i64->ptr"), sym("p")],
                                    sym("nbytes")
                                ],
                                [sym("ret"), [sym("call"), "rt_big_norm", [sym("i64->val"), [sym("or"), sym("bp"), 6]]]]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("tag"), 5],
                        [
                            sym("let"),
                            [[sym("rev"), sym("val"), [None]], [sym("cnt"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [sym("set!"), sym("cnt"), [sym("+"), sym("cnt"), 1]],
                                [
                                    sym("if"),
                                    [sym(">"), sym("cnt"), 65536],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16, 0],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("hd"),
                                            sym("val"),
                                            [sym("call"), "rt_w2s_iso_dec_val", sym("cur_ptr"), [sym("+"), sym("d"), 1]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16], 0],
                                        [sym("ret"), [None]]
                                    ],
                                    [sym("set!"), sym("rev"), [sym("call"), "rt_b_cons", sym("hd"), sym("rev")]]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                                        [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]],
                                        [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("u>="), sym("p"), sym("e")],
                                        [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16, 0], [sym("ret"), [None]]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0]], 5],
                                        [sym("break")]
                                    ],
                                    [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p"), 1]]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("acc"),
                                        sym("val"),
                                        [sym("call"), "rt_w2s_iso_dec_val", sym("cur_ptr"), [sym("+"), sym("d"), 1]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16], 0],
                                    [sym("ret"), [None]]
                                ],
                                [
                                    sym("while"),
                                    [sym("=="), [sym("and"), [sym("val->i64"), sym("rev")], 7], 1],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("hd"),
                                                sym("val"),
                                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rev")], 1]], 8]
                                            ],
                                            [
                                                sym("tl"),
                                                sym("val"),
                                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rev")], 1]], 16]
                                            ]
                                        ],
                                        [sym("set!"), sym("rev"), sym("tl")],
                                        [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("hd"), sym("acc")]]
                                    ]
                                ],
                                [sym("ret"), sym("acc")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("tag"), 6],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u32", sym("cur_ptr")]]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16], 0],
                                    [sym("u>"), sym("n"), 65536]
                                ],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16, 0],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("rev"), sym("val"), [None]], [sym("i"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("n")],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("el"),
                                                sym("val"),
                                                [sym("call"), "rt_w2s_iso_dec_val", sym("cur_ptr"), [sym("+"), sym("d"), 1]]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16], 0],
                                            [sym("ret"), [None]]
                                        ],
                                        [sym("set!"), sym("rev"), [sym("call"), "rt_b_cons", sym("el"), sym("rev")]]
                                    ],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("totb"), sym("i64"), [sym("+"), 16, [sym("*"), sym("n"), 8]]],
                                        [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                        [sym("vpp"), sym("ptr"), [sym("i64->ptr"), sym("vp")]],
                                        [sym("k"), sym("i64"), [sym("-"), sym("n"), 1]]
                                    ],
                                    [sym("store"), sym("i64"), sym("vpp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 104]],
                                    [sym("store"), sym("i64"), sym("vpp"), 8, sym("n")],
                                    [
                                        sym("while"),
                                        [sym(">="), sym("k"), 0],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("hd"),
                                                    sym("val"),
                                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rev")], 1]], 8]
                                                ],
                                                [
                                                    sym("tl"),
                                                    sym("val"),
                                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rev")], 1]], 16]
                                                ]
                                            ],
                                            [sym("set!"), sym("rev"), sym("tl")],
                                            [sym("storex"), sym("val"), sym("vpp"), sym("k"), 8, 16, sym("hd")]
                                        ],
                                        [sym("set!"), sym("k"), [sym("-"), sym("k"), 1]]
                                    ],
                                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("vp"), 5]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("tag"), 7],
                        [
                            sym("let"),
                            [[sym("cnt"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u32", sym("cur_ptr")]]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16], 0],
                                    [sym("u>"), sym("cnt"), 65536]
                                ],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16, 0],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("m"), sym("val"), [sym("call-rt"), "rt_b_make_map"]], [sym("i"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("cnt")],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("k"), sym("val"), [sym("call"), "rt_w2s_iso_dec_val", sym("cur_ptr"), [sym("+"), sym("d"), 1]]],
                                            [sym("v"), sym("val"), [sym("call"), "rt_w2s_iso_dec_val", sym("cur_ptr"), [sym("+"), sym("d"), 1]]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16], 0],
                                            [sym("ret"), [None]]
                                        ],
                                        [sym("set!"), sym("m"), [sym("call-rt"), "rt_b_map_put", sym("m"), sym("k"), sym("v")]]
                                    ],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ],
                                [sym("ret"), sym("m")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), sym("tag"), 12],
                            [sym("=="), sym("tag"), 21],
                            [sym("=="), sym("tag"), 16],
                            [sym("=="), sym("tag"), 17],
                            [sym("=="), sym("tag"), 18]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("n"), sym("i64"), [sym("call"), "rt_w2s_iso_dec_u32", sym("cur_ptr")]],
                                [
                                    sym("shift"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("tag"), 12], [sym("=="), sym("tag"), 21]],
                                        3,
                                        [sym("if"), [sym("or"), [sym("=="), sym("tag"), 16], [sym("=="), sym("tag"), 17]], 2, 0]
                                    ]
                                ],
                                [
                                    sym("sub"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("tag"), 12],
                                        136,
                                        [
                                            sym("if"),
                                            [sym("=="), sym("tag"), 21],
                                            56,
                                            [sym("if"), [sym("=="), sym("tag"), 16], 88, [sym("if"), [sym("=="), sym("tag"), 17], 184, 248]]
                                        ]
                                    ]
                                ],
                                [sym("nbytes"), sym("i64"), [sym("shl"), sym("n"), sym("shift")]],
                                [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("cur_ptr")]],
                                [sym("p"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]],
                                [sym("e"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 8]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), [sym("load"), sym("i64"), sym("cp"), 16], 0],
                                    [sym("u>"), sym("nbytes"), [sym("-"), sym("e"), sym("p")]],
                                    [sym("u>"), sym("nbytes"), 4194304]
                                ],
                                [sym("progn"), [sym("store"), sym("i64"), sym("cp"), 16, 0], [sym("ret"), [None]]]
                            ],
                            [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), sym("p"), sym("nbytes")]],
                            [
                                sym("let*"),
                                [
                                    [sym("totb"), sym("i64"), [sym("and"), [sym("+"), 16, sym("nbytes"), 7], -8]],
                                    [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                                    [sym("vpp"), sym("ptr"), [sym("i64->ptr"), sym("vp")]]
                                ],
                                [sym("store"), sym("i64"), sym("vpp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], sym("sub")]],
                                [sym("store"), sym("i64"), sym("vpp"), 8, sym("n")],
                                [
                                    sym("if"),
                                    [sym(">"), sym("totb"), 16],
                                    [sym("store"), sym("i64"), sym("vpp"), [sym("-"), sym("totb"), 8], 0]
                                ],
                                [
                                    sym("if"),
                                    [sym(">"), sym("nbytes"), 0],
                                    [
                                        sym("memcpy"),
                                        [sym("i64->ptr"), [sym("+"), sym("vp"), 16]],
                                        [sym("i64->ptr"), sym("p")],
                                        sym("nbytes")
                                    ]
                                ],
                                [sym("ret"), [sym("i64->val"), [sym("or"), sym("vp"), 5]]]
                            ]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur_ptr")], 16, 0],
                    [sym("ret"), [None]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_decode_from",
            [[sym("buf"), sym("i64")], [sym("nbytes"), sym("i64")], [sym("ok_out"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("cp"), sym("ptr"), [sym("alloca"), 24]],
                    [sym("cp_i"), sym("i64"), [sym("ptr->i64"), sym("cp")]]
                ],
                [sym("store"), sym("i64"), sym("cp"), 0, sym("buf")],
                [sym("store"), sym("i64"), sym("cp"), 8, [sym("+"), sym("buf"), sym("nbytes")]],
                [sym("store"), sym("i64"), sym("cp"), 16, 1],
                [
                    sym("let*"),
                    [
                        [sym("v"), sym("val"), [sym("call"), "rt_w2s_iso_dec_val", sym("cp_i"), 0]],
                        [sym("ok"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cp_i")], 16]],
                        [sym("endp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cp_i")], 0]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), sym("ok"), 0],
                            [sym("!="), sym("endp"), [sym("+"), sym("buf"), sym("nbytes")]]
                        ],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ok_out")], 0, 0],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ok_out")], 0, 1],
                    [sym("ret"), sym("v")]
                ]
            ]
        ]
    ]

# Returns Wave 2 Sandbox arch-aware seccomp-BPF filter builder, timed pipe IPC,
# fork/exec xa-jit-sandbox-isolated, rlimit/prctl lockdown, and rt_sandbox_worker_main.
def xa_air_rt_w2s_iso_routines():
    return [
        [
            sym("routine"),
            "rt_w2s_emit_bpf_ins",
            [
                [sym("buf_i64"), sym("i64")],
                [sym("idx"), sym("i64")],
                [sym("code"), sym("i64")],
                [sym("jt"), sym("i64")],
                [sym("jf"), sym("i64")],
                [sym("k"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("buf_i64"), [sym("*"), sym("idx"), 8]]]]],
                [sym("store"), sym("i16"), sym("p"), 0, [sym("trunc"), sym("i16"), sym("code")]],
                [sym("store"), sym("i8"), sym("p"), 2, [sym("trunc"), sym("i8"), sym("jt")]],
                [sym("store"), sym("i8"), sym("p"), 3, [sym("trunc"), sym("i8"), sym("jf")]],
                [sym("store"), sym("i32"), sym("p"), 4, [sym("trunc"), sym("i32"), sym("k")]]
            ]
        ],
        [
            sym("routine"),
            "rt_build_seccomp_bpf",
            [[sym("buf"), sym("ptr")], [sym("is_a64"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("bi"), sym("i64"), [sym("ptr->i64"), sym("buf")]],
                    [sym("a64"), sym("b1"), [sym("!="), sym("is_a64"), 0]],
                    [sym("arch_c"), sym("i64"), [sym("if"), sym("a64"), 3221225655, 3221225534]],
                    [sym("nr_rd"), sym("i64"), [sym("if"), sym("a64"), 63, 0]],
                    [sym("nr_wr"), sym("i64"), [sym("if"), sym("a64"), 64, 1]],
                    [sym("nr_mp"), sym("i64"), [sym("if"), sym("a64"), 222, 9]],
                    [sym("nr_pr"), sym("i64"), [sym("if"), sym("a64"), 226, 10]],
                    [sym("nr_mu"), sym("i64"), [sym("if"), sym("a64"), 215, 11]],
                    [sym("nr_ex"), sym("i64"), [sym("if"), sym("a64"), 93, 60]],
                    [sym("nr_eg"), sym("i64"), [sym("if"), sym("a64"), 94, 231]]
                ],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 0, 32, 0, 0, 4],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 1, 21, 0, 32, sym("arch_c")],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 2, 32, 0, 0, 0],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 3, 21, 6, 0, sym("nr_rd")],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 4, 21, 9, 0, sym("nr_wr")],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 5, 21, 12, 0, sym("nr_mp")],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 6, 21, 21, 0, sym("nr_pr")],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 7, 21, 25, 0, sym("nr_mu")],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 8, 21, 24, 0, sym("nr_ex")],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 9, 21, 23, 24, sym("nr_eg")],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 10, 32, 0, 0, 20],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 11, 21, 0, 22, 0],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 12, 32, 0, 0, 16],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 13, 21, 19, 20, 0],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 14, 32, 0, 0, 20],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 15, 21, 0, 18, 0],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 16, 32, 0, 0, 16],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 17, 21, 15, 16, 1],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 18, 32, 0, 0, 36],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 19, 21, 0, 14, 0],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 20, 32, 0, 0, 32],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 21, 69, 12, 0, 4],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 22, 32, 0, 0, 40],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 23, 69, 0, 10, 32],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 24, 32, 0, 0, 52],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 25, 21, 0, 8, 4294967295],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 26, 32, 0, 0, 48],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 27, 21, 5, 6, 4294967295],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 28, 32, 0, 0, 36],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 29, 21, 0, 4, 0],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 30, 32, 0, 0, 32],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 31, 69, 0, 1, 2],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 32, 69, 1, 0, 4],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 33, 6, 0, 0, 2147418112],
                [sym("call-void"), "rt_w2s_emit_bpf_ins", sym("bi"), 34, 6, 0, 0, 2147483648],
                [sym("ret"), 35]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_mk_pair",
            [[sym("tag"), sym("val")], [sym("payload"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, 8296],
                [sym("store"), sym("i64"), sym("pp"), 8, 2],
                [sym("store"), sym("val"), sym("pp"), 16, sym("tag")],
                [sym("store"), sym("val"), sym("pp"), 24, sym("payload")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_mk_err",
            [[sym("msg"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [
                        sym("esym"),
                        sym("val"),
                        [
                            sym("call"),
                            "rt_intern_buf",
                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_err"]], 2], 16],
                            3
                        ]
                    ]
                ],
                [sym("tailcall"), "rt_w2s_iso_mk_pair", sym("esym"), sym("msg")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_now_ms",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("ts"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("rc"), sym("i64"), [sym("sys"), sym("clock_gettime"), 1, [sym("ptr->i64"), sym("ts")]]]
                ],
                [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), 0]],
                [
                    sym("ret"),
                    [
                        sym("+"),
                        [sym("*"), [sym("load"), sym("i64"), sym("ts"), 0], 1000],
                        [sym("sdiv"), [sym("load"), sym("i64"), sym("ts"), 8], 1000000]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_write_timed",
            [
                [sym("fd"), sym("i64")],
                [sym("buf_in"), sym("i64")],
                [sym("n_in"), sym("i64")],
                [sym("deadline_ms"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("buf"), sym("i64"), sym("buf_in")],
                    [sym("rem"), sym("i64"), sym("n_in")],
                    [sym("pfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
                ],
                [
                    sym("while"),
                    [sym(">"), sym("rem"), 0],
                    [
                        sym("let"),
                        [[sym("left_ms"), sym("i64"), [sym("-"), sym("deadline_ms"), [sym("call"), "rt_w2s_iso_now_ms"]]]],
                        [sym("if"), [sym("<="), sym("left_ms"), 0], [sym("ret"), -2]],
                        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("pfd")], 0, [sym("trunc"), sym("i32"), sym("fd")]],
                        [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 4, [sym("trunc"), sym("i16"), 4]],
                        [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6, [sym("trunc"), sym("i16"), 0]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, [sym("sdiv"), sym("left_ms"), 1000]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("ts")],
                            8,
                            [sym("*"), [sym("srem"), sym("left_ms"), 1000], 1000000]
                        ],
                        [
                            sym("let"),
                            [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd"), 1, sym("ts"), 0, 8]]],
                            [sym("if"), [sym("=="), sym("prc"), -4], [sym("continue")]],
                            [sym("if"), [sym("=="), sym("prc"), 0], [sym("ret"), -2]],
                            [sym("if"), [sym("<"), sym("prc"), 0], [sym("ret"), -1]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("rev"),
                                        sym("i64"),
                                        [
                                            sym("and"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6]],
                                            65535
                                        ]
                                    ]
                                ],
                                [sym("if"), [sym("!="), [sym("and"), sym("rev"), 56], 0], [sym("ret"), -1]],
                                [sym("if"), [sym("=="), [sym("and"), sym("rev"), 4], 0], [sym("continue")]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("chunk"), sym("i64"), [sym("if"), [sym(">"), sym("rem"), 4096], 4096, sym("rem")]],
                                    [sym("wrc"), sym("i64"), [sym("sys"), sym("write"), sym("fd"), sym("buf"), sym("chunk")]]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("=="), sym("wrc"), -4], [sym("=="), sym("wrc"), -11]],
                                    [sym("continue")]
                                ],
                                [sym("if"), [sym("<="), sym("wrc"), 0], [sym("ret"), -1]],
                                [sym("set!"), sym("buf"), [sym("+"), sym("buf"), sym("wrc")]],
                                [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("wrc")]]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_read_timed",
            [
                [sym("fd"), sym("i64")],
                [sym("buf_in"), sym("i64")],
                [sym("n_in"), sym("i64")],
                [sym("deadline_ms"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("buf"), sym("i64"), sym("buf_in")],
                    [sym("rem"), sym("i64"), sym("n_in")],
                    [sym("pfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
                ],
                [
                    sym("while"),
                    [sym(">"), sym("rem"), 0],
                    [
                        sym("let"),
                        [[sym("left_ms"), sym("i64"), [sym("-"), sym("deadline_ms"), [sym("call"), "rt_w2s_iso_now_ms"]]]],
                        [sym("if"), [sym("<="), sym("left_ms"), 0], [sym("ret"), -2]],
                        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("pfd")], 0, [sym("trunc"), sym("i32"), sym("fd")]],
                        [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 4, [sym("trunc"), sym("i16"), 1]],
                        [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6, [sym("trunc"), sym("i16"), 0]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, [sym("sdiv"), sym("left_ms"), 1000]],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("ts")],
                            8,
                            [sym("*"), [sym("srem"), sym("left_ms"), 1000], 1000000]
                        ],
                        [
                            sym("let"),
                            [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd"), 1, sym("ts"), 0, 8]]],
                            [sym("if"), [sym("=="), sym("prc"), -4], [sym("continue")]],
                            [sym("if"), [sym("=="), sym("prc"), 0], [sym("ret"), -2]],
                            [sym("if"), [sym("<"), sym("prc"), 0], [sym("ret"), -1]],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("rev"),
                                        sym("i64"),
                                        [
                                            sym("and"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6]],
                                            65535
                                        ]
                                    ]
                                ],
                                [sym("if"), [sym("=="), [sym("and"), sym("rev"), 1], 0], [sym("ret"), -1]]
                            ],
                            [
                                sym("let"),
                                [[sym("rrc"), sym("i64"), [sym("sys"), sym("read"), sym("fd"), sym("buf"), sym("rem")]]],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("=="), sym("rrc"), -4], [sym("=="), sym("rrc"), -11]],
                                    [sym("continue")]
                                ],
                                [sym("if"), [sym("<="), sym("rrc"), 0], [sym("ret"), -1]],
                                [sym("set!"), sym("buf"), [sym("+"), sym("buf"), sym("rrc")]],
                                [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("rrc")]]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_read_exact",
            [[sym("fd"), sym("i64")], [sym("buf_in"), sym("i64")], [sym("n_in"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("buf"), sym("i64"), sym("buf_in")], [sym("rem"), sym("i64"), sym("n_in")]],
                [
                    sym("while"),
                    [sym(">"), sym("rem"), 0],
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("fd"), sym("buf"), sym("rem")]]],
                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                        [sym("if"), [sym("<="), sym("rc"), 0], [sym("ret"), 0]],
                        [sym("set!"), sym("buf"), [sym("+"), sym("buf"), sym("rc")]],
                        [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("rc")]]
                    ]
                ],
                [sym("ret"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_write_all_chk",
            [[sym("fd"), sym("i64")], [sym("buf_in"), sym("i64")], [sym("n_in"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("buf"), sym("i64"), sym("buf_in")], [sym("rem"), sym("i64"), sym("n_in")]],
                [
                    sym("while"),
                    [sym(">"), sym("rem"), 0],
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("sys"), sym("write"), sym("fd"), sym("buf"), sym("rem")]]],
                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                        [sym("if"), [sym("<="), sym("rc"), 0], [sym("ret"), -1]],
                        [sym("set!"), sym("buf"), [sym("+"), sym("buf"), sym("rc")]],
                        [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("rc")]]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_wait_reap",
            [[sym("pid"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("wst"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wst")], 0, 0],
                [
                    sym("while"),
                    [sym("=="), [sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 0, 0], -4],
                    [sym("set!"), sym("pid"), sym("pid")]
                ],
                [sym("ret"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("wst")], 0]]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_reap_err",
            [[sym("pid"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wst"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                    [sym("tries"), sym("i64"), 10],
                    [sym("status"), sym("i64"), 0],
                    [sym("got"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym(">"), sym("tries"), 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wst")], 0, 0],
                    [
                        sym("let"),
                        [[sym("wrc"), sym("i64"), [sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 1, 0]]],
                        [sym("if"), [sym("=="), sym("wrc"), -4], [sym("continue")]],
                        [
                            sym("if"),
                            [sym(">"), sym("wrc"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("set!"),
                                    sym("status"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("wst")], 0]]
                                ],
                                [sym("set!"), sym("got"), 1],
                                [sym("break")]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("wrc"), 0], [sym("progn"), [sym("set!"), sym("got"), 1], [sym("break")]]]
                    ],
                    [sym("set!"), sym("tries"), [sym("-"), sym("tries"), 1]],
                    [
                        sym("if"),
                        [sym(">"), sym("tries"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 5000000],
                            [sym("sys-void"), sym("nanosleep"), sym("ts"), 0]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("got"), 0],
                    [
                        sym("progn"),
                        [sym("sys-void"), sym("kill"), sym("pid"), 9],
                        [sym("set!"), sym("status"), [sym("call"), "rt_w2s_iso_wait_reap", sym("pid")]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("sig"), sym("i64"), [sym("and"), sym("status"), 127]]],
                    [
                        sym("if"),
                        [sym("=="), sym("sig"), 31],
                        [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_seccomp"]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sig"), 24],
                        [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_xcpu"]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sig"), 11],
                        [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_segv"]]
                    ],
                    [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_term"]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_move_fd_ge2",
            [[sym("fd_in"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym(">="), sym("fd_in"), 2], [sym("ret"), sym("fd_in")]],
            [
                sym("let"),
                [[sym("nfd"), sym("i64"), [sym("sys"), sym("fcntl"), sym("fd_in"), 0, 3]]],
                [sym("ret"), sym("nfd")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_dup3_retry",
            [[sym("oldfd"), sym("i64")], [sym("newfd"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("oldfd"), sym("newfd")], [sym("ret"), 0]],
            [
                sym("while"),
                [sym("=="), 1, 1],
                [
                    sym("let"),
                    [[sym("rc"), sym("i64"), [sym("sys"), sym("dup3"), sym("oldfd"), sym("newfd"), 0]]],
                    [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                    [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), -1]],
                    [sym("ret"), 0]
                ]
            ],
            [sym("ret"), -1]
        ],
        [
            sym("routine"),
            "rt_b_xa_jit_sandbox_isolated",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("sb"), 2], [sym("=="), sym("sb"), 1]],
                    [sym("progn"), [sym("call-void"), "rt_sb_cap_err"], [sym("ret"), [None]]]
                ]
            ],
            [
                sym("if"),
                [sym("and"), [sym("!="), sym("argc"), 6], [sym("!="), sym("argc"), 7]],
                [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_arity"]]
            ],
            [
                sym("let*"),
                [
                    [sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]],
                    [sym("forms"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 0, 8, 0]],
                    [sym("fn_name"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 1, 8, 0]],
                    [sym("fn_args"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 2, 8, 0]],
                    [sym("caps"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 3, 8, 0]],
                    [sym("mem_v"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 4, 8, 0]],
                    [sym("steps_v"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 5, 8, 0]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("fw"), sym("i64"), [sym("val->i64"), sym("forms")]],
                        [sym("ftg"), sym("i64"), [sym("and"), sym("fw"), 7]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("fw"), 7], [sym("!="), sym("ftg"), 1]],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("!="), sym("ftg"), 2],
                                [sym("u>"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("fw"), 2]], 8], 1048576]
                            ],
                            [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_forms"]]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("fnw"), sym("i64"), [sym("val->i64"), sym("fn_name")]]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("fnw"), 7], 2],
                        [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_fn"]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("fno"), sym("i64"), [sym("-"), sym("fnw"), 2]],
                            [sym("fnlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fno")], 8]],
                            [sym("i"), sym("i64"), 0]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("fnlen"), 1], [sym(">"), sym("fnlen"), 255]],
                            [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_fn"]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("fnlen")],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("fno"), 16]], sym("i")]
                                    ],
                                    0
                                ],
                                [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_fn"]]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("aw"), sym("i64"), [sym("val->i64"), sym("fn_args")]]],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("aw"), 7], [sym("!="), [sym("and"), sym("aw"), 7], 1]],
                        [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_args"]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("cw"), sym("i64"), [sym("val->i64"), sym("caps")]]],
                    [
                        sym("if"),
                        [sym("!="), sym("cw"), 7],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("!="), [sym("and"), sym("cw"), 7], 2],
                                [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_caps"]]
                            ],
                            [
                                sym("let"),
                                [[sym("co"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cw"), 2]]]],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("!="), [sym("load"), sym("i64"), sym("co"), 8], 4],
                                        [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("co"), 16]], 1701736302]
                                    ],
                                    [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_caps"]]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("mw"), sym("i64"), [sym("val->i64"), sym("mem_v")]],
                        [sym("sw"), sym("i64"), [sym("val->i64"), sym("steps_v")]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("!="), [sym("and"), sym("mw"), 7], 0], [sym("!="), [sym("and"), sym("sw"), 7], 0]],
                        [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_limits"]]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("mb"), sym("i64"), [sym("sar"), sym("mw"), 3]],
                            [sym("ms"), sym("i64"), [sym("sar"), sym("sw"), 3]],
                            [sym("tmo_ms"), sym("i64"), 5000]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("<"), sym("mb"), 1],
                                [sym(">"), sym("mb"), 67108864],
                                [sym("<"), sym("ms"), 1],
                                [sym(">"), sym("ms"), 1000000000]
                            ],
                            [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_limits"]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("argc"), 7],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("tw"),
                                        sym("i64"),
                                        [sym("val->i64"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], 6, 8, 0]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("tw"), 7], 0],
                                    [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_limits"]]
                                ],
                                [sym("set!"), sym("tmo_ms"), [sym("sar"), sym("tw"), 3]],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<"), sym("tmo_ms"), 1], [sym(">"), sym("tmo_ms"), 60000]],
                                    [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_limits"]]
                                ]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("req_p"), sym("i64"), [sym("call"), "rt_alloc", 56]],
                                [sym("req_pp"), sym("ptr"), [sym("i64->ptr"), sym("req_p")]]
                            ],
                            [sym("store"), sym("i64"), sym("req_pp"), 0, 14440],
                            [sym("store"), sym("i64"), sym("req_pp"), 8, 5],
                            [sym("storex"), sym("val"), sym("req_pp"), 0, 8, 16, sym("forms")],
                            [sym("storex"), sym("val"), sym("req_pp"), 1, 8, 16, sym("fn_name")],
                            [sym("storex"), sym("val"), sym("req_pp"), 2, 8, 16, sym("fn_args")],
                            [sym("storex"), sym("val"), sym("req_pp"), 3, 8, 16, sym("mem_v")],
                            [sym("storex"), sym("val"), sym("req_pp"), 4, 8, 16, sym("steps_v")],
                            [
                                sym("let*"),
                                [
                                    [sym("req"), sym("val"), [sym("i64->val"), [sym("or"), sym("req_p"), 5]]],
                                    [sym("ipc_buf"), sym("i64"), [sym("sys"), sym("mmap"), 0, 4198400, 3, 34, -1, 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<="), sym("ipc_buf"), 0], [sym("u>"), sym("ipc_buf"), -4096]],
                                    [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_enc"]]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("enc_len"),
                                            sym("i64"),
                                            [sym("call"), "rt_w2s_iso_encode_into", sym("req"), [sym("+"), sym("ipc_buf"), 24], 4194304]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<="), sym("enc_len"), 0], [sym("u>"), sym("enc_len"), 4194304]],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400],
                                            [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_enc"]]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [sym("p0"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                                            [sym("p1"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("<"), [sym("sys"), sym("pipe2"), sym("p0"), 524288], 0],
                                            [
                                                sym("progn"),
                                                [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400],
                                                [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_pipe"]]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("<"), [sym("sys"), sym("pipe2"), sym("p1"), 524288], 0],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("sys-void"),
                                                    sym("close"),
                                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p0")], 0]]
                                                ],
                                                [
                                                    sym("sys-void"),
                                                    sym("close"),
                                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p0")], 4]]
                                                ],
                                                [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400],
                                                [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_pipe"]]
                                            ]
                                        ],
                                        [
                                            sym("let*"),
                                            [
                                                [
                                                    sym("p0_rd"),
                                                    sym("i64"),
                                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p0")], 0]]
                                                ],
                                                [
                                                    sym("p0_wr"),
                                                    sym("i64"),
                                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p0")], 4]]
                                                ],
                                                [
                                                    sym("p1_rd"),
                                                    sym("i64"),
                                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 0]]
                                                ],
                                                [
                                                    sym("p1_wr"),
                                                    sym("i64"),
                                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 4]]
                                                ],
                                                [sym("pid"), sym("i64"), [sym("sys"), sym("clone"), 17, 0, 0, 0, 0]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("<"), sym("pid"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("sys-void"), sym("close"), sym("p0_rd")],
                                                    [sym("sys-void"), sym("close"), sym("p0_wr")],
                                                    [sym("sys-void"), sym("close"), sym("p1_rd")],
                                                    [sym("sys-void"), sym("close"), sym("p1_wr")],
                                                    [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400],
                                                    [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_fork"]]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("pid"), 0],
                                                [
                                                    sym("let"),
                                                    [
                                                        [sym("fd_in"), sym("i64"), [sym("call"), "rt_w2s_iso_move_fd_ge2", sym("p0_rd")]],
                                                        [sym("fd_out"), sym("i64"), [sym("call"), "rt_w2s_iso_move_fd_ge2", sym("p1_wr")]]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("or"),
                                                            [sym("<"), sym("fd_in"), 0],
                                                            [sym("<"), sym("fd_out"), 0],
                                                            [sym("<"), [sym("call"), "rt_w2s_iso_dup3_retry", sym("fd_in"), 0], 0],
                                                            [sym("<"), [sym("call"), "rt_w2s_iso_dup3_retry", sym("fd_out"), 1], 0]
                                                        ],
                                                        [sym("sys-void"), sym("exit_group"), 127]
                                                    ],
                                                    [sym("sys-void"), sym("close"), 2],
                                                    [sym("if"), [sym(">"), sym("fd_in"), 2], [sym("sys-void"), sym("close"), sym("fd_in")]],
                                                    [sym("if"), [sym(">"), sym("fd_out"), 2], [sym("sys-void"), sym("close"), sym("fd_out")]],
                                                    [
                                                        sym("if"),
                                                        [sym("<"), [sym("sys"), sym("close_range"), 3, 4294967295, 0], 0],
                                                        [
                                                            sym("let"),
                                                            [[sym("cfd"), sym("i64"), 3]],
                                                            [
                                                                sym("while"),
                                                                [sym("<="), sym("cfd"), 1024],
                                                                [sym("sys-void"), sym("close"), sym("cfd")],
                                                                [sym("set!"), sym("cfd"), [sym("+"), sym("cfd"), 1]]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [sym("av_exec"), sym("ptr"), [sym("alloca"), 40]],
                                                            [sym("ev_exec"), sym("ptr"), [sym("alloca"), 8]],
                                                            [sym("notc"), sym("i64"), 0],
                                                            [
                                                                sym("argc"),
                                                                sym("i64"),
                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argc"]], 0]
                                                            ],
                                                            [
                                                                sym("argv_base"),
                                                                sym("i64"),
                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argv"]], 0]
                                                            ],
                                                            [sym("ai"), sym("i64"), 1]
                                                        ],
                                                        [
                                                            sym("while"),
                                                            [sym("<"), sym("ai"), sym("argc")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [
                                                                        sym("ap"),
                                                                        sym("i64"),
                                                                        [
                                                                            sym("load"),
                                                                            sym("i64"),
                                                                            [sym("i64->ptr"), [sym("+"), sym("argv_base"), [sym("shl"), sym("ai"), 3]]],
                                                                            0
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("if"), [sym("=="), sym("ap"), 0], [sym("break")]],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("!="),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_w2s_cstr_eq",
                                                                            sym("ap"),
                                                                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_dashdash"]], 2], 16]
                                                                        ],
                                                                        0
                                                                    ],
                                                                    [sym("break")]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("!="),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_w2s_cstr_eq",
                                                                            sym("ap"),
                                                                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_notc_flag"]], 2], 16]
                                                                        ],
                                                                        0
                                                                    ],
                                                                    [
                                                                        sym("progn"),
                                                                        [sym("set!"), sym("notc"), [sym("or"), sym("notc"), 1]],
                                                                        [sym("set!"), sym("ai"), [sym("+"), sym("ai"), 1]],
                                                                        [sym("continue")]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("!="),
                                                                        [
                                                                            sym("call"),
                                                                            "rt_w2s_cstr_eq",
                                                                            sym("ap"),
                                                                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_strict_flag"]], 2], 16]
                                                                        ],
                                                                        0
                                                                    ],
                                                                    [
                                                                        sym("progn"),
                                                                        [sym("set!"), sym("notc"), [sym("or"), sym("notc"), 2]],
                                                                        [sym("set!"), sym("ai"), [sym("+"), sym("ai"), 1]],
                                                                        [sym("continue")]
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("or"),
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_call"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_args"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_arg"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_intarg"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_farg"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_farg2"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_larg"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_lman"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_out"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_oelf"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_ohex"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_jit"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_gcsz"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_gcth"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_bench"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_rinit"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_rstep"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_rrep"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_tsep"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_sfile"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ],
                                                                        [
                                                                            sym("!="),
                                                                            [
                                                                                sym("call"),
                                                                                "rt_w2s_cstr_eq",
                                                                                sym("ap"),
                                                                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_f_s"]], 2], 16]
                                                                            ],
                                                                            0
                                                                        ]
                                                                    ],
                                                                    [sym("set!"), sym("ai"), [sym("+"), sym("ai"), 2]],
                                                                    [sym("set!"), sym("ai"), [sym("+"), sym("ai"), 1]]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("store"),
                                                            sym("i64"),
                                                            sym("av_exec"),
                                                            0,
                                                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_self_exe"]], 2], 16]
                                                        ],
                                                        [
                                                            sym("store"),
                                                            sym("i64"),
                                                            sym("av_exec"),
                                                            8,
                                                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_worker_flag"]], 2], 16]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("=="), sym("notc"), 3],
                                                            [
                                                                sym("progn"),
                                                                [
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    sym("av_exec"),
                                                                    16,
                                                                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_notc_flag"]], 2], 16]
                                                                ],
                                                                [
                                                                    sym("store"),
                                                                    sym("i64"),
                                                                    sym("av_exec"),
                                                                    24,
                                                                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_strict_flag"]], 2], 16]
                                                                ],
                                                                [sym("store"), sym("i64"), sym("av_exec"), 32, 0]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), sym("notc"), 1],
                                                                [
                                                                    sym("progn"),
                                                                    [
                                                                        sym("store"),
                                                                        sym("i64"),
                                                                        sym("av_exec"),
                                                                        16,
                                                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_notc_flag"]], 2], 16]
                                                                    ],
                                                                    [sym("store"), sym("i64"), sym("av_exec"), 24, 0]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("notc"), 2],
                                                                    [
                                                                        sym("progn"),
                                                                        [
                                                                            sym("store"),
                                                                            sym("i64"),
                                                                            sym("av_exec"),
                                                                            16,
                                                                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_iso_strict_flag"]], 2], 16]
                                                                        ],
                                                                        [sym("store"), sym("i64"), sym("av_exec"), 24, 0]
                                                                    ],
                                                                    [sym("store"), sym("i64"), sym("av_exec"), 16, 0]
                                                                ]
                                                            ]
                                                        ],
                                                        [sym("store"), sym("i64"), sym("ev_exec"), 0, 0],
                                                        [
                                                            sym("sys-void"),
                                                            sym("execve"),
                                                            [sym("load"), sym("i64"), sym("av_exec"), 0],
                                                            [sym("ptr->i64"), sym("av_exec")],
                                                            [sym("ptr->i64"), sym("ev_exec")]
                                                        ],
                                                        [sym("sys-void"), sym("exit_group"), 127]
                                                    ]
                                                ]
                                            ],
                                            [sym("sys-void"), sym("close"), sym("p0_rd")],
                                            [sym("sys-void"), sym("close"), sym("p1_wr")],
                                            [
                                                sym("let"),
                                                [[sym("deadline"), sym("i64"), [sym("+"), [sym("call"), "rt_w2s_iso_now_ms"], sym("tmo_ms")]]],
                                                [
                                                    sym("store"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), [sym("+"), sym("ipc_buf"), 20]],
                                                    0,
                                                    [sym("trunc"), sym("i32"), sym("enc_len")]
                                                ],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("wrc"),
                                                            sym("i64"),
                                                            [
                                                                sym("call"),
                                                                "rt_w2s_iso_write_timed",
                                                                sym("p0_wr"),
                                                                [sym("+"), sym("ipc_buf"), 20],
                                                                [sym("+"), sym("enc_len"), 4],
                                                                sym("deadline")
                                                            ]
                                                        ]
                                                    ],
                                                    [sym("sys-void"), sym("close"), sym("p0_wr")],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("wrc"), -2],
                                                        [
                                                            sym("progn"),
                                                            [sym("sys-void"), sym("close"), sym("p1_rd")],
                                                            [sym("sys-void"), sym("kill"), sym("pid"), 9],
                                                            [sym("call-void"), "rt_w2s_iso_wait_reap", sym("pid")],
                                                            [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400],
                                                            [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_timeout"]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("<"), sym("wrc"), 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("sys-void"), sym("close"), sym("p1_rd")],
                                                            [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400],
                                                            [sym("tailcall"), "rt_w2s_iso_reap_err", sym("pid")]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("rrc"),
                                                            sym("i64"),
                                                            [
                                                                sym("call"),
                                                                "rt_w2s_iso_read_timed",
                                                                sym("p1_rd"),
                                                                [sym("+"), sym("ipc_buf"), 20],
                                                                4,
                                                                sym("deadline")
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("rrc"), -2],
                                                        [
                                                            sym("progn"),
                                                            [sym("sys-void"), sym("close"), sym("p1_rd")],
                                                            [sym("sys-void"), sym("kill"), sym("pid"), 9],
                                                            [sym("call-void"), "rt_w2s_iso_wait_reap", sym("pid")],
                                                            [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400],
                                                            [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_timeout"]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("<"), sym("rrc"), 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("sys-void"), sym("close"), sym("p1_rd")],
                                                            [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400],
                                                            [sym("tailcall"), "rt_w2s_iso_reap_err", sym("pid")]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("rep_len"),
                                                            sym("i64"),
                                                            [
                                                                sym("zext"),
                                                                sym("i64"),
                                                                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ipc_buf"), 20]], 0]
                                                            ]
                                                        ],
                                                        [
                                                            sym("rep_cap"),
                                                            sym("i64"),
                                                            [
                                                                sym("if"),
                                                                [sym("<"), sym("mb"), 4096],
                                                                4096,
                                                                [sym("if"), [sym(">"), sym("mb"), 4194304], 4194304, sym("mb")]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("or"), [sym("<"), sym("rep_len"), 1], [sym("u>"), sym("rep_len"), sym("rep_cap")]],
                                                        [
                                                            sym("progn"),
                                                            [sym("sys-void"), sym("close"), sym("p1_rd")],
                                                            [sym("sys-void"), sym("kill"), sym("pid"), 9],
                                                            [sym("call-void"), "rt_w2s_iso_wait_reap", sym("pid")],
                                                            [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400],
                                                            [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_inv_rep"]]
                                                        ]
                                                    ],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("rrc2"),
                                                                sym("i64"),
                                                                [
                                                                    sym("call"),
                                                                    "rt_w2s_iso_read_timed",
                                                                    sym("p1_rd"),
                                                                    [sym("+"), sym("ipc_buf"), 24],
                                                                    sym("rep_len"),
                                                                    sym("deadline")
                                                                ]
                                                            ]
                                                        ],
                                                        [sym("sys-void"), sym("close"), sym("p1_rd")],
                                                        [
                                                            sym("if"),
                                                            [sym("=="), sym("rrc2"), -2],
                                                            [
                                                                sym("progn"),
                                                                [sym("sys-void"), sym("kill"), sym("pid"), 9],
                                                                [sym("call-void"), "rt_w2s_iso_wait_reap", sym("pid")],
                                                                [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400],
                                                                [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_timeout"]]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("<"), sym("rrc2"), 0],
                                                            [
                                                                sym("progn"),
                                                                [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400],
                                                                [sym("tailcall"), "rt_w2s_iso_reap_err", sym("pid")]
                                                            ]
                                                        ]
                                                    ],
                                                    [sym("sys-void"), sym("kill"), sym("pid"), 9],
                                                    [sym("call-void"), "rt_w2s_iso_wait_reap", sym("pid")],
                                                    [
                                                        sym("let*"),
                                                        [
                                                            [sym("bgt"), sym("ptr"), [sym("alloca"), 24]],
                                                            [sym("nb0"), sym("i64"), [sym("shr"), sym("mb"), 3]],
                                                            [
                                                                sym("nb1"),
                                                                sym("i64"),
                                                                [
                                                                    sym("if"),
                                                                    [sym("<"), sym("nb0"), 512],
                                                                    512,
                                                                    [sym("if"), [sym(">"), sym("nb0"), 262144], 262144, sym("nb0")]
                                                                ]
                                                            ],
                                                            [sym("mb0"), sym("i64"), [sym("shr"), sym("mb"), 8]],
                                                            [
                                                                sym("mb1"),
                                                                sym("i64"),
                                                                [
                                                                    sym("if"),
                                                                    [sym("<"), sym("mb0"), 64],
                                                                    64,
                                                                    [sym("if"), [sym(">"), sym("mb0"), 65536], 65536, sym("mb0")]
                                                                ]
                                                            ],
                                                            [sym("rbuf"), sym("i64"), [sym("+"), sym("ipc_buf"), 24]],
                                                            [sym("rend"), sym("i64"), [sym("+"), sym("rbuf"), sym("rep_len")]]
                                                        ],
                                                        [sym("store"), sym("i64"), sym("bgt"), 0, 1024],
                                                        [sym("store"), sym("i64"), sym("bgt"), 8, sym("nb1")],
                                                        [sym("store"), sym("i64"), sym("bgt"), 16, sym("mb1")],
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("!="),
                                                                [sym("call"), "rt_w2p_validate_wire", sym("rbuf"), sym("rend"), 0, [sym("ptr->i64"), sym("bgt")]],
                                                                sym("rend")
                                                            ],
                                                            [
                                                                sym("progn"),
                                                                [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400],
                                                                [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_inv_rep"]]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("let*"),
                                                        [
                                                            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                                            [sym("ok_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                                                        ],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, sym("ipc_buf")],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 4198400],
                                                        [
                                                            sym("let"),
                                                            [
                                                                [
                                                                    sym("rep"),
                                                                    sym("val"),
                                                                    [sym("call"), "rt_w2s_iso_decode_from", [sym("+"), sym("ipc_buf"), 24], sym("rep_len"), sym("ok_i")]
                                                                ],
                                                                [sym("ok"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ok_i")], 0]]
                                                            ],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 88]], 0, 0],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 312]], 0, 0],
                                                            [sym("sys-void"), sym("munmap"), sym("ipc_buf"), 4198400],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), sym("ok"), 0],
                                                                [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_inv_rep"]]
                                                            ],
                                                            [
                                                                sym("let"),
                                                                [[sym("rw"), sym("i64"), [sym("val->i64"), sym("rep")]]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("and"), sym("rw"), 7], 5],
                                                                    [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_mal_rep"]]
                                                                ],
                                                                [
                                                                    sym("let"),
                                                                    [[sym("rp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("rw"), 5]]]],
                                                                    [
                                                                        sym("if"),
                                                                        [
                                                                            sym("or"),
                                                                            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("rp"), 0], 248], 104],
                                                                            [sym("!="), [sym("load"), sym("i64"), sym("rp"), 8], 2]
                                                                        ],
                                                                        [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_mal_rep"]]
                                                                    ],
                                                                    [
                                                                        sym("let*"),
                                                                        [
                                                                            [sym("tag_v"), sym("val"), [sym("load"), sym("val"), sym("rp"), 16]],
                                                                            [
                                                                                sym("ok_sym"),
                                                                                sym("val"),
                                                                                [
                                                                                    sym("call"),
                                                                                    "rt_intern_buf",
                                                                                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_ok"]], 2], 16],
                                                                                    2
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), [sym("val->i64"), sym("tag_v")], [sym("val->i64"), sym("ok_sym")]],
                                                                            [sym("ret"), sym("rep")]
                                                                        ],
                                                                        [
                                                                            sym("let*"),
                                                                            [
                                                                                [sym("rp2"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("rep")], 5]]],
                                                                                [sym("tag2"), sym("val"), [sym("load"), sym("val"), sym("rp2"), 16]],
                                                                                [
                                                                                    sym("err_sym"),
                                                                                    sym("val"),
                                                                                    [
                                                                                        sym("call"),
                                                                                        "rt_intern_buf",
                                                                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_err"]], 2], 16],
                                                                                        3
                                                                                    ]
                                                                                ]
                                                                            ],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("=="), [sym("val->i64"), sym("tag2")], [sym("val->i64"), sym("err_sym")]],
                                                                                [sym("ret"), sym("rep")]
                                                                            ]
                                                                        ],
                                                                        [sym("tailcall"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_mal_rep"]]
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
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_set_rlimit",
            [[sym("res"), sym("i64")], [sym("lim_in"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("rl"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("rl_i"), sym("i64"), [sym("ptr->i64"), sym("rl")]],
                    [sym("lim"), sym("i64"), sym("lim_in")]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("sys"), sym("prlimit64"), 0, sym("res"), 0, sym("rl_i")], 0],
                    [
                        sym("let"),
                        [[sym("hmax"), sym("i64"), [sym("load"), sym("i64"), sym("rl"), 8]]],
                        [sym("if"), [sym("u<"), sym("hmax"), sym("lim")], [sym("set!"), sym("lim"), sym("hmax")]]
                    ]
                ],
                [sym("store"), sym("i64"), sym("rl"), 0, sym("lim")],
                [sym("store"), sym("i64"), sym("rl"), 8, sym("lim")],
                [
                    sym("if"),
                    [sym("<"), [sym("sys"), sym("prlimit64"), 0, sym("res"), sym("rl_i"), 0], 0],
                    [sym("sys-void"), sym("exit_group"), 125]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_iso_prctl",
            [[sym("opt"), sym("i64")], [sym("a2"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("<"), [sym("sys"), sym("prctl"), sym("opt"), sym("a2"), 0, 0, 0], 0],
                [sym("sys-void"), sym("exit_group"), 124]
            ]
        ],
        [
            sym("routine"),
            "rt_sandbox_worker_main",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noreturn")],
            [sym("call-void"), "rt_w2s_iso_set_rlimit", 4, 0],
            [sym("call-void"), "rt_w2s_iso_set_rlimit", 1, 0],
            [sym("call-void"), "rt_w2s_iso_set_rlimit", 6, 0],
            [sym("call-void"), "rt_w2s_iso_set_rlimit", 7, 4],
            [sym("call-void"), "rt_w2s_iso_set_rlimit", 0, 60],
            [sym("call-void"), "rt_w2s_iso_set_rlimit", 9, 536870912],
            [sym("call-void"), "rt_w2s_iso_prctl", 1, 9],
            [sym("call-void"), "rt_w2s_iso_prctl", 4, 0],
            [sym("call-void"), "rt_w2s_iso_prctl", 38, 1],
            [
                sym("let*"),
                [
                    [sym("bpf_buf"), sym("ptr"), [sym("alloca"), 512]],
                    [
                        sym("n_insns"),
                        sym("i64"),
                        [sym("call"), "rt_build_seccomp_bpf", sym("bpf_buf"), [sym("arch-id")]]
                    ],
                    [sym("prog"), sym("ptr"), [sym("alloca"), 16]]
                ],
                [sym("store"), sym("i16"), sym("prog"), 0, [sym("trunc"), sym("i16"), sym("n_insns")]],
                [sym("store"), sym("i64"), sym("prog"), 8, [sym("ptr->i64"), sym("bpf_buf")]],
                [
                    sym("if"),
                    [sym("!="), [sym("sys"), sym("seccomp"), 1, 0, [sym("ptr->i64"), sym("prog")]], 0],
                    [sym("sys-void"), sym("exit_group"), 123]
                ]
            ],
            [
                sym("let"),
                [[sym("ipc_buf"), sym("i64"), [sym("sys"), sym("mmap"), 0, 4198400, 3, 34, -1, 0]]],
                [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("ipc_buf"), 0], [sym("u>"), sym("ipc_buf"), -4096]],
                    [sym("sys-void"), sym("exit_group"), 1]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("call"), "rt_w2s_iso_read_exact", 0, [sym("+"), sym("ipc_buf"), 20], 4], 0],
                    [sym("sys-void"), sym("exit_group"), 1]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("req_len"),
                            sym("i64"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ipc_buf"), 20]], 0]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("req_len"), 1], [sym("u>"), sym("req_len"), 4194304]],
                        [sym("sys-void"), sym("exit_group"), 1]
                    ],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [sym("call"), "rt_w2s_iso_read_exact", 0, [sym("+"), sym("ipc_buf"), 24], sym("req_len")],
                            0
                        ],
                        [sym("sys-void"), sym("exit_group"), 1]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("ok_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                            [
                                sym("req"),
                                sym("val"),
                                [sym("call"), "rt_w2s_iso_decode_from", [sym("+"), sym("ipc_buf"), 24], sym("req_len"), sym("ok_i")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ok_i")], 0], 0],
                            [sym("sys-void"), sym("exit_group"), 1]
                        ],
                        [
                            sym("let"),
                            [[sym("rw"), sym("i64"), [sym("val->i64"), sym("req")]]],
                            [sym("if"), [sym("!="), [sym("and"), sym("rw"), 7], 5], [sym("sys-void"), sym("exit_group"), 1]],
                            [
                                sym("let"),
                                [[sym("rp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("rw"), 5]]]],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("rp"), 0], 248], 104],
                                        [sym("!="), [sym("load"), sym("i64"), sym("rp"), 8], 5]
                                    ],
                                    [sym("sys-void"), sym("exit_group"), 1]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("forms"), sym("val"), [sym("load"), sym("val"), sym("rp"), 16]],
                                        [sym("fn_name"), sym("val"), [sym("load"), sym("val"), sym("rp"), 24]],
                                        [sym("fn_args"), sym("val"), [sym("load"), sym("val"), sym("rp"), 32]],
                                        [sym("mem_v"), sym("val"), [sym("load"), sym("val"), sym("rp"), 40]],
                                        [sym("mem_v_orig"), sym("val"), sym("mem_v")],
                                        [sym("steps_v"), sym("val"), [sym("load"), sym("val"), sym("rp"), 48]],
                                        [sym("rep"), sym("val"), [None]],
                                        [sym("parse_err"), sym("i64"), 0]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("and"), [sym("val->i64"), sym("forms")], 7], 2],
                                        [
                                            sym("let"),
                                            [
                                                [sym("fo"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("forms")], 2]]],
                                                [sym("mw"), sym("i64"), [sym("val->i64"), sym("mem_v")]],
                                                [sym("sw"), sym("i64"), [sym("val->i64"), sym("steps_v")]]
                                            ],
                                            [
                                                sym("if"),
                                                [
                                                    sym("or"),
                                                    [sym("u>"), [sym("load"), sym("i64"), sym("fo"), 8], 1048576],
                                                    [sym("!="), [sym("and"), sym("mw"), 7], 0],
                                                    [sym("!="), [sym("and"), sym("sw"), 7], 0]
                                                ],
                                                [sym("sys-void"), sym("exit_group"), 1]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [sym("mb"), sym("i64"), [sym("sar"), sym("mw"), 3]],
                                                    [sym("ms"), sym("i64"), [sym("sar"), sym("sw"), 3]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("or"),
                                                        [sym("<"), sym("mb"), 1],
                                                        [sym(">"), sym("mb"), 67108864],
                                                        [sym("<"), sym("ms"), 1],
                                                        [sym(">"), sym("ms"), 1000000000]
                                                    ],
                                                    [sym("sys-void"), sym("exit_group"), 1]
                                                ],
                                                [
                                                    sym("let"),
                                                    [
                                                        [sym("pav"), sym("ptr"), [sym("alloca"), 8]],
                                                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                                        [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                                                        [sym("cur_hl"), sym("i64"), [sym("hl-get")]]
                                                    ],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("cur_hp")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0, sym("cur_hl")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416]], 0, 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 424]], 0, 0],
                                                    [
                                                        sym("let"),
                                                        [[sym("end_mb"), sym("i64"), [sym("+"), sym("cur_hp"), sym("mb")]]],
                                                        [
                                                            sym("if"),
                                                            [sym("and"), [sym("u>="), sym("end_mb"), sym("cur_hp")], [sym("u<"), sym("end_mb"), sym("cur_hl")]],
                                                            [sym("hl-set"), sym("end_mb")]
                                                        ]
                                                    ],
                                                    [sym("store"), sym("val"), sym("pav"), 0, sym("forms")],
                                                    [
                                                        sym("let"),
                                                        [
                                                            [
                                                                sym("pres"),
                                                                sym("val"),
                                                                [
                                                                    sym("call-rt"),
                                                                    "rt_jit_invoke_tramp",
                                                                    [sym("sym-addr"), "rt_parse_lisp"],
                                                                    1,
                                                                    [sym("ptr->i64"), sym("pav")],
                                                                    2,
                                                                    sym("ms"),
                                                                    sym("mb"),
                                                                    0
                                                                ]
                                                            ],
                                                            [
                                                                sym("orig_hl"),
                                                                sym("i64"),
                                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0]
                                                            ]
                                                        ],
                                                        [sym("if"), [sym("!="), sym("orig_hl"), 0], [sym("hl-set"), sym("orig_hl")]],
                                                        [
                                                            sym("let*"),
                                                            [
                                                                [sym("prp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("pres")], 5]]],
                                                                [sym("ptag"), sym("val"), [sym("load"), sym("val"), sym("prp"), 16]],
                                                                [sym("pval"), sym("val"), [sym("load"), sym("val"), sym("prp"), 24]],
                                                                [
                                                                    sym("ok_sym"),
                                                                    sym("val"),
                                                                    [
                                                                        sym("call"),
                                                                        "rt_intern_buf",
                                                                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_w2s_ok"]], 2], 16],
                                                                        2
                                                                    ]
                                                                ]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), [sym("val->i64"), sym("ptag")], [sym("val->i64"), sym("ok_sym")]],
                                                                [
                                                                    sym("let*"),
                                                                    [
                                                                        [
                                                                            sym("rem_ms"),
                                                                            sym("i64"),
                                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0]
                                                                        ],
                                                                        [
                                                                            sym("rem_m"),
                                                                            sym("i64"),
                                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                                                                        ],
                                                                        [
                                                                            sym("sbhp"),
                                                                            sym("i64"),
                                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                                                                        ],
                                                                        [
                                                                            sym("oom_f"),
                                                                            sym("i64"),
                                                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 424]], 0]
                                                                        ],
                                                                        [sym("cur_hp2"), sym("i64"), [sym("hp-get")]],
                                                                        [
                                                                            sym("cur_used"),
                                                                            sym("i64"),
                                                                            [sym("if"), [sym("u>"), sym("cur_hp2"), sym("sbhp")], [sym("-"), sym("cur_hp2"), sym("sbhp")], 0]
                                                                        ],
                                                                        [
                                                                            sym("rem_mb"),
                                                                            sym("i64"),
                                                                            [sym("if"), [sym("!="), sym("oom_f"), 0], 0, [sym("-"), sym("rem_m"), sym("cur_used")]]
                                                                        ]
                                                                    ],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("<="), sym("rem_mb"), 0],
                                                                        [
                                                                            sym("progn"),
                                                                            [sym("set!"), sym("rep"), [sym("call"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_msg_sb_mem"]]],
                                                                            [sym("set!"), sym("parse_err"), 1]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("<="), sym("rem_ms"), 0],
                                                                            [
                                                                                sym("progn"),
                                                                                [sym("set!"), sym("rep"), [sym("call"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_msg_sb_fuel"]]],
                                                                                [sym("set!"), sym("parse_err"), 1]
                                                                            ],
                                                                            [
                                                                                sym("progn"),
                                                                                [sym("set!"), sym("mem_v"), [sym("fix-word"), [sym("shl"), sym("rem_mb"), 3]]],
                                                                                [sym("set!"), sym("steps_v"), [sym("fix-word"), [sym("shl"), sym("rem_ms"), 3]]],
                                                                                [sym("set!"), sym("forms"), sym("pval")]
                                                                            ]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("progn"), [sym("set!"), sym("rep"), sym("pres")], [sym("set!"), sym("parse_err"), 1]]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("parse_err"), 0],
                                        [
                                            sym("let"),
                                            [[sym("sba"), sym("ptr"), [sym("alloca"), 48]]],
                                            [sym("storex"), sym("val"), sym("sba"), 0, 8, 0, sym("forms")],
                                            [sym("storex"), sym("val"), sym("sba"), 1, 8, 0, sym("fn_name")],
                                            [sym("storex"), sym("val"), sym("sba"), 2, 8, 0, sym("fn_args")],
                                            [sym("storex"), sym("val"), sym("sba"), 3, 8, 0, [sym("data"), "rt_d_w2s_iso_none"]],
                                            [sym("storex"), sym("val"), sym("sba"), 4, 8, 0, sym("mem_v")],
                                            [sym("storex"), sym("val"), sym("sba"), 5, 8, 0, sym("steps_v")],
                                            [sym("set!"), sym("rep"), [sym("call"), "rt_w2s_sb_common", 6, sym("sba"), 0]]
                                        ]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("mw_o"), sym("i64"), [sym("val->i64"), sym("mem_v_orig")]],
                                            [
                                                sym("mb_o"),
                                                sym("i64"),
                                                [sym("if"), [sym("=="), [sym("and"), sym("mw_o"), 7], 0], [sym("sar"), sym("mw_o"), 3], 4194304]
                                            ],
                                            [
                                                sym("rep_cap"),
                                                sym("i64"),
                                                [
                                                    sym("if"),
                                                    [sym("<"), sym("mb_o"), 4096],
                                                    4096,
                                                    [sym("if"), [sym(">"), sym("mb_o"), 4194304], 4194304, sym("mb_o")]
                                                ]
                                            ],
                                            [
                                                sym("rep_len"),
                                                sym("i64"),
                                                [sym("call"), "rt_w2s_iso_encode_into", sym("rep"), [sym("+"), sym("ipc_buf"), 24], sym("rep_cap")]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("or"), [sym("<="), sym("rep_len"), 0], [sym("u>"), sym("rep_len"), sym("rep_cap")]],
                                            [
                                                sym("let"),
                                                [[sym("er"), sym("val"), [sym("call"), "rt_w2s_iso_mk_err", [sym("data"), "rt_d_w2s_iso_rep_big"]]]],
                                                [
                                                    sym("set!"),
                                                    sym("rep_len"),
                                                    [sym("call"), "rt_w2s_iso_encode_into", sym("er"), [sym("+"), sym("ipc_buf"), 24], 4096]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("or"), [sym("<="), sym("rep_len"), 0], [sym("u>"), sym("rep_len"), 4096]],
                                                    [sym("sys-void"), sym("exit_group"), 1]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("ipc_buf"), 20]],
                                            0,
                                            [sym("trunc"), sym("i32"), sym("rep_len")]
                                        ],
                                        [
                                            sym("call-void"),
                                            "rt_w2s_iso_write_all_chk",
                                            1,
                                            [sym("+"), sym("ipc_buf"), 20],
                                            [sym("+"), sym("rep_len"), 4]
                                        ],
                                        [sym("sys-void"), sym("exit_group"), 0],
                                        [sym("ret")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Returns the Wave 2 Sandbox region cache (rt_w2s_jit_acquire / rt_w2s_jit_release) and the JIT-unit constant
# freeze hooks (rt_w2s_freeze_chain_roots, rt_w2s_freeze_chain_gc, rt_w2s_cli_freeze, rt_w2s_jit_init_freeze).
def xa_air_rt_w2s_pool_routines():
    return [
        [
            sym("routine"),
            "rt_w2s_jit_acquire",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("static"),
                    [
                        sym("let"),
                        [[sym("cells"), sym("i64"), [sym("call"), "rt_w2s_jit_cache_cells"]], [sym("i"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 2],
                            [
                                sym("let*"),
                                [
                                    [sym("sp"), sym("i64"), [sym("+"), sym("cells"), [sym("+"), 24, [sym("shl"), sym("i"), 3]]]],
                                    [sym("r"), sym("i64"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("r"), 0],
                                    [
                                        sym("let-mv"),
                                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                        [sym("cas"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0, sym("r"), 0],
                                        [sym("if"), sym("ok"), [sym("ret"), sym("r")]]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [sym("tailcall"), "rt_w2s_jit_mmap"]
                    ]
                ],
                [sym("portable"), [sym("tailcall"), "rt_w2s_jit_mmap"]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jit_release",
            [[sym("base"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("static"),
                    [
                        sym("let"),
                        [[sym("ext"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("base")], 33554344]]],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("u>"), sym("ext"), 1048576],
                                [
                                    sym("and"),
                                    [sym("!="), sym("ext"), 0],
                                    [sym("<"), [sym("sys"), sym("mprotect"), sym("base"), sym("ext"), 3], 0]
                                ]
                            ],
                            [sym("progn"), [sym("sys-void"), sym("munmap"), sym("base"), 33554432], [sym("ret")]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("ext"), 0],
                            [sym("memset"), [sym("i64->ptr"), sym("base")], 0, sym("ext")]
                        ],
                        [sym("memset"), [sym("i64->ptr"), [sym("+"), sym("base"), 33554344]], 0, 88],
                        [
                            sym("let"),
                            [[sym("cells"), sym("i64"), [sym("call"), "rt_w2s_jit_cache_cells"]], [sym("i"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), 2],
                                [
                                    sym("let-mv"),
                                    [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                    [
                                        sym("cas"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("cells"), [sym("+"), 24, [sym("shl"), sym("i"), 3]]]],
                                        0,
                                        0,
                                        sym("base")
                                    ],
                                    [sym("if"), sym("ok"), [sym("ret")]]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ],
                        [sym("sys-void"), sym("munmap"), sym("base"), 33554432]
                    ]
                ],
                [sym("portable"), [sym("sys-void"), sym("munmap"), sym("base"), 33554432]]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_freeze_chain_roots",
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
                    ],
                    [sym("changed"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("node"), 0],
                    [
                        sym("let"),
                        [
                            [
                                sym("cur"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554408]], 0]
                            ],
                            [
                                sym("hi"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554416]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("cur"), 0],
                            [
                                sym("while"),
                                [sym("u<"), sym("cur"), sym("hi")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("v"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                        [sym("fv"), sym("i64"), [sym("call"), "rt_w1s_freeze_val", sym("v")]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("fv"), sym("v")],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("fv")],
                                            [sym("set!"), sym("changed"), 1]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 8]]
                            ]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("node"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554424]], 0]
                    ]
                ],
                [sym("ret"), sym("changed")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_freeze_chain_gc",
            None,
            sym("->"),
            [sym("i64")],
            [
                sym("let*"),
                [
                    [sym("sb"), sym("i64"), [sym("call"), "rt_w2s_freeze_enter"]],
                    [sym("gc"), sym("i64"), [sym("call"), "rt_w2s_freeze_chain_roots"]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("gc"), 0],
                    [sym("progn"), [sym("tc-store"), sym("is-major"), 1], [sym("call-void"), "rt_gc_entry"]]
                ],
                [sym("call-void"), "rt_w2s_freeze_leave", sym("sb"), sym("gc")],
                [sym("ret"), sym("gc")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_cli_freeze",
            [[sym("late"), sym("i64")]],
            sym("->"),
            None,
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0],
                    0
                ],
                [sym("ret")]
            ],
            [
                sym("let"),
                [
                    [
                        sym("node"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 400]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("node"), 0], [sym("ret")]],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("node"), 33554352]], 0], 2],
                    [sym("ret")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("sb"), sym("i64"), [sym("call"), "rt_w2s_freeze_enter"]],
                        [sym("moved"), sym("i64"), [sym("call"), "rt_w2s_freeze_chain_roots"]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("moved"), 0], [sym("!="), sym("late"), 0]],
                        [sym("progn"), [sym("tc-store"), sym("is-major"), 1], [sym("call-void"), "rt_gc_entry"]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("moved"), 0], [sym("=="), sym("late"), 0]],
                        [sym("call-void"), "rt_w1s_fwd_all_roots"]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w2s_freeze_leave",
                        sym("sb"),
                        [sym("if"), [sym("=="), sym("late"), 0], 0, sym("moved")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_jit_init_freeze",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w2s_cli_freeze", 0]
        ],
        [
            sym("routine"),
            "rt_w2s_freeze_enter",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
                [sym("if"), [sym("=="), sym("sb"), 0], [sym("ret"), 0]],
                [
                    sym("let"),
                    [[sym("slim"), sym("i64"), [sym("tc-load"), sym("stack-limit")]]],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("slim"), 0],
                            [sym("u<="), [sym("-"), [sym("fp-get")], 16384], sym("slim")]
                        ],
                        [sym("call-void"), "rt_sb_stack_err"]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sb"), 2],
                    [
                        sym("let*"),
                        [
                            [sym("tc_p"), sym("ptr"), [sym("i64->ptr"), [sym("tc-load"), sym("base")]]],
                            [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                            [sym("sbhp"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 408]],
                            [
                                sym("used"),
                                sym("i64"),
                                [sym("if"), [sym("u>"), sym("cur_hp"), sym("sbhp")], [sym("-"), sym("cur_hp"), sym("sbhp")], 0]
                            ],
                            [sym("mlft"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 336]]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("tc_p"),
                            336,
                            [sym("if"), [sym("u>"), sym("used"), sym("mlft")], 0, [sym("-"), sym("mlft"), sym("used")]]
                        ],
                        [sym("store"), sym("i64"), sym("tc_p"), 408, sym("cur_hp")],
                        [sym("store"), sym("i64"), sym("tc_p"), 416, sym("cur_hp")]
                    ]
                ],
                [sym("tc-store"), sym("sandbox"), 0],
                [sym("ret"), sym("sb")]
            ]
        ],
        [
            sym("routine"),
            "rt_w2s_freeze_leave",
            [[sym("sb"), sym("i64")], [sym("gc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), sym("sb"), 0], [sym("ret")]],
            [
                sym("if"),
                [sym("and"), [sym("=="), sym("sb"), 2], [sym("!="), sym("gc"), 0]],
                [
                    sym("let*"),
                    [
                        [sym("tc_p"), sym("ptr"), [sym("i64->ptr"), [sym("tc-load"), sym("base")]]],
                        [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                        [sym("cur_hl"), sym("i64"), [sym("hl-get")]],
                        [sym("mlft"), sym("i64"), [sym("load"), sym("i64"), sym("tc_p"), 336]]
                    ],
                    [sym("store"), sym("i64"), sym("tc_p"), 368, sym("cur_hl")],
                    [sym("store"), sym("i64"), sym("tc_p"), 408, sym("cur_hp")],
                    [sym("store"), sym("i64"), sym("tc_p"), 416, sym("cur_hp")],
                    [
                        sym("if"),
                        [sym("u<"), sym("mlft"), [sym("-"), sym("cur_hl"), sym("cur_hp")]],
                        [sym("hl-set"), [sym("+"), sym("cur_hp"), sym("mlft")]]
                    ]
                ]
            ],
            [sym("tc-store"), sym("sandbox"), sym("sb")]
        ]
    ]

# Public export concatenating all Wave 2 Sandbox Alien-S v2 routine groups for AIR runtime assembly.
def xa_air_rt_w2s_routines():
    return xa_air_rt_w2s_concat_rev(reverse(
        [
            xa_air_rt_w2s_guard_routines(),
            xa_air_rt_w2s_jit_helpers(),
            xa_air_rt_w2s_jev_routines(),
            xa_air_rt_w2s_sb_routines(),
            xa_air_rt_w2s_iso_codec_routines(),
            xa_air_rt_w2s_iso_routines(),
            xa_air_rt_w2s_pool_routines()
        ]
    ), None)

