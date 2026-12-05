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
                                                                        (
                                                                            lambda __th_9:
                                                                                (
                                                                                    lambda __th_10:
                                                                                        (
                                                                                            lambda __th_11:
                                                                                                (
                                                                                                    lambda __th_12:
                                                                                                        (
                                                                                                            lambda __th_13:
                                                                                                                (
                                                                                                                    lambda __th_14:
                                                                                                                        (
                                                                                                                            lambda __th_15:
                                                                                                                                (
                                                                                                                                    lambda __th_16:
                                                                                                                                        (
                                                                                                                                            lambda __th_17:
                                                                                                                                                (
                                                                                                                                                    lambda __th_18:
                                                                                                                                                        (
                                                                                                                                                            lambda __th_19:
                                                                                                                                                                xa_rt_data_bclo("rt_acr_clo_io_shm_ring_call", "rt_acr_io_shm_ring_call", 3, __th_19)
                                                                                                                                                        )(xa_rt_data_bclo("rt_acr_clo_io_sys_readdir", "rt_acr_io_sys_readdir", 1, __th_18))
                                                                                                                                                )(xa_rt_data_bclo("rt_acr_clo_io_sys_getcwd", "rt_acr_io_sys_getcwd", 0, __th_17))
                                                                                                                                        )(xa_rt_data_bclo("rt_acr_clo_io_sys_readlink", "rt_acr_io_sys_readlink", 1, __th_16))
                                                                                                                                )(xa_rt_data_bclo("rt_acr_clo_io_sys_lstat", "rt_acr_io_sys_lstat", 1, __th_15))
                                                                                                                        )(xa_rt_data_bclo("rt_acr_clo_io_proc_wait", "rt_acr_io_proc_wait", 1, __th_14))
                                                                                                                )(xa_rt_data_bclo("rt_acr_clo_io_proc_read_line", "rt_acr_io_proc_read_line", 1, __th_13))
                                                                                                        )(xa_rt_data_bclo("rt_acr_clo_io_proc_write", "rt_acr_io_proc_write", 2, __th_12))
                                                                                                )(xa_rt_data_bclo("rt_acr_clo_io_proc_spawn", "rt_acr_io_proc_spawn", 1, __th_11))
                                                                                        )(xa_rt_data_bclo("rt_acr_clo_io_sys_exec", "rt_acr_io_sys_exec", 2, __th_10))
                                                                                )(xa_rt_data_bclo("rt_acr_clo_io_read_line", "rt_acr_io_read_line", 0, __th_9))
                                                                        )(xa_rt_data_bclo("rt_acr_clo_io_sys_unlink", "rt_acr_io_sys_unlink", 1, __th_8))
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
                quad_data(0),
                label("acr_dio_base"),
                quad_data(0),
                label("acr_dio_queued"),
                quad_data(0),
                label("acr_dio_running"),
                quad_data(0),
                label("acr_dio_slow"),
                quad_data(0),
                label("acr_dio_readers"),
                quad_data(0),
                label("acr_dio_stdin_mode"),
                quad_data(0),
                label("acr_dio_proc_refs"),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                quad_data(0),
                label("acr_dio_fast_inited"),
                quad_data(0),
                label("acr_dio_fast_init_lock"),
                quad_data(0),
                label("acr_dio_fast_nworkers"),
                quad_data(0),
                label("acr_dio_fast_q_lock"),
                quad_data(0),
                label("acr_dio_fast_q_head"),
                quad_data(0),
                label("acr_dio_fast_q_tail"),
                quad_data(0),
                label("acr_dio_fast_q_futex"),
                quad_data(0),
                label("acr_dio_fast_base"),
                quad_data(0),
                label("acr_dio_fast_queued"),
                quad_data(0),
                label("acr_dio_fast_running"),
                quad_data(0),
                label("acr_dio_fast_slow"),
                quad_data(0),
                label("acr_dio_fast_readers"),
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
        "acr_dio_base",
        "acr_dio_queued",
        "acr_dio_running",
        "acr_dio_slow",
        "acr_dio_readers",
        "acr_dio_stdin_mode",
        "acr_dio_proc_refs",
        "acr_dio_fast_inited",
        "acr_dio_fast_init_lock",
        "acr_dio_fast_nworkers",
        "acr_dio_fast_q_lock",
        "acr_dio_fast_q_head",
        "acr_dio_fast_q_tail",
        "acr_dio_fast_q_futex",
        "acr_dio_fast_base",
        "acr_dio_fast_queued",
        "acr_dio_fast_running",
        "acr_dio_fast_slow",
        "acr_dio_fast_readers",
        "rt_acr_clo_io_read_file",
        "rt_acr_clo_io_write_file",
        "rt_acr_clo_io_append_file",
        "rt_acr_clo_io_bytes_write_file",
        "rt_acr_clo_io_sys_stat",
        "rt_acr_clo_io_sys_mkdir",
        "rt_acr_clo_io_sys_rename",
        "rt_acr_clo_io_sys_unlink",
        "rt_acr_clo_io_read_line",
        "rt_acr_clo_io_sys_exec",
        "rt_acr_clo_io_proc_spawn",
        "rt_acr_clo_io_proc_write",
        "rt_acr_clo_io_proc_read_line",
        "rt_acr_clo_io_proc_wait",
        "rt_acr_clo_io_sys_lstat",
        "rt_acr_clo_io_sys_readlink",
        "rt_acr_clo_io_sys_getcwd",
        "rt_acr_clo_io_sys_readdir",
        "rt_acr_clo_io_shm_ring_call"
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
        "rt_acr_io_sys_unlink",
        "rt_acr_io_read_line",
        "rt_acr_io_sys_exec",
        "rt_acr_io_proc_spawn",
        "rt_acr_io_proc_write",
        "rt_acr_io_proc_read_line",
        "rt_acr_io_proc_wait",
        "rt_acr_io_sys_lstat",
        "rt_acr_io_sys_readlink",
        "rt_acr_io_sys_getcwd",
        "rt_acr_io_sys_readdir",
        "rt_acr_io_shm_ring_call"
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
        [sym("data"), "acr_d_dio_stdin_path", "raw", "/proc/self/fd/0"],
        [sym("data"), "acr_d_msg_dio_init_err", "string", "ACR dirty I/O pool initialization error\n"],
        [sym("data"), "acr_d_dio_usrbin", "string", "/usr/bin/"],
        [sym("data"), "acr_d_dio_bin", "string", "/bin/"],
        [sym("data"), "acr_d_dio_usrlocbin", "string", "/usr/local/bin/"],
        [sym("data"), "acr_d_dio_sexec_pre", "string", "sys-exec: cannot execute '"],
        [sym("data"), "acr_d_dio_pspawn_pre", "string", "proc-spawn: cannot execute '"],
        [
            sym("data"),
            "acr_d_dio_sexec_post",
            "string",
            "' (bare names resolve only in /usr/bin:/bin:/usr/local/bin; use ./x or an absolute path)"
        ],
        [sym("data"), "acr_d_dio_sexec_post2", "string", "'"],
        [sym("data"), "acr_d_dio_nl", "string", "\n"],
        [sym("data"), "acr_d_dio_rl_toolarge", "string", "read-line exceeded 16 MiB limit\n"],
        [sym("data"), "acr_d_dio_proc_handle", "string", "proc: invalid or closed handle\n"],
        [sym("data"), "acr_d_dio_proc_full", "string", "proc-spawn: process table full\n"]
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
            [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("src")], sym("n")]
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
            [[sym("fd"), sym("i64")], [sym("scratch"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64"), sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("cap"), sym("i64"), 4096],
                    [sym("buf"), sym("i64"), sym("scratch")],
                    [sym("is_mmap"), sym("i64"), 0],
                    [sym("off"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("buf"), 0],
                    [
                        sym("progn"),
                        [sym("set!"), sym("buf"), [sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("buf"), 0], [sym("u>"), sym("buf"), -4096]],
                            [sym("ret"), 0, 0, 0, 1]
                        ],
                        [sym("set!"), sym("is_mmap"), 1]
                    ]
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
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("!="), sym("is_mmap"), 0],
                                        [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                    ],
                                    [sym("ret"), 0, 0, 0, 1]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("nbuf"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("ncap"), 3, 34, -1, 0]]],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<="), sym("nbuf"), 0], [sym("u>"), sym("nbuf"), -4096]],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym("!="), sym("is_mmap"), 0],
                                            [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                        ],
                                        [sym("ret"), 0, 0, 0, 1]
                                    ]
                                ],
                                [sym("call-void"), "rt_acr_dio_memcpy", sym("nbuf"), sym("buf"), sym("off")],
                                [
                                    sym("if"),
                                    [sym("!="), sym("is_mmap"), 0],
                                    [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                ],
                                [sym("set!"), sym("buf"), sym("nbuf")],
                                [sym("set!"), sym("cap"), sym("ncap")],
                                [sym("set!"), sym("is_mmap"), 1]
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
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("!="), sym("is_mmap"), 0],
                                    [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                ],
                                [sym("ret"), 0, 0, 0, 1]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                [sym("ret"), sym("buf"), sym("off"), [sym("if"), [sym("!="), sym("is_mmap"), 0], sym("cap"), 0], 0]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_read_stream_slow",
            [[sym("fd"), sym("i64")], [sym("scratch"), sym("i64")], [sym("job"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64"), sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 1, sym("job")], 0],
                [sym("ret"), 0, 0, 0, 1]
            ],
            [
                sym("let"),
                [
                    [sym("cap"), sym("i64"), 4096],
                    [sym("buf"), sym("i64"), sym("scratch")],
                    [sym("is_mmap"), sym("i64"), 0],
                    [sym("off"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("buf"), 0],
                    [
                        sym("progn"),
                        [sym("set!"), sym("buf"), [sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("buf"), 0], [sym("u>"), sym("buf"), -4096]],
                            [sym("ret"), 0, 0, 0, 1]
                        ],
                        [sym("set!"), sym("is_mmap"), 1]
                    ]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("if"),
                        [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("!="), sym("is_mmap"), 0],
                                [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                            ],
                            [sym("ret"), 0, 0, 0, 1]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("off"), sym("cap")],
                        [
                            sym("let*"),
                            [[sym("ncap"), sym("i64"), [sym("*"), sym("cap"), 2]]],
                            [
                                sym("if"),
                                [sym("u>"), sym("ncap"), 268435456],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("!="), sym("is_mmap"), 0],
                                        [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                    ],
                                    [sym("ret"), 0, 0, 0, 1]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("nbuf"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("ncap"), 3, 34, -1, 0]]],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<="), sym("nbuf"), 0], [sym("u>"), sym("nbuf"), -4096]],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym("!="), sym("is_mmap"), 0],
                                            [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                        ],
                                        [sym("ret"), 0, 0, 0, 1]
                                    ]
                                ],
                                [sym("call-void"), "rt_acr_dio_memcpy", sym("nbuf"), sym("buf"), sym("off")],
                                [
                                    sym("if"),
                                    [sym("!="), sym("is_mmap"), 0],
                                    [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                ],
                                [sym("set!"), sym("buf"), sym("nbuf")],
                                [sym("set!"), sym("cap"), sym("ncap")],
                                [sym("set!"), sym("is_mmap"), 1]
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
                            [sym("=="), sym("rc"), -11],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 1, sym("job")], 0],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym("!="), sym("is_mmap"), 0],
                                            [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                        ],
                                        [sym("ret"), 0, 0, 0, 1]
                                    ]
                                ],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("rc"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("!="), sym("is_mmap"), 0],
                                    [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                ],
                                [sym("ret"), 0, 0, 0, 1]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                [sym("ret"), sym("buf"), sym("off"), [sym("if"), [sym("!="), sym("is_mmap"), 0], sym("cap"), 0], 0]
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
                sym("impl"),
                [
                    sym("android"),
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
                                        sym("newfstatat"),
                                        sym("dirfd"),
                                        sym("cpath"),
                                        [sym("ptr->i64"), sym("buf")],
                                        sym("fstat_flags")
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("!="), sym("rc"), 0], [sym("ret"), sym("rc")]],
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
                [
                    sym("portable"),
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
            "rt_acr_dio_sb_rem",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2], [sym("ret"), -1]],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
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
                [sym("if"), [sym("u>"), sym("used_sb"), sym("mlft")], [sym("ret"), 0]],
                [sym("ret"), [sym("-"), sym("mlft"), sym("used_sb")]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_detach_argv",
            [[sym("argv"), sym("val")], [sym("stack_buf"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64")],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("argv")], 7], 1],
                [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), 0, 0]]
            ],
            [
                sym("let"),
                [
                    [sym("cur"), sym("val"), sym("argv")],
                    [sym("argc"), sym("i64"), 0],
                    [sym("str_tot"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("=="), [sym("and"), [sym("val->i64"), sym("cur")], 7], 1],
                    [
                        sym("if"),
                        [sym(">="), sym("argc"), 256],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0, 0]]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("elem"),
                                sym("val"),
                                [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("cur")], 1]], 8]
                            ]
                        ],
                        [sym("call-void"), "rt_w1s_str_check_no_nul", sym("elem")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("slen"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("elem")], 2]], 8]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("=="), sym("argc"), 0], [sym(">="), sym("slen"), 480]],
                                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0, 0]]
                            ],
                            [sym("set!"), sym("str_tot"), [sym("+"), [sym("+"), sym("str_tot"), sym("slen")], 1]],
                            [sym("set!"), sym("argc"), [sym("+"), sym("argc"), 1]],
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
                    [sym("!="), [sym("val->i64"), sym("cur")], 7],
                    [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), 0, 0]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("hdr_bytes"), sym("i64"), [sym("shl"), [sym("+"), sym("argc"), 1], 3]],
                        [sym("need"), sym("i64"), [sym("+"), sym("hdr_bytes"), sym("str_tot")]],
                        [sym("buf"), sym("i64"), 0],
                        [sym("cap"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("<="), sym("need"), 4096],
                        [sym("set!"), sym("buf"), sym("stack_buf")],
                        [
                            sym("progn"),
                            [sym("set!"), sym("cap"), [sym("and"), [sym("+"), sym("need"), 4095], -4096]],
                            [sym("set!"), sym("buf"), [sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<="), sym("buf"), 0], [sym("u>"), sym("buf"), -4096]],
                                [sym("ret"), 0, 0]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("c2"), sym("val"), sym("argv")],
                            [sym("idx"), sym("i64"), 0],
                            [sym("off"), sym("i64"), sym("hdr_bytes")]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("idx"), sym("argc")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("el"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1]], 8]
                                    ],
                                    [sym("eo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("el")], 2]],
                                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("eo")], 8]],
                                    [sym("dst"), sym("i64"), [sym("+"), sym("buf"), sym("off")]]
                                ],
                                [sym("call-void"), "rt_acr_dio_memcpy", sym("dst"), [sym("+"), sym("eo"), 16], sym("slen")],
                                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("dst")], sym("slen"), [sym("trunc"), sym("i8"), 0]],
                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("buf")], sym("idx"), 8, 0, sym("dst")],
                                [sym("set!"), sym("off"), [sym("+"), [sym("+"), sym("off"), sym("slen")], 1]],
                                [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1]],
                                [
                                    sym("set!"),
                                    sym("c2"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c2")], 1]], 16]
                                ]
                            ]
                        ],
                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("buf")], sym("argc"), 8, 0, 0],
                        [sym("ret"), sym("buf"), sym("cap")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_grow_buf",
            [
                [sym("old_p"), sym("i64")],
                [sym("used"), sym("i64")],
                [sym("cap"), sym("i64")],
                [sym("other_cap"), sym("i64")],
                [sym("sb_rem"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ncap"), sym("i64"), [sym("shl"), sym("cap"), 1]]],
                [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("ncap"), 0], [sym("u>"), sym("ncap"), 536870880]],
                    [sym("ret"), -1]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("sb_rem"), 0],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>"), sym("ncap"), sym("sb_rem")],
                            [sym("u>"), sym("other_cap"), sym("sb_rem")],
                            [sym("u>"), [sym("+"), sym("ncap"), sym("other_cap")], sym("sb_rem")]
                        ],
                        [sym("ret"), -2]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("nbuf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", sym("ncap"), 0]]],
                    [sym("if"), [sym("<="), sym("nbuf"), 0], [sym("ret"), -1]],
                    [
                        sym("if"),
                        [sym(">"), sym("used"), 0],
                        [sym("call-void"), "rt_acr_dio_memcpy", sym("nbuf"), sym("old_p"), sym("used")]
                    ],
                    [sym("sys-void"), sym("munmap"), sym("old_p"), sym("cap")],
                    [sym("ret"), sym("nbuf")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_wait_fd",
            [[sym("fd"), sym("i64")], [sym("events"), sym("i64")], [sym("job"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("pfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                    [sym("scnt"), sym("i64"), [sym("sym-addr"), "acr_dio_slow"]],
                    [sym("blocked"), sym("i64"), 0],
                    [sym("rc"), sym("i64"), 1]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("if"),
                        [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                        [sym("progn"), [sym("set!"), sym("rc"), 0], [sym("break")]]
                    ],
                    [sym("store"), sym("i32"), [sym("i64->ptr"), sym("pfd")], 0, [sym("trunc"), sym("i32"), sym("fd")]],
                    [
                        sym("store"),
                        sym("i16"),
                        [sym("i64->ptr"), sym("pfd")],
                        4,
                        [sym("trunc"), sym("i16"), sym("events")]
                    ],
                    [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6, [sym("trunc"), sym("i16"), 0]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 20000000],
                    [
                        sym("let"),
                        [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd"), 1, sym("ts"), 0, 8]]],
                        [sym("if"), [sym(">"), sym("prc"), 0], [sym("break")]],
                        [sym("if"), [sym("and"), [sym("<"), sym("prc"), 0], [sym("!="), sym("prc"), -4]], [sym("break")]],
                        [
                            sym("if"),
                            [sym("=="), sym("prc"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("blocked"), 0],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("blocked"), 1],
                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, 1]
                                    ]
                                ],
                                [sym("call-void"), "rt_acr_dio_maybe_grow"]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("blocked"), 0],
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, -1]
                ],
                [sym("ret"), sym("rc")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_rl_lookahead",
            [[sym("fd"), sym("i64")], [sym("job"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("bp"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]], [sym("seen_cr"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("fd"), 0],
                                    [sym("call"), "rt_acr_dio_stdin_read1", sym("bp"), sym("job")],
                                    [sym("sys"), sym("read"), sym("fd"), sym("bp"), 1]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), -2], [sym("ret"), 4]],
                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                        [
                            sym("if"),
                            [sym("=="), sym("rc"), -11],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 1, sym("job")], 0],
                                    [sym("ret"), 4]
                                ],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("rc"), 0],
                            [sym("ret"), [sym("if"), [sym("!="), sym("seen_cr"), 0], 2, 1]]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), 4]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("b"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("bp")], 0]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("b"), 10],
                                [sym("ret"), [sym("if"), [sym("!="), sym("seen_cr"), 0], 2, 1]]
                            ],
                            [sym("if"), [sym("or"), [sym("!="), sym("b"), 13], [sym("!="), sym("seen_cr"), 0]], [sym("ret"), 3]],
                            [sym("set!"), sym("seen_cr"), 1]
                        ]
                    ]
                ],
                [sym("ret"), 3]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_stdin_mode",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("cell"), sym("i64"), [sym("sym-addr"), "acr_dio_stdin_mode"]],
                    [sym("lk"), sym("i64"), [sym("sym-addr"), "acr_dio_init_lock"]],
                    [sym("m"), sym("i64"), 0]
                ],
                [sym("set!"), sym("m"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cell")], 0]],
                [sym("if"), [sym("!="), sym("m"), 0], [sym("ret"), sym("m")]],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [sym("set!"), sym("m"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("cell")], 0]],
                [
                    sym("if"),
                    [sym("=="), sym("m"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48]]],
                            [sym("src"), sym("i64"), [sym("call"), "rt_acr_dio_stat_fd", 0, sym("st_i")]],
                            [
                                sym("fmt"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("<"), sym("src"), 0],
                                    -1,
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("st_i")], 0], 61440]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("m"), 4],
                        [sym("if"), [sym("=="), sym("fmt"), 49152], [sym("set!"), sym("m"), 3]],
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("fmt"), 4096], [sym("=="), sym("fmt"), 8192]],
                            [
                                sym("let"),
                                [[sym("fl"), sym("i64"), [sym("sys"), sym("fcntl"), 0, 3, 0]]],
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">="), sym("fl"), 0], [sym("!="), [sym("and"), sym("fl"), 2048], 0]],
                                    [sym("set!"), sym("m"), 2],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("nfd"),
                                                sym("i64"),
                                                [
                                                    sym("sys"),
                                                    sym("openat"),
                                                    -100,
                                                    [sym("val->i64"), [sym("data"), "acr_d_dio_stdin_path"]],
                                                    526592,
                                                    0
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym(">"), sym("nfd"), 0],
                                            [sym("set!"), sym("m"), [sym("or"), [sym("shl"), sym("nfd"), 8], 2]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym(">="), sym("fmt"), 0],
                                [sym("!="), sym("fmt"), 49152],
                                [sym("!="), sym("fmt"), 4096],
                                [sym("!="), sym("fmt"), 8192]
                            ],
                            [sym("set!"), sym("m"), 1]
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("cell")], 0, sym("m")]
                    ]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                [sym("ret"), sym("m")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_stdin_read1",
            [[sym("bp"), sym("i64")], [sym("job"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("m"), sym("i64"), [sym("call"), "rt_acr_dio_stdin_mode"]],
                    [sym("kind"), sym("i64"), [sym("and"), sym("m"), 255]],
                    [sym("fd"), sym("i64"), [sym("shr"), sym("m"), 8]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("if"),
                        [sym("=="), sym("kind"), 4],
                        [
                            sym("progn"),
                            [sym("if"), [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", 0, 1, sym("job")], 0], [sym("ret"), -2]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("kind"), 3],
                                    [sym("sys"), sym("recvfrom"), sym("fd"), sym("bp"), 1, 64, 0, 0],
                                    [sym("sys"), sym("read"), sym("fd"), sym("bp"), 1]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                        [
                            sym("if"),
                            [sym("=="), sym("rc"), -11],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 1, sym("job")], 0],
                                    [sym("ret"), -2]
                                ],
                                [sym("continue")]
                            ]
                        ],
                        [sym("if"), [sym(">"), sym("rc"), 0], [sym("ret"), 1]],
                        [sym("if"), [sym("=="), sym("rc"), 0], [sym("ret"), 0]],
                        [sym("ret"), -1]
                    ]
                ],
                [sym("ret"), -1]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_rl_poison",
            [[sym("ctx"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_w1s_proc_lock"],
            [
                sym("if"),
                [sym("=="), sym("ctx"), 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_rl_stdin_poison"]], 0, 1],
                [
                    sym("let"),
                    [
                        [
                            sym("sp"),
                            sym("ptr"),
                            [
                                sym("i64->ptr"),
                                [sym("+"), [sym("sym-addr"), "rt_proc_tab"], [sym("shl"), [sym("and"), sym("ctx"), 63], 5]]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), sym("sp"), 0], sym("ctx")],
                        [
                            sym("let"),
                            [[sym("ofd"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 24]]],
                            [
                                sym("if"),
                                [sym(">="), sym("ofd"), 0],
                                [sym("store"), sym("i64"), sym("sp"), 24, [sym("or"), sym("ofd"), 4294967296]]
                            ]
                        ]
                    ]
                ]
            ],
            [sym("call-void"), "rt_w1s_proc_unlock"]
        ],
        [
            sym("routine"),
            "rt_acr_dio_fd_read_line",
            [
                [sym("fd"), sym("i64")],
                [sym("ctx"), sym("i64")],
                [sym("sb_rem"), sym("i64")],
                [sym("job"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("and"), [sym(">="), sym("sb_rem"), 0], [sym("u>"), 65536, sym("sb_rem")]],
                [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 2], [sym("ret")]]
            ],
            [
                sym("let"),
                [[sym("buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536, 0]]],
                [
                    sym("if"),
                    [sym("<="), sym("buf"), 0],
                    [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1], [sym("ret")]]
                ],
                [
                    sym("let"),
                    [
                        [sym("cap"), sym("i64"), 65536],
                        [sym("n"), sym("i64"), 0],
                        [sym("got"), sym("i64"), 0],
                        [sym("lim"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [
                            sym("if"),
                            [sym("=="), sym("n"), sym("cap")],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("u>="), sym("cap"), 16777216],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("lim"), [sym("call"), "rt_acr_dio_rl_lookahead", sym("fd"), sym("job")]],
                                        [sym("break")]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("ncap"), sym("i64"), [sym("shl"), sym("cap"), 1]]],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym(">="), sym("sb_rem"), 0],
                                            [sym("u>"), [sym("+"), sym("cap"), sym("ncap")], sym("sb_rem")]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 2],
                                            [sym("ret")]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("nbuf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", sym("ncap"), 0]]],
                                        [
                                            sym("if"),
                                            [sym("<="), sym("nbuf"), 0],
                                            [
                                                sym("progn"),
                                                [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                                [sym("ret")]
                                            ]
                                        ],
                                        [sym("call-void"), "rt_acr_dio_memcpy", sym("nbuf"), sym("buf"), sym("n")],
                                        [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                        [sym("set!"), sym("buf"), sym("nbuf")],
                                        [sym("set!"), sym("cap"), sym("ncap")]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), [sym("and"), sym("n"), 4095], 0],
                                [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0]
                            ],
                            [sym("progn"), [sym("set!"), sym("got"), 0], [sym("break")]]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("ctx"), 0],
                                        [sym("call"), "rt_acr_dio_stdin_read1", [sym("+"), sym("buf"), sym("n")], sym("job")],
                                        [sym("sys"), sym("read"), sym("fd"), [sym("+"), sym("buf"), sym("n")], 1]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("rc"), -2],
                                [sym("progn"), [sym("set!"), sym("got"), 0], [sym("break")]]
                            ],
                            [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                            [
                                sym("if"),
                                [sym("=="), sym("rc"), -11],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 1, sym("job")], 0],
                                        [sym("progn"), [sym("set!"), sym("got"), 0], [sym("break")]]
                                    ],
                                    [sym("continue")]
                                ]
                            ],
                            [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                            [sym("if"), [sym("<"), sym("rc"), 0], [sym("progn"), [sym("set!"), sym("got"), 0], [sym("break")]]],
                            [sym("set!"), sym("got"), 1],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("n")]],
                                    10
                                ],
                                [sym("break")]
                            ],
                            [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("lim"), 3],
                        [
                            sym("progn"),
                            [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                            [sym("call-void"), "rt_acr_dio_rl_poison", sym("ctx")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 3],
                            [sym("ret")]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("lim"), 4], [sym("set!"), sym("got"), 0]],
                    [
                        sym("if"),
                        [sym("=="), sym("got"), 0],
                        [
                            sym("progn"),
                            [sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                            [sym("ret")]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("lim"), 2],
                            [
                                sym("and"),
                                [sym(">"), sym("n"), 0],
                                [
                                    sym("=="),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], [sym("-"), sym("n"), 1]]
                                    ],
                                    13
                                ]
                            ]
                        ],
                        [sym("set!"), sym("n"), [sym("-"), sym("n"), 1]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("buf")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, sym("n")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, sym("cap")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80, 1],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_exec_readdir",
            [[sym("cpath"), sym("i64")], [sym("scratch"), sym("i64")], [sym("job"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("dirp"), sym("i64"), [sym("call-ext-raw"), "opendir", 0, sym("cpath")]]],
                        [
                            sym("if"),
                            [sym("=="), sym("dirp"), 0],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("cap"), sym("i64"), 4096],
                                [sym("out"), sym("i64"), sym("scratch")],
                                [sym("is_mmap"), sym("i64"), 0],
                                [sym("used"), sym("i64"), 0]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("out"), 0],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("out"), [sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<="), sym("out"), 0], [sym("u>"), sym("out"), -4096]],
                                        [
                                            sym("progn"),
                                            [sym("call-ext-raw-void"), "closedir", 0, sym("dirp")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                            [sym("ret")]
                                        ]
                                    ],
                                    [sym("set!"), sym("is_mmap"), 1]
                                ]
                            ],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [
                                    sym("let"),
                                    [[sym("ent"), sym("i64"), [sym("call-ext-raw"), "readdir", 0, sym("dirp")]]],
                                    [sym("if"), [sym("=="), sym("ent"), 0], [sym("break")]],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("nlen"),
                                                sym("i64"),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("ent")], 18]]
                                            ],
                                            [sym("name_p"), sym("i64"), [sym("+"), sym("ent"), 21]],
                                            [sym("skip"), sym("i64"), 0]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("=="), sym("nlen"), 1],
                                                [
                                                    sym("=="),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 0]],
                                                    46
                                                ]
                                            ],
                                            [sym("set!"), sym("skip"), 1]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("=="), sym("nlen"), 2],
                                                [
                                                    sym("=="),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 0]],
                                                    46
                                                ],
                                                [
                                                    sym("=="),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 1]],
                                                    46
                                                ]
                                            ],
                                            [sym("set!"), sym("skip"), 1]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("skip"), 0],
                                            [
                                                sym("let"),
                                                [[sym("need"), sym("i64"), [sym("+"), [sym("+"), sym("used"), sym("nlen")], 1]]],
                                                [
                                                    sym("if"),
                                                    [sym("u>"), sym("need"), sym("cap")],
                                                    [
                                                        sym("let"),
                                                        [[sym("ncap"), sym("i64"), [sym("shl"), sym("cap"), 1]]],
                                                        [
                                                            sym("while"),
                                                            [sym("u<"), sym("ncap"), sym("need")],
                                                            [sym("set!"), sym("ncap"), [sym("shl"), sym("ncap"), 1]]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("u>"), sym("ncap"), 268435456],
                                                            [
                                                                sym("progn"),
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), sym("is_mmap"), 0],
                                                                    [sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                                                ],
                                                                [sym("call-ext-raw-void"), "closedir", 0, sym("dirp")],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                                                [sym("ret")]
                                                            ]
                                                        ],
                                                        [
                                                            sym("let"),
                                                            [[sym("nout"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("ncap"), 3, 34, -1, 0]]],
                                                            [
                                                                sym("if"),
                                                                [sym("or"), [sym("<="), sym("nout"), 0], [sym("u>"), sym("nout"), -4096]],
                                                                [
                                                                    sym("progn"),
                                                                    [
                                                                        sym("if"),
                                                                        [sym("!="), sym("is_mmap"), 0],
                                                                        [sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                                                    ],
                                                                    [sym("call-ext-raw-void"), "closedir", 0, sym("dirp")],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                                                    [sym("ret")]
                                                                ]
                                                            ],
                                                            [sym("call-void"), "rt_acr_dio_memcpy", sym("nout"), sym("out"), sym("used")],
                                                            [
                                                                sym("if"),
                                                                [sym("!="), sym("is_mmap"), 0],
                                                                [sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                                            ],
                                                            [sym("set!"), sym("out"), sym("nout")],
                                                            [sym("set!"), sym("cap"), sym("ncap")],
                                                            [sym("set!"), sym("is_mmap"), 1]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym(">"), sym("nlen"), 0],
                                                    [
                                                        sym("call-void"),
                                                        "rt_acr_dio_memcpy",
                                                        [sym("+"), sym("out"), sym("used")],
                                                        sym("name_p"),
                                                        sym("nlen")
                                                    ]
                                                ],
                                                [
                                                    sym("store"),
                                                    sym("i8"),
                                                    [sym("i64->ptr"), [sym("+"), sym("out"), [sym("+"), sym("used"), sym("nlen")]]],
                                                    0,
                                                    [sym("trunc"), sym("i8"), 0]
                                                ],
                                                [sym("set!"), sym("used"), sym("need")]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("call-ext-raw-void"), "closedir", 0, sym("dirp")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("out")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, sym("used")],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("job")],
                                72,
                                [sym("if"), [sym("!="), sym("is_mmap"), 0], sym("cap"), 0]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                            [sym("ret")]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let*"),
                        [
                            [sym("oflags"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 540672, 589824]],
                            [sym("fd"), sym("i64"), [sym("sys"), sym("openat"), -100, sym("cpath"), sym("oflags"), 0]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("fd"), 0],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("dbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                                [sym("cap"), sym("i64"), 4096],
                                [sym("out"), sym("i64"), sym("scratch")],
                                [sym("is_mmap"), sym("i64"), 0],
                                [sym("used"), sym("i64"), 0]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("out"), 0],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("out"), [sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<="), sym("out"), 0], [sym("u>"), sym("out"), -4096]],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("close"), sym("fd")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                            [sym("ret")]
                                        ]
                                    ],
                                    [sym("set!"), sym("is_mmap"), 1]
                                ]
                            ],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [
                                    sym("let"),
                                    [[sym("nread"), sym("i64"), [sym("sys"), sym("getdents64"), sym("fd"), sym("dbuf"), 4096]]],
                                    [sym("if"), [sym("=="), sym("nread"), -4], [sym("continue")]],
                                    [sym("if"), [sym("<="), sym("nread"), 0], [sym("break")]],
                                    [
                                        sym("let"),
                                        [[sym("pos"), sym("i64"), 0]],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("pos"), sym("nread")],
                                            [
                                                sym("let*"),
                                                [
                                                    [sym("ent"), sym("i64"), [sym("+"), sym("dbuf"), sym("pos")]],
                                                    [
                                                        sym("b0"),
                                                        sym("i64"),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ent")], 16]]
                                                    ],
                                                    [
                                                        sym("b1"),
                                                        sym("i64"),
                                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ent")], 17]]
                                                    ],
                                                    [sym("reclen"), sym("i64"), [sym("or"), sym("b0"), [sym("shl"), sym("b1"), 8]]]
                                                ],
                                                [sym("if"), [sym("<="), sym("reclen"), 0], [sym("break")]],
                                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), sym("reclen")]],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [sym("name_p"), sym("i64"), [sym("+"), sym("ent"), 19]],
                                                        [
                                                            sym("c0"),
                                                            sym("i64"),
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 0]]
                                                        ],
                                                        [sym("skip"), sym("i64"), 0]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("c0"), 46],
                                                        [
                                                            sym("let"),
                                                            [
                                                                [
                                                                    sym("c1"),
                                                                    sym("i64"),
                                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 1]]
                                                                ]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [sym("=="), sym("c1"), 0],
                                                                [sym("set!"), sym("skip"), 1],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym("=="), sym("c1"), 46],
                                                                        [
                                                                            sym("=="),
                                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], 2]],
                                                                            0
                                                                        ]
                                                                    ],
                                                                    [sym("set!"), sym("skip"), 1]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("skip"), 0],
                                                        [
                                                            sym("let"),
                                                            [[sym("nlen"), sym("i64"), 0]],
                                                            [
                                                                sym("while"),
                                                                [
                                                                    sym("!="),
                                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("name_p")], sym("nlen")]],
                                                                    0
                                                                ],
                                                                [sym("set!"), sym("nlen"), [sym("+"), sym("nlen"), 1]]
                                                            ],
                                                            [
                                                                sym("let"),
                                                                [[sym("need"), sym("i64"), [sym("+"), [sym("+"), sym("used"), sym("nlen")], 1]]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("u>"), sym("need"), sym("cap")],
                                                                    [
                                                                        sym("let"),
                                                                        [[sym("ncap"), sym("i64"), [sym("shl"), sym("cap"), 1]]],
                                                                        [
                                                                            sym("while"),
                                                                            [sym("u<"), sym("ncap"), sym("need")],
                                                                            [sym("set!"), sym("ncap"), [sym("shl"), sym("ncap"), 1]]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("u>"), sym("ncap"), 268435456],
                                                                            [
                                                                                sym("progn"),
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("!="), sym("is_mmap"), 0],
                                                                                    [sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                                                                ],
                                                                                [sym("sys-void"), sym("close"), sym("fd")],
                                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                                                                [sym("ret")]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("let"),
                                                                            [[sym("nout"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("ncap"), 3, 34, -1, 0]]],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("or"), [sym("<="), sym("nout"), 0], [sym("u>"), sym("nout"), -4096]],
                                                                                [
                                                                                    sym("progn"),
                                                                                    [
                                                                                        sym("if"),
                                                                                        [sym("!="), sym("is_mmap"), 0],
                                                                                        [sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                                                                    ],
                                                                                    [sym("sys-void"), sym("close"), sym("fd")],
                                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                                                                    [sym("ret")]
                                                                                ]
                                                                            ],
                                                                            [sym("call-void"), "rt_acr_dio_memcpy", sym("nout"), sym("out"), sym("used")],
                                                                            [
                                                                                sym("if"),
                                                                                [sym("!="), sym("is_mmap"), 0],
                                                                                [sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                                                            ],
                                                                            [sym("set!"), sym("out"), sym("nout")],
                                                                            [sym("set!"), sym("cap"), sym("ncap")],
                                                                            [sym("set!"), sym("is_mmap"), 1]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            [
                                                                sym("call-void"),
                                                                "rt_acr_dio_memcpy",
                                                                [sym("+"), sym("out"), sym("used")],
                                                                sym("name_p"),
                                                                [sym("+"), sym("nlen"), 1]
                                                            ],
                                                            [sym("set!"), sym("used"), [sym("+"), [sym("+"), sym("used"), sym("nlen")], 1]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("out")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, sym("used")],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("job")],
                                72,
                                [sym("if"), [sym("!="), sym("is_mmap"), 0], sym("cap"), 0]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_exec_fail_job",
            [
                [sym("job"), sym("i64")],
                [sym("cmd0"), sym("i64")],
                [sym("in_rd"), sym("i64")],
                [sym("in_wr"), sym("i64")],
                [sym("out_rd"), sym("i64")],
                [sym("out_wr"), sym("i64")],
                [sym("err_rd"), sym("i64")],
                [sym("err_wr"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("sys-void"), sym("close"), sym("in_rd")],
            [sym("sys-void"), sym("close"), sym("in_wr")],
            [sym("sys-void"), sym("close"), sym("out_rd")],
            [sym("sys-void"), sym("close"), sym("out_wr")],
            [sym("sys-void"), sym("close"), sym("err_rd")],
            [sym("sys-void"), sym("close"), sym("err_wr")],
            [
                sym("let"),
                [
                    [sym("ob"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536, 0]],
                    [sym("eb"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536, 0]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("ob"), 0], [sym("<="), sym("eb"), 0]],
                    [
                        sym("progn"),
                        [sym("if"), [sym(">"), sym("ob"), 0], [sym("sys-void"), sym("munmap"), sym("ob"), 65536]],
                        [sym("if"), [sym(">"), sym("eb"), 0], [sym("sys-void"), sym("munmap"), sym("eb"), 65536]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("el"), sym("i64"), [sym("call"), "rt_w1s_exec_fail_text", sym("eb"), 65536, sym("cmd0")]],
                        [sym("jp"), sym("ptr"), [sym("i64->ptr"), sym("job")]]
                    ],
                    [sym("store"), sym("i64"), sym("jp"), 56, 127],
                    [sym("store"), sym("i64"), sym("jp"), 64, sym("ob")],
                    [sym("store"), sym("i64"), sym("jp"), 72, 0],
                    [sym("store"), sym("i64"), sym("jp"), 80, 65536],
                    [sym("store"), sym("i64"), sym("jp"), 96, sym("eb")],
                    [sym("store"), sym("i64"), sym("jp"), 104, sym("el")],
                    [sym("store"), sym("i64"), sym("jp"), 112, 65536],
                    [sym("store"), sym("i64"), sym("jp"), 88, 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_exec_sys_exec",
            [[sym("job"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("av_buf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24]],
                    [sym("in_buf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32]],
                    [sym("sin_len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40]],
                    [sym("sb_rem"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48]],
                    [sym("p1"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("p2"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("p3"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("r1"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p1"), 524288]]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("r1"), 0],
                    [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1], [sym("ret")]]
                ],
                [
                    sym("let"),
                    [[sym("r2"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p2"), 524288]]],
                    [
                        sym("if"),
                        [sym("<"), sym("r2"), 0],
                        [
                            sym("progn"),
                            [
                                sym("sys-void"),
                                sym("close"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 0]]
                            ],
                            [
                                sym("sys-void"),
                                sym("close"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 4]]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                            [sym("ret")]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("r3"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p3"), 524288]]],
                    [
                        sym("if"),
                        [sym("<"), sym("r3"), 0],
                        [
                            sym("progn"),
                            [
                                sym("sys-void"),
                                sym("close"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 0]]
                            ],
                            [
                                sym("sys-void"),
                                sym("close"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 4]]
                            ],
                            [
                                sym("sys-void"),
                                sym("close"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p2")], 0]]
                            ],
                            [
                                sym("sys-void"),
                                sym("close"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p2")], 4]]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                            [sym("ret")]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("in_rd"),
                            sym("i64"),
                            [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 0]]
                        ],
                        [
                            sym("in_wr"),
                            sym("i64"),
                            [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p1")], 4]]
                        ],
                        [
                            sym("out_rd"),
                            sym("i64"),
                            [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p2")], 0]]
                        ],
                        [
                            sym("out_wr"),
                            sym("i64"),
                            [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p2")], 4]]
                        ],
                        [
                            sym("err_rd"),
                            sym("i64"),
                            [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p3")], 0]]
                        ],
                        [
                            sym("err_wr"),
                            sym("i64"),
                            [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p3")], 4]]
                        ],
                        [sym("pid"), sym("i64"), [sym("sys"), sym("clone"), 17, 0, 0, 0, 0]]
                    ],
                    [
                        sym("impl"),
                        [
                            sym("darwin"),
                            [
                                sym("let"),
                                [[sym("cmd0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], 0]]],
                                [
                                    sym("set!"),
                                    sym("pid"),
                                    [
                                        sym("call"),
                                        "rt_pal_spawn_exec_search",
                                        sym("cmd0"),
                                        sym("av_buf"),
                                        0,
                                        sym("in_rd"),
                                        sym("out_wr"),
                                        sym("err_wr")
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("call"), "rt_w1s_exec_fail_p", sym("pid")], 0],
                                    [
                                        sym("progn"),
                                        [
                                            sym("call-void"),
                                            "rt_acr_dio_exec_fail_job",
                                            sym("job"),
                                            sym("cmd0"),
                                            sym("in_rd"),
                                            sym("in_wr"),
                                            sym("out_rd"),
                                            sym("out_wr"),
                                            sym("err_rd"),
                                            sym("err_wr")
                                        ],
                                        [sym("ret")]
                                    ]
                                ]
                            ]
                        ],
                        [sym("portable")]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("pid"), 0],
                        [
                            sym("progn"),
                            [sym("sys-void"), sym("close"), sym("in_rd")],
                            [sym("sys-void"), sym("close"), sym("in_wr")],
                            [sym("sys-void"), sym("close"), sym("out_rd")],
                            [sym("sys-void"), sym("close"), sym("out_wr")],
                            [sym("sys-void"), sym("close"), sym("err_rd")],
                            [sym("sys-void"), sym("close"), sym("err_wr")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                            [sym("ret")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("pid"), 0],
                        [
                            sym("let"),
                            [
                                [sym("cmd0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], 0]],
                                [
                                    sym("envp"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0]
                                ],
                                [sym("pbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512]]]
                            ],
                            [sym("call-void"), "rt_w1s_sig_dfl_child"],
                            [
                                sym("if"),
                                [sym("!="), sym("in_rd"), 0],
                                [sym("sys-void"), sym("dup3"), sym("in_rd"), 0, 0],
                                [sym("sys-void"), sym("fcntl"), 0, 2, 0]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("out_wr"), 1],
                                [sym("sys-void"), sym("dup3"), sym("out_wr"), 1, 0],
                                [sym("sys-void"), sym("fcntl"), 1, 2, 0]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("err_wr"), 2],
                                [sym("sys-void"), sym("dup3"), sym("err_wr"), 2, 0],
                                [sym("sys-void"), sym("fcntl"), 2, 2, 0]
                            ],
                            [sym("call-void"), "rt_w1s_close_gt2", sym("in_rd")],
                            [sym("call-void"), "rt_w1s_close_gt2", sym("in_wr")],
                            [sym("call-void"), "rt_w1s_close_gt2", sym("out_rd")],
                            [sym("call-void"), "rt_w1s_close_gt2", sym("out_wr")],
                            [sym("call-void"), "rt_w1s_close_gt2", sym("err_rd")],
                            [sym("call-void"), "rt_w1s_close_gt2", sym("err_wr")],
                            [
                                sym("let"),
                                [[sym("has_slash"), sym("i64"), 0], [sym("clen"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [
                                        sym("and"),
                                        [sym("<"), sym("clen"), 480],
                                        [
                                            sym("!="),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd0")], sym("clen")]],
                                            0
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("=="),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd0")], sym("clen")]],
                                            47
                                        ],
                                        [sym("set!"), sym("has_slash"), 1]
                                    ],
                                    [sym("set!"), sym("clen"), [sym("+"), sym("clen"), 1]]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("has_slash"), 0],
                                    [sym("sys-void"), sym("execve"), sym("cmd0"), sym("av_buf"), sym("envp")],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("clen"), 0],
                                        [
                                            sym("progn"),
                                            [
                                                sym("call-void"),
                                                "rt_w1s_exec_try_pfx",
                                                [sym("data"), "acr_d_dio_usrbin"],
                                                sym("cmd0"),
                                                sym("pbuf"),
                                                sym("av_buf"),
                                                sym("envp")
                                            ],
                                            [
                                                sym("call-void"),
                                                "rt_w1s_exec_try_pfx",
                                                [sym("data"), "acr_d_dio_bin"],
                                                sym("cmd0"),
                                                sym("pbuf"),
                                                sym("av_buf"),
                                                sym("envp")
                                            ],
                                            [
                                                sym("call-void"),
                                                "rt_w1s_exec_try_pfx",
                                                [sym("data"), "acr_d_dio_usrlocbin"],
                                                sym("cmd0"),
                                                sym("pbuf"),
                                                sym("av_buf"),
                                                sym("envp")
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "acr_d_dio_sexec_pre"]],
                                [sym("call-void"), "rt_write_all", 2, sym("cmd0"), sym("clen")],
                                [
                                    sym("if"),
                                    [sym("!="), sym("has_slash"), 0],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "acr_d_dio_sexec_post2"]],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "acr_d_dio_sexec_post"]]
                                ],
                                [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "acr_d_dio_nl"]],
                                [sym("sys-void"), sym("exit_group"), 127]
                            ]
                        ]
                    ],
                    [sym("call"), "rt_acr_dio_publish_child", sym("job"), sym("pid")],
                    [sym("sys-void"), sym("close"), sym("in_rd")],
                    [sym("sys-void"), sym("close"), sym("out_wr")],
                    [sym("sys-void"), sym("close"), sym("err_wr")],
                    [
                        sym("let"),
                        [
                            [sym("sin_off"), sym("i64"), 0],
                            [sym("in_open"), sym("i64"), 0],
                            [sym("out_open"), sym("i64"), 1],
                            [sym("err_open"), sym("i64"), 1],
                            [sym("out_buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536, 0]],
                            [sym("out_used"), sym("i64"), 0],
                            [sym("out_cap"), sym("i64"), 65536],
                            [sym("err_buf"), sym("i64"), [sym("call"), "rt_w1s_mmap_anon", 65536, 0]],
                            [sym("err_used"), sym("i64"), 0],
                            [sym("err_cap"), sym("i64"), 65536],
                            [sym("grow_rc"), sym("i64"), 0],
                            [sym("blocked"), sym("i64"), 0],
                            [sym("scnt"), sym("i64"), [sym("sym-addr"), "acr_dio_slow"]],
                            [sym("pfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 24]]],
                            [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                            [sym("wst"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("sin_len"), 0],
                            [
                                sym("progn"),
                                [sym("sys-void"), sym("fcntl"), sym("in_wr"), 4, 2048],
                                [sym("set!"), sym("in_open"), 1]
                            ],
                            [sym("sys-void"), sym("close"), sym("in_wr")]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("out_buf"), 0], [sym("<="), sym("err_buf"), 0]],
                            [sym("set!"), sym("grow_rc"), -1],
                            [
                                sym("while"),
                                [sym("!="), [sym("or"), [sym("or"), sym("out_open"), sym("err_open")], sym("in_open")], 0],
                                [sym("if"), [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0], [sym("break")]],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("pfd")],
                                    0,
                                    [sym("trunc"), sym("i32"), [sym("if"), [sym("!="), sym("out_open"), 0], sym("out_rd"), -1]]
                                ],
                                [
                                    sym("store"),
                                    sym("i16"),
                                    [sym("i64->ptr"), sym("pfd")],
                                    4,
                                    [sym("trunc"), sym("i16"), [sym("if"), [sym("!="), sym("out_open"), 0], 1, 0]]
                                ],
                                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6, [sym("trunc"), sym("i16"), 0]],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("pfd")],
                                    8,
                                    [sym("trunc"), sym("i32"), [sym("if"), [sym("!="), sym("err_open"), 0], sym("err_rd"), -1]]
                                ],
                                [
                                    sym("store"),
                                    sym("i16"),
                                    [sym("i64->ptr"), sym("pfd")],
                                    12,
                                    [sym("trunc"), sym("i16"), [sym("if"), [sym("!="), sym("err_open"), 0], 1, 0]]
                                ],
                                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 14, [sym("trunc"), sym("i16"), 0]],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("pfd")],
                                    16,
                                    [sym("trunc"), sym("i32"), [sym("if"), [sym("!="), sym("in_open"), 0], sym("in_wr"), -1]]
                                ],
                                [
                                    sym("store"),
                                    sym("i16"),
                                    [sym("i64->ptr"), sym("pfd")],
                                    20,
                                    [sym("trunc"), sym("i16"), [sym("if"), [sym("!="), sym("in_open"), 0], 4, 0]]
                                ],
                                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 22, [sym("trunc"), sym("i16"), 0]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 20000000],
                                [
                                    sym("let"),
                                    [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd"), 3, sym("ts"), 0, 8]]],
                                    [sym("if"), [sym("=="), sym("prc"), -4], [sym("continue")]],
                                    [sym("if"), [sym("<"), sym("prc"), 0], [sym("break")]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("prc"), 0],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [sym("=="), sym("blocked"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("set!"), sym("blocked"), 1],
                                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, 1]
                                                ]
                                            ],
                                            [sym("call-void"), "rt_acr_dio_maybe_grow"],
                                            [sym("continue")]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("in_open"), 0],
                                            [
                                                sym("!="),
                                                [
                                                    sym("and"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 22]],
                                                    65535
                                                ],
                                                0
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("rem_in"), sym("i64"), [sym("-"), sym("sin_len"), sym("sin_off")]]],
                                            [
                                                sym("if"),
                                                [sym("<="), sym("rem_in"), 0],
                                                [sym("progn"), [sym("sys-void"), sym("close"), sym("in_wr")], [sym("set!"), sym("in_open"), 0]],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("wrc"),
                                                            sym("i64"),
                                                            [sym("sys"), sym("write"), sym("in_wr"), [sym("+"), sym("in_buf"), sym("sin_off")], sym("rem_in")]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("and"), [sym("!="), sym("wrc"), -4], [sym("!="), sym("wrc"), -11]],
                                                        [
                                                            sym("if"),
                                                            [sym("<="), sym("wrc"), 0],
                                                            [sym("progn"), [sym("sys-void"), sym("close"), sym("in_wr")], [sym("set!"), sym("in_open"), 0]],
                                                            [
                                                                sym("progn"),
                                                                [sym("set!"), sym("sin_off"), [sym("+"), sym("sin_off"), sym("wrc")]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("u>="), sym("sin_off"), sym("sin_len")],
                                                                    [sym("progn"), [sym("sys-void"), sym("close"), sym("in_wr")], [sym("set!"), sym("in_open"), 0]]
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
                                        [
                                            sym("and"),
                                            [sym("!="), sym("out_open"), 0],
                                            [
                                                sym("!="),
                                                [
                                                    sym("and"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6]],
                                                    65535
                                                ],
                                                0
                                            ]
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [sym("u>"), [sym("+"), sym("out_used"), 4096], sym("out_cap")],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("nb"),
                                                            sym("i64"),
                                                            [
                                                                sym("call"),
                                                                "rt_acr_dio_grow_buf",
                                                                sym("out_buf"),
                                                                sym("out_used"),
                                                                sym("out_cap"),
                                                                sym("err_cap"),
                                                                sym("sb_rem")
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("<="), sym("nb"), 0],
                                                        [sym("progn"), [sym("set!"), sym("grow_rc"), sym("nb")], [sym("break")]]
                                                    ],
                                                    [sym("set!"), sym("out_buf"), sym("nb")],
                                                    [sym("set!"), sym("out_cap"), [sym("shl"), sym("out_cap"), 1]]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("rrc"),
                                                        sym("i64"),
                                                        [sym("sys"), sym("read"), sym("out_rd"), [sym("+"), sym("out_buf"), sym("out_used")], 4096]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("rrc"), -4],
                                                    [
                                                        sym("if"),
                                                        [sym("<="), sym("rrc"), 0],
                                                        [sym("progn"), [sym("sys-void"), sym("close"), sym("out_rd")], [sym("set!"), sym("out_open"), 0]],
                                                        [sym("set!"), sym("out_used"), [sym("+"), sym("out_used"), sym("rrc")]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("!="), sym("err_open"), 0],
                                            [
                                                sym("!="),
                                                [
                                                    sym("and"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 14]],
                                                    65535
                                                ],
                                                0
                                            ]
                                        ],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [sym("u>"), [sym("+"), sym("err_used"), 4096], sym("err_cap")],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("nb"),
                                                            sym("i64"),
                                                            [
                                                                sym("call"),
                                                                "rt_acr_dio_grow_buf",
                                                                sym("err_buf"),
                                                                sym("err_used"),
                                                                sym("err_cap"),
                                                                sym("out_cap"),
                                                                sym("sb_rem")
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("<="), sym("nb"), 0],
                                                        [sym("progn"), [sym("set!"), sym("grow_rc"), sym("nb")], [sym("break")]]
                                                    ],
                                                    [sym("set!"), sym("err_buf"), sym("nb")],
                                                    [sym("set!"), sym("err_cap"), [sym("shl"), sym("err_cap"), 1]]
                                                ]
                                            ],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("rrc"),
                                                        sym("i64"),
                                                        [sym("sys"), sym("read"), sym("err_rd"), [sym("+"), sym("err_buf"), sym("err_used")], 4096]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("rrc"), -4],
                                                    [
                                                        sym("if"),
                                                        [sym("<="), sym("rrc"), 0],
                                                        [sym("progn"), [sym("sys-void"), sym("close"), sym("err_rd")], [sym("set!"), sym("err_open"), 0]],
                                                        [sym("set!"), sym("err_used"), [sym("+"), sym("err_used"), sym("rrc")]]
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
                            [sym("!="), sym("blocked"), 0],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, -1]
                        ],
                        [sym("if"), [sym("!="), sym("in_open"), 0], [sym("sys-void"), sym("close"), sym("in_wr")]],
                        [sym("if"), [sym("!="), sym("out_open"), 0], [sym("sys-void"), sym("close"), sym("out_rd")]],
                        [sym("if"), [sym("!="), sym("err_open"), 0], [sym("sys-void"), sym("close"), sym("err_rd")]],
                        [
                            sym("if"),
                            [sym("<"), sym("grow_rc"), 0],
                            [
                                sym("progn"),
                                [sym("sys-void"), sym("kill"), sym("pid"), 9],
                                [sym("call"), "rt_acr_dio_reap_child", sym("job"), sym("pid"), sym("wst"), -1],
                                [
                                    sym("if"),
                                    [sym(">"), sym("out_buf"), 0],
                                    [sym("sys-void"), sym("munmap"), sym("out_buf"), sym("out_cap")]
                                ],
                                [
                                    sym("if"),
                                    [sym(">"), sym("err_buf"), 0],
                                    [sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("job")],
                                    88,
                                    [sym("if"), [sym("=="), sym("grow_rc"), -2], 2, 1]
                                ],
                                [sym("ret")]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wst")], 0, 0],
                        [sym("call"), "rt_acr_dio_reap_child", sym("job"), sym("pid"), sym("wst"), -1],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("status"),
                                    sym("i64"),
                                    [
                                        sym("and"),
                                        [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("wst")], 0]],
                                        65535
                                    ]
                                ],
                                [sym("sig"), sym("i64"), [sym("and"), sym("status"), 127]],
                                [
                                    sym("code"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("sig"), 0],
                                        [sym("and"), [sym("shr"), sym("status"), 8], 255],
                                        [sym("-"), 0, sym("sig")]
                                    ]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("code")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, sym("out_buf")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, sym("out_used")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80, sym("out_cap")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 96, sym("err_buf")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 104, sym("err_used")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 112, sym("err_cap")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_publish_child",
            [[sym("job"), sym("i64")], [sym("pid"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 8]],
                    [sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64]],
                    [sym("marked"), sym("i64"), 0]
                ],
                [sym("call-void"), "rt_spin_lock", sym("mlk")],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("job")], 120, sym("pid")],
                [
                    sym("if"),
                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2],
                    [sym("set!"), sym("marked"), 1]
                ],
                [sym("call-void"), "rt_spin_unlock", sym("mlk")],
                [sym("if"), [sym("!="), sym("marked"), 0], [sym("sys-void"), sym("kill"), sym("pid"), 9]],
                [sym("ret"), sym("marked")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_cancelled",
            [[sym("job"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 8]]],
                [sym("if"), [sym("=="), sym("act"), 0], [sym("ret"), 0]],
                [
                    sym("ret"),
                    [sym("if"), [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("act")], 192], 2], 1, 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_unpublish_child",
            [[sym("job"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("job")], 120, -1],
            [
                sym("let"),
                [[sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 8]]],
                [
                    sym("if"),
                    [sym("!="), sym("act"), 0],
                    [
                        sym("let"),
                        [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64]]],
                        [sym("call-void"), "rt_spin_lock", sym("mlk")],
                        [sym("call-void"), "rt_spin_unlock", sym("mlk")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_reap_child",
            [
                [sym("job"), sym("i64")],
                [sym("pid"), sym("i64")],
                [sym("wst"), sym("i64")],
                [sym("slot"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("si"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]], [sym("wrc"), sym("i64"), 0]],
                [
                    sym("impl"),
                    [
                        sym("apple"),
                        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("si")], 0, [sym("trunc"), sym("i32"), 0]],
                        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("si")], 12, [sym("trunc"), sym("i32"), 0]],
                        [
                            sym("let"),
                            [[sym("nh"), sym("i64"), [sym("call"), "rt_pal_waitid_exited_nowait_nohang", sym("pid"), sym("si")]]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), sym("nh"), -4],
                                    [
                                        sym("and"),
                                        [sym("=="), sym("nh"), 0],
                                        [
                                            sym("=="),
                                            [sym("load"), sym("i32"), [sym("i64->ptr"), sym("si")], 12],
                                            [sym("trunc"), sym("i32"), 0]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("scnt"), sym("i64"), [sym("sym-addr"), "acr_dio_slow"]]],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, 1],
                                    [sym("call-void"), "rt_acr_dio_maybe_grow"],
                                    [
                                        sym("while"),
                                        [sym("=="), [sym("call"), "rt_pal_waitid_exited_nowait", sym("pid"), sym("si")], -4],
                                        [sym("set!"), sym("pid"), sym("pid")]
                                    ],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, -1]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("portable"),
                        [sym("store"), sym("i32"), [sym("i64->ptr"), sym("si")], 0, [sym("trunc"), sym("i32"), 0]],
                        [
                            sym("let"),
                            [[sym("nh"), sym("i64"), [sym("sys"), sym("waitid"), 1, sym("pid"), sym("si"), 16777221, 0]]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), sym("nh"), -4],
                                    [
                                        sym("and"),
                                        [sym("=="), sym("nh"), 0],
                                        [
                                            sym("=="),
                                            [sym("load"), sym("i32"), [sym("i64->ptr"), sym("si")], 0],
                                            [sym("trunc"), sym("i32"), 0]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("scnt"), sym("i64"), [sym("sym-addr"), "acr_dio_slow"]]],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, 1],
                                    [sym("call-void"), "rt_acr_dio_maybe_grow"],
                                    [
                                        sym("while"),
                                        [sym("=="), [sym("sys"), sym("waitid"), 1, sym("pid"), sym("si"), 16777220, 0], -4],
                                        [sym("set!"), sym("pid"), sym("pid")]
                                    ],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, -1]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_acr_dio_unpublish_child", sym("job")],
                [
                    sym("if"),
                    [sym(">="), sym("slot"), 0],
                    [
                        sym("let"),
                        [
                            [
                                sym("ref_addr"),
                                sym("i64"),
                                [sym("+"), [sym("sym-addr"), "acr_dio_proc_refs"], [sym("shl"), sym("slot"), 3]]
                            ],
                            [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 1000000],
                        [
                            sym("while"),
                            [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("ref_addr")], 0], 0],
                            [sym("sys-void"), sym("nanosleep"), sym("ts"), 0]
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [sym("set!"), sym("wrc"), [sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 0, 0]],
                    [sym("if"), [sym("!="), sym("wrc"), -4], [sym("break")]]
                ],
                [sym("ret"), sym("wrc")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_exec_proc_spawn",
            [[sym("job"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("av_buf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24]],
                    [sym("slot_idx"), sym("i64"), -1],
                    [sym("handle_i"), sym("i64"), 0],
                    [sym("tab"), sym("i64"), [sym("sym-addr"), "rt_proc_tab"]]
                ],
                [sym("call-void"), "rt_w1s_proc_lock"],
                [
                    sym("let"),
                    [[sym("i"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), 64],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("i"), 5]]], 0],
                                0
                            ],
                            [sym("progn"), [sym("set!"), sym("slot_idx"), sym("i")], [sym("break")]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("slot_idx"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w1s_proc_unlock"],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 4],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("gp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_proc_generation"]]],
                        [sym("gen"), sym("i64"), [sym("load"), sym("i64"), sym("gp"), 0]]
                    ],
                    [
                        sym("if"),
                        [sym("u>="), sym("gen"), 281474976710655],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1s_proc_unlock"],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 4],
                            [sym("ret")]
                        ]
                    ],
                    [sym("set!"), sym("gen"), [sym("+"), sym("gen"), 1]],
                    [sym("store"), sym("i64"), sym("gp"), 0, sym("gen")],
                    [sym("set!"), sym("handle_i"), [sym("or"), [sym("shl"), sym("gen"), 6], sym("slot_idx")]],
                    [
                        sym("let"),
                        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("slot_idx"), 5]]]]],
                        [sym("store"), sym("i64"), sym("sp"), 0, -1],
                        [sym("store"), sym("i64"), sym("sp"), 8, 0],
                        [sym("store"), sym("i64"), sym("sp"), 16, -1],
                        [sym("store"), sym("i64"), sym("sp"), 24, -1]
                    ]
                ],
                [sym("call-void"), "rt_w1s_proc_unlock"],
                [
                    sym("let*"),
                    [
                        [sym("p_in"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                        [sym("p_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                        [sym("r1"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p_in"), 524288]]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("r1"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1s_proc_lock"],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("slot_idx"), 5]]],
                                0,
                                0
                            ],
                            [sym("call-void"), "rt_w1s_proc_unlock"],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                            [sym("ret")]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("r2"), sym("i64"), [sym("sys"), sym("pipe2"), sym("p_out"), 524288]]],
                        [
                            sym("if"),
                            [sym("<"), sym("r2"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("sys-void"),
                                    sym("close"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_in")], 0]]
                                ],
                                [
                                    sym("sys-void"),
                                    sym("close"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_in")], 4]]
                                ],
                                [sym("call-void"), "rt_w1s_proc_lock"],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("slot_idx"), 5]]],
                                    0,
                                    0
                                ],
                                [sym("call-void"), "rt_w1s_proc_unlock"],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                [sym("ret")]
                            ]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("in_rd"),
                                sym("i64"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_in")], 0]]
                            ],
                            [
                                sym("in_wr"),
                                sym("i64"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_in")], 4]]
                            ],
                            [
                                sym("out_rd"),
                                sym("i64"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_out")], 0]]
                            ],
                            [
                                sym("out_wr"),
                                sym("i64"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p_out")], 4]]
                            ],
                            [sym("pid"), sym("i64"), [sym("sys"), sym("clone"), 17, 0, 0, 0, 0]]
                        ],
                        [
                            sym("impl"),
                            [
                                sym("darwin"),
                                [
                                    sym("set!"),
                                    sym("pid"),
                                    [
                                        sym("call"),
                                        "rt_pal_spawn_exec_search",
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], 0],
                                        sym("av_buf"),
                                        0,
                                        sym("in_rd"),
                                        sym("out_wr"),
                                        -1
                                    ]
                                ]
                            ],
                            [sym("portable")]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("pid"), 0],
                            [
                                sym("progn"),
                                [sym("sys-void"), sym("close"), sym("in_rd")],
                                [sym("sys-void"), sym("close"), sym("in_wr")],
                                [sym("sys-void"), sym("close"), sym("out_rd")],
                                [sym("sys-void"), sym("close"), sym("out_wr")],
                                [sym("call-void"), "rt_w1s_proc_lock"],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("slot_idx"), 5]]],
                                    0,
                                    0
                                ],
                                [sym("call-void"), "rt_w1s_proc_unlock"],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("pid"), 0],
                            [
                                sym("let"),
                                [
                                    [sym("cmd0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("av_buf")], 0]],
                                    [
                                        sym("envp"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0]
                                    ],
                                    [sym("pbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 512]]]
                                ],
                                [sym("call-void"), "rt_w1s_sig_dfl_child"],
                                [
                                    sym("if"),
                                    [sym("=="), sym("in_rd"), 0],
                                    [sym("sys-void"), sym("fcntl"), 0, 2, 0],
                                    [sym("sys-void"), sym("dup3"), sym("in_rd"), 0, 0]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("out_wr"), 1],
                                    [sym("sys-void"), sym("fcntl"), 1, 2, 0],
                                    [sym("sys-void"), sym("dup3"), sym("out_wr"), 1, 0]
                                ],
                                [sym("call-void"), "rt_w1s_close_gt2", sym("in_rd")],
                                [sym("call-void"), "rt_w1s_close_gt2", sym("in_wr")],
                                [sym("call-void"), "rt_w1s_close_gt2", sym("out_rd")],
                                [sym("call-void"), "rt_w1s_close_gt2", sym("out_wr")],
                                [
                                    sym("let"),
                                    [[sym("has_slash"), sym("i64"), 0], [sym("clen"), sym("i64"), 0]],
                                    [
                                        sym("while"),
                                        [
                                            sym("and"),
                                            [sym("<"), sym("clen"), 480],
                                            [
                                                sym("!="),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd0")], sym("clen")]],
                                                0
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("=="),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("cmd0")], sym("clen")]],
                                                47
                                            ],
                                            [sym("set!"), sym("has_slash"), 1]
                                        ],
                                        [sym("set!"), sym("clen"), [sym("+"), sym("clen"), 1]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("has_slash"), 0],
                                        [sym("sys-void"), sym("execve"), sym("cmd0"), sym("av_buf"), sym("envp")],
                                        [
                                            sym("if"),
                                            [sym(">"), sym("clen"), 0],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("call-void"),
                                                    "rt_w1s_exec_try_pfx",
                                                    [sym("data"), "acr_d_dio_usrbin"],
                                                    sym("cmd0"),
                                                    sym("pbuf"),
                                                    sym("av_buf"),
                                                    sym("envp")
                                                ],
                                                [
                                                    sym("call-void"),
                                                    "rt_w1s_exec_try_pfx",
                                                    [sym("data"), "acr_d_dio_bin"],
                                                    sym("cmd0"),
                                                    sym("pbuf"),
                                                    sym("av_buf"),
                                                    sym("envp")
                                                ],
                                                [
                                                    sym("call-void"),
                                                    "rt_w1s_exec_try_pfx",
                                                    [sym("data"), "acr_d_dio_usrlocbin"],
                                                    sym("cmd0"),
                                                    sym("pbuf"),
                                                    sym("av_buf"),
                                                    sym("envp")
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "acr_d_dio_pspawn_pre"]],
                                    [sym("call-void"), "rt_write_all", 2, sym("cmd0"), sym("clen")],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("has_slash"), 0],
                                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "acr_d_dio_sexec_post2"]],
                                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "acr_d_dio_sexec_post"]]
                                    ],
                                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "acr_d_dio_nl"]],
                                    [sym("sys-void"), sym("exit_group"), 127]
                                ]
                            ]
                        ],
                        [sym("sys-void"), sym("close"), sym("in_rd")],
                        [sym("sys-void"), sym("close"), sym("out_wr")],
                        [sym("sys-void"), sym("fcntl"), sym("in_wr"), 4, 2048],
                        [sym("sys-void"), sym("fcntl"), sym("out_rd"), 4, 2048],
                        [sym("call-void"), "rt_w1s_proc_lock"],
                        [
                            sym("let"),
                            [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tab"), [sym("shl"), sym("slot_idx"), 5]]]]],
                            [sym("store"), sym("i64"), sym("sp"), 8, sym("pid")],
                            [sym("store"), sym("i64"), sym("sp"), 16, sym("in_wr")],
                            [sym("store"), sym("i64"), sym("sp"), 24, sym("out_rd")],
                            [sym("store"), sym("i64"), sym("sp"), 0, sym("handle_i")],
                            [
                                sym("xadd"),
                                sym("i64"),
                                [
                                    sym("i64->ptr"),
                                    [sym("+"), [sym("sym-addr"), "acr_dio_proc_refs"], [sym("shl"), sym("slot_idx"), 3]]
                                ],
                                0,
                                1
                            ]
                        ],
                        [sym("call-void"), "rt_w1s_proc_unlock"],
                        [sym("call"), "rt_acr_dio_publish_child", sym("job"), sym("pid")],
                        [sym("call-void"), "rt_acr_dio_unpublish_child", sym("job")],
                        [
                            sym("xadd"),
                            sym("i64"),
                            [
                                sym("i64->ptr"),
                                [sym("+"), [sym("sym-addr"), "acr_dio_proc_refs"], [sym("shl"), sym("slot_idx"), 3]]
                            ],
                            0,
                            -1
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("handle_i")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_acr_dio_cancel_proc", sym("job"), sym("handle_i")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 6]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_exec_proc_write",
            [[sym("job"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("hi"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24]],
                    [sym("dbuf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32]],
                    [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40]],
                    [sym("slot"), sym("i64"), [sym("and"), sym("hi"), 63]],
                    [
                        sym("sp_i"),
                        sym("i64"),
                        [sym("+"), [sym("sym-addr"), "rt_proc_tab"], [sym("shl"), sym("slot"), 5]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("dlen"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w1s_proc_lock"],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 0], sym("hi")],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1s_proc_unlock"],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 5],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("old_fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 16]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 16, -1],
                            [sym("call-void"), "rt_w1s_proc_unlock"],
                            [sym("if"), [sym(">="), sym("old_fd"), 0], [sym("sys-void"), sym("close"), sym("old_fd")]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                            [sym("ret")]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_w1s_proc_lock"],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 0], sym("hi")],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w1s_proc_unlock"],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 5],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 16]],
                        [sym("pid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 8]]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("fd"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1s_proc_unlock"],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                            [sym("ret")]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("dupfd"), sym("i64"), [sym("sys"), sym("fcntl"), sym("fd"), 1030, 0]]],
                        [
                            sym("if"),
                            [sym("<"), sym("dupfd"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1s_proc_unlock"],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("xadd"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_dio_proc_refs"], [sym("shl"), sym("slot"), 3]]],
                            0,
                            1
                        ],
                        [sym("call-void"), "rt_w1s_proc_unlock"],
                        [sym("call"), "rt_acr_dio_publish_child", sym("job"), sym("pid")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [sym("call"), "rt_acr_dio_write_all", sym("dupfd"), sym("dbuf"), sym("dlen"), sym("job")]
                                ]
                            ],
                            [sym("sys-void"), sym("close"), sym("dupfd")],
                            [sym("call-void"), "rt_acr_dio_unpublish_child", sym("job")],
                            [
                                sym("xadd"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_dio_proc_refs"], [sym("shl"), sym("slot"), 3]]],
                                0,
                                -1
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("job")],
                                88,
                                [sym("if"), [sym("<"), sym("rc"), 0], 1, 0]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_acr_dio_cancel_proc", sym("job"), sym("hi")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 6]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_exec_proc_read_line",
            [[sym("job"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("hi"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24]],
                    [sym("sb_rem"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32]],
                    [sym("slot"), sym("i64"), [sym("and"), sym("hi"), 63]],
                    [
                        sym("sp_i"),
                        sym("i64"),
                        [sym("+"), [sym("sym-addr"), "rt_proc_tab"], [sym("shl"), sym("slot"), 5]]
                    ]
                ],
                [sym("call-void"), "rt_w1s_proc_lock"],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 0], sym("hi")],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w1s_proc_unlock"],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 5],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 24]],
                        [sym("pid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 8]]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("fd"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1s_proc_unlock"],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                            [sym("ret")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("shr"), sym("fd"), 32], 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1s_proc_unlock"],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 3],
                            [sym("ret")]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("dupfd"), sym("i64"), [sym("sys"), sym("fcntl"), sym("fd"), 1030, 0]]],
                        [
                            sym("if"),
                            [sym("<"), sym("dupfd"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1s_proc_unlock"],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("xadd"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_dio_proc_refs"], [sym("shl"), sym("slot"), 3]]],
                            0,
                            1
                        ],
                        [sym("call-void"), "rt_w1s_proc_unlock"],
                        [sym("call"), "rt_acr_dio_publish_child", sym("job"), sym("pid")],
                        [sym("call-void"), "rt_acr_dio_fd_read_line", sym("dupfd"), sym("hi"), sym("sb_rem"), sym("job")],
                        [sym("sys-void"), sym("close"), sym("dupfd")],
                        [sym("call-void"), "rt_acr_dio_unpublish_child", sym("job")],
                        [
                            sym("xadd"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "acr_dio_proc_refs"], [sym("shl"), sym("slot"), 3]]],
                            0,
                            -1
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88], 0],
                                    [
                                        sym("let"),
                                        [
                                            [sym("rbuf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]],
                                            [sym("rcap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 72]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("!="), sym("rbuf"), 0], [sym(">"), sym("rcap"), 0]],
                                            [sym("sys-void"), sym("munmap"), sym("rbuf"), sym("rcap")]
                                        ]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80, 0],
                                [sym("call-void"), "rt_acr_dio_cancel_proc", sym("job"), sym("hi")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 6]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_write_nonblock",
            [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64")],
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
                                    sym("write"),
                                    sym("fd"),
                                    [sym("+"), sym("buf"), sym("off")],
                                    [sym("-"), sym("n"), sym("off")]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                        [sym("if"), [sym("=="), sym("rc"), -11], [sym("ret"), 1, sym("off")]],
                        [sym("if"), [sym("<="), sym("rc"), 0], [sym("ret"), -1, sym("off")]],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                [sym("ret"), 0, sym("off")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_write_all",
            [
                [sym("fd"), sym("i64")],
                [sym("buf"), sym("i64")],
                [sym("n"), sym("i64")],
                [sym("job"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("off"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("off"), sym("n")],
                    [sym("if"), [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0], [sym("ret"), -1]],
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
                                    [sym("+"), sym("buf"), sym("off")],
                                    [sym("-"), sym("n"), sym("off")]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                        [
                            sym("if"),
                            [sym("=="), sym("rc"), -11],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 4, sym("job")], 0],
                                    [sym("ret"), -1]
                                ],
                                [sym("continue")]
                            ]
                        ],
                        [sym("if"), [sym("<="), sym("rc"), 0], [sym("ret"), -1]],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_cancel_proc",
            [[sym("job"), sym("i64")], [sym("hi"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("a0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24]],
                    [sym("r0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]],
                    [sym("e0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("hi")],
                [sym("call-void"), "rt_acr_dio_exec_proc_wait", sym("job")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("a0")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("r0")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, sym("e0")]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_exec_proc_wait",
            [[sym("job"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("hi"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24]],
                    [sym("slot"), sym("i64"), [sym("and"), sym("hi"), 63]],
                    [
                        sym("sp_i"),
                        sym("i64"),
                        [sym("+"), [sym("sym-addr"), "rt_proc_tab"], [sym("shl"), sym("slot"), 5]]
                    ]
                ],
                [sym("call-void"), "rt_w1s_proc_lock"],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 0], sym("hi")],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w1s_proc_unlock"],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 5],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("pid"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 8]],
                        [sym("in_w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 16]],
                        [sym("out_raw"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 24]],
                        [
                            sym("out_r"),
                            sym("i64"),
                            [sym("if"), [sym("<"), sym("out_raw"), 0], -1, [sym("and"), sym("out_raw"), 2147483647]]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 0, -1],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 8, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 16, -1],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 24, -1],
                    [sym("call-void"), "rt_w1s_proc_unlock"],
                    [sym("call"), "rt_acr_dio_publish_child", sym("job"), sym("pid")],
                    [sym("if"), [sym(">="), sym("in_w"), 0], [sym("sys-void"), sym("close"), sym("in_w")]],
                    [
                        sym("if"),
                        [sym(">="), sym("out_r"), 0],
                        [
                            sym("let"),
                            [[sym("dbuf"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 2048]]]],
                            [
                                sym("while"),
                                [sym("=="), 1, 1],
                                [sym("if"), [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0], [sym("break")]],
                                [
                                    sym("let"),
                                    [[sym("rc"), sym("i64"), [sym("sys"), sym("read"), sym("out_r"), sym("dbuf"), 2048]]],
                                    [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("rc"), -11],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("call"), "rt_acr_dio_wait_fd", sym("out_r"), 1, sym("job")], 0],
                                                [sym("break")]
                                            ],
                                            [sym("continue")]
                                        ]
                                    ],
                                    [sym("if"), [sym("<="), sym("rc"), 0], [sym("break")]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("wst"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]], [sym("wrc"), sym("i64"), 0]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("wst")], 0, 0],
                        [
                            sym("set!"),
                            sym("wrc"),
                            [sym("call"), "rt_acr_dio_reap_child", sym("job"), sym("pid"), sym("wst"), sym("slot")]
                        ],
                        [sym("if"), [sym(">="), sym("out_r"), 0], [sym("sys-void"), sym("close"), sym("out_r")]],
                        [sym("call-void"), "rt_w1s_proc_lock"],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sp_i")], 0, 0],
                        [sym("call-void"), "rt_w1s_proc_unlock"],
                        [
                            sym("if"),
                            [sym("<"), sym("wrc"), 0],
                            [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1], [sym("ret")]]
                        ],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("status"),
                                    sym("i64"),
                                    [
                                        sym("and"),
                                        [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("wst")], 0]],
                                        65535
                                    ]
                                ],
                                [sym("sig"), sym("i64"), [sym("and"), sym("status"), 127]],
                                [
                                    sym("code"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("sig"), 0],
                                        [sym("and"), [sym("shr"), sym("status"), 8], 255],
                                        [sym("+"), 128, sym("sig")]
                                    ]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("code")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_exec_write_slow",
            [[sym("job"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24]],
                    [sym("buf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 32]],
                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 40]],
                    [sym("mflags"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 48]],
                    [sym("cpath"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 96]],
                    [sym("oflags"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 104]],
                    [sym("mode"), sym("i64"), [sym("and"), sym("mflags"), 4095]],
                    [sym("scnt"), sym("i64"), [sym("sym-addr"), "acr_dio_slow"]],
                    [sym("qcnt"), sym("i64"), [sym("sym-addr"), "acr_dio_queued"]],
                    [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                    [sym("pfd"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                    [sym("blocked"), sym("i64"), 0],
                    [sym("off"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("fd"), 0],
                    [
                        sym("if"),
                        [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("!="), sym("blocked"), 0],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, -1]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                            [sym("ret")]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("ofd"),
                                sym("i64"),
                                [sym("sys"), sym("openat"), -100, sym("cpath"), sym("oflags"), sym("mode")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("ofd"), 0],
                            [sym("progn"), [sym("set!"), sym("fd"), sym("ofd")], [sym("break")]]
                        ],
                        [sym("if"), [sym("=="), sym("ofd"), -4], [sym("continue")]],
                        [
                            sym("if"),
                            [sym("!="), sym("ofd"), -6],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("!="), sym("blocked"), 0],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, -1]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("blocked"), 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("blocked"), 1],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, 1]
                            ]
                        ],
                        [sym("call-void"), "rt_acr_dio_maybe_grow"],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 20000000],
                        [sym("sys-void"), sym("nanosleep"), sym("ts"), 0],
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("!="), sym("blocked"), 0],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, -1]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("qcnt")], 0], 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("ofd2"),
                                        sym("i64"),
                                        [sym("sys"), sym("openat"), -100, sym("cpath"), sym("oflags"), sym("mode")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym(">="), sym("ofd2"), 0],
                                    [sym("progn"), [sym("set!"), sym("fd"), sym("ofd2")], [sym("break")]]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("ofd2"), -6], [sym("!="), sym("ofd2"), -4]],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym("!="), sym("blocked"), 0],
                                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, -1]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                        [sym("ret")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("blocked"), 0],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, -1]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, -1],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 8],
                                [sym("ret")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("off"), sym("n")],
                    [
                        sym("if"),
                        [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("!="), sym("blocked"), 0],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, -1]
                            ],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                            [sym("ret")]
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
                                    sym("write"),
                                    sym("fd"),
                                    [sym("+"), sym("buf"), sym("off")],
                                    [sym("-"), sym("n"), sym("off")]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                        [
                            sym("if"),
                            [sym("=="), sym("rc"), -11],
                            [
                                sym("progn"),
                                [sym("store"), sym("i32"), [sym("i64->ptr"), sym("pfd")], 0, [sym("trunc"), sym("i32"), sym("fd")]],
                                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 4, [sym("trunc"), sym("i16"), 4]],
                                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd")], 6, [sym("trunc"), sym("i16"), 0]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 20000000],
                                [
                                    sym("let"),
                                    [[sym("prc"), sym("i64"), [sym("sys"), sym("ppoll"), sym("pfd"), 1, sym("ts"), 0, 8]]],
                                    [sym("if"), [sym(">"), sym("prc"), 0], [sym("continue")]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("prc"), 0],
                                        [
                                            sym("progn"),
                                            [
                                                sym("if"),
                                                [sym("=="), sym("blocked"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("set!"), sym("blocked"), 1],
                                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, 1]
                                                ]
                                            ],
                                            [sym("call-void"), "rt_acr_dio_maybe_grow"],
                                            [
                                                sym("if"),
                                                [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                                                [
                                                    sym("progn"),
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("blocked"), 0],
                                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, -1]
                                                    ],
                                                    [sym("sys-void"), sym("close"), sym("fd")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                                    [sym("ret")]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym(">"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("qcnt")], 0], 0],
                                                [
                                                    sym("progn"),
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("blocked"), 0],
                                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, -1]
                                                    ],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("fd")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, sym("off")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 8],
                                                    [sym("ret")]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("continue")]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<="), sym("rc"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [sym("!="), sym("blocked"), 0],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, -1]
                                ],
                                [sym("sys-void"), sym("close"), sym("fd")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                [sym("ret")]
                            ]
                        ],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("blocked"), 0],
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, -1]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                    [
                        sym("progn"),
                        [sym("sys-void"), sym("close"), sym("fd")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("mflags"), 65536], 0],
                    [sym("sys-void"), sym("fchmod"), sym("fd"), sym("mode")]
                ],
                [sym("sys-void"), sym("close"), sym("fd")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0]
            ]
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
                                [sym("or"), 526336, [sym("if"), [sym("=="), sym("sb"), 2], sym("nofollow"), 0]]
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
                                        [
                                            sym("or"),
                                            [sym("=="), sym("sb"), 2],
                                            [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("close"), sym("fd")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                            [sym("ret")]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("fd")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 7],
                                    [sym("ret")]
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
                                        [sym("call"), "rt_acr_dio_read_stream", sym("fd"), sym("arg1")],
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
                                sym("if"),
                                [sym("and"), [sym("<="), sym("fsize"), 4096], [sym("!="), sym("arg1"), 0]],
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
                                                        [sym("+"), sym("arg1"), sym("off")],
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
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("arg1")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, sym("off")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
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
                            [sym("base_fl"), sym("i64"), [sym("if"), [sym("=="), sym("op"), 2], 526913, 527425]],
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
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("=="), sym("fd"), -6],
                                        [sym("!="), sym("sb"), 2],
                                        [sym("=="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48]]],
                                            [sym("src"), sym("i64"), [sym("call"), "rt_acr_dio_stat_path", sym("arg0"), sym("st_i")]],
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
                                            [sym("and"), [sym(">="), sym("src"), 0], [sym("=="), [sym("and"), sym("mode"), 61440], 4096]],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, -1],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 104, [sym("and"), sym("oflags"), -65]],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 7],
                                                [sym("ret")]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                [sym("ret")]
                            ]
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
                            sym("let-mv"),
                            [[sym("wst"), sym("i64")], [sym("woff"), sym("i64")]],
                            [sym("call"), "rt_acr_dio_write_nonblock", sym("fd"), sym("arg1"), sym("arg2")],
                            [
                                sym("if"),
                                [sym("=="), sym("wst"), 1],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("=="), sym("sb"), 2],
                                            [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("close"), sym("fd")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                            [sym("ret")]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("fd")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, sym("woff")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 104, [sym("and"), sym("oflags"), -65]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 7],
                                    [sym("ret")]
                                ]
                            ],
                            [sym("sys-void"), sym("close"), sym("fd")],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("job")],
                                88,
                                [sym("if"), [sym("<"), sym("wst"), 0], 1, 0]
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
                                [sym("or"), 526913, [sym("if"), [sym("=="), sym("sb"), 2], sym("nofollow"), 0]]
                            ],
                            [sym("fd"), sym("i64"), [sym("sys"), sym("openat"), -100, sym("arg0"), sym("oflags"), sym("m")]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("fd"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("=="), sym("fd"), -6],
                                        [sym("!="), sym("sb"), 2],
                                        [sym("=="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48]]],
                                            [sym("src"), sym("i64"), [sym("call"), "rt_acr_dio_stat_path", sym("arg0"), sym("st_i")]],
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
                                            [sym("and"), [sym(">="), sym("src"), 0], [sym("=="), [sym("and"), sym("st_mode"), 61440], 4096]],
                                            [
                                                sym("progn"),
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, -1],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 104, [sym("and"), sym("oflags"), -65]],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 7],
                                                [sym("ret")]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                [sym("ret")]
                            ]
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
                            sym("let-mv"),
                            [[sym("wst"), sym("i64")], [sym("woff"), sym("i64")]],
                            [sym("call"), "rt_acr_dio_write_nonblock", sym("fd"), sym("arg1"), sym("arg2")],
                            [
                                sym("if"),
                                [sym("=="), sym("wst"), 1],
                                [
                                    sym("progn"),
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("=="), sym("sb"), 2],
                                            [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("sys-void"), sym("close"), sym("fd")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                            [sym("ret")]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("fd")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, sym("woff")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 104, [sym("and"), sym("oflags"), -65]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 7],
                                    [sym("ret")]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("<"), sym("wst"), 0],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("close"), sym("fd")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                                    [sym("ret")]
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
                        sym("impl"),
                        [
                            sym("apple"),
                            [
                                sym("let"),
                                [[sym("pfd_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("pfd_i")],
                                    0,
                                    [sym("trunc"), sym("i32"), sym("arg0")]
                                ],
                                [
                                    sym("store"),
                                    sym("i16"),
                                    [sym("i64->ptr"), sym("pfd_i")],
                                    4,
                                    [sym("trunc"), sym("i16"), sym("arg1")]
                                ],
                                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 6, [sym("trunc"), sym("i16"), 0]],
                                [
                                    sym("let"),
                                    [[sym("rc"), sym("i64"), 0]],
                                    [
                                        sym("while"),
                                        [sym("=="), 1, 1],
                                        [sym("set!"), sym("rc"), [sym("call"), "rt_pal_poll", sym("pfd_i"), 1, sym("arg2")]],
                                        [sym("if"), [sym("!="), sym("rc"), -4], [sym("break")]]
                                    ],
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
                                                [
                                                    sym("and"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("pfd_i")], 6]],
                                                    65535
                                                ]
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
                        ],
                        [
                            sym("portable"),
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
                    sym("if"),
                    [sym("=="), sym("op"), 10],
                    [
                        sym("let*"),
                        [
                            [sym("st_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 48]]],
                            [
                                sym("rc"),
                                sym("i64"),
                                [sym("call"), "rt_acr_dio_stat_at", -100, sym("arg0"), 2304, 256, sym("st_i")]
                            ]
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
                    [sym("=="), sym("op"), 11],
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("sys"), sym("readlinkat"), -100, sym("arg0"), sym("arg1"), 4096]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("rc")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 12],
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("sys"), sym("getcwd"), sym("arg0"), 4096]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("rc")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 13],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_acr_dio_exec_readdir", sym("arg0"), sym("arg1"), sym("job")],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 14],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_acr_dio_fd_read_line", 0, 0, sym("arg0"), sym("job")],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("impl"),
                    [
                        sym("android"),
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("op"), 15], [sym("=="), sym("op"), 16]],
                            [sym("progn"), [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1], [sym("ret")]]
                        ]
                    ],
                    [
                        sym("portable"),
                        [
                            sym("if"),
                            [sym("=="), sym("op"), 15],
                            [sym("progn"), [sym("call-void"), "rt_acr_dio_exec_sys_exec", sym("job")], [sym("ret")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("op"), 16],
                            [sym("progn"), [sym("call-void"), "rt_acr_dio_exec_proc_spawn", sym("job")], [sym("ret")]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 17],
                    [sym("progn"), [sym("call-void"), "rt_acr_dio_exec_proc_write", sym("job")], [sym("ret")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 18],
                    [sym("progn"), [sym("call-void"), "rt_acr_dio_exec_proc_read_line", sym("job")], [sym("ret")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 19],
                    [sym("progn"), [sym("call-void"), "rt_acr_dio_exec_proc_wait", sym("job")], [sym("ret")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 20],
                    [
                        sym("let"),
                        [
                            [sym("wst"), sym("i64"), 0],
                            [sym("spin"), sym("i64"), 4000],
                            [sym("scnt"), sym("i64"), [sym("sym-addr"), "acr_dio_fast_slow"]],
                            [sym("blocked"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("let*"),
                                [
                                    [sym("now"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]],
                                    [
                                        sym("slice_dl"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("or"), [sym("<"), sym("now"), 0], [sym("<"), [sym("-"), sym("arg1"), sym("now")], 100000000]],
                                            sym("arg1"),
                                            [sym("+"), sym("now"), 100000000]
                                        ]
                                    ]
                                ],
                                [
                                    sym("set!"),
                                    sym("wst"),
                                    [sym("call"), "rt_w1s_shm_call_wait", sym("arg0"), sym("spin"), sym("slice_dl")]
                                ],
                                [sym("set!"), sym("spin"), 0],
                                [sym("if"), [sym("!="), sym("wst"), 0], [sym("break")]],
                                [
                                    sym("let"),
                                    [[sym("now2"), sym("i64"), [sym("call"), "rt_w1s_now_ns"]]],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("<"), sym("now2"), 0], [sym(">="), sym("now2"), sym("arg1")]],
                                        [sym("break")]
                                    ]
                                ],
                                [sym("if"), [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0], [sym("break")]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("blocked"), 0],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("blocked"), 1],
                                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, 1]
                                    ]
                                ],
                                [sym("call-void"), "rt_acr_dio_fast_maybe_grow"]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("blocked"), 0],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("scnt")], 0, -1]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("wst")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 21],
                    [
                        sym("let-mv"),
                        [[sym("b"), sym("i64")], [sym("n"), sym("i64")], [sym("c"), sym("i64")], [sym("e"), sym("i64")]],
                        [sym("call"), "rt_acr_dio_read_stream_slow", sym("arg0"), sym("arg1"), sym("job")],
                        [sym("sys-void"), sym("close"), sym("arg0")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, sym("b")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, sym("n")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, sym("c")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, sym("e")],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 22],
                    [sym("progn"), [sym("call-void"), "rt_acr_dio_exec_write_slow", sym("job")], [sym("ret")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_op_is_fast",
            [[sym("op"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("ret"),
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("and"), [sym(">="), sym("op"), 1], [sym("<="), sym("op"), 8]],
                        [
                            sym("or"),
                            [sym("and"), [sym(">="), sym("op"), 10], [sym("<="), sym("op"), 13]],
                            [sym("=="), sym("op"), 20]
                        ]
                    ],
                    1,
                    0
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_spawn_worker",
            [[sym("wid"), sym("i64")], [sym("lane"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                            [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                            [
                                sym("entry"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("!="), sym("lane"), 0],
                                    [sym("sym-addr"), "rt_acr_dio_fast_worker_entry"],
                                    [sym("sym-addr"), "rt_acr_dio_worker_entry"]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("tc"), 0], [sym("ret"), -1]],
                        [
                            sym("if"),
                            [
                                sym("<"),
                                [sym("call"), "rt_pal_thread_spawn_tc", sym("entry"), sym("wid"), sym("tc"), sym("tid_out")],
                                0
                            ],
                            [sym("progn"), [sym("sys-void"), sym("munmap"), sym("tc"), 131072], [sym("ret"), -1]]
                        ],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("android"),
                    [
                        sym("let"),
                        [
                            [sym("tc"), sym("i64"), [sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                            [sym("tid_out"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                            [
                                sym("entry"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("!="), sym("lane"), 0],
                                    [sym("sym-addr"), "rt_acr_dio_fast_worker_entry"],
                                    [sym("sym-addr"), "rt_acr_dio_worker_entry"]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("tc"), 0], [sym("ret"), -1]],
                        [
                            sym("if"),
                            [
                                sym("<"),
                                [sym("call"), "rt_pal_thread_spawn_tc", sym("entry"), sym("wid"), sym("tc"), sym("tid_out")],
                                0
                            ],
                            [sym("progn"), [sym("sys-void"), sym("munmap"), sym("tc"), 131072], [sym("ret"), -1]]
                        ],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("stk"), sym("i64"), [sym("sys"), sym("mmap"), 0, 524288, 3, 34, -1, 0]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("stk"), 0], [sym("u>"), sym("stk"), -4096]],
                            [sym("ret"), -1]
                        ],
                        [
                            sym("if"),
                            [sym("<"), [sym("sys"), sym("mprotect"), sym("stk"), 4096, 0], 0],
                            [sym("progn"), [sym("sys-void"), sym("munmap"), sym("stk"), 524288], [sym("ret"), -1]]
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
                                [sym("progn"), [sym("sys-void"), sym("munmap"), sym("stk"), 524288], [sym("ret"), -1]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("entry"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("!="), sym("lane"), 0],
                                            [sym("sym-addr"), "rt_acr_dio_fast_worker_entry"],
                                            [sym("sym-addr"), "rt_acr_dio_worker_entry"]
                                        ]
                                    ],
                                    [
                                        sym("tid"),
                                        sym("i64"),
                                        [
                                            sym("call"),
                                            "rt_clone_thread",
                                            sym("entry"),
                                            sym("wid"),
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
                                        [sym("ret"), -1]
                                    ]
                                ],
                                [sym("ret"), 0]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_maybe_grow",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [
                        sym("nw"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_nworkers"]], 0]
                    ],
                    [
                        sym("q"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_queued"]], 0]
                    ],
                    [
                        sym("r"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_running"]], 0]
                    ],
                    [
                        sym("s"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_slow"]], 0]
                    ],
                    [
                        sym("b"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_readers"]], 0]
                    ],
                    [
                        sym("base"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_base"]], 0]
                    ],
                    [
                        sym("lim"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("and"), [sym(">="), sym("b"), 56], [sym("<"), [sym("+"), sym("base"), sym("s")], 64]],
                            64,
                            [sym("+"), sym("base"), sym("s")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("<="), sym("q"), 0],
                        [sym("<="), [sym("+"), sym("q"), sym("r")], sym("nw")],
                        [sym(">="), sym("nw"), sym("lim")],
                        [sym(">="), sym("nw"), 64]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("let"),
                    [[sym("lk"), sym("i64"), [sym("sym-addr"), "acr_dio_init_lock"]]],
                    [sym("call-void"), "rt_spin_lock", sym("lk")],
                    [
                        sym("set!"),
                        sym("nw"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_nworkers"]], 0]
                    ],
                    [
                        sym("set!"),
                        sym("q"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_queued"]], 0]
                    ],
                    [
                        sym("set!"),
                        sym("r"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_running"]], 0]
                    ],
                    [
                        sym("set!"),
                        sym("s"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_slow"]], 0]
                    ],
                    [
                        sym("set!"),
                        sym("b"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_readers"]], 0]
                    ],
                    [
                        sym("set!"),
                        sym("lim"),
                        [
                            sym("if"),
                            [sym("and"), [sym(">="), sym("b"), 56], [sym("<"), [sym("+"), sym("base"), sym("s")], 64]],
                            64,
                            [sym("+"), sym("base"), sym("s")]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym(">"), sym("q"), 0],
                            [sym(">"), [sym("+"), sym("q"), sym("r")], sym("nw")],
                            [sym("<"), sym("nw"), sym("lim")],
                            [sym("<"), sym("nw"), 64]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("call"), "rt_acr_dio_spawn_worker", sym("nw"), 0], 0],
                            [
                                sym("store-rel"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_nworkers"]],
                                0,
                                [sym("+"), sym("nw"), 1]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("lk")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_fast_maybe_grow",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [
                        sym("nw"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_nworkers"]], 0]
                    ],
                    [
                        sym("q"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_queued"]], 0]
                    ],
                    [
                        sym("r"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_running"]], 0]
                    ],
                    [
                        sym("s"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_slow"]], 0]
                    ],
                    [
                        sym("b"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_readers"]], 0]
                    ],
                    [
                        sym("base"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_base"]], 0]
                    ],
                    [
                        sym("lim"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("and"), [sym(">="), sym("b"), 24], [sym("<"), [sym("+"), sym("base"), sym("s")], 25]],
                            25,
                            [sym("+"), sym("base"), sym("s")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("<="), sym("q"), 0],
                        [sym("<="), [sym("+"), sym("q"), sym("r")], sym("nw")],
                        [sym(">="), sym("nw"), sym("lim")],
                        [sym(">="), sym("nw"), 32]
                    ],
                    [sym("ret")]
                ],
                [
                    sym("let"),
                    [[sym("lk"), sym("i64"), [sym("sym-addr"), "acr_dio_fast_init_lock"]]],
                    [sym("call-void"), "rt_spin_lock", sym("lk")],
                    [
                        sym("set!"),
                        sym("nw"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_nworkers"]], 0]
                    ],
                    [
                        sym("set!"),
                        sym("q"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_queued"]], 0]
                    ],
                    [
                        sym("set!"),
                        sym("r"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_running"]], 0]
                    ],
                    [
                        sym("set!"),
                        sym("s"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_slow"]], 0]
                    ],
                    [
                        sym("set!"),
                        sym("b"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_readers"]], 0]
                    ],
                    [
                        sym("set!"),
                        sym("lim"),
                        [
                            sym("if"),
                            [sym("and"), [sym(">="), sym("b"), 24], [sym("<"), [sym("+"), sym("base"), sym("s")], 25]],
                            25,
                            [sym("+"), sym("base"), sym("s")]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym(">"), sym("q"), 0],
                            [sym(">"), [sym("+"), sym("q"), sym("r")], sym("nw")],
                            [sym("<"), sym("nw"), sym("lim")],
                            [sym("<"), sym("nw"), 32]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("call"), "rt_acr_dio_spawn_worker", sym("nw"), 1], 0],
                            [
                                sym("store-rel"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_nworkers"]],
                                0,
                                [sym("+"), sym("nw"), 1]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("lk")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_job_blocking",
            [[sym("job"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("op"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 16]]],
                [
                    sym("ret"),
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), sym("op"), 14],
                            [
                                sym("or"),
                                [sym("=="), sym("op"), 18],
                                [
                                    sym("or"),
                                    [sym("=="), sym("op"), 19],
                                    [sym("or"), [sym("=="), sym("op"), 20], [sym("=="), sym("op"), 21]]
                                ]
                            ]
                        ],
                        1,
                        0
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_cancel_job",
            [[sym("job"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("op"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 16]],
                    [sym("arg0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 24]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("op"), 21], [sym("=="), sym("op"), 22]],
                    [
                        sym("progn"),
                        [sym("if"), [sym(">="), sym("arg0"), 0], [sym("sys-void"), sym("close"), sym("arg0")]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 18],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80, 0],
                        [sym("call-void"), "rt_acr_dio_cancel_proc", sym("job"), sym("arg0")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 6],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 19],
                    [sym("progn"), [sym("call-void"), "rt_acr_dio_exec_proc_wait", sym("job")], [sym("ret")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 20],
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                        [sym("ret")]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80, 0],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), sym("job")],
                    88,
                    [sym("if"), [sym("=="), sym("op"), 14], 0, 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_worker_loop",
            [[sym("lane"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("qlk"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("lane"), 0],
                            [sym("sym-addr"), "acr_dio_fast_q_lock"],
                            [sym("sym-addr"), "acr_dio_q_lock"]
                        ]
                    ],
                    [
                        sym("qhd"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("lane"), 0],
                            [sym("sym-addr"), "acr_dio_fast_q_head"],
                            [sym("sym-addr"), "acr_dio_q_head"]
                        ]
                    ],
                    [
                        sym("qtl"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("lane"), 0],
                            [sym("sym-addr"), "acr_dio_fast_q_tail"],
                            [sym("sym-addr"), "acr_dio_q_tail"]
                        ]
                    ],
                    [
                        sym("qft"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("lane"), 0],
                            [sym("sym-addr"), "acr_dio_fast_q_futex"],
                            [sym("sym-addr"), "acr_dio_q_futex"]
                        ]
                    ],
                    [
                        sym("qcnt"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("lane"), 0],
                            [sym("sym-addr"), "acr_dio_fast_queued"],
                            [sym("sym-addr"), "acr_dio_queued"]
                        ]
                    ],
                    [
                        sym("rcnt"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("lane"), 0],
                            [sym("sym-addr"), "acr_dio_fast_running"],
                            [sym("sym-addr"), "acr_dio_running"]
                        ]
                    ],
                    [
                        sym("bcnt"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("lane"), 0],
                            [sym("sym-addr"), "acr_dio_fast_readers"],
                            [sym("sym-addr"), "acr_dio_readers"]
                        ]
                    ],
                    [sym("bcap"), sym("i64"), [sym("if"), [sym("!="), sym("lane"), 0], 24, 56]],
                    [sym("ts"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [
                            [sym("job"), sym("i64"), 0],
                            [sym("prev"), sym("i64"), 0],
                            [sym("blk"), sym("i64"), 0],
                            [sym("can_cancel"), sym("i64"), 0],
                            [sym("skipped"), sym("i64"), 0],
                            [sym("seq"), sym("i64"), 0]
                        ],
                        [sym("call-void"), "rt_spin_lock", sym("qlk")],
                        [sym("set!"), sym("job"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0]],
                        [
                            sym("while"),
                            [sym("!="), sym("job"), 0],
                            [sym("set!"), sym("blk"), [sym("call"), "rt_acr_dio_job_blocking", sym("job")]],
                            [
                                sym("if"),
                                [sym("!="), sym("blk"), 0],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                                    [sym("progn"), [sym("set!"), sym("can_cancel"), 1], [sym("break")]],
                                    [
                                        sym("if"),
                                        [sym("<"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("bcnt")], 0], sym("bcap")],
                                        [sym("break")],
                                        [sym("set!"), sym("skipped"), 1]
                                    ]
                                ],
                                [sym("break")]
                            ],
                            [sym("set!"), sym("prev"), sym("job")],
                            [sym("set!"), sym("job"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 0]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("job"), 0],
                            [
                                sym("let"),
                                [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 0]]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 0, 0],
                                [
                                    sym("if"),
                                    [sym("=="), sym("prev"), 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qhd")], 0, sym("nxt")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("nxt"), 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("qtl")], 0, sym("prev")]
                                ],
                                [
                                    sym("store-rel"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("qcnt")],
                                    0,
                                    [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qcnt")], 0], 1]
                                ],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("rcnt")], 0, 1],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("blk"), 0], [sym("=="), sym("can_cancel"), 0]],
                                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("bcnt")], 0, 1]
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
                                [
                                    sym("impl"),
                                    [
                                        sym("acr-lib"),
                                        [
                                            sym("if"),
                                            [
                                                sym("!="),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_lib_stopping"]], 0],
                                                0
                                            ],
                                            [sym("break")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("skipped"), 0],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 0, 0],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ts")], 8, 20000000],
                                        [sym("sys-void"), sym("futex"), sym("qft"), 128, sym("seq"), sym("ts"), 0, 0]
                                    ],
                                    [sym("sys-void"), sym("futex"), sym("qft"), 128, sym("seq"), 0, 0, 0]
                                ],
                                [sym("continue")]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("act"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 8]]],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("job")], 120, -1],
                            [
                                sym("if"),
                                [sym("!="), sym("can_cancel"), 0],
                                [sym("call-void"), "rt_acr_dio_cancel_job", sym("job")],
                                [sym("call-void"), "rt_acr_dio_exec_job", sym("job")]
                            ],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("rcnt")], 0, -1],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("blk"), 0], [sym("=="), sym("can_cancel"), 0]],
                                [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("bcnt")], 0, -1]
                            ],
                            [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("act")], 208, 1],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("job")], 120, 1],
                            [sym("call-void"), "rt_acr_wake_from_io", sym("act")],
                            [sym("call-void"), "rt_acr_desc_release", sym("act")]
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
            [sym("tailcall"), "rt_acr_dio_worker_loop", 0]
        ],
        [
            sym("routine"),
            "rt_acr_dio_fast_worker_entry",
            [[sym("wid"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_acr_dio_worker_loop", 1]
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
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_base"]], 0, sym("nw")],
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
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_acr_dio_spawn_worker", sym("i"), 0], 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_dio_init_err"]],
                                [sym("ret")]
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
            "rt_acr_dio_fast_ensure",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_inited"]], 0],
                    0
                ],
                [sym("ret")]
            ],
            [sym("call-void"), "rt_w2p_enter_multicore"],
            [
                sym("let"),
                [[sym("lk"), sym("i64"), [sym("sym-addr"), "acr_dio_fast_init_lock"]]],
                [sym("call-void"), "rt_spin_lock", sym("lk")],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_inited"]], 0],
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
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_base"]],
                        0,
                        sym("nw")
                    ],
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_nworkers"]],
                        0,
                        sym("nw")
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("nw")],
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_acr_dio_spawn_worker", sym("i"), 1], 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_spin_unlock", sym("lk")],
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_msg_dio_init_err"]],
                                [sym("ret")]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "acr_dio_fast_inited"]], 0, 1],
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
            [
                sym("let"),
                [
                    [
                        sym("fast"),
                        sym("i64"),
                        [sym("call"), "rt_acr_dio_op_is_fast", [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 16]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("fast"), 0],
                    [sym("call-void"), "rt_acr_dio_fast_ensure"],
                    [sym("call-void"), "rt_acr_dio_ensure"]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 0, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 8, sym("act")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 120, 0],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), sym("act")], 216, 0],
                [
                    sym("let"),
                    [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64]], [sym("tc"), sym("i64"), 0]],
                    [sym("call-void"), "rt_spin_lock", sym("mlk")],
                    [sym("set!"), sym("tc"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32]],
                    [
                        sym("if"),
                        [sym("!="), sym("tc"), 0],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122984]], 0, sym("job")]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("mlk")]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("qlk"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("!="), sym("fast"), 0],
                                [sym("sym-addr"), "acr_dio_fast_q_lock"],
                                [sym("sym-addr"), "acr_dio_q_lock"]
                            ]
                        ],
                        [
                            sym("qhd"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("!="), sym("fast"), 0],
                                [sym("sym-addr"), "acr_dio_fast_q_head"],
                                [sym("sym-addr"), "acr_dio_q_head"]
                            ]
                        ],
                        [
                            sym("qtl"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("!="), sym("fast"), 0],
                                [sym("sym-addr"), "acr_dio_fast_q_tail"],
                                [sym("sym-addr"), "acr_dio_q_tail"]
                            ]
                        ],
                        [
                            sym("qft"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("!="), sym("fast"), 0],
                                [sym("sym-addr"), "acr_dio_fast_q_futex"],
                                [sym("sym-addr"), "acr_dio_q_futex"]
                            ]
                        ],
                        [
                            sym("qcnt"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("!="), sym("fast"), 0],
                                [sym("sym-addr"), "acr_dio_fast_queued"],
                                [sym("sym-addr"), "acr_dio_queued"]
                            ]
                        ]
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
                    [
                        sym("store-rel"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("qcnt")],
                        0,
                        [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("qcnt")], 0], 1]
                    ],
                    [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("qft")], 0, 1],
                    [sym("call-void"), "rt_spin_unlock", sym("qlk")],
                    [sym("sys-void"), sym("futex"), sym("qft"), 129, 1, 0, 0, 0]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("fast"), 0],
                    [sym("call-void"), "rt_acr_dio_fast_maybe_grow"],
                    [sym("call-void"), "rt_acr_dio_maybe_grow"]
                ],
                [
                    sym("while"),
                    [sym("!="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("job")], 120], 1],
                    [sym("call-void"), "rt_acr_park_wait_io", sym("act")]
                ],
                [
                    sym("let"),
                    [[sym("mlk"), sym("i64"), [sym("+"), sym("act"), 64]], [sym("tc"), sym("i64"), 0]],
                    [sym("call-void"), "rt_spin_lock", sym("mlk")],
                    [sym("set!"), sym("tc"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("act")], 32]],
                    [
                        sym("if"),
                        [sym("!="), sym("tc"), 0],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122984]], 0],
                                sym("job")
                            ],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122984]], 0, 0]
                        ]
                    ],
                    [sym("call-void"), "rt_spin_unlock", sym("mlk")]
                ]
            ]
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
                    [sym("rstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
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
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, sym("rstack")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, sym("sb")],
                    [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88], 7],
                        [
                            sym("let"),
                            [[sym("sfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]]],
                            [
                                sym("if"),
                                [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                                [
                                    sym("progn"),
                                    [sym("sys-void"), sym("close"), sym("sfd")],
                                    [sym("call-void"), "rt_w1s_io_err"],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 21],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("sfd")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, sym("rstack")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, sym("sb")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                            [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88], 0],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("rbuf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]],
                            [sym("rlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64]],
                            [sym("rcap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 72]]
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
                                [sym("out"), sym("val"), [sym("call"), "rt_w1s_str_alloc_large", sym("rlen"), 0]],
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
            "rt_acr_dio_finish_write_handoff",
            [
                [sym("act"), sym("i64")],
                [sym("job"), sym("i64")],
                [sym("pbuf"), sym("i64")],
                [sym("dbuf"), sym("i64")],
                [sym("dlen"), sym("i64")],
                [sym("mflags"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("sfd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]],
                    [sym("soff"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64]],
                    [sym("oflags"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 104]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("if"),
                        [sym("!="), [sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                        [
                            sym("progn"),
                            [sym("if"), [sym(">="), sym("sfd"), 0], [sym("sys-void"), sym("close"), sym("sfd")]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 1],
                            [sym("ret")]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 22],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("sfd")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, [sym("+"), sym("dbuf"), sym("soff")]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, [sym("-"), sym("dlen"), sym("soff")]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, sym("mflags")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, -1],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 96, sym("pbuf")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 104, sym("oflags")],
                    [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    [
                        sym("let"),
                        [[sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88]]],
                        [sym("if"), [sym("!="), sym("err"), 8], [sym("ret")]],
                        [sym("set!"), sym("sfd"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]],
                        [
                            sym("set!"),
                            sym("soff"),
                            [sym("+"), sym("soff"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64]]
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
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                        [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88], 7],
                            [
                                sym("call-void"),
                                "rt_acr_dio_finish_write_handoff",
                                sym("act"),
                                sym("job"),
                                sym("pbuf"),
                                sym("dbuf"),
                                sym("clen"),
                                420
                            ]
                        ],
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
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                        [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88], 7],
                            [
                                sym("call-void"),
                                "rt_acr_dio_finish_write_handoff",
                                sym("act"),
                                sym("job"),
                                sym("pbuf"),
                                sym("dbuf"),
                                sym("clen"),
                                420
                            ]
                        ],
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
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                                [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88], 7],
                                    [
                                        sym("call-void"),
                                        "rt_acr_dio_finish_write_handoff",
                                        sym("act"),
                                        sym("job"),
                                        sym("pbuf"),
                                        sym("dbuf"),
                                        sym("dlen"),
                                        [sym("or"), sym("m"), 65536]
                                    ]
                                ],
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
        ],
        [
            sym("routine"),
            "rt_acr_io_sys_lstat",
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
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 10],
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
            "rt_acr_io_sys_readlink",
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
                    [sym("ostack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                ],
                [
                    sym("let-mv"),
                    [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
                    [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16], sym("plen"), sym("pstack")],
                    [sym("if"), [sym("=="), sym("pbuf"), 0], [sym("ret"), [None]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 11],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, sym("ostack")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, 0],
                    [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("rc"), 0], [sym(">="), sym("rc"), 4096]],
                            [sym("ret"), [None]]
                        ],
                        [sym("ret"), [sym("call"), "rt_w1s_str_from_buf", sym("ostack"), sym("rc")]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_io_sys_getcwd",
            None,
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 2],
            [
                sym("let*"),
                [
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("ostack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 12],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("ostack")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, 0],
                [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                [
                    sym("let"),
                    [[sym("rc"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("rc"), 2],
                            [
                                sym("!="),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("ostack")], 0]],
                                47
                            ]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [sym("ret"), [sym("call"), "rt_w1s_str_from_buf", sym("ostack"), [sym("-"), sym("rc"), 1]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_io_sys_readdir",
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
                    [sym("ostack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                ],
                [
                    sym("let-mv"),
                    [[sym("pbuf"), sym("i64")], [sym("pcap"), sym("i64")]],
                    [sym("call"), "rt_acr_dio_detach_cstr", [sym("+"), sym("po"), 16], sym("plen"), sym("pstack")],
                    [sym("if"), [sym("=="), sym("pbuf"), 0], [sym("ret"), [None]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 13],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, sym("ostack")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, 0],
                    [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    [sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                    [
                        sym("let"),
                        [
                            [sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88]],
                            [sym("rbuf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]],
                            [sym("rused"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64]],
                            [sym("rcap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 72]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("err"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("acc"), sym("val"), [None]], [sym("off"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("<"), sym("off"), sym("rused")],
                                [
                                    sym("let"),
                                    [[sym("nlen"), sym("i64"), 0], [sym("np"), sym("i64"), [sym("+"), sym("rbuf"), sym("off")]]],
                                    [
                                        sym("while"),
                                        [
                                            sym("!="),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("np")], sym("nlen")]],
                                            0
                                        ],
                                        [sym("set!"), sym("nlen"), [sym("+"), sym("nlen"), 1]]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("s"), sym("val"), [sym("call"), "rt_w1s_str_from_buf", sym("np"), sym("nlen")]]],
                                        [sym("set!"), sym("acc"), [sym("call"), "rt_b_cons", sym("s"), sym("acc")]]
                                    ],
                                    [sym("set!"), sym("off"), [sym("+"), [sym("+"), sym("off"), sym("nlen")], 1]]
                                ]
                            ],
                            [sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                            [sym("ret"), sym("acc")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_dio_finish_read_line",
            [[sym("job"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88]],
                    [sym("buf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]],
                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64]],
                    [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 72]],
                    [sym("got"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 80]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("err"), 5],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("err"), 3],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_rl_toolarge"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("err"), 2],
                    [sym("progn"), [sym("call-void"), "rt_sandbox_mem_err"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("err"), 0],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("got"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_acr_dio_free_buf", sym("buf"), sym("cap")],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym(">"), sym("n"), 0], [sym("=="), [sym("tc-load"), sym("sandbox")], 2]],
                    [
                        sym("let*"),
                        [
                            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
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
                                [
                                    sym("u>"),
                                    [sym("+"), sym("cap"), [sym("and"), [sym("+"), sym("n"), 24], -8]],
                                    [sym("-"), sym("mlft"), sym("used_sb")]
                                ]
                            ],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_acr_dio_free_buf", sym("buf"), sym("cap")],
                                [sym("call-void"), "rt_sandbox_mem_err"],
                                [sym("ret"), [None]]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("s"),
                            sym("val"),
                            [
                                sym("if"),
                                [sym("=="), sym("n"), 0],
                                [sym("data"), "acr_d_dio_empty"],
                                [sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("n")]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_acr_dio_free_buf", sym("buf"), sym("cap")],
                    [sym("ret"), sym("s")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_io_read_line",
            None,
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 1],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_rl_stdin_poison"]], 0],
                    0
                ],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_rl_toolarge"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("sb_rem"), sym("i64"), [sym("call"), "rt_acr_dio_sb_rem"]],
                    [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 14],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("sb_rem")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80, 0],
                [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                [sym("ret"), [sym("call"), "rt_acr_dio_finish_read_line", sym("job")]]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_io_sys_exec",
            [[sym("argv"), sym("val")], [sym("stdin_str"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 16],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("stdin_str")], 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("so"), sym("i64"), [sym("-"), [sym("val->i64"), sym("stdin_str")], 2]],
                    [sym("sin_len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8]],
                    [sym("sb_rem"), sym("i64"), [sym("call"), "rt_acr_dio_sb_rem"]],
                    [sym("avstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("instack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                ],
                [
                    sym("let-mv"),
                    [[sym("av_buf"), sym("i64")], [sym("av_cap"), sym("i64")]],
                    [sym("call"), "rt_acr_dio_detach_argv", sym("argv"), sym("avstack")],
                    [
                        sym("if"),
                        [sym("=="), sym("av_buf"), 0],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let-mv"),
                        [[sym("in_buf"), sym("i64")], [sym("in_cap"), sym("i64")]],
                        [sym("call"), "rt_acr_dio_detach_bytes", [sym("+"), sym("so"), 16], sym("sin_len"), sym("instack")],
                        [
                            sym("if"),
                            [sym("=="), sym("in_buf"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_acr_dio_free_buf", sym("av_buf"), sym("av_cap")],
                                [sym("call-void"), "rt_w1s_io_err"],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 15],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("av_buf")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, sym("in_buf")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, sym("sin_len")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, sym("sb_rem")],
                        [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        [sym("call-void"), "rt_acr_dio_free_buf", sym("in_buf"), sym("in_cap")],
                        [sym("call-void"), "rt_acr_dio_free_buf", sym("av_buf"), sym("av_cap")],
                        [
                            sym("let"),
                            [[sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88]]],
                            [
                                sym("if"),
                                [sym("=="), sym("err"), 2],
                                [sym("progn"), [sym("call-void"), "rt_w1s_fatal_sb_mem"], [sym("ret"), [None]]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("err"), 0],
                                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("code"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]],
                                    [sym("out_buf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 64]],
                                    [sym("out_used"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 72]],
                                    [sym("out_cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 80]],
                                    [sym("err_buf"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 96]],
                                    [sym("err_used"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 104]],
                                    [sym("err_cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 112]]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("u>"), sym("out_used"), 536870880], [sym("u>"), sym("err_used"), 536870880]],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_acr_dio_free_buf", sym("out_buf"), sym("out_cap")],
                                        [sym("call-void"), "rt_acr_dio_free_buf", sym("err_buf"), sym("err_cap")],
                                        [sym("call-void"), "rt_prim_oob"],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                            [sym("need"), sym("i64"), [sym("+"), [sym("+"), sym("out_used"), sym("err_used")], 256]],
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
                                                [sym("u>"), sym("need"), [sym("-"), sym("mlft"), sym("used_sb")]]
                                            ],
                                            [
                                                sym("progn"),
                                                [sym("call-void"), "rt_acr_dio_free_buf", sym("out_buf"), sym("out_cap")],
                                                [sym("call-void"), "rt_acr_dio_free_buf", sym("err_buf"), sym("err_cap")],
                                                [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                                [sym("ret"), [None]]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("out_s"),
                                            sym("val"),
                                            [
                                                sym("if"),
                                                [sym("=="), sym("out_used"), 0],
                                                [sym("data"), "acr_d_dio_empty"],
                                                [sym("call"), "rt_w1s_str_from_buf", sym("out_buf"), sym("out_used")]
                                            ]
                                        ]
                                    ],
                                    [sym("call-void"), "rt_acr_dio_free_buf", sym("out_buf"), sym("out_cap")],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("err_s"),
                                                sym("val"),
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("err_used"), 0],
                                                    [sym("data"), "acr_d_dio_empty"],
                                                    [sym("call"), "rt_w1s_str_from_buf", sym("err_buf"), sym("err_used")]
                                                ]
                                            ]
                                        ],
                                        [sym("call-void"), "rt_acr_dio_free_buf", sym("err_buf"), sym("err_cap")],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("l1"), sym("val"), [sym("call"), "rt_b_cons", sym("err_s"), [None]]],
                                                [sym("l2"), sym("val"), [sym("call"), "rt_b_cons", sym("out_s"), sym("l1")]]
                                            ],
                                            [sym("tailcall"), "rt_b_cons", [sym("fix-word"), [sym("shl"), sym("code"), 3]], sym("l2")]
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
            "rt_acr_io_proc_spawn",
            [[sym("argv"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 16],
            [
                sym("let*"),
                [
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [sym("avstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]],
                    [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                ],
                [
                    sym("let-mv"),
                    [[sym("av_buf"), sym("i64")], [sym("av_cap"), sym("i64")]],
                    [sym("call"), "rt_acr_dio_detach_argv", sym("argv"), sym("avstack")],
                    [
                        sym("if"),
                        [sym("=="), sym("av_buf"), 0],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 16],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("av_buf")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, 0],
                    [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    [sym("call-void"), "rt_acr_dio_free_buf", sym("av_buf"), sym("av_cap")],
                    [
                        sym("let"),
                        [[sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88]]],
                        [
                            sym("if"),
                            [sym("=="), sym("err"), 4],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_full"]],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("err"), 0],
                            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                        ],
                        [
                            sym("ret"),
                            [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56], 3]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_io_proc_write",
            [[sym("h"), sym("val")], [sym("data"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 16],
            [
                sym("let"),
                [
                    [sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]],
                    [sym("dw"), sym("i64"), [sym("val->i64"), sym("data")]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hw"), 7], 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("hi"), sym("i64"), [sym("sar"), sym("hw"), 3]]],
                    [
                        sym("if"),
                        [sym("<"), sym("hi"), 64],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                            [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("dw"), 7],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 17],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("hi")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, -1],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, 0],
                                [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                                [
                                    sym("let"),
                                    [[sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88]]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("err"), 5],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
                                            [sym("ret"), [None]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("err"), 0],
                                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                                    ],
                                    [sym("ret"), [sym("true")]]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("dw"), 7], 2],
                            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("so"), sym("i64"), [sym("-"), sym("dw"), 2]],
                                [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("so")], 8]],
                                [sym("dstack"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 4096]]]
                            ],
                            [
                                sym("let-mv"),
                                [[sym("dbuf"), sym("i64")], [sym("dcap"), sym("i64")]],
                                [sym("call"), "rt_acr_dio_detach_bytes", [sym("+"), sym("so"), 16], sym("slen"), sym("dstack")],
                                [
                                    sym("if"),
                                    [sym("=="), sym("dbuf"), 0],
                                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 17],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("hi")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, sym("dbuf")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, sym("slen")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, 0],
                                [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                                [sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")],
                                [
                                    sym("let"),
                                    [[sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88]]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("err"), 5],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
                                            [sym("ret"), [None]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("err"), 0],
                                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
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
            "rt_acr_io_proc_read_line",
            [[sym("h"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 16],
            [
                sym("let"),
                [[sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hw"), 7], 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("hi"), sym("i64"), [sym("sar"), sym("hw"), 3]]],
                    [
                        sym("if"),
                        [sym("<"), sym("hi"), 64],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                            [sym("sb_rem"), sym("i64"), [sym("call"), "rt_acr_dio_sb_rem"]],
                            [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 18],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("hi")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, sym("sb_rem")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 64, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 72, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 80, 0],
                        [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        [sym("ret"), [sym("call"), "rt_acr_dio_finish_read_line", sym("job")]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_io_proc_wait",
            [[sym("h"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_w1s_chk_cap", 16],
            [
                sym("let"),
                [[sym("hw"), sym("i64"), [sym("val->i64"), sym("h")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("hw"), 7], 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("hi"), sym("i64"), [sym("sar"), sym("hw"), 3]]],
                    [
                        sym("if"),
                        [sym("<"), sym("hi"), 64],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                            [sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 19],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("hi")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, 0],
                        [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        [
                            sym("let"),
                            [[sym("err"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 88]]],
                            [
                                sym("if"),
                                [sym("=="), sym("err"), 5],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_fatal_str", [sym("data"), "acr_d_dio_proc_handle"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("err"), 0],
                                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                            ],
                            [
                                sym("ret"),
                                [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56], 3]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_acr_io_shm_ring_call",
            [[sym("h"), sym("val")], [sym("req"), sym("val")], [sym("timeout_ms"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("act"), sym("i64"), [sym("call"), "rt_acr_current_actor"]],
                    [
                        sym("idx"),
                        sym("i64"),
                        [sym("call"), "rt_w1s_shm_call_begin", sym("h"), sym("req"), sym("timeout_ms")]
                    ]
                ],
                [sym("if"), [sym("<"), sym("idx"), 0], [sym("ret"), [None]]],
                [
                    sym("let*"),
                    [
                        [
                            sym("dl"),
                            sym("i64"),
                            [sym("call"), "rt_w1s_shm_deadline", [sym("sar"), [sym("val->i64"), sym("timeout_ms")], 3]]
                        ],
                        [sym("wst"), sym("i64"), [sym("call"), "rt_w1s_shm_call_wait", sym("idx"), 256, -1]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("wst"), 0], [sym(">="), sym("dl"), 0]],
                        [
                            sym("let"),
                            [[sym("job"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 16, 20],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 24, sym("idx")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 32, sym("dl")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 40, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 48, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 56, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("job")], 88, 0],
                            [sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                            [sym("set!"), sym("wst"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("job")], 56]]
                        ]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1s_shm_call_finish",
                        [sym("sar"), [sym("val->i64"), sym("h")], 3],
                        sym("idx"),
                        sym("wst")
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
        ["rt_acr_dio_read_stream", ["i64", "i64"], ["i64", "i64", "i64", "i64"]],
        ["rt_acr_dio_read_stream_slow", ["i64", "i64", "i64"], ["i64", "i64", "i64", "i64"]],
        ["rt_acr_dio_stat_at", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_dio_stat_fd", ["i64", "i64"], ["i64"]],
        ["rt_acr_dio_stat_path", ["i64", "i64"], ["i64"]],
        ["rt_acr_dio_sb_rem", None, ["i64"]],
        ["rt_acr_dio_detach_argv", ["val", "i64"], ["i64", "i64"]],
        ["rt_acr_dio_grow_buf", ["i64", "i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_dio_wait_fd", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_dio_rl_lookahead", ["i64", "i64"], ["i64"]],
        ["rt_acr_dio_stdin_mode", None, ["i64"]],
        ["rt_acr_dio_stdin_read1", ["i64", "i64"], ["i64"]],
        ["rt_acr_dio_rl_poison", ["i64"], None],
        ["rt_acr_dio_fd_read_line", ["i64", "i64", "i64", "i64"], None],
        ["rt_acr_dio_exec_readdir", ["i64", "i64", "i64"], None],
        ["rt_acr_dio_exec_fail_job", ["i64", "i64", "i64", "i64", "i64", "i64", "i64", "i64"], None],
        ["rt_acr_dio_exec_sys_exec", ["i64"], None],
        ["rt_acr_dio_publish_child", ["i64", "i64"], ["i64"]],
        ["rt_acr_dio_cancelled", ["i64"], ["i64"]],
        ["rt_acr_dio_unpublish_child", ["i64"], None],
        ["rt_acr_dio_reap_child", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_dio_write_nonblock", ["i64", "i64", "i64"], ["i64", "i64"]],
        ["rt_acr_dio_write_all", ["i64", "i64", "i64", "i64"], ["i64"]],
        ["rt_acr_dio_cancel_proc", ["i64", "i64"], None],
        ["rt_acr_dio_exec_proc_spawn", ["i64"], None],
        ["rt_acr_dio_exec_proc_write", ["i64"], None],
        ["rt_acr_dio_exec_proc_read_line", ["i64"], None],
        ["rt_acr_dio_exec_proc_wait", ["i64"], None],
        ["rt_acr_dio_exec_write_slow", ["i64"], None],
        ["rt_acr_dio_exec_job", ["i64"], None],
        ["rt_acr_dio_op_is_fast", ["i64"], ["i64"]],
        ["rt_acr_dio_spawn_worker", ["i64", "i64"], ["i64"]],
        ["rt_acr_dio_maybe_grow", None, None],
        ["rt_acr_dio_fast_maybe_grow", None, None],
        ["rt_acr_dio_job_blocking", ["i64"], ["i64"]],
        ["rt_acr_dio_cancel_job", ["i64"], None],
        ["rt_acr_dio_worker_loop", ["i64"], None],
        ["rt_acr_dio_worker_entry", ["i64"], None],
        ["rt_acr_dio_fast_worker_entry", ["i64"], None],
        ["rt_acr_dio_ensure", None, None],
        ["rt_acr_dio_fast_ensure", None, None],
        ["rt_acr_dio_submit_and_wait", ["i64", "i64"], None],
        ["rt_acr_epoll_wait_fd", ["i64", "i64", "i64"], ["i64"]],
        ["rt_acr_io_read_file", ["val"], ["val"]],
        ["rt_acr_dio_finish_write_handoff", ["i64", "i64", "i64", "i64", "i64", "i64"], None],
        ["rt_acr_io_write_file", ["val", "val"], ["val"]],
        ["rt_acr_io_append_file", ["val", "val"], ["val"]],
        ["rt_acr_io_bytes_write_file", ["val", "val", "val"], ["val"]],
        ["rt_acr_io_sys_stat", ["val"], ["val"]],
        ["rt_acr_io_sys_mkdir", ["val"], ["val"]],
        ["rt_acr_io_sys_rename", ["val", "val"], ["val"]],
        ["rt_acr_io_sys_unlink", ["val"], ["val"]],
        ["rt_acr_io_sys_lstat", ["val"], ["val"]],
        ["rt_acr_io_sys_readlink", ["val"], ["val"]],
        ["rt_acr_io_sys_getcwd", None, ["val"]],
        ["rt_acr_io_sys_readdir", ["val"], ["val"]],
        ["rt_acr_dio_finish_read_line", ["i64"], ["val"]],
        ["rt_acr_io_read_line", None, ["val"]],
        ["rt_acr_io_sys_exec", ["val", "val"], ["val"]],
        ["rt_acr_io_proc_spawn", ["val"], ["val"]],
        ["rt_acr_io_proc_write", ["val", "val"], ["val"]],
        ["rt_acr_io_proc_read_line", ["val"], ["val"]],
        ["rt_acr_io_proc_wait", ["val"], ["val"]],
        ["rt_acr_io_shm_ring_call", ["val", "val", "val"], ["val"]]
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
    __th_9 = xa_sb_put("__acr_b_sys_unlink", ["rt_acr_io_sys_unlink", "rt_acr_clo_io_sys_unlink", 1], __th_8)
    __th_10 = xa_sb_put("__acr_b_read_line", ["rt_acr_io_read_line", "rt_acr_clo_io_read_line", 0], __th_9)
    __th_11 = xa_sb_put("__acr_b_sys_exec", ["rt_acr_io_sys_exec", "rt_acr_clo_io_sys_exec", 2], __th_10)
    __th_12 = xa_sb_put("__acr_b_proc_spawn", ["rt_acr_io_proc_spawn", "rt_acr_clo_io_proc_spawn", 1], __th_11)
    __th_13 = xa_sb_put("__acr_b_proc_write", ["rt_acr_io_proc_write", "rt_acr_clo_io_proc_write", 2], __th_12)
    __th_14 = xa_sb_put(
        "__acr_b_proc_read_line",
        ["rt_acr_io_proc_read_line", "rt_acr_clo_io_proc_read_line", 1],
        __th_13
    )
    __th_15 = xa_sb_put("__acr_b_proc_wait", ["rt_acr_io_proc_wait", "rt_acr_clo_io_proc_wait", 1], __th_14)
    __th_16 = xa_sb_put("__acr_b_sys_lstat", ["rt_acr_io_sys_lstat", "rt_acr_clo_io_sys_lstat", 1], __th_15)
    __th_17 = xa_sb_put(
        "__acr_b_sys_readlink",
        ["rt_acr_io_sys_readlink", "rt_acr_clo_io_sys_readlink", 1],
        __th_16
    )
    __th_18 = xa_sb_put("__acr_b_sys_getcwd", ["rt_acr_io_sys_getcwd", "rt_acr_clo_io_sys_getcwd", 0], __th_17)
    __th_19 = xa_sb_put("__acr_b_sys_readdir", ["rt_acr_io_sys_readdir", "rt_acr_clo_io_sys_readdir", 1], __th_18)
    return xa_sb_put(
        "__acr_b_shm_ring_call",
        ["rt_acr_io_shm_ring_call", "rt_acr_clo_io_shm_ring_call", 3],
        __th_19
    )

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
        merged_sigs = (
            lambda __th_1:
                (
                    lambda __th_2:
                        (
                            lambda __th_3:
                                (
                                    lambda __th_4:
                                        (
                                            lambda __th_5:
                                                xa_sb_put("rt_acr_node_send_demon_async", None, __th_5)
                                        )(xa_sb_put("rt_acr_node_send_down_async", None, __th_4))
                                )(xa_sb_put("rt_acr_node_send_mon_req", ["i64"], __th_3))
                        )(xa_sb_put("rt_acr_node_send_remote", ["val"], __th_2))
                )(xa_sb_put("rt_acr_reactor_ensure", None, __th_1))
        )(xa_acr_merge_map(opt_sigs, nth(2, stock_raw)))
        opt_fns0 = xa_air_rt_lower_routines(opt_rforms, "x86-64", merged_sigs)
        opt_fns = xa_air_l_fix_effects_opts(opt_fns0, True)
        _asm_ok = xa_acr_check_asm_calls(opt_fns, xa_acr_man_asm_roots(man))
        opt_lmod = xa_air_mk_mod(xa_acr_man_name(man), opt_data, opt_fns, ["privileged"])
        ver = xa_air_verify_mod_opts(opt_lmod, True)
        if (nth(0, ver) is None):
            raise RuntimeError(("acr-dio-selftest: AIR verify failed: " + xa_be_x64_join_errs(nth(1, ver))))
        else:
            return ("acr-dio-selftest ok (" + str(xa_list_len(opt_fns)) + " routines, " + str(xa_list_len(xa_acr_man_asm_roots(man))) + " asm roots, " + str(xa_list_len(xa_acr_man_data_labels(man))) + " data labels, AIR verified)")

