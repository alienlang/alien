# [Alien pure view (python) | 16 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)

# Tail-recursively reverse-prepend elements of rxs onto acc.
# local
def xa_acr_dio_rev_prepend(rxs, acc):
    if (rxs is None):
        return acc
    else:
        return xa_acr_dio_rev_prepend(tail(rxs), cons(head(rxs), acc))

# Tail-recursively fold a list of form groups into a single reversed accumulator.
# local
def xa_acr_dio_concat_rev(groups, acc):
    if (groups is None):
        return acc
    else:
        return xa_acr_dio_concat_rev(tail(groups), xa_acr_dio_rev_prepend(head(groups), acc))

# Flatten a list of Alien-S v2 form groups preserving declaration order.
# local
def xa_acr_dio_concat(groups):
    return reverse(xa_acr_dio_concat_rev(groups, None))

# Emit forward normalized x86-64 .data IR for dirty I/O pool state and 8 FS closures.
def xa_acr_dio_data_ir():
    return reverse(
        (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                (
                                                    lambda __th_6:
                                                        (
                                                            lambda __th_7:
                                                                (
                                                                    lambda __th_8:
                                                                        xa_rt_data_bclo("rt_acr_clo_io_sys_unlink", "rt_acr_io_sys_unlink", 1, __th_8)
                                                                )(xa_rt_data_bclo("rt_acr_clo_io_sys_rename", "rt_acr_io_sys_rename", 2, __th_7))
                                                        )(xa_rt_data_bclo("rt_acr_clo_io_sys_mkdir", "rt_acr_io_sys_mkdir", 1, __th_6))
                                                )(xa_rt_data_bclo("rt_acr_clo_io_sys_stat", "rt_acr_io_sys_stat", 1, __th_5))
                                        )(xa_rt_data_bclo("rt_acr_clo_io_bytes_write_file", "rt_acr_io_bytes_write_file", 3, __th_4))
                                )(xa_rt_data_bclo("rt_acr_clo_io_append_file", "rt_acr_io_append_file", 2, __th_3))
                        )(xa_rt_data_bclo("rt_acr_clo_io_write_file", "rt_acr_io_write_file", 2, __th_2))
                )(xa_rt_data_bclo("rt_acr_clo_io_read_file", "rt_acr_io_read_file", 1, __th_1))
        )(xa_asm(
                None,
                align8(),
                label("acr_dio_inited"),
                quad_data(0),
                label("acr_dio_init_lock"),
                quad_data(0),
                label("acr_dio_nworkers"),
                quad_data(0),
                label("acr_dio_q_lock"),
                quad_data(0),
                label("acr_dio_q_head"),
                quad_data(0),
                label("acr_dio_q_tail"),
                quad_data(0),
                label("acr_dio_q_futex"),
                quad_data(0)
            ))
    )

# Return the exact list of static .data labels defined by xa-acr-dio-data-ir.
def xa_acr_dio_data_labels():
    return [
        "acr_dio_inited",
        "acr_dio_init_lock",
        "acr_dio_nworkers",
        "acr_dio_q_lock",
        "acr_dio_q_head",
        "acr_dio_q_tail",
        "acr_dio_q_futex",
        "rt_acr_clo_io_read_file",
        "rt_acr_clo_io_write_file",
        "rt_acr_clo_io_append_file",
        "rt_acr_clo_io_bytes_write_file",
        "rt_acr_clo_io_sys_stat",
        "rt_acr_clo_io_sys_mkdir",
        "rt_acr_clo_io_sys_rename",
        "rt_acr_clo_io_sys_unlink"
    ]

# Return the exact quad-label relocation targets referenced by xa-acr-dio-data-ir.
def xa_acr_dio_reloc_targets():
    return [
        "rt_acr_io_read_file",
        "rt_acr_io_write_file",
        "rt_acr_io_append_file",
        "rt_acr_io_bytes_write_file",
        "rt_acr_io_sys_stat",
        "rt_acr_io_sys_mkdir",
        "rt_acr_io_sys_rename",
        "rt_acr_io_sys_unlink"
    ]

# Emit forward normalized x86-64 ASM IR for raw Linux epoll and eventfd2 syscalls.
# Linux x86-64 numbers: epoll_create1=291, epoll_ctl=233, epoll_wait=232, eventfd2=290.
def xa_acr_dio_asm_ir():
    return reverse(
        xa_asm(
            None,
            label("rt_acr_sys_epoll_create1"),
            mov_ri(0, 291),
            syscall(),
            ret(),
            label("rt_acr_sys_epoll_ctl"),
            mov_rr(10, 1),
            mov_ri(0, 233),
            syscall(),
            ret(),
            label("rt_acr_sys_epoll_wait"),
            mov_rr(10, 1),
            mov_ri(0, 232),
            syscall(),
            ret(),
            label("rt_acr_sys_eventfd2"),
            mov_ri(0, 290),
            syscall(),
            ret()
        )
    )

# Declare handwritten ASM root signatures checked by xa-acr-c-check-asm-calls.
def xa_acr_dio_asm_roots():
    return [
        ["rt_acr_sys_epoll_create1", ["i64"], ["i64"]],
        ["rt_acr_sys_epoll_ctl", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_epoll_wait", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_sys_eventfd2", ["i64", "i64"], ["i64"]]
    ]

# Return static AIR (data ...) forms for dirty I/O env key, empty string, and errors.
# local
def xa_acr_dio_data_forms():
    return [
        [sym("data"), "acr_d_env_dirty_workers", "raw", "ALIEN_ACR_DIRTY_WORKERS="],
        [sym("data"), "acr_d_dio_empty", "string", ""],
        [sym("data"), "acr_d_msg_dio_init_err", "string", "ACR dirty I/O pool initialization error\n"]
    ]

# Return Alien-S v2 routines for detached off-heap buffer helpers and dirty worker pool.
# local
def xa_acr_dio_pool_routines():
    return [
        [
            sym("routine"),
            "rt_acr_dio_memcpy",
            [[sym("dst"), sym("i64")], [sym("src"), sym("i64")], [sym("n"), sym("i64")]],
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
                        sym("store"),
                        sym("i8"),
                        [sym("i64->ptr"), sym("dst")],
                        sym("i"),
                        [sym("load"), sym("i8"), [sym("i64->ptr"), sym("src")], sym("i")]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_detach_cstr",
            [[sym("src"), sym("i64")], [sym("slen"), sym("i64")], [sym("stack_buf"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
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
                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("src")], sym("k")]],
                            0
                        ],
                        [sym("ret"), 0, 0]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                ]
            ],
            [
                sym("if"),
                [sym("<"), sym("slen"), 4096],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_acr_dio_memcpy", sym("stack_buf"), sym("src"), sym("slen")],
                    [
                        sym("store"),
                        sym("i8"),
                        [sym("i64->ptr"), sym("stack_buf")],
                        sym("slen"),
                        [sym("trunc"), sym("i8"), 0]
                    ],
                    [sym("ret"), sym("stack_buf"), 0]
                ],
                [
                    sym("let*"),
                    [
                        [sym("cap"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), sym("slen"), 1], 4095], -4096]],
                        [sym("buf"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("buf"), 0], [sym("u>"), sym("buf"), -4096]],
                        [sym("ret"), 0, 0]
                    ],
                    [sym("call-void"), "rt_acr_dio_memcpy", sym("buf"), sym("src"), sym("slen")],
                    [sym("store"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("slen"), [sym("trunc"), sym("i8"), 0]],
                    [sym("ret"), sym("buf"), sym("cap")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_detach_bytes",
            [[sym("src"), sym("i64")], [sym("dlen"), sym("i64")], [sym("stack_buf"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("<="), sym("dlen"), 4096],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_acr_dio_memcpy", sym("stack_buf"), sym("src"), sym("dlen")],
                    [sym("ret"), sym("stack_buf"), 0]
                ],
                [
                    sym("let*"),
                    [
                        [sym("cap"), sym("i64"), [sym("and"), [sym("+"), sym("dlen"), 4095], -4096]],
                        [sym("buf"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("buf"), 0], [sym("u>"), sym("buf"), -4096]],
                        [sym("ret"), 0, 0]
                    ],
                    [sym("call-void"), "rt_acr_dio_memcpy", sym("buf"), sym("src"), sym("dlen")],
                    [sym("ret"), sym("buf"), sym("cap")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_free_buf",
            [[sym("buf"), sym("i64")], [sym("cap"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("and"), [sym("!="), sym("buf"), 0], [sym(">"), sym("cap"), 0]],
                [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_read_stream",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64"), sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("cap"), sym("i64"), 4096],
                    [sym("buf"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]],
                    [sym("off"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("buf"), 0], [sym("u>"), sym("buf"), -4096]],
                    [sym("ret"), 0, 0, 0, 1]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("if"),
                        [sym("=="), sym("off"), sym("cap")],
                        [
                            sym("let*"),
                            [[sym("ncap"), sym("i64"), [sym("*"), sym("cap"), 2]]],
                            [
                                sym("if"),
                                [sym("u>"), sym("ncap"), 268435456],
                                [sym("progn"), [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")], [sym("ret"), 0, 0, 0, 1]]
                            ],
                            [
                                sym("let"),
                                [[sym("nbuf"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("ncap"), 3, 34, -1, 0]]],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<="), sym("nbuf"), 0], [sym("u>"), sym("nbuf"), -4096]],
                                    [sym("progn"), [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")], [sym("ret"), 0, 0, 0, 1]]
                                ],
                                [sym("call-void"), "rt_acr_dio_memcpy", sym("nbuf"), sym("buf"), sym("off")],
                                [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                [sym("set!"), sym("buf"), sym("nbuf")],
                                [sym("set!"), sym("cap"), sym("ncap")]
                            ]
                        ]
                    ],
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
                                    [sym("-"), sym("cap"), sym("off")]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                        [
                            sym("if"),
                            [sym("<"), sym("rc"), 0],
                            [sym("progn"), [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")], [sym("ret"), 0, 0, 0, 1]]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                [sym("ret"), sym("buf"), sym("off"), sym("cap"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_stat_at",
            [
                [sym("dirfd"), sym("i64")],
                [sym("cpath"), sym("i64")],
                [sym("stx_flags"), sym("i64")],
                [sym("fstat_flags"), sym("i64")],
                [sym("out_i"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("buf"), sym("ptr"), [sym("alloca"), 256]]],
                [sym("memset"), sym("buf"), 0, 256],
                [
                    sym("let"),
                    [
                        [
                            sym("rc"),
                            sym("i64"),
                            [
                                sym("sys"),
                                sym("statx"),
                                sym("dirfd"),
                                sym("cpath"),
                                sym("stx_flags"),
                                2047,
                                [sym("ptr->i64"), sym("buf")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("rc"), 0],
                        [
                            sym("progn"),
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("out_i")],
                                0,
                                [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("buf"), 28]], 65535]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("out_i")],
                                8,
                                [sym("load"), sym("i64"), sym("buf"), 40]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("out_i")],
                                16,
                                [sym("load"), sym("i64"), sym("buf"), 112]
                            ],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("rc"), -38], [sym("=="), sym("rc"), -1]],
                        [
                            sym("progn"),
                            [sym("memset"), sym("buf"), 0, 256],
                            [
                                sym("set!"),
                                sym("rc"),
                                [
                                    sym("sys"),
                                    sym("newfstatat"),
                                    sym("dirfd"),
                                    sym("cpath"),
                                    [sym("ptr->i64"), sym("buf")],
                                    sym("fstat_flags")
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("rc"), 0],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("mode"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("arch-id")], 0],
                                                [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 24]], 4294967295],
                                                [sym("and"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("buf"), 16]], 4294967295]
                                            ]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out_i")], 0, sym("mode")],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("out_i")],
                                        8,
                                        [sym("load"), sym("i64"), sym("buf"), 48]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("out_i")],
                                        16,
                                        [sym("load"), sym("i64"), sym("buf"), 88]
                                    ],
                                    [sym("ret"), 0]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret"), sym("rc")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_stat_fd",
            [[sym("fd"), sym("i64")], [sym("out_i"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("emp_c"),
                        sym("i64"),
                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "acr_d_dio_empty"]], 2], 16]
                    ]
                ],
                [sym("tailcall"), "rt_acr_dio_stat_at", sym("fd"), sym("emp_c"), 4096, 4096, sym("out_i")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_stat_path",
            [[sym("cpath"), sym("i64")], [sym("out_i"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_acr_dio_stat_at", -100, sym("cpath"), 2048, 0, sym("out_i")]
        ],
        [
            sym("routine"),
            "rt_acr_dio_exec_job",
            [[sym("job"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("op"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 16]],
                    [sym("arg0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24]],
                    [sym("arg1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32]],
                    [sym("arg2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40]],
                    [sym("arg3"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48]],
                    [sym("nofollow"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0], 131072, 32768]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 1],
                    [
                        sym("let*"),
                        [
                            [sym("sb"), sym("i64"), sym("arg3")],
                            [
                                sym("oflags"),
                                sym("i64"),
                                [sym("or"), 524288, [sym("if"), [sym("=="), sym("sb"), 2], sym("nofollow"), 0]]
                            ],
                            [sym("fd"), sym("i64"), [sym("sys"), sym("openat"), -100, sym("arg0"), sym("oflags"), 0]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("fd"), 0],
                            [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1], [sym("ret")]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48]]],
                                [sym("src"), sym("i64"), [sym("call"), "rt_acr_dio_stat_fd", sym("fd"), sym("st_i")]],
                                [
                                    sym("mode"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("<"), sym("src"), 0],
                                        0,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0]
                                    ]
                                ],
                                [
                                    sym("fsize"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("<"), sym("src"), 0],
                                        0,
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 8]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("or"), [sym("<"), sym("src"), 0], [sym("=="), [sym("and"), sym("mode"), 61440], 16384]],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("close"), sym("fd")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                    [sym("ret")]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("and"), sym("mode"), 61440], 32768],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("sb"), 2],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("close"), sym("fd")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                            [sym("ret")]
                                        ]
                                    ],
                                    [
                                        sym("let-mv"),
                                        [[sym("b"), sym("i64")], [sym("n"), sym("i64")], [sym("c"), sym("i64")], [sym("e"), sym("i64")]],
                                        [sym("call"), "rt_acr_dio_read_stream", sym("fd")],
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("b")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, sym("n")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, sym("c")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, sym("e")],
                                        [sym("ret")]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("fsize"), 0],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("sb"), 2],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("close"), sym("fd")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                                            [sym("ret")]
                                        ]
                                    ],
                                    [
                                        sym("let-mv"),
                                        [[sym("b"), sym("i64")], [sym("n"), sym("i64")], [sym("c"), sym("i64")], [sym("e"), sym("i64")]],
                                        [sym("call"), "rt_acr_dio_read_stream", sym("fd")],
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("b")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, sym("n")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, sym("c")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, sym("e")],
                                        [sym("ret")]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("u>"), sym("fsize"), 268435456],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("close"), sym("fd")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                    [sym("ret")]
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("cap"), sym("i64"), [sym("and"), [sym("+"), sym("fsize"), 4095], -4096]],
                                    [sym("buf"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<="), sym("buf"), 0], [sym("u>"), sym("buf"), -4096]],
                                    [
                                        sym("progn"),
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                        [sym("ret")]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("off"), sym("i64"), 0]],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("off"), sym("fsize")],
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
                                                        [sym("-"), sym("fsize"), sym("off")]
                                                    ]
                                                ]
                                            ],
                                            [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                            [
                                                sym("if"),
                                                [sym("<"), sym("rc"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                                    [sym("sys-void"), sym("close"), sym("fd")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                                    [sym("ret")]
                                                ]
                                            ],
                                            [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                                            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                                        ]
                                    ],
                                    [sym("sys-void"), sym("close"), sym("fd")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("buf")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, sym("off")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, sym("cap")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                                    [sym("ret")]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 2], [sym("=="), sym("op"), 3]],
                    [
                        sym("let*"),
                        [
                            [sym("sb"), sym("i64"), sym("arg3")],
                            [sym("base_fl"), sym("i64"), [sym("if"), [sym("=="), sym("op"), 2], 524865, 525377]],
                            [
                                sym("oflags"),
                                sym("i64"),
                                [
                                    sym("or"),
                                    sym("base_fl"),
                                    [sym("if"), [sym("or"), [sym("=="), sym("op"), 3], [sym("=="), sym("sb"), 2]], sym("nofollow"), 0]
                                ]
                            ],
                            [sym("fd"), sym("i64"), [sym("sys"), sym("openat"), -100, sym("arg0"), sym("oflags"), 420]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("fd"), 0],
                            [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1], [sym("ret")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sb"), 2],
                            [
                                sym("let*"),
                                [
                                    [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48]]],
                                    [sym("src"), sym("i64"), [sym("call"), "rt_acr_dio_stat_fd", sym("fd"), sym("st_i")]],
                                    [
                                        sym("mode"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("<"), sym("src"), 0],
                                            0,
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<"), sym("src"), 0], [sym("!="), [sym("and"), sym("mode"), 61440], 32768]],
                                    [
                                        sym("progn"),
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                        [sym("ret")]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("wrc"), sym("i64"), [sym("call"), "rt_w1s_write_all_chk", sym("fd"), sym("arg1"), sym("arg2")]]],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("job")],
                                88,
                                [sym("if"), [sym("<"), sym("wrc"), 0], 1, 0]
                            ],
                            [sym("ret")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 4],
                    [
                        sym("let*"),
                        [
                            [sym("m"), sym("i64"), [sym("and"), sym("arg3"), 4095]],
                            [sym("sb"), sym("i64"), [sym("sar"), sym("arg3"), 16]],
                            [
                                sym("oflags"),
                                sym("i64"),
                                [sym("or"), 524865, [sym("if"), [sym("=="), sym("sb"), 2], sym("nofollow"), 0]]
                            ],
                            [sym("fd"), sym("i64"), [sym("sys"), sym("openat"), -100, sym("arg0"), sym("oflags"), sym("m")]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("fd"), 0],
                            [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1], [sym("ret")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sb"), 2],
                            [
                                sym("let*"),
                                [
                                    [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48]]],
                                    [sym("src"), sym("i64"), [sym("call"), "rt_acr_dio_stat_fd", sym("fd"), sym("st_i")]],
                                    [
                                        sym("st_mode"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("<"), sym("src"), 0],
                                            0,
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<"), sym("src"), 0], [sym("!="), [sym("and"), sym("st_mode"), 61440], 32768]],
                                    [
                                        sym("progn"),
                                        [sym("sys-void"), sym("close"), sym("fd")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                        [sym("ret")]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("off"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("<"), sym("off"), sym("arg2")],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("rc"),
                                            sym("i64"),
                                            [
                                                sym("sys"),
                                                sym("write"),
                                                sym("fd"),
                                                [sym("+"), sym("arg1"), sym("off")],
                                                [sym("-"), sym("arg2"), sym("off")]
                                            ]
                                        ]
                                    ],
                                    [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                    [
                                        sym("if"),
                                        [sym("<="), sym("rc"), 0],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("close"), sym("fd")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                            [sym("ret")]
                                        ]
                                    ],
                                    [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                                ]
                            ],
                            [sym("sys-void"), sym("fchmod"), sym("fd"), sym("m")],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                            [sym("ret")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 5],
                    [
                        sym("let*"),
                        [
                            [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48]]],
                            [sym("rc"), sym("i64"), [sym("call"), "rt_acr_dio_stat_path", sym("arg0"), sym("st_i")]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("rc")],
                        [
                            sym("if"),
                            [sym(">="), sym("rc"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("job")],
                                    64,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("job")],
                                    72,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 8]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("job")],
                                    80,
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 16]
                                ]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 6],
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("sys"), sym("mkdirat"), -100, sym("arg0"), 493]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("rc")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 7],
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("sys"), sym("renameat"), -100, sym("arg0"), -100, sym("arg1")]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("rc")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 8],
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("sys"), sym("unlinkat"), -100, sym("arg0"), 0]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("rc")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 9],
                    [
                        sym("let"),
                        [[sym("epfd"), sym("i64"), [sym("call"), "rt_acr_sys_epoll_create1", 524288]]],
                        [
                            sym("if"),
                            [sym("<"), sym("epfd"), 0],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("epfd")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, sym("epfd")],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("evfd"), sym("i64"), [sym("call"), "rt_acr_sys_eventfd2", 0, 526336]],
                                [sym("ev_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                [sym("out_ev_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
                            ],
                            [
                                sym("if"),
                                [sym(">="), sym("evfd"), 0],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i32"), [sym("i64->ptr"), sym("ev_i")], 0, [sym("trunc"), sym("i32"), 1]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ev_i")], 4, sym("evfd")],
                                    [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1, sym("evfd"), sym("ev_i")]
                                ]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("ev_i")],
                                0,
                                [sym("trunc"), sym("i32"), sym("arg1")]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ev_i")], 4, sym("arg0")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("ctl_rc"),
                                        sym("i64"),
                                        [sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1, sym("arg0"), sym("ev_i")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), sym("ctl_rc"), 0],
                                    [
                                        sym("progn"),
                                        [sym("if"), [sym(">="), sym("evfd"), 0], [sym("sys-void"), sym("close"), sym("evfd")]],
                                        [sym("sys-void"), sym("close"), sym("epfd")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("ctl_rc")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, sym("ctl_rc")],
                                        [sym("ret")]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("rc"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("=="), 1, 1],
                                    [
                                        sym("set!"),
                                        sym("rc"),
                                        [sym("call"), "rt_acr_sys_epoll_wait", sym("epfd"), sym("out_ev_i"), 1, sym("arg2")]
                                    ],
                                    [sym("if"), [sym("!="), sym("rc"), -4], [sym("break")]]
                                ],
                                [sym("if"), [sym(">="), sym("evfd"), 0], [sym("sys-void"), sym("close"), sym("evfd")]],
                                [sym("sys-void"), sym("close"), sym("epfd")],
                                [
                                    sym("if"),
                                    [sym(">"), sym("rc"), 0],
                                    [
                                        sym("progn"),
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("job")],
                                            56,
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("out_ev_i")], 0]]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("rc")],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("job")],
                                            88,
                                            [sym("if"), [sym("<"), sym("rc"), 0], sym("rc"), 0]
                                        ]
                                    ]
                                ],
                                [sym("ret")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_worker_entry",
            [[sym("wid"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("qlk"), sym("i64"), [sym("sym-addr"), "acr_dio_q_lock"]],
                    [sym("qhd"), sym("i64"), [sym("sym-addr"), "acr_dio_q_head"]],
                    [sym("qtl"), sym("i64"), [sym("sym-addr"), "acr_dio_q_tail"]],
                    [sym("qft"), sym("i64"), [sym("sym-addr"), "acr_dio_q_futex"]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [[sym("job"), sym("i64"), 0], [sym("seq"), sym("i64"), 0]],
                        [sym("call-void"), "rt_spin_lock", sym("qlk")],
                        [sym("set!"), sym("job"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0]],
                        [
                            sym("if"),
                            [sym("!="), sym("job"), 0],
                            [
                                sym("let"),
                                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 0]]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 0, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0, sym("nxt")],
                                [
                                    sym("if"),
                                    [sym("=="), sym("nxt"), 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0, 0]
                                ]
                            ],
                            [sym("set!"), sym("seq"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qft")], 0]]
                        ],
                        [sym("call-void"), "rt_spin_unlock", sym("qlk")],
                        [
                            sym("if"),
                            [sym("=="), sym("job"), 0],
                            [
                                sym("progn"),
                                [sym("sys-void"), sym("futex"), sym("qft"), 128, sym("seq"), 0, 0, 0],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 8]]],
                            [sym("call-void"), "rt_acr_dio_exec_job", sym("job")],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("act")],
                                200,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("act")],
                                208,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88]
                            ],
                            [sym("call-void"), "rt_acr_wake_from_io", sym("act")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_ensure",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_inited"]], 0],
                    0
                ],
                [sym("ret")]
            ],
            [sym("call-void"), "rt_w2p_enter_multicore"],
            [
                sym("let"),
                [[sym("lk"), sym("i64"), [sym("sym-addr"), "acr_dio_init_lock"]]],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_inited"]], 0],
                        0
                    ],
                    [sym("progn"), [sym("call-void"), "rt_spin_unlock", sym("lk")], [sym("ret")]]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("nw"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                [sym("val->i64"), [sym("data"), "acr_d_env_dirty_workers"]],
                                24,
                                2,
                                1,
                                16
                            ]
                        ],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_nworkers"]],
                        0,
                        sym("nw")
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("nw")],
                        [
                            sym("let"),
                            [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0, 524288, 3, 34, -1, 0]]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("stk"), 0], [sym("u>"), sym("stk"), -4096]],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_dio_init_err"]],
                                    [sym("ret")]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("<"), [sym("sys"), sym("mprotect"), sym("stk"), 4096, 0], 0],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("munmap"), sym("stk"), 524288],
                                    [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_dio_init_err"]],
                                    [sym("ret")]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("tc"),
                                        sym("i64"),
                                        [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, [sym("+"), sym("stk"), 65536], 0, 0, 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("tc"), 0],
                                    [
                                        sym("progn"),
                                        [sym("sys-void"), sym("munmap"), sym("stk"), 524288],
                                        [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_dio_init_err"]],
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
                                                [sym("sym-addr"), "rt_acr_dio_worker_entry"],
                                                sym("i"),
                                                [sym("+"), sym("stk"), 524272],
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
                                            [sym("sys-void"), sym("munmap"), sym("stk"), 524288],
                                            [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_dio_init_err"]],
                                            [sym("ret")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_inited"]], 0, 1],
                    [sym("call-void"), "rt_spin_unlock", sym("lk")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_submit_and_wait",
            [[sym("act"), sym("i64")], [sym("job"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_acr_dio_ensure"],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 0, 0],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 8, sym("act")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216, 0],
            [
                sym("let"),
                [
                    [sym("qlk"), sym("i64"), [sym("sym-addr"), "acr_dio_q_lock"]],
                    [sym("qhd"), sym("i64"), [sym("sym-addr"), "acr_dio_q_head"]],
                    [sym("qtl"), sym("i64"), [sym("sym-addr"), "acr_dio_q_tail"]],
                    [sym("qft"), sym("i64"), [sym("sym-addr"), "acr_dio_q_futex"]]
                ],
                [sym("call-void"), "rt_spin_lock", sym("qlk")],
                [
                    sym("let"),
                    [[sym("tl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0]]],
                    [
                        sym("if"),
                        [sym("=="), sym("tl"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0, sym("job")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0, sym("job")]
                        ],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tl")], 0, sym("job")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0, sym("job")]
                        ]
                    ]
                ],
                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("qft")], 0, 1],
                [sym("call-void"), "rt_spin_unlock", sym("qlk")],
                [sym("sys-void"), sym("futex"), sym("qft"), 129, 1, 0, 0, 0]
            ],
            [sym("call-void"), "rt_acr_park_wait_io", sym("act")]
        ]
    ]

# Return Alien-S v2 routines for epoll_wait_fd and the 8 nonblocking dirty-pool FS builtins.
# local
def xa_acr_dio_abi_routines():
    return [
        [
            sym("routine"),
            "rt_acr_epoll_wait_fd",
            [[sym("fd_i64"), sym("i64")], [sym("events_i64"), sym("i64")], [sym("timeout_ms_i64"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]],
                    [
                        sym("tmo"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("timeout_ms_i64"), 0], [sym(">"), sym("timeout_ms_i64"), 60000]],
                            60000,
                            sym("timeout_ms_i64")
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 9],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("fd_i64")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, sym("events_i64")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, sym("tmo")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, 0],
                [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_io_read_file",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 2],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let*"),
                [
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2]],
                    [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8]],
                    [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                    [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                ],
                [
                    sym("let-mv"),
                    [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
                    [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16], sym("plen"), sym("pstack")],
                    [
                        sym("if"),
                        [sym("=="), sym("pbuf"), 0],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 1],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, sym("sb")],
                    [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                    [
                        sym("let"),
                        [
                            [sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88]],
                            [sym("rbuf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]],
                            [sym("rlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64]],
                            [sym("rcap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 72]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("err"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                                [sym("call-void"), "rt_w1s_io_err"],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("rlen"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                                [sym("ret"), [sym("data"), "acr_d_dio_empty"]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sb"), 2],
                            [
                                sym("let*"),
                                [
                                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                    [sym("totb"), sym("i64"), [sym("and"), [sym("+"), sym("rlen"), 24], -8]],
                                    [
                                        sym("used_sb"),
                                        sym("i64"),
                                        [
                                            sym("-"),
                                            [sym("hp-get")],
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                                        ]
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
                                        [sym("u>"), sym("used_sb"), sym("mlft")],
                                        [sym("u>"), sym("totb"), [sym("-"), sym("mlft"), sym("used_sb")]]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                                        [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                        [sym("ret"), [None]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("out"), sym("val"), [sym("call"), "rt_w1s_str_alloc_large", sym("rlen")]],
                                [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]
                            ],
                            [sym("call-void"), "rt_acr_dio_memcpy", [sym("+"), sym("oo"), 16], sym("rbuf"), sym("rlen")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oo")], 8, sym("rlen")],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                sym("rlen"),
                                [sym("trunc"), sym("i8"), 0]
                            ],
                            [sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                            [sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_io_write_file",
            [[sym("path"), sym("val")], [sym("content"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("path")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("content")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let*"),
                [
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2]],
                    [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8]],
                    [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("content")], 2]],
                    [sym("clen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8]],
                    [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                    [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("dstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                ],
                [
                    sym("let-mv"),
                    [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
                    [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16], sym("plen"), sym("pstack")],
                    [
                        sym("if"),
                        [sym("=="), sym("pbuf"), 0],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let-mv"),
                        [[sym("dbuf"), sym("i64")], [sym("dcap"), sym("i64")]],
                        [sym("call"), "rt_acr_dio_detach_bytes", [sym("+"), sym("co"), 16], sym("clen"), sym("dstack")],
                        [
                            sym("if"),
                            [sym("=="), sym("dbuf"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                                [sym("call-void"), "rt_w1s_io_err"],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 2],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, sym("dbuf")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, sym("clen")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, sym("sb")],
                        [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        [sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")],
                        [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88], 0],
                            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                        ],
                        [sym("ret"), [sym("true")]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_io_append_file",
            [[sym("path"), sym("val")], [sym("content"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("path")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("content")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let*"),
                [
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2]],
                    [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8]],
                    [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("content")], 2]],
                    [sym("clen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8]],
                    [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                    [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("dstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                ],
                [
                    sym("let-mv"),
                    [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
                    [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16], sym("plen"), sym("pstack")],
                    [
                        sym("if"),
                        [sym("=="), sym("pbuf"), 0],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let-mv"),
                        [[sym("dbuf"), sym("i64")], [sym("dcap"), sym("i64")]],
                        [sym("call"), "rt_acr_dio_detach_bytes", [sym("+"), sym("co"), 16], sym("clen"), sym("dstack")],
                        [
                            sym("if"),
                            [sym("=="), sym("dbuf"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                                [sym("call-void"), "rt_w1s_io_err"],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 3],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, sym("dbuf")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, sym("clen")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, sym("sb")],
                        [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        [sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")],
                        [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88], 0],
                            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                        ],
                        [sym("ret"), [sym("true")]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_io_bytes_write_file",
            [[sym("data_v"), sym("val")], [sym("path"), sym("val")], [sym("mode"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_sb_chk_cap", 4],
            [
                sym("let"),
                [
                    [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                    [sym("wp"), sym("i64"), [sym("val->i64"), sym("path")]],
                    [sym("wd"), sym("i64"), [sym("val->i64"), sym("data_v")]],
                    [sym("wm"), sym("i64"), [sym("val->i64"), sym("mode")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wp"), 7], 2], [sym("!="), [sym("and"), sym("wd"), 7], 2]],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wm"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("po"), sym("i64"), [sym("-"), sym("wp"), 2]],
                        [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("plen")],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("po"), 16]], sym("i")]
                                ],
                                0
                            ],
                            [sym("progn"), [sym("call-void"), "rt_err_nul"], [sym("ret"), [None]]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                            [sym("do_"), sym("i64"), [sym("-"), sym("wd"), 2]],
                            [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("do_")], 8]],
                            [sym("m"), sym("i64"), [sym("and"), [sym("sar"), sym("wm"), 3], 4095]],
                            [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                            [sym("dstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                            [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                        ],
                        [
                            sym("let-mv"),
                            [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
                            [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16], sym("plen"), sym("pstack")],
                            [
                                sym("if"),
                                [sym("=="), sym("pbuf"), 0],
                                [sym("progn"), [sym("call-void"), "rt_err_io"], [sym("ret"), [None]]]
                            ],
                            [
                                sym("let-mv"),
                                [[sym("dbuf"), sym("i64")], [sym("dcap"), sym("i64")]],
                                [sym("call"), "rt_acr_dio_detach_bytes", [sym("+"), sym("do_"), 16], sym("dlen"), sym("dstack")],
                                [
                                    sym("if"),
                                    [sym("=="), sym("dbuf"), 0],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                                        [sym("call-void"), "rt_err_io"],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 4],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, sym("dbuf")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, sym("dlen")],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("job")],
                                    48,
                                    [sym("or"), sym("m"), [sym("shl"), sym("sb"), 16]]
                                ],
                                [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                                [sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")],
                                [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88], 0],
                                    [sym("progn"), [sym("call-void"), "rt_err_io"], [sym("ret"), [None]]]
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
            "rt_acr_io_sys_stat",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 2],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let*"),
                [
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2]],
                    [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8]],
                    [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                ],
                [
                    sym("let-mv"),
                    [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
                    [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16], sym("plen"), sym("pstack")],
                    [
                        sym("if"),
                        [sym("=="), sym("pbuf"), 0],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 5],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, 0],
                    [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]]],
                        [
                            sym("if"),
                            [sym("<"), sym("rc"), 0],
                            [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("rc"), -2], [sym("=="), sym("rc"), -20], [sym("=="), sym("rc"), -36]],
                                [sym("ret"), [None]],
                                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("mode"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64]],
                                [sym("fsize"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 72]],
                                [sym("mtime"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 80]],
                                [
                                    sym("dir_v"),
                                    sym("val"),
                                    [sym("if"), [sym("=="), [sym("and"), sym("mode"), 61440], 16384], [sym("true")], [None]]
                                ],
                                [sym("l1"), sym("val"), [sym("call"), "rt_b_cons", sym("dir_v"), [None]]],
                                [
                                    sym("l2"),
                                    sym("val"),
                                    [sym("call"), "rt_b_cons", [sym("fix-word"), [sym("shl"), sym("mode"), 3]], sym("l1")]
                                ],
                                [sym("mt_v"), sym("val"), [sym("call"), "rt_i64_to_val", sym("mtime")]],
                                [sym("l3"), sym("val"), [sym("call"), "rt_b_cons", sym("mt_v"), sym("l2")]],
                                [sym("sz_v"), sym("val"), [sym("call"), "rt_i64_to_val", sym("fsize")]]
                            ],
                            [sym("tailcall"), "rt_b_cons", sym("sz_v"), sym("l3")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_io_sys_mkdir",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let*"),
                [
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2]],
                    [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8]],
                    [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                ],
                [
                    sym("let-mv"),
                    [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
                    [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16], sym("plen"), sym("pstack")],
                    [sym("if"), [sym("=="), sym("pbuf"), 0], [sym("ret"), [None]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 6],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, 0],
                    [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]]],
                        [
                            sym("ret"),
                            [
                                sym("if"),
                                [sym("or"), [sym("=="), sym("rc"), 0], [sym("=="), sym("rc"), -17]],
                                [sym("true")],
                                [None]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_io_sys_rename",
            [[sym("src"), sym("val")], [sym("dst"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("src")],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("dst")],
            [
                sym("let*"),
                [
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("so"), sym("i64"), [sym("-"), [sym("val->i64"), sym("src")], 2]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8]],
                    [sym("do_"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dst")], 2]],
                    [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("do_")], 8]],
                    [sym("sstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("dstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                ],
                [
                    sym("let-mv"),
                    [[sym("sbuf"), sym("i64")], [sym("scap"), sym("i64")]],
                    [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("so"), 16], sym("slen"), sym("sstack")],
                    [sym("if"), [sym("=="), sym("sbuf"), 0], [sym("ret"), [None]]],
                    [
                        sym("let-mv"),
                        [[sym("dbuf"), sym("i64")], [sym("dcap"), sym("i64")]],
                        [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("do_"), 16], sym("dlen"), sym("dstack")],
                        [
                            sym("if"),
                            [sym("=="), sym("dbuf"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_acr_dio_free_buf", sym("sbuf"), sym("scap")],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 7],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("sbuf")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, sym("dbuf")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, 0],
                        [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        [sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")],
                        [sym("call-void"), "rt_acr_dio_free_buf", sym("sbuf"), sym("scap")],
                        [
                            sym("ret"),
                            [
                                sym("if"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56], 0],
                                [sym("true")],
                                [None]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_io_sys_unlink",
            [[sym("path"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 4],
            [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            [
                sym("let*"),
                [
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("po"), sym("i64"), [sym("-"), [sym("val->i64"), sym("path")], 2]],
                    [sym("plen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("po")], 8]],
                    [sym("pstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                ],
                [
                    sym("let-mv"),
                    [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
                    [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16], sym("plen"), sym("pstack")],
                    [sym("if"), [sym("=="), sym("pbuf"), 0], [sym("ret"), [None]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 8],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, 0],
                    [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                    [
                        sym("ret"),
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56], 0],
                            [sym("true")],
                            [None]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Return the complete list of trusted Alien-S v2 forms for the ACR dirty I/O module.
def xa_acr_dio_forms():
    return xa_acr_dio_concat([xa_acr_dio_data_forms(), xa_acr_dio_pool_routines(), xa_acr_dio_abi_routines()])

# Return the exact signature allowlist matching every (routine ...) in xa-acr-dio-forms.
def xa_acr_dio_expected_sigs():
    return [
        ["rt_acr_dio_memcpy", ["i64", "i64", "i64"], None],
        ["rt_acr_dio_detach_cstr", ["i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_dio_detach_bytes", ["i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_dio_free_buf", ["i64", "i64"], None],
        ["rt_acr_dio_read_stream", ["i64"], ["i64", "i64", "i64", "i64"]],
        ["rt_acr_dio_stat_at", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_dio_stat_fd", ["i64", "i64"], ["i64"]],
        ["rt_acr_dio_stat_path", ["i64", "i64"], ["i64"]],
        ["rt_acr_dio_exec_job", ["i64"], None],
        ["rt_acr_dio_worker_entry", ["i64"], None],
        ["rt_acr_dio_ensure", None, None],
        ["rt_acr_dio_submit_and_wait", ["i64", "i64"], None],
        ["rt_acr_epoll_wait_fd", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_io_read_file", ["val"], ["val"]],
        ["rt_acr_io_write_file", ["val", "val"], ["val"]],
        ["rt_acr_io_append_file", ["val", "val"], ["val"]],
        ["rt_acr_io_bytes_write_file", ["val", "val", "val"], ["val"]],
        ["rt_acr_io_sys_stat", ["val"], ["val"]],
        ["rt_acr_io_sys_mkdir", ["val"], ["val"]],
        ["rt_acr_io_sys_rename", ["val", "val"], ["val"]],
        ["rt_acr_io_sys_unlink", ["val"], ["val"]]
    ]

# Extend fn-lbl-map with first-class ACR dirty I/O builtin closure mappings.
def xa_acr_dio_bclo_fn_lbls(fn_lbl_map):
    __th_1 = fn_lbl_map
    __th_2 = xa_sb_put("__acr_b_read_file", ["rt_acr_io_read_file", "rt_acr_clo_io_read_file", 1], __th_1)
    __th_3 = xa_sb_put("__acr_b_write_file", ["rt_acr_io_write_file", "rt_acr_clo_io_write_file", 2], __th_2)
    __th_4 = xa_sb_put("__acr_b_append_file", ["rt_acr_io_append_file", "rt_acr_clo_io_append_file", 2], __th_3)
    __th_5 = xa_sb_put(
        "__acr_b_bytes_write_file",
        ["rt_acr_io_bytes_write_file", "rt_acr_clo_io_bytes_write_file", 3],
        __th_4
    )
    __th_6 = xa_sb_put("__acr_b_sys_stat", ["rt_acr_io_sys_stat", "rt_acr_clo_io_sys_stat", 1], __th_5)
    __th_7 = xa_sb_put("__acr_b_sys_mkdir", ["rt_acr_io_sys_mkdir", "rt_acr_clo_io_sys_mkdir", 1], __th_6)
    __th_8 = xa_sb_put("__acr_b_sys_rename", ["rt_acr_io_sys_rename", "rt_acr_clo_io_sys_rename", 2], __th_7)
    return xa_sb_put("__acr_b_sys_unlink", ["rt_acr_io_sys_unlink", "rt_acr_clo_io_sys_unlink", 1], __th_8)

# Construct the combined ACR runtime + dirty I/O manifest for compilation & verification.
def xa_acr_dio_combined_manifest():
    return xa_acr_mk_manifest(
        "xa_acr_runtime_dio",
        xa_append_fast(xa_acr_rt_forms(), xa_acr_dio_forms()),
        xa_append_fast(xa_acr_rt_expected_sigs(), xa_acr_dio_expected_sigs()),
        None,
        xa_append_fast(xa_acr_rt_asm_ir(), xa_acr_dio_asm_ir()),
        xa_append_fast(xa_acr_rt_asm_roots(), xa_acr_dio_asm_roots()),
        xa_append_fast(xa_acr_rt_data_ir(), xa_acr_dio_data_ir()),
        xa_append_fast(xa_acr_rt_data_labels(), xa_acr_dio_data_labels()),
        xa_append_fast(xa_acr_rt_reloc_targets(), xa_acr_dio_reloc_targets())
    )

# Verify combined ACR runtime + dirty I/O manifest validation, ASM roots, and AIR verification.
def xa_acr_selftest_dirty_io():
    man = xa_acr_dio_combined_manifest()
    vr = xa_acr_validate_manifest(man)
    if (not al_truthy(xa_acr_ok_p(vr))):
        raise RuntimeError(("acr-dio-selftest: manifest validation failed: " + tail(vr)))
    else:
        vv = tail(vr)
        opt_data = nth(0, vv)
        opt_rforms = nth(1, vv)
        opt_sigs = nth(2, vv)
        stock_raw = xa_air_rt_full_raw_and_lbl_map()
        merged_sigs = xa_acr_merge_map(opt_sigs, nth(2, stock_raw))
        opt_fns0 = xa_air_rt_lower_routines(opt_rforms, "x86-64", merged_sigs)
        opt_fns = xa_air_l_fix_effects_opts(opt_fns0, True)
        _asm_ok = xa_acr_check_asm_calls(opt_fns, xa_acr_man_asm_roots(man))
        opt_lmod = xa_air_mk_mod(xa_acr_man_name(man), opt_data, opt_fns, ["privileged"])
        ver = xa_air_verify_mod_opts(opt_lmod, True)
        if (nth(0, ver) is None):
            raise RuntimeError(("acr-dio-selftest: AIR verify failed: " + xa_be_x64_join_errs(nth(1, ver))))
        else:
            return ("acr-dio-selftest ok (" + str(xa_list_len(opt_fns)) + " routines, " + str(xa_list_len(xa_acr_man_asm_roots(man))) + " asm roots, " + str(xa_list_len(xa_acr_man_data_labels(man))) + " data labels, AIR verified)")

