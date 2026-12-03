// [Alien pure view (rust) | 16 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default

/// Tail-recursively reverse-prepend elements of rxs onto acc.
// local
fn xa_acr_dio_rev_prepend(rxs: Val, acc: Val) -> Val {
    if rxs.is_none() {
        acc
    } else {
        xa_acr_dio_rev_prepend(tail(rxs), cons(head(rxs), acc))
    }
}

/// Tail-recursively fold a list of form groups into a single reversed accumulator.
// local
fn xa_acr_dio_concat_rev(groups: Val, acc: Val) -> Val {
    if groups.is_none() {
        acc
    } else {
        xa_acr_dio_concat_rev(tail(groups), xa_acr_dio_rev_prepend(head(groups), acc))
    }
}

/// Flatten a list of Alien-S v2 form groups preserving declaration order.
// local
fn xa_acr_dio_concat(groups: Val) -> Val {
    reverse(xa_acr_dio_concat_rev(groups, None))
}

/// Emit forward normalized x86-64 .data IR for dirty I/O pool state and 8 FS closures.
pub fn xa_acr_dio_data_ir() -> Val {
    reverse(
        {
            let __th_1 = xa_asm(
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
            );
            let __th_2 = xa_rt_data_bclo("rt_acr_clo_io_read_file", "rt_acr_io_read_file", 1, __th_1);
            let __th_3 = xa_rt_data_bclo("rt_acr_clo_io_write_file", "rt_acr_io_write_file", 2, __th_2);
            let __th_4 = xa_rt_data_bclo("rt_acr_clo_io_append_file", "rt_acr_io_append_file", 2, __th_3);
            let __th_5 = xa_rt_data_bclo("rt_acr_clo_io_bytes_write_file", "rt_acr_io_bytes_write_file", 3, __th_4);
            let __th_6 = xa_rt_data_bclo("rt_acr_clo_io_sys_stat", "rt_acr_io_sys_stat", 1, __th_5);
            let __th_7 = xa_rt_data_bclo("rt_acr_clo_io_sys_mkdir", "rt_acr_io_sys_mkdir", 1, __th_6);
            let __th_8 = xa_rt_data_bclo("rt_acr_clo_io_sys_rename", "rt_acr_io_sys_rename", 2, __th_7);
            xa_rt_data_bclo("rt_acr_clo_io_sys_unlink", "rt_acr_io_sys_unlink", 1, __th_8)
        }
    )
}

/// Return the exact list of static .data labels defined by xa-acr-dio-data-ir.
pub fn xa_acr_dio_data_labels() -> Val {
    vec![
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
}

/// Return the exact quad-label relocation targets referenced by xa-acr-dio-data-ir.
pub fn xa_acr_dio_reloc_targets() -> Val {
    vec![
        "rt_acr_io_read_file",
        "rt_acr_io_write_file",
        "rt_acr_io_append_file",
        "rt_acr_io_bytes_write_file",
        "rt_acr_io_sys_stat",
        "rt_acr_io_sys_mkdir",
        "rt_acr_io_sys_rename",
        "rt_acr_io_sys_unlink"
    ]
}

/// Emit forward normalized x86-64 ASM IR for raw Linux epoll and eventfd2 syscalls.
/// Linux x86-64 numbers: epoll_create1=291, epoll_ctl=233, epoll_wait=232, eventfd2=290.
pub fn xa_acr_dio_asm_ir() -> Val {
    reverse(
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
}

/// Declare handwritten ASM root signatures checked by xa-acr-c-check-asm-calls.
pub fn xa_acr_dio_asm_roots() -> Val {
    vec![
        vec!["rt_acr_sys_epoll_create1", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_sys_epoll_ctl", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_epoll_wait", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_eventfd2", vec!["i64", "i64"], vec!["i64"]]
    ]
}

/// Return static AIR (data ...) forms for dirty I/O env key, empty string, and errors.
// local
fn xa_acr_dio_data_forms() -> Val {
    vec![
        vec![sym("data"), "acr_d_env_dirty_workers", "raw", "ALIEN_ACR_DIRTY_WORKERS="],
        vec![sym("data"), "acr_d_dio_empty", "string", ""],
        vec![sym("data"), "acr_d_msg_dio_init_err", "string", "ACR dirty I/O pool initialization error\n"]
    ]
}

/// Return Alien-S v2 routines for detached off-heap buffer helpers and dirty worker pool.
// local
fn xa_acr_dio_pool_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_dio_memcpy",
            vec![vec![sym("dst"), sym("i64")], vec![sym("src"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("i"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![
                        sym("store"),
                        sym("i8"),
                        vec![sym("i64->ptr"), sym("dst")],
                        sym("i"),
                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("src")], sym("i")]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_detach_cstr",
            vec![
                vec![sym("src"), sym("i64")],
                vec![sym("slen"), sym("i64")],
                vec![sym("stack_buf"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("k"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("k"), sym("slen")],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("src")], sym("k")]
                            ],
                            0
                        ],
                        vec![sym("ret"), 0, 0]
                    ],
                    vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("<"), sym("slen"), 4096],
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_acr_dio_memcpy", sym("stack_buf"), sym("src"), sym("slen")],
                    vec![
                        sym("store"),
                        sym("i8"),
                        vec![sym("i64->ptr"), sym("stack_buf")],
                        sym("slen"),
                        vec![sym("trunc"), sym("i8"), 0]
                    ],
                    vec![sym("ret"), sym("stack_buf"), 0]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("cap"),
                            sym("i64"),
                            vec![sym("and"), vec![sym("+"), vec![sym("+"), sym("slen"), 1], 4095], -4096]
                        ],
                        vec![sym("buf"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<="), sym("buf"), 0], vec![sym("u>"), sym("buf"), -4096]],
                        vec![sym("ret"), 0, 0]
                    ],
                    vec![sym("call-void"), "rt_acr_dio_memcpy", sym("buf"), sym("src"), sym("slen")],
                    vec![
                        sym("store"),
                        sym("i8"),
                        vec![sym("i64->ptr"), sym("buf")],
                        sym("slen"),
                        vec![sym("trunc"), sym("i8"), 0]
                    ],
                    vec![sym("ret"), sym("buf"), sym("cap")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_detach_bytes",
            vec![
                vec![sym("src"), sym("i64")],
                vec![sym("dlen"), sym("i64")],
                vec![sym("stack_buf"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("<="), sym("dlen"), 4096],
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_acr_dio_memcpy", sym("stack_buf"), sym("src"), sym("dlen")],
                    vec![sym("ret"), sym("stack_buf"), 0]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("cap"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("dlen"), 4095], -4096]],
                        vec![sym("buf"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<="), sym("buf"), 0], vec![sym("u>"), sym("buf"), -4096]],
                        vec![sym("ret"), 0, 0]
                    ],
                    vec![sym("call-void"), "rt_acr_dio_memcpy", sym("buf"), sym("src"), sym("dlen")],
                    vec![sym("ret"), sym("buf"), sym("cap")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_free_buf",
            vec![vec![sym("buf"), sym("i64")], vec![sym("cap"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym("!="), sym("buf"), 0], vec![sym(">"), sym("cap"), 0]],
                vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_read_stream",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64"), sym("i64"), sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("cap"), sym("i64"), 4096],
                    vec![sym("buf"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]],
                    vec![sym("off"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("buf"), 0], vec![sym("u>"), sym("buf"), -4096]],
                    vec![sym("ret"), 0, 0, 0, 1]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("off"), sym("cap")],
                        vec![
                            sym("let*"),
                            vec![vec![sym("ncap"), sym("i64"), vec![sym("*"), sym("cap"), 2]]],
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("ncap"), 268435456],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                    vec![sym("ret"), 0, 0, 0, 1]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("nbuf"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("ncap"), 3, 34, -1, 0]]],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("<="), sym("nbuf"), 0], vec![sym("u>"), sym("nbuf"), -4096]],
                                    vec![
                                        sym("progn"),
                                        vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                        vec![sym("ret"), 0, 0, 0, 1]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_acr_dio_memcpy", sym("nbuf"), sym("buf"), sym("off")],
                                vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                vec![sym("set!"), sym("buf"), sym("nbuf")],
                                vec![sym("set!"), sym("cap"), sym("ncap")]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sys"),
                                    sym("read"),
                                    sym("fd"),
                                    vec![sym("+"), sym("buf"), sym("off")],
                                    vec![sym("-"), sym("cap"), sym("off")]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("rc"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                vec![sym("ret"), 0, 0, 0, 1]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                vec![sym("ret"), sym("buf"), sym("off"), sym("cap"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_stat_at",
            vec![
                vec![sym("dirfd"), sym("i64")],
                vec![sym("cpath"), sym("i64")],
                vec![sym("stx_flags"), sym("i64")],
                vec![sym("fstat_flags"), sym("i64")],
                vec![sym("out_i"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 256]]],
                vec![sym("memset"), sym("buf"), 0, 256],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("rc"),
                            sym("i64"),
                            vec![
                                sym("sys"),
                                sym("statx"),
                                sym("dirfd"),
                                sym("cpath"),
                                sym("stx_flags"),
                                2047,
                                vec![sym("ptr->i64"), sym("buf")]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("rc"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("out_i")],
                                0,
                                vec![
                                    sym("and"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("buf"), 28]],
                                    65535
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("out_i")],
                                8,
                                vec![sym("load"), sym("i64"), sym("buf"), 40]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("out_i")],
                                16,
                                vec![sym("load"), sym("i64"), sym("buf"), 112]
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("rc"), -38], vec![sym("=="), sym("rc"), -1]],
                        vec![
                            sym("progn"),
                            vec![sym("memset"), sym("buf"), 0, 256],
                            vec![
                                sym("set!"),
                                sym("rc"),
                                vec![
                                    sym("sys"),
                                    sym("newfstatat"),
                                    sym("dirfd"),
                                    sym("cpath"),
                                    vec![sym("ptr->i64"), sym("buf")],
                                    sym("fstat_flags")
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("rc"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("mode"),
                                            sym("i64"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("arch-id")], 0],
                                                vec![
                                                    sym("and"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("buf"), 24]],
                                                    4294967295
                                                ],
                                                vec![
                                                    sym("and"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("buf"), 16]],
                                                    4294967295
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("out_i")], 0, sym("mode")],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("out_i")],
                                        8,
                                        vec![sym("load"), sym("i64"), sym("buf"), 48]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("out_i")],
                                        16,
                                        vec![sym("load"), sym("i64"), sym("buf"), 88]
                                    ],
                                    vec![sym("ret"), 0]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("rc")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_stat_fd",
            vec![vec![sym("fd"), sym("i64")], vec![sym("out_i"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("emp_c"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "acr_d_dio_empty"]], 2], 16]
                    ]
                ],
                vec![sym("tailcall"), "rt_acr_dio_stat_at", sym("fd"), sym("emp_c"), 4096, 4096, sym("out_i")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_stat_path",
            vec![vec![sym("cpath"), sym("i64")], vec![sym("out_i"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_acr_dio_stat_at", -100, sym("cpath"), 2048, 0, sym("out_i")]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_exec_job",
            vec![vec![sym("job"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("op"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16]],
                    vec![sym("arg0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24]],
                    vec![sym("arg1"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32]],
                    vec![sym("arg2"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40]],
                    vec![sym("arg3"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48]],
                    vec![
                        sym("nofollow"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], 131072, 32768]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 1],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("sb"), sym("i64"), sym("arg3")],
                            vec![
                                sym("oflags"),
                                sym("i64"),
                                vec![sym("or"), 524288, vec![sym("if"), vec![sym("=="), sym("sb"), 2], sym("nofollow"), 0]]
                            ],
                            vec![sym("fd"), sym("i64"), vec![sym("sys"), sym("openat"), -100, sym("arg0"), sym("oflags"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("fd"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("st_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 48]]],
                                vec![sym("src"), sym("i64"), vec![sym("call"), "rt_acr_dio_stat_fd", sym("fd"), sym("st_i")]],
                                vec![
                                    sym("mode"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("src"), 0],
                                        0,
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 0]
                                    ]
                                ],
                                vec![
                                    sym("fsize"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("src"), 0],
                                        0,
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 8]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("<"), sym("src"), 0],
                                    vec![sym("=="), vec![sym("and"), sym("mode"), 61440], 16384]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                    vec![sym("ret")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("and"), sym("mode"), 61440], 32768],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("sb"), 2],
                                        vec![
                                            sym("progn"),
                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                            vec![sym("ret")]
                                        ]
                                    ],
                                    vec![
                                        sym("let-mv"),
                                        vec![
                                            vec![sym("b"), sym("i64")],
                                            vec![sym("n"), sym("i64")],
                                            vec![sym("c"), sym("i64")],
                                            vec![sym("e"), sym("i64")]
                                        ],
                                        vec![sym("call"), "rt_acr_dio_read_stream", sym("fd")],
                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("b")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, sym("n")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, sym("c")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, sym("e")],
                                        vec![sym("ret")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("fsize"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("sb"), 2],
                                        vec![
                                            sym("progn"),
                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                                            vec![sym("ret")]
                                        ]
                                    ],
                                    vec![
                                        sym("let-mv"),
                                        vec![
                                            vec![sym("b"), sym("i64")],
                                            vec![sym("n"), sym("i64")],
                                            vec![sym("c"), sym("i64")],
                                            vec![sym("e"), sym("i64")]
                                        ],
                                        vec![sym("call"), "rt_acr_dio_read_stream", sym("fd")],
                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("b")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, sym("n")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, sym("c")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, sym("e")],
                                        vec![sym("ret")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("fsize"), 268435456],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                    vec![sym("ret")]
                                ]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("cap"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("fsize"), 4095], -4096]],
                                    vec![sym("buf"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("<="), sym("buf"), 0], vec![sym("u>"), sym("buf"), -4096]],
                                    vec![
                                        sym("progn"),
                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                        vec![sym("ret")]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("off"), sym("i64"), 0]],
                                    vec![
                                        sym("while"),
                                        vec![sym("<"), sym("off"), sym("fsize")],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("rc"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("sys"),
                                                        sym("read"),
                                                        sym("fd"),
                                                        vec![sym("+"), sym("buf"), sym("off")],
                                                        vec![sym("-"), sym("fsize"), sym("off")]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                            vec![
                                                sym("if"),
                                                vec![sym("<"), sym("rc"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                                    vec![sym("ret")]
                                                ]
                                            ],
                                            vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                                            vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                                        ]
                                    ],
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("buf")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, sym("off")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, sym("cap")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                                    vec![sym("ret")]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("op"), 2], vec![sym("=="), sym("op"), 3]],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("sb"), sym("i64"), sym("arg3")],
                            vec![sym("base_fl"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("op"), 2], 524865, 525377]],
                            vec![
                                sym("oflags"),
                                sym("i64"),
                                vec![
                                    sym("or"),
                                    sym("base_fl"),
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("=="), sym("op"), 3], vec![sym("=="), sym("sb"), 2]],
                                        sym("nofollow"),
                                        0
                                    ]
                                ]
                            ],
                            vec![sym("fd"), sym("i64"), vec![sym("sys"), sym("openat"), -100, sym("arg0"), sym("oflags"), 420]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("fd"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sb"), 2],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("st_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 48]]],
                                    vec![sym("src"), sym("i64"), vec![sym("call"), "rt_acr_dio_stat_fd", sym("fd"), sym("st_i")]],
                                    vec![
                                        sym("mode"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("src"), 0],
                                            0,
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 0]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("<"), sym("src"), 0],
                                        vec![sym("!="), vec![sym("and"), sym("mode"), 61440], 32768]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                        vec![sym("ret")]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("wrc"),
                                    sym("i64"),
                                    vec![sym("call"), "rt_w1s_write_all_chk", sym("fd"), sym("arg1"), sym("arg2")]
                                ]
                            ],
                            vec![sym("sys-void"), sym("close"), sym("fd")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("job")],
                                88,
                                vec![sym("if"), vec![sym("<"), sym("wrc"), 0], 1, 0]
                            ],
                            vec![sym("ret")]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 4],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("m"), sym("i64"), vec![sym("and"), sym("arg3"), 4095]],
                            vec![sym("sb"), sym("i64"), vec![sym("sar"), sym("arg3"), 16]],
                            vec![
                                sym("oflags"),
                                sym("i64"),
                                vec![sym("or"), 524865, vec![sym("if"), vec![sym("=="), sym("sb"), 2], sym("nofollow"), 0]]
                            ],
                            vec![
                                sym("fd"),
                                sym("i64"),
                                vec![sym("sys"), sym("openat"), -100, sym("arg0"), sym("oflags"), sym("m")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("fd"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sb"), 2],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("st_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 48]]],
                                    vec![sym("src"), sym("i64"), vec![sym("call"), "rt_acr_dio_stat_fd", sym("fd"), sym("st_i")]],
                                    vec![
                                        sym("st_mode"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("src"), 0],
                                            0,
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 0]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("<"), sym("src"), 0],
                                        vec![sym("!="), vec![sym("and"), sym("st_mode"), 61440], 32768]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                        vec![sym("ret")]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("off"), sym("i64"), 0]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("off"), sym("arg2")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("rc"),
                                            sym("i64"),
                                            vec![
                                                sym("sys"),
                                                sym("write"),
                                                sym("fd"),
                                                vec![sym("+"), sym("arg1"), sym("off")],
                                                vec![sym("-"), sym("arg2"), sym("off")]
                                            ]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("<="), sym("rc"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                            vec![sym("ret")]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                                ]
                            ],
                            vec![sym("sys-void"), sym("fchmod"), sym("fd"), sym("m")],
                            vec![sym("sys-void"), sym("close"), sym("fd")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                            vec![sym("ret")]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 5],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("st_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 48]]],
                            vec![sym("rc"), sym("i64"), vec![sym("call"), "rt_acr_dio_stat_path", sym("arg0"), sym("st_i")]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("rc")],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("rc"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("job")],
                                    64,
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 0]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("job")],
                                    72,
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 8]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("job")],
                                    80,
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 16]
                                ]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 6],
                    vec![
                        sym("let"),
                        vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("mkdirat"), -100, sym("arg0"), 493]]],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("rc")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 7],
                    vec![
                        sym("let"),
                        vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("renameat"), -100, sym("arg0"), -100, sym("arg1")]]],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("rc")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 8],
                    vec![
                        sym("let"),
                        vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("unlinkat"), -100, sym("arg0"), 0]]],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("rc")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 9],
                    vec![
                        sym("let"),
                        vec![vec![sym("epfd"), sym("i64"), vec![sym("call"), "rt_acr_sys_epoll_create1", 524288]]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("epfd"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("epfd")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, sym("epfd")],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("evfd"), sym("i64"), vec![sym("call"), "rt_acr_sys_eventfd2", 0, 526336]],
                                vec![sym("ev_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                                vec![sym("out_ev_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("evfd"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("store"),
                                        sym("i32"),
                                        vec![sym("i64->ptr"), sym("ev_i")],
                                        0,
                                        vec![sym("trunc"), sym("i32"), 1]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ev_i")], 4, sym("evfd")],
                                    vec![sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1, sym("evfd"), sym("ev_i")]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("ev_i")],
                                0,
                                vec![sym("trunc"), sym("i32"), sym("arg1")]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ev_i")], 4, sym("arg0")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("ctl_rc"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1, sym("arg0"), sym("ev_i")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("ctl_rc"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("if"), vec![sym(">="), sym("evfd"), 0], vec![sym("sys-void"), sym("close"), sym("evfd")]],
                                        vec![sym("sys-void"), sym("close"), sym("epfd")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("ctl_rc")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, sym("ctl_rc")],
                                        vec![sym("ret")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("rc"), sym("i64"), 0]],
                                vec![
                                    sym("while"),
                                    vec![sym("=="), 1, 1],
                                    vec![
                                        sym("set!"),
                                        sym("rc"),
                                        vec![sym("call"), "rt_acr_sys_epoll_wait", sym("epfd"), sym("out_ev_i"), 1, sym("arg2")]
                                    ],
                                    vec![sym("if"), vec![sym("!="), sym("rc"), -4], vec![sym("break")]]
                                ],
                                vec![sym("if"), vec![sym(">="), sym("evfd"), 0], vec![sym("sys-void"), sym("close"), sym("evfd")]],
                                vec![sym("sys-void"), sym("close"), sym("epfd")],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("rc"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("job")],
                                            56,
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("out_ev_i")], 0]
                                            ]
                                        ],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("rc")],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("job")],
                                            88,
                                            vec![sym("if"), vec![sym("<"), sym("rc"), 0], sym("rc"), 0]
                                        ]
                                    ]
                                ],
                                vec![sym("ret")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_worker_entry",
            vec![vec![sym("wid"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("qlk"), sym("i64"), vec![sym("sym-addr"), "acr_dio_q_lock"]],
                    vec![sym("qhd"), sym("i64"), vec![sym("sym-addr"), "acr_dio_q_head"]],
                    vec![sym("qtl"), sym("i64"), vec![sym("sym-addr"), "acr_dio_q_tail"]],
                    vec![sym("qft"), sym("i64"), vec![sym("sym-addr"), "acr_dio_q_futex"]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let"),
                        vec![vec![sym("job"), sym("i64"), 0], vec![sym("seq"), sym("i64"), 0]],
                        vec![sym("call-void"), "rt_spin_lock", sym("qlk")],
                        vec![sym("set!"), sym("job"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("qhd")], 0]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("job"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 0]]],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 0, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("qhd")], 0, sym("nxt")],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("nxt"), 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("qtl")], 0, 0]
                                ]
                            ],
                            vec![sym("set!"), sym("seq"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("qft")], 0]]
                        ],
                        vec![sym("call-void"), "rt_spin_unlock", sym("qlk")],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("job"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("futex"), sym("qft"), 128, sym("seq"), 0, 0, 0],
                                vec![sym("continue")]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("act"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 8]]],
                            vec![sym("call-void"), "rt_acr_dio_exec_job", sym("job")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("act")],
                                200,
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("act")],
                                208,
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88]
                            ],
                            vec![sym("call-void"), "rt_acr_wake_from_io", sym("act")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_ensure",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_inited"]], 0],
                    0
                ],
                vec![sym("ret")]
            ],
            vec![sym("call-void"), "rt_w2p_enter_multicore"],
            vec![
                sym("let"),
                vec![vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_dio_init_lock"]]],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_inited"]], 0],
                        0
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret")]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("nw"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                vec![sym("val->i64"), vec![sym("data"), "acr_d_env_dirty_workers"]],
                                24,
                                2,
                                1,
                                16
                            ]
                        ],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_nworkers"]],
                        0,
                        sym("nw")
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("nw")],
                        vec![
                            sym("let"),
                            vec![vec![sym("stk"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 524288, 3, 34, -1, 0]]],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<="), sym("stk"), 0], vec![sym("u>"), sym("stk"), -4096]],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_dio_init_err"]],
                                    vec![sym("ret")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("sys"), sym("mprotect"), sym("stk"), 4096, 0], 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("munmap"), sym("stk"), 524288],
                                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_dio_init_err"]],
                                    vec![sym("ret")]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("tc"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, vec![sym("+"), sym("stk"), 65536], 0, 0, 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("tc"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("sys-void"), sym("munmap"), sym("stk"), 524288],
                                        vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_dio_init_err"]],
                                        vec![sym("ret")]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("tid"),
                                            sym("i64"),
                                            vec![
                                                sym("call"),
                                                "rt_clone_thread",
                                                vec![sym("sym-addr"), "rt_acr_dio_worker_entry"],
                                                sym("i"),
                                                vec![sym("+"), sym("stk"), 524272],
                                                sym("tc")
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("tid"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                            vec![sym("sys-void"), sym("munmap"), sym("stk"), 524288],
                                            vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_dio_init_err"]],
                                            vec![sym("ret")]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_inited"]],
                        0,
                        1
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_submit_and_wait",
            vec![vec![sym("act"), sym("i64")], vec![sym("job"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-void"), "rt_acr_dio_ensure"],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 0, 0],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 8, sym("act")],
            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 216, 0],
            vec![
                sym("let"),
                vec![
                    vec![sym("qlk"), sym("i64"), vec![sym("sym-addr"), "acr_dio_q_lock"]],
                    vec![sym("qhd"), sym("i64"), vec![sym("sym-addr"), "acr_dio_q_head"]],
                    vec![sym("qtl"), sym("i64"), vec![sym("sym-addr"), "acr_dio_q_tail"]],
                    vec![sym("qft"), sym("i64"), vec![sym("sym-addr"), "acr_dio_q_futex"]]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("qlk")],
                vec![
                    sym("let"),
                    vec![vec![sym("tl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("qtl")], 0]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("tl"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("qhd")], 0, sym("job")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("qtl")], 0, sym("job")]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tl")], 0, sym("job")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("qtl")], 0, sym("job")]
                        ]
                    ]
                ],
                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("qft")], 0, 1],
                vec![sym("call-void"), "rt_spin_unlock", sym("qlk")],
                vec![sym("sys-void"), sym("futex"), sym("qft"), 129, 1, 0, 0, 0]
            ],
            vec![sym("call-void"), "rt_acr_park_wait_io", sym("act")]
        ]
    ]
}

/// Return Alien-S v2 routines for epoll_wait_fd and the 8 nonblocking dirty-pool FS builtins.
// local
fn xa_acr_dio_abi_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_epoll_wait_fd",
            vec![
                vec![sym("fd_i64"), sym("i64")],
                vec![sym("events_i64"), sym("i64")],
                vec![sym("timeout_ms_i64"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]],
                    vec![
                        sym("tmo"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("<"), sym("timeout_ms_i64"), 0],
                                vec![sym(">"), sym("timeout_ms_i64"), 60000]
                            ],
                            60000,
                            sym("timeout_ms_i64")
                        ]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 9],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("fd_i64")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, sym("events_i64")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, sym("tmo")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0],
                vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                vec![sym("ret"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_read_file",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 2],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![sym("po"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2]],
                    vec![sym("plen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("po")], 8]],
                    vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]],
                    vec![sym("pstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("pbuf"), sym("i64")], vec![sym("pcap"), sym("i64")]],
                    vec![
                        sym("call"),
                        "rt_acr_dio_detach_cstr",
                        vec![sym("+"), sym("po"), 16],
                        sym("plen"),
                        sym("pstack")
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("pbuf"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 1],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, sym("sb")],
                    vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("err"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88]],
                            vec![sym("rbuf"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]],
                            vec![sym("rlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64]],
                            vec![sym("rcap"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("err"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                                vec![sym("call-void"), "rt_w1s_io_err"],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("rlen"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                                vec![sym("ret"), vec![sym("data"), "acr_d_dio_empty"]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("sb"), 2],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                                    vec![sym("totb"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("rlen"), 24], -8]],
                                    vec![
                                        sym("used_sb"),
                                        sym("i64"),
                                        vec![
                                            sym("-"),
                                            vec![sym("hp-get")],
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 408]], 0]
                                        ]
                                    ],
                                    vec![
                                        sym("mlft"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 336]], 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("u>"), sym("used_sb"), sym("mlft")],
                                        vec![sym("u>"), sym("totb"), vec![sym("-"), sym("mlft"), sym("used_sb")]]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                                        vec![sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("out"), sym("val"), vec![sym("call"), "rt_w1s_str_alloc_large", sym("rlen")]],
                                vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]
                            ],
                            vec![sym("call-void"), "rt_acr_dio_memcpy", vec![sym("+"), sym("oo"), 16], sym("rbuf"), sym("rlen")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("oo")], 8, sym("rlen")],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                                sym("rlen"),
                                vec![sym("trunc"), sym("i8"), 0]
                            ],
                            vec![sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                            vec![sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_write_file",
            vec![vec![sym("path"), sym("val")], vec![sym("content"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 4],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("path")], 7], 2],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("content")], 7], 2],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
            ],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![sym("po"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2]],
                    vec![sym("plen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("po")], 8]],
                    vec![sym("co"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("content")], 2]],
                    vec![sym("clen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("co")], 8]],
                    vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]],
                    vec![sym("pstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![sym("dstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("pbuf"), sym("i64")], vec![sym("pcap"), sym("i64")]],
                    vec![
                        sym("call"),
                        "rt_acr_dio_detach_cstr",
                        vec![sym("+"), sym("po"), 16],
                        sym("plen"),
                        sym("pstack")
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("pbuf"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("dbuf"), sym("i64")], vec![sym("dcap"), sym("i64")]],
                        vec![
                            sym("call"),
                            "rt_acr_dio_detach_bytes",
                            vec![sym("+"), sym("co"), 16],
                            sym("clen"),
                            sym("dstack")
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("dbuf"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                                vec![sym("call-void"), "rt_w1s_io_err"],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 2],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, sym("dbuf")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, sym("clen")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, sym("sb")],
                        vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        vec![sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")],
                        vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88], 0],
                            vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![sym("ret"), vec![sym("true")]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_append_file",
            vec![vec![sym("path"), sym("val")], vec![sym("content"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 4],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("path")], 7], 2],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("content")], 7], 2],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
            ],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![sym("po"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2]],
                    vec![sym("plen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("po")], 8]],
                    vec![sym("co"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("content")], 2]],
                    vec![sym("clen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("co")], 8]],
                    vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]],
                    vec![sym("pstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![sym("dstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("pbuf"), sym("i64")], vec![sym("pcap"), sym("i64")]],
                    vec![
                        sym("call"),
                        "rt_acr_dio_detach_cstr",
                        vec![sym("+"), sym("po"), 16],
                        sym("plen"),
                        sym("pstack")
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("pbuf"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("dbuf"), sym("i64")], vec![sym("dcap"), sym("i64")]],
                        vec![
                            sym("call"),
                            "rt_acr_dio_detach_bytes",
                            vec![sym("+"), sym("co"), 16],
                            sym("clen"),
                            sym("dstack")
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("dbuf"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                                vec![sym("call-void"), "rt_w1s_io_err"],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 3],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, sym("dbuf")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, sym("clen")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, sym("sb")],
                        vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        vec![sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")],
                        vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88], 0],
                            vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![sym("ret"), vec![sym("true")]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_bytes_write_file",
            vec![vec![sym("data_v"), sym("val")], vec![sym("path"), sym("val")], vec![sym("mode"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_sb_chk_cap", 4],
            vec![
                sym("let"),
                vec![
                    vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]],
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("path")]],
                    vec![sym("wd"), sym("i64"), vec![sym("val->i64"), sym("data_v")]],
                    vec![sym("wm"), sym("i64"), vec![sym("val->i64"), sym("mode")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("wd"), 7], 2]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wm"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("po"), sym("i64"), vec![sym("-"), sym("wp"), 2]],
                        vec![sym("plen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("po")], 8]],
                        vec![sym("i"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("plen")],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("po"), 16]], sym("i")]
                                ],
                                0
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_err_nul"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                            vec![sym("do_"), sym("i64"), vec![sym("-"), sym("wd"), 2]],
                            vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("do_")], 8]],
                            vec![sym("m"), sym("i64"), vec![sym("and"), vec![sym("sar"), sym("wm"), 3], 4095]],
                            vec![sym("pstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                            vec![sym("dstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                            vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                        ],
                        vec![
                            sym("let-mv"),
                            vec![vec![sym("pbuf"), sym("i64")], vec![sym("pcap"), sym("i64")]],
                            vec![
                                sym("call"),
                                "rt_acr_dio_detach_cstr",
                                vec![sym("+"), sym("po"), 16],
                                sym("plen"),
                                sym("pstack")
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("pbuf"), 0],
                                vec![sym("progn"), vec![sym("call-void"), "rt_err_io"], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("let-mv"),
                                vec![vec![sym("dbuf"), sym("i64")], vec![sym("dcap"), sym("i64")]],
                                vec![
                                    sym("call"),
                                    "rt_acr_dio_detach_bytes",
                                    vec![sym("+"), sym("do_"), 16],
                                    sym("dlen"),
                                    sym("dstack")
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("dbuf"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                                        vec![sym("call-void"), "rt_err_io"],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 4],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, sym("dbuf")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, sym("dlen")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("job")],
                                    48,
                                    vec![sym("or"), sym("m"), vec![sym("shl"), sym("sb"), 16]]
                                ],
                                vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                                vec![sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")],
                                vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88], 0],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_err_io"], vec![sym("ret"), vec![None]]]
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
            "rt_acr_io_sys_stat",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 2],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![sym("po"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2]],
                    vec![sym("plen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("po")], 8]],
                    vec![sym("pstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("pbuf"), sym("i64")], vec![sym("pcap"), sym("i64")]],
                    vec![
                        sym("call"),
                        "rt_acr_dio_detach_cstr",
                        vec![sym("+"), sym("po"), 16],
                        sym("plen"),
                        sym("pstack")
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("pbuf"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 5],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0],
                    vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                    vec![
                        sym("let"),
                        vec![vec![sym("rc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("rc"), 0],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), sym("rc"), -2],
                                    vec![sym("=="), sym("rc"), -20],
                                    vec![sym("=="), sym("rc"), -36]
                                ],
                                vec![sym("ret"), vec![None]],
                                vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("mode"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64]],
                                vec![sym("fsize"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72]],
                                vec![sym("mtime"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 80]],
                                vec![
                                    sym("dir_v"),
                                    sym("val"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("and"), sym("mode"), 61440], 16384],
                                        vec![sym("true")],
                                        vec![None]
                                    ]
                                ],
                                vec![sym("l1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("dir_v"), vec![None]]],
                                vec![
                                    sym("l2"),
                                    sym("val"),
                                    vec![sym("call"), "rt_b_cons", vec![sym("fix-word"), vec![sym("shl"), sym("mode"), 3]], sym("l1")]
                                ],
                                vec![sym("mt_v"), sym("val"), vec![sym("call"), "rt_i64_to_val", sym("mtime")]],
                                vec![sym("l3"), sym("val"), vec![sym("call"), "rt_b_cons", sym("mt_v"), sym("l2")]],
                                vec![sym("sz_v"), sym("val"), vec![sym("call"), "rt_i64_to_val", sym("fsize")]]
                            ],
                            vec![sym("tailcall"), "rt_b_cons", sym("sz_v"), sym("l3")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_sys_mkdir",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 4],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![sym("po"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2]],
                    vec![sym("plen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("po")], 8]],
                    vec![sym("pstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("pbuf"), sym("i64")], vec![sym("pcap"), sym("i64")]],
                    vec![
                        sym("call"),
                        "rt_acr_dio_detach_cstr",
                        vec![sym("+"), sym("po"), 16],
                        sym("plen"),
                        sym("pstack")
                    ],
                    vec![sym("if"), vec![sym("=="), sym("pbuf"), 0], vec![sym("ret"), vec![None]]],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 6],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0],
                    vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                    vec![
                        sym("let"),
                        vec![vec![sym("rc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]]],
                        vec![
                            sym("ret"),
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("=="), sym("rc"), 0], vec![sym("=="), sym("rc"), -17]],
                                vec![sym("true")],
                                vec![None]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_sys_rename",
            vec![vec![sym("src"), sym("val")], vec![sym("dst"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 4],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("src")],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("dst")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![sym("so"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("src")], 2]],
                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 8]],
                    vec![sym("do_"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("dst")], 2]],
                    vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("do_")], 8]],
                    vec![sym("sstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![sym("dstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("sbuf"), sym("i64")], vec![sym("scap"), sym("i64")]],
                    vec![
                        sym("call"),
                        "rt_acr_dio_detach_cstr",
                        vec![sym("+"), sym("so"), 16],
                        sym("slen"),
                        sym("sstack")
                    ],
                    vec![sym("if"), vec![sym("=="), sym("sbuf"), 0], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("dbuf"), sym("i64")], vec![sym("dcap"), sym("i64")]],
                        vec![
                            sym("call"),
                            "rt_acr_dio_detach_cstr",
                            vec![sym("+"), sym("do_"), 16],
                            sym("dlen"),
                            sym("dstack")
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("dbuf"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_acr_dio_free_buf", sym("sbuf"), sym("scap")],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 7],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("sbuf")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, sym("dbuf")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0],
                        vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        vec![sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")],
                        vec![sym("call-void"), "rt_acr_dio_free_buf", sym("sbuf"), sym("scap")],
                        vec![
                            sym("ret"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56], 0],
                                vec![sym("true")],
                                vec![None]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_sys_unlink",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 4],
            vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![sym("po"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2]],
                    vec![sym("plen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("po")], 8]],
                    vec![sym("pstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("pbuf"), sym("i64")], vec![sym("pcap"), sym("i64")]],
                    vec![
                        sym("call"),
                        "rt_acr_dio_detach_cstr",
                        vec![sym("+"), sym("po"), 16],
                        sym("plen"),
                        sym("pstack")
                    ],
                    vec![sym("if"), vec![sym("=="), sym("pbuf"), 0], vec![sym("ret"), vec![None]]],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 8],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0],
                    vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                    vec![
                        sym("ret"),
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56], 0],
                            vec![sym("true")],
                            vec![None]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Return the complete list of trusted Alien-S v2 forms for the ACR dirty I/O module.
pub fn xa_acr_dio_forms() -> Val {
    xa_acr_dio_concat(vec![xa_acr_dio_data_forms(), xa_acr_dio_pool_routines(), xa_acr_dio_abi_routines()])
}

/// Return the exact signature allowlist matching every (routine ...) in xa-acr-dio-forms.
pub fn xa_acr_dio_expected_sigs() -> Val {
    vec![
        vec!["rt_acr_dio_memcpy", vec!["i64", "i64", "i64"], None],
        vec!["rt_acr_dio_detach_cstr", vec!["i64", "i64", "i64"], vec!["i64", "i64"]],
        vec!["rt_acr_dio_detach_bytes", vec!["i64", "i64", "i64"], vec!["i64", "i64"]],
        vec!["rt_acr_dio_free_buf", vec!["i64", "i64"], None],
        vec!["rt_acr_dio_read_stream", vec!["i64"], vec!["i64", "i64", "i64", "i64"]],
        vec!["rt_acr_dio_stat_at", vec!["i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_stat_fd", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_stat_path", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_exec_job", vec!["i64"], None],
        vec!["rt_acr_dio_worker_entry", vec!["i64"], None],
        vec!["rt_acr_dio_ensure", None, None],
        vec!["rt_acr_dio_submit_and_wait", vec!["i64", "i64"], None],
        vec!["rt_acr_epoll_wait_fd", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_io_read_file", vec!["val"], vec!["val"]],
        vec!["rt_acr_io_write_file", vec!["val", "val"], vec!["val"]],
        vec!["rt_acr_io_append_file", vec!["val", "val"], vec!["val"]],
        vec!["rt_acr_io_bytes_write_file", vec!["val", "val", "val"], vec!["val"]],
        vec!["rt_acr_io_sys_stat", vec!["val"], vec!["val"]],
        vec!["rt_acr_io_sys_mkdir", vec!["val"], vec!["val"]],
        vec!["rt_acr_io_sys_rename", vec!["val", "val"], vec!["val"]],
        vec!["rt_acr_io_sys_unlink", vec!["val"], vec!["val"]]
    ]
}

/// Extend fn-lbl-map with first-class ACR dirty I/O builtin closure mappings.
pub fn xa_acr_dio_bclo_fn_lbls(fn_lbl_map: Val) -> Val {
    let __th_1 = fn_lbl_map;
    let __th_2 = xa_sb_put("__acr_b_read_file", vec!["rt_acr_io_read_file", "rt_acr_clo_io_read_file", 1], __th_1);
    let __th_3 = xa_sb_put("__acr_b_write_file", vec!["rt_acr_io_write_file", "rt_acr_clo_io_write_file", 2], __th_2);
    let __th_4 = xa_sb_put(
        "__acr_b_append_file",
        vec!["rt_acr_io_append_file", "rt_acr_clo_io_append_file", 2],
        __th_3
    );
    let __th_5 = xa_sb_put(
        "__acr_b_bytes_write_file",
        vec!["rt_acr_io_bytes_write_file", "rt_acr_clo_io_bytes_write_file", 3],
        __th_4
    );
    let __th_6 = xa_sb_put("__acr_b_sys_stat", vec!["rt_acr_io_sys_stat", "rt_acr_clo_io_sys_stat", 1], __th_5);
    let __th_7 = xa_sb_put("__acr_b_sys_mkdir", vec!["rt_acr_io_sys_mkdir", "rt_acr_clo_io_sys_mkdir", 1], __th_6);
    let __th_8 = xa_sb_put("__acr_b_sys_rename", vec!["rt_acr_io_sys_rename", "rt_acr_clo_io_sys_rename", 2], __th_7);
    xa_sb_put("__acr_b_sys_unlink", vec!["rt_acr_io_sys_unlink", "rt_acr_clo_io_sys_unlink", 1], __th_8)
}

/// Construct the combined ACR runtime + dirty I/O manifest for compilation & verification.
pub fn xa_acr_dio_combined_manifest() -> Val {
    xa_acr_mk_manifest(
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
}

/// Verify combined ACR runtime + dirty I/O manifest validation, ASM roots, and AIR verification.
pub fn xa_acr_selftest_dirty_io() -> Val {
    let man = xa_acr_dio_combined_manifest();
    let vr = xa_acr_validate_manifest(man);
    if (!al_truthy(xa_acr_ok_p(vr))) {
        panic!("{}", concat("acr-dio-selftest: manifest validation failed: ", tail(vr)));
    } else {
        let vv = tail(vr);
        let opt_data = nth(0, vv);
        let opt_rforms = nth(1, vv);
        let opt_sigs = nth(2, vv);
        let stock_raw = xa_air_rt_full_raw_and_lbl_map();
        let merged_sigs = xa_acr_merge_map(opt_sigs, nth(2, stock_raw));
        let opt_fns0 = xa_air_rt_lower_routines(opt_rforms, "x86-64", merged_sigs);
        let opt_fns = xa_air_l_fix_effects_opts(opt_fns0, true);
        let _asm_ok = xa_acr_check_asm_calls(opt_fns, xa_acr_man_asm_roots(man));
        let opt_lmod = xa_air_mk_mod(xa_acr_man_name(man), opt_data, opt_fns, vec!["privileged"]);
        let ver = xa_air_verify_mod_opts(opt_lmod, true);
        if (nth(0, ver)).is_none() {
            panic!("{}", concat("acr-dio-selftest: AIR verify failed: ", xa_be_x64_join_errs(nth(1, ver))));
        } else {
            concat("acr-dio-selftest ok (", xa_list_len(opt_fns).to_string(), " routines, ", xa_list_len(xa_acr_man_asm_roots(man)).to_string(), " asm roots, ", xa_list_len(xa_acr_man_data_labels(man)).to_string(), " data labels, AIR verified)")
        }
    }
}

