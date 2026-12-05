// [Alien pure view (rust) | 16 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }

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
            );
            let __th_2 = xa_rt_data_bclo("rt_acr_clo_io_read_file", "rt_acr_io_read_file", 1, __th_1);
            let __th_3 = xa_rt_data_bclo("rt_acr_clo_io_write_file", "rt_acr_io_write_file", 2, __th_2);
            let __th_4 = xa_rt_data_bclo("rt_acr_clo_io_append_file", "rt_acr_io_append_file", 2, __th_3);
            let __th_5 = xa_rt_data_bclo("rt_acr_clo_io_bytes_write_file", "rt_acr_io_bytes_write_file", 3, __th_4);
            let __th_6 = xa_rt_data_bclo("rt_acr_clo_io_sys_stat", "rt_acr_io_sys_stat", 1, __th_5);
            let __th_7 = xa_rt_data_bclo("rt_acr_clo_io_sys_mkdir", "rt_acr_io_sys_mkdir", 1, __th_6);
            let __th_8 = xa_rt_data_bclo("rt_acr_clo_io_sys_rename", "rt_acr_io_sys_rename", 2, __th_7);
            let __th_9 = xa_rt_data_bclo("rt_acr_clo_io_sys_unlink", "rt_acr_io_sys_unlink", 1, __th_8);
            let __th_10 = xa_rt_data_bclo("rt_acr_clo_io_read_line", "rt_acr_io_read_line", 0, __th_9);
            let __th_11 = xa_rt_data_bclo("rt_acr_clo_io_sys_exec", "rt_acr_io_sys_exec", 2, __th_10);
            let __th_12 = xa_rt_data_bclo("rt_acr_clo_io_proc_spawn", "rt_acr_io_proc_spawn", 1, __th_11);
            let __th_13 = xa_rt_data_bclo("rt_acr_clo_io_proc_write", "rt_acr_io_proc_write", 2, __th_12);
            let __th_14 = xa_rt_data_bclo("rt_acr_clo_io_proc_read_line", "rt_acr_io_proc_read_line", 1, __th_13);
            let __th_15 = xa_rt_data_bclo("rt_acr_clo_io_proc_wait", "rt_acr_io_proc_wait", 1, __th_14);
            let __th_16 = xa_rt_data_bclo("rt_acr_clo_io_sys_lstat", "rt_acr_io_sys_lstat", 1, __th_15);
            let __th_17 = xa_rt_data_bclo("rt_acr_clo_io_sys_readlink", "rt_acr_io_sys_readlink", 1, __th_16);
            let __th_18 = xa_rt_data_bclo("rt_acr_clo_io_sys_getcwd", "rt_acr_io_sys_getcwd", 0, __th_17);
            let __th_19 = xa_rt_data_bclo("rt_acr_clo_io_sys_readdir", "rt_acr_io_sys_readdir", 1, __th_18);
            xa_rt_data_bclo("rt_acr_clo_io_shm_ring_call", "rt_acr_io_shm_ring_call", 3, __th_19)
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
        vec![sym("data"), "acr_d_dio_stdin_path", "raw", "/proc/self/fd/0"],
        vec![sym("data"), "acr_d_msg_dio_init_err", "string", "ACR dirty I/O pool initialization error\n"],
        vec![sym("data"), "acr_d_dio_usrbin", "string", "/usr/bin/"],
        vec![sym("data"), "acr_d_dio_bin", "string", "/bin/"],
        vec![sym("data"), "acr_d_dio_usrlocbin", "string", "/usr/local/bin/"],
        vec![sym("data"), "acr_d_dio_sexec_pre", "string", "sys-exec: cannot execute '"],
        vec![sym("data"), "acr_d_dio_pspawn_pre", "string", "proc-spawn: cannot execute '"],
        vec![
            sym("data"),
            "acr_d_dio_sexec_post",
            "string",
            "' (bare names resolve only in /usr/bin:/bin:/usr/local/bin; use ./x or an absolute path)"
        ],
        vec![sym("data"), "acr_d_dio_sexec_post2", "string", "'"],
        vec![sym("data"), "acr_d_dio_nl", "string", "\n"],
        vec![sym("data"), "acr_d_dio_rl_toolarge", "string", "read-line exceeded 16 MiB limit\n"],
        vec![sym("data"), "acr_d_dio_proc_handle", "string", "proc: invalid or closed handle\n"],
        vec![sym("data"), "acr_d_dio_proc_full", "string", "proc-spawn: process table full\n"]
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
            vec![sym("memcpy"), vec![sym("i64->ptr"), sym("dst")], vec![sym("i64->ptr"), sym("src")], sym("n")]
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
            vec![vec![sym("fd"), sym("i64")], vec![sym("scratch"), sym("i64")]],
            sym("->"),
            vec![sym("i64"), sym("i64"), sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("cap"), sym("i64"), 4096],
                    vec![sym("buf"), sym("i64"), sym("scratch")],
                    vec![sym("is_mmap"), sym("i64"), 0],
                    vec![sym("off"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("buf"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("set!"), sym("buf"), vec![sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("buf"), 0], vec![sym("u>"), sym("buf"), -4096]],
                            vec![sym("ret"), 0, 0, 0, 1]
                        ],
                        vec![sym("set!"), sym("is_mmap"), 1]
                    ]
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
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("is_mmap"), 0],
                                        vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                    ],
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
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("is_mmap"), 0],
                                            vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                        ],
                                        vec![sym("ret"), 0, 0, 0, 1]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_acr_dio_memcpy", sym("nbuf"), sym("buf"), sym("off")],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("is_mmap"), 0],
                                    vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                ],
                                vec![sym("set!"), sym("buf"), sym("nbuf")],
                                vec![sym("set!"), sym("cap"), sym("ncap")],
                                vec![sym("set!"), sym("is_mmap"), 1]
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
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("is_mmap"), 0],
                                    vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                ],
                                vec![sym("ret"), 0, 0, 0, 1]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                vec![
                    sym("ret"),
                    sym("buf"),
                    sym("off"),
                    vec![sym("if"), vec![sym("!="), sym("is_mmap"), 0], sym("cap"), 0],
                    0
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_read_stream_slow",
            vec![vec![sym("fd"), sym("i64")], vec![sym("scratch"), sym("i64")], vec![sym("job"), sym("i64")]],
            sym("->"),
            vec![sym("i64"), sym("i64"), sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 1, sym("job")], 0],
                vec![sym("ret"), 0, 0, 0, 1]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("cap"), sym("i64"), 4096],
                    vec![sym("buf"), sym("i64"), sym("scratch")],
                    vec![sym("is_mmap"), sym("i64"), 0],
                    vec![sym("off"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("buf"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("set!"), sym("buf"), vec![sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("buf"), 0], vec![sym("u>"), sym("buf"), -4096]],
                            vec![sym("ret"), 0, 0, 0, 1]
                        ],
                        vec![sym("set!"), sym("is_mmap"), 1]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("is_mmap"), 0],
                                vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                            ],
                            vec![sym("ret"), 0, 0, 0, 1]
                        ]
                    ],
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
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("is_mmap"), 0],
                                        vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                    ],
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
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("is_mmap"), 0],
                                            vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                        ],
                                        vec![sym("ret"), 0, 0, 0, 1]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_acr_dio_memcpy", sym("nbuf"), sym("buf"), sym("off")],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("is_mmap"), 0],
                                    vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                ],
                                vec![sym("set!"), sym("buf"), sym("nbuf")],
                                vec![sym("set!"), sym("cap"), sym("ncap")],
                                vec![sym("set!"), sym("is_mmap"), 1]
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
                            vec![sym("=="), sym("rc"), -11],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 1, sym("job")], 0],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("is_mmap"), 0],
                                            vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                        ],
                                        vec![sym("ret"), 0, 0, 0, 1]
                                    ]
                                ],
                                vec![sym("continue")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("rc"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("is_mmap"), 0],
                                    vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")]
                                ],
                                vec![sym("ret"), 0, 0, 0, 1]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                vec![
                    sym("ret"),
                    sym("buf"),
                    sym("off"),
                    vec![sym("if"), vec![sym("!="), sym("is_mmap"), 0], sym("cap"), 0],
                    0
                ]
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
                sym("impl"),
                vec![
                    sym("android"),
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
                                        sym("newfstatat"),
                                        sym("dirfd"),
                                        sym("cpath"),
                                        vec![sym("ptr->i64"), sym("buf")],
                                        sym("fstat_flags")
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("!="), sym("rc"), 0], vec![sym("ret"), sym("rc")]],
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
                vec![
                    sym("portable"),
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
            "rt_acr_dio_sb_rem",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("!="), vec![sym("tc-load"), sym("sandbox")], 2], vec![sym("ret"), -1]],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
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
                vec![sym("if"), vec![sym("u>"), sym("used_sb"), sym("mlft")], vec![sym("ret"), 0]],
                vec![sym("ret"), vec![sym("-"), sym("mlft"), sym("used_sb")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_detach_argv",
            vec![vec![sym("argv"), sym("val")], vec![sym("stack_buf"), sym("i64")]],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("argv")], 7], 1],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_pair"], vec![sym("ret"), 0, 0]]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("cur"), sym("val"), sym("argv")],
                    vec![sym("argc"), sym("i64"), 0],
                    vec![sym("str_tot"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("and"), vec![sym("val->i64"), sym("cur")], 7], 1],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("argc"), 256],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0, 0]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("elem"),
                                sym("val"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                    8
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("elem")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("slen"),
                                    sym("i64"),
                                    vec![
                                        sym("load"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("elem")], 2]],
                                        8
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("=="), sym("argc"), 0], vec![sym(">="), sym("slen"), 480]],
                                vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), 0, 0]]
                            ],
                            vec![sym("set!"), sym("str_tot"), vec![sym("+"), vec![sym("+"), sym("str_tot"), sym("slen")], 1]],
                            vec![sym("set!"), sym("argc"), vec![sym("+"), sym("argc"), 1]],
                            vec![
                                sym("set!"),
                                sym("cur"),
                                vec![
                                    sym("load"),
                                    sym("val"),
                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("cur")], 1]],
                                    16
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("val->i64"), sym("cur")], 7],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_pair"], vec![sym("ret"), 0, 0]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("hdr_bytes"), sym("i64"), vec![sym("shl"), vec![sym("+"), sym("argc"), 1], 3]],
                        vec![sym("need"), sym("i64"), vec![sym("+"), sym("hdr_bytes"), sym("str_tot")]],
                        vec![sym("buf"), sym("i64"), 0],
                        vec![sym("cap"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<="), sym("need"), 4096],
                        vec![sym("set!"), sym("buf"), sym("stack_buf")],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("cap"), vec![sym("and"), vec![sym("+"), sym("need"), 4095], -4096]],
                            vec![sym("set!"), sym("buf"), vec![sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<="), sym("buf"), 0], vec![sym("u>"), sym("buf"), -4096]],
                                vec![sym("ret"), 0, 0]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("c2"), sym("val"), sym("argv")],
                            vec![sym("idx"), sym("i64"), 0],
                            vec![sym("off"), sym("i64"), sym("hdr_bytes")]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("idx"), sym("argc")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("el"),
                                        sym("val"),
                                        vec![
                                            sym("load"),
                                            sym("val"),
                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c2")], 1]],
                                            8
                                        ]
                                    ],
                                    vec![sym("eo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("el")], 2]],
                                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("eo")], 8]],
                                    vec![sym("dst"), sym("i64"), vec![sym("+"), sym("buf"), sym("off")]]
                                ],
                                vec![sym("call-void"), "rt_acr_dio_memcpy", sym("dst"), vec![sym("+"), sym("eo"), 16], sym("slen")],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("dst")],
                                    sym("slen"),
                                    vec![sym("trunc"), sym("i8"), 0]
                                ],
                                vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("buf")], sym("idx"), 8, 0, sym("dst")],
                                vec![sym("set!"), sym("off"), vec![sym("+"), vec![sym("+"), sym("off"), sym("slen")], 1]],
                                vec![sym("set!"), sym("idx"), vec![sym("+"), sym("idx"), 1]],
                                vec![
                                    sym("set!"),
                                    sym("c2"),
                                    vec![
                                        sym("load"),
                                        sym("val"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("c2")], 1]],
                                        16
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("storex"), sym("i64"), vec![sym("i64->ptr"), sym("buf")], sym("argc"), 8, 0, 0],
                        vec![sym("ret"), sym("buf"), sym("cap")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_grow_buf",
            vec![
                vec![sym("old_p"), sym("i64")],
                vec![sym("used"), sym("i64")],
                vec![sym("cap"), sym("i64")],
                vec![sym("other_cap"), sym("i64")],
                vec![sym("sb_rem"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("ncap"), sym("i64"), vec![sym("shl"), sym("cap"), 1]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("ncap"), 0], vec![sym("u>"), sym("ncap"), 536870880]],
                    vec![sym("ret"), -1]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("sb_rem"), 0],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>"), sym("ncap"), sym("sb_rem")],
                            vec![sym("u>"), sym("other_cap"), sym("sb_rem")],
                            vec![sym("u>"), vec![sym("+"), sym("ncap"), sym("other_cap")], sym("sb_rem")]
                        ],
                        vec![sym("ret"), -2]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("nbuf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", sym("ncap"), 0]]],
                    vec![sym("if"), vec![sym("<="), sym("nbuf"), 0], vec![sym("ret"), -1]],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("used"), 0],
                        vec![sym("call-void"), "rt_acr_dio_memcpy", sym("nbuf"), sym("old_p"), sym("used")]
                    ],
                    vec![sym("sys-void"), sym("munmap"), sym("old_p"), sym("cap")],
                    vec![sym("ret"), sym("nbuf")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_wait_fd",
            vec![vec![sym("fd"), sym("i64")], vec![sym("events"), sym("i64")], vec![sym("job"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("pfd"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                    vec![sym("scnt"), sym("i64"), vec![sym("sym-addr"), "acr_dio_slow"]],
                    vec![sym("blocked"), sym("i64"), 0],
                    vec![sym("rc"), sym("i64"), 1]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                        vec![sym("progn"), vec![sym("set!"), sym("rc"), 0], vec![sym("break")]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        vec![sym("i64->ptr"), sym("pfd")],
                        0,
                        vec![sym("trunc"), sym("i32"), sym("fd")]
                    ],
                    vec![
                        sym("store"),
                        sym("i16"),
                        vec![sym("i64->ptr"), sym("pfd")],
                        4,
                        vec![sym("trunc"), sym("i16"), sym("events")]
                    ],
                    vec![
                        sym("store"),
                        sym("i16"),
                        vec![sym("i64->ptr"), sym("pfd")],
                        6,
                        vec![sym("trunc"), sym("i16"), 0]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 0, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 8, 20000000],
                    vec![
                        sym("let"),
                        vec![vec![sym("prc"), sym("i64"), vec![sym("sys"), sym("ppoll"), sym("pfd"), 1, sym("ts"), 0, 8]]],
                        vec![sym("if"), vec![sym(">"), sym("prc"), 0], vec![sym("break")]],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("<"), sym("prc"), 0], vec![sym("!="), sym("prc"), -4]],
                            vec![sym("break")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("prc"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("blocked"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("blocked"), 1],
                                        vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, 1]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_acr_dio_maybe_grow"]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("blocked"), 0],
                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, -1]
                ],
                vec![sym("ret"), sym("rc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_rl_lookahead",
            vec![vec![sym("fd"), sym("i64")], vec![sym("job"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("bp"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("seen_cr"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("fd"), 0],
                                    vec![sym("call"), "rt_acr_dio_stdin_read1", sym("bp"), sym("job")],
                                    vec![sym("sys"), sym("read"), sym("fd"), sym("bp"), 1]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rc"), -2], vec![sym("ret"), 4]],
                        vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("rc"), -11],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 1, sym("job")], 0],
                                    vec![sym("ret"), 4]
                                ],
                                vec![sym("continue")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("rc"), 0],
                            vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("seen_cr"), 0], 2, 1]]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("ret"), 4]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("b"),
                                    sym("i64"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("bp")], 0]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("b"), 10],
                                vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("seen_cr"), 0], 2, 1]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("!="), sym("b"), 13], vec![sym("!="), sym("seen_cr"), 0]],
                                vec![sym("ret"), 3]
                            ],
                            vec![sym("set!"), sym("seen_cr"), 1]
                        ]
                    ]
                ],
                vec![sym("ret"), 3]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_stdin_mode",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("cell"), sym("i64"), vec![sym("sym-addr"), "acr_dio_stdin_mode"]],
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_dio_init_lock"]],
                    vec![sym("m"), sym("i64"), 0]
                ],
                vec![
                    sym("set!"),
                    sym("m"),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cell")], 0]
                ],
                vec![sym("if"), vec![sym("!="), sym("m"), 0], vec![sym("ret"), sym("m")]],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("set!"),
                    sym("m"),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("cell")], 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("m"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("st_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 48]]],
                            vec![sym("src"), sym("i64"), vec![sym("call"), "rt_acr_dio_stat_fd", 0, sym("st_i")]],
                            vec![
                                sym("fmt"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("src"), 0],
                                    -1,
                                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 0], 61440]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("m"), 4],
                        vec![sym("if"), vec![sym("=="), sym("fmt"), 49152], vec![sym("set!"), sym("m"), 3]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("=="), sym("fmt"), 4096], vec![sym("=="), sym("fmt"), 8192]],
                            vec![
                                sym("let"),
                                vec![vec![sym("fl"), sym("i64"), vec![sym("sys"), sym("fcntl"), 0, 3, 0]]],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym(">="), sym("fl"), 0],
                                        vec![sym("!="), vec![sym("and"), sym("fl"), 2048], 0]
                                    ],
                                    vec![sym("set!"), sym("m"), 2],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("nfd"),
                                                sym("i64"),
                                                vec![
                                                    sym("sys"),
                                                    sym("openat"),
                                                    -100,
                                                    vec![sym("val->i64"), vec![sym("data"), "acr_d_dio_stdin_path"]],
                                                    526592,
                                                    0
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym(">"), sym("nfd"), 0],
                                            vec![sym("set!"), sym("m"), vec![sym("or"), vec![sym("shl"), sym("nfd"), 8], 2]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("fmt"), 0],
                                vec![sym("!="), sym("fmt"), 49152],
                                vec![sym("!="), sym("fmt"), 4096],
                                vec![sym("!="), sym("fmt"), 8192]
                            ],
                            vec![sym("set!"), sym("m"), 1]
                        ],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("cell")], 0, sym("m")]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                vec![sym("ret"), sym("m")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_stdin_read1",
            vec![vec![sym("bp"), sym("i64")], vec![sym("job"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("m"), sym("i64"), vec![sym("call"), "rt_acr_dio_stdin_mode"]],
                    vec![sym("kind"), sym("i64"), vec![sym("and"), sym("m"), 255]],
                    vec![sym("fd"), sym("i64"), vec![sym("shr"), sym("m"), 8]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("kind"), 4],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("call"), "rt_acr_dio_wait_fd", 0, 1, sym("job")], 0],
                                vec![sym("ret"), -2]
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
                                    sym("if"),
                                    vec![sym("=="), sym("kind"), 3],
                                    vec![sym("sys"), sym("recvfrom"), sym("fd"), sym("bp"), 1, 64, 0, 0],
                                    vec![sym("sys"), sym("read"), sym("fd"), sym("bp"), 1]
                                ]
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
                                    vec![sym("=="), vec![sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 1, sym("job")], 0],
                                    vec![sym("ret"), -2]
                                ],
                                vec![sym("continue")]
                            ]
                        ],
                        vec![sym("if"), vec![sym(">"), sym("rc"), 0], vec![sym("ret"), 1]],
                        vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("ret"), 0]],
                        vec![sym("ret"), -1]
                    ]
                ],
                vec![sym("ret"), -1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_rl_poison",
            vec![vec![sym("ctx"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-void"), "rt_w1s_proc_lock"],
            vec![
                sym("if"),
                vec![sym("=="), sym("ctx"), 0],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_rl_stdin_poison"]],
                    0,
                    1
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("sp"),
                            sym("ptr"),
                            vec![
                                sym("i64->ptr"),
                                vec![
                                    sym("+"),
                                    vec![sym("sym-addr"), "rt_proc_tab"],
                                    vec![sym("shl"), vec![sym("and"), sym("ctx"), 63], 5]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), sym("sp"), 0], sym("ctx")],
                        vec![
                            sym("let"),
                            vec![vec![sym("ofd"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 24]]],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("ofd"), 0],
                                vec![sym("store"), sym("i64"), sym("sp"), 24, vec![sym("or"), sym("ofd"), 4294967296]]
                            ]
                        ]
                    ]
                ]
            ],
            vec![sym("call-void"), "rt_w1s_proc_unlock"]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_fd_read_line",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("ctx"), sym("i64")],
                vec![sym("sb_rem"), sym("i64")],
                vec![sym("job"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym(">="), sym("sb_rem"), 0], vec![sym("u>"), 65536, sym("sb_rem")]],
                vec![
                    sym("progn"),
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 2],
                    vec![sym("ret")]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("buf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", 65536, 0]]],
                vec![
                    sym("if"),
                    vec![sym("<="), sym("buf"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("cap"), sym("i64"), 65536],
                        vec![sym("n"), sym("i64"), 0],
                        vec![sym("got"), sym("i64"), 0],
                        vec![sym("lim"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("=="), 1, 1],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("n"), sym("cap")],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("u>="), sym("cap"), 16777216],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("lim"), vec![sym("call"), "rt_acr_dio_rl_lookahead", sym("fd"), sym("job")]],
                                        vec![sym("break")]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("ncap"), sym("i64"), vec![sym("shl"), sym("cap"), 1]]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym(">="), sym("sb_rem"), 0],
                                            vec![sym("u>"), vec![sym("+"), sym("cap"), sym("ncap")], sym("sb_rem")]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 2],
                                            vec![sym("ret")]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("nbuf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", sym("ncap"), 0]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("<="), sym("nbuf"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                                vec![sym("ret")]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_acr_dio_memcpy", sym("nbuf"), sym("buf"), sym("n")],
                                        vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                        vec![sym("set!"), sym("buf"), sym("nbuf")],
                                        vec![sym("set!"), sym("cap"), sym("ncap")]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("and"), sym("n"), 4095], 0],
                                vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0]
                            ],
                            vec![sym("progn"), vec![sym("set!"), sym("got"), 0], vec![sym("break")]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("ctx"), 0],
                                        vec![sym("call"), "rt_acr_dio_stdin_read1", vec![sym("+"), sym("buf"), sym("n")], sym("job")],
                                        vec![sym("sys"), sym("read"), sym("fd"), vec![sym("+"), sym("buf"), sym("n")], 1]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("rc"), -2],
                                vec![sym("progn"), vec![sym("set!"), sym("got"), 0], vec![sym("break")]]
                            ],
                            vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("rc"), -11],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 1, sym("job")], 0],
                                        vec![sym("progn"), vec![sym("set!"), sym("got"), 0], vec![sym("break")]]
                                    ],
                                    vec![sym("continue")]
                                ]
                            ],
                            vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("rc"), 0],
                                vec![sym("progn"), vec![sym("set!"), sym("got"), 0], vec![sym("break")]]
                            ],
                            vec![sym("set!"), sym("got"), 1],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], sym("n")]
                                    ],
                                    10
                                ],
                                vec![sym("break")]
                            ],
                            vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("lim"), 3],
                        vec![
                            sym("progn"),
                            vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                            vec![sym("call-void"), "rt_acr_dio_rl_poison", sym("ctx")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 3],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("lim"), 4], vec![sym("set!"), sym("got"), 0]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("got"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 80, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("lim"), 2],
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("n"), 0],
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("buf")], vec![sym("-"), sym("n"), 1]]
                                    ],
                                    13
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("n"), vec![sym("-"), sym("n"), 1]]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("buf")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, sym("n")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, sym("cap")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 80, 1],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_exec_readdir",
            vec![vec![sym("cpath"), sym("i64")], vec![sym("scratch"), sym("i64")], vec![sym("job"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![vec![sym("dirp"), sym("i64"), vec![sym("call-ext-raw"), "opendir", 0, sym("cpath")]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("dirp"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("cap"), sym("i64"), 4096],
                                vec![sym("out"), sym("i64"), sym("scratch")],
                                vec![sym("is_mmap"), sym("i64"), 0],
                                vec![sym("used"), sym("i64"), 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("out"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("out"), vec![sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("<="), sym("out"), 0], vec![sym("u>"), sym("out"), -4096]],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-ext-raw-void"), "closedir", 0, sym("dirp")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                            vec![sym("ret")]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("is_mmap"), 1]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("=="), 1, 1],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("ent"), sym("i64"), vec![sym("call-ext-raw"), "readdir", 0, sym("dirp")]]],
                                    vec![sym("if"), vec![sym("=="), sym("ent"), 0], vec![sym("break")]],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("nlen"),
                                                sym("i64"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("ent")], 18]]
                                            ],
                                            vec![sym("name_p"), sym("i64"), vec![sym("+"), sym("ent"), 21]],
                                            vec![sym("skip"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), sym("nlen"), 1],
                                                vec![
                                                    sym("=="),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("name_p")], 0]],
                                                    46
                                                ]
                                            ],
                                            vec![sym("set!"), sym("skip"), 1]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), sym("nlen"), 2],
                                                vec![
                                                    sym("=="),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("name_p")], 0]],
                                                    46
                                                ],
                                                vec![
                                                    sym("=="),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("name_p")], 1]],
                                                    46
                                                ]
                                            ],
                                            vec![sym("set!"), sym("skip"), 1]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("skip"), 0],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("need"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("used"), sym("nlen")], 1]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("u>"), sym("need"), sym("cap")],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("ncap"), sym("i64"), vec![sym("shl"), sym("cap"), 1]]],
                                                        vec![
                                                            sym("while"),
                                                            vec![sym("u<"), sym("ncap"), sym("need")],
                                                            vec![sym("set!"), sym("ncap"), vec![sym("shl"), sym("ncap"), 1]]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("u>"), sym("ncap"), 268435456],
                                                            vec![
                                                                sym("progn"),
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("!="), sym("is_mmap"), 0],
                                                                    vec![sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                                                ],
                                                                vec![sym("call-ext-raw-void"), "closedir", 0, sym("dirp")],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                                                vec![sym("ret")]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("nout"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("ncap"), 3, 34, -1, 0]]],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("or"), vec![sym("<="), sym("nout"), 0], vec![sym("u>"), sym("nout"), -4096]],
                                                                vec![
                                                                    sym("progn"),
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("!="), sym("is_mmap"), 0],
                                                                        vec![sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                                                    ],
                                                                    vec![sym("call-ext-raw-void"), "closedir", 0, sym("dirp")],
                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                                                    vec![sym("ret")]
                                                                ]
                                                            ],
                                                            vec![sym("call-void"), "rt_acr_dio_memcpy", sym("nout"), sym("out"), sym("used")],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("!="), sym("is_mmap"), 0],
                                                                vec![sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                                            ],
                                                            vec![sym("set!"), sym("out"), sym("nout")],
                                                            vec![sym("set!"), sym("cap"), sym("ncap")],
                                                            vec![sym("set!"), sym("is_mmap"), 1]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">"), sym("nlen"), 0],
                                                    vec![
                                                        sym("call-void"),
                                                        "rt_acr_dio_memcpy",
                                                        vec![sym("+"), sym("out"), sym("used")],
                                                        sym("name_p"),
                                                        sym("nlen")
                                                    ]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i8"),
                                                    vec![sym("i64->ptr"), vec![sym("+"), sym("out"), vec![sym("+"), sym("used"), sym("nlen")]]],
                                                    0,
                                                    vec![sym("trunc"), sym("i8"), 0]
                                                ],
                                                vec![sym("set!"), sym("used"), sym("need")]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("call-ext-raw-void"), "closedir", 0, sym("dirp")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("out")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, sym("used")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("job")],
                                72,
                                vec![sym("if"), vec![sym("!="), sym("is_mmap"), 0], sym("cap"), 0]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                            vec![sym("ret")]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("oflags"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 540672, 589824]
                            ],
                            vec![sym("fd"), sym("i64"), vec![sym("sys"), sym("openat"), -100, sym("cpath"), sym("oflags"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("fd"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("dbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                                vec![sym("cap"), sym("i64"), 4096],
                                vec![sym("out"), sym("i64"), sym("scratch")],
                                vec![sym("is_mmap"), sym("i64"), 0],
                                vec![sym("used"), sym("i64"), 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("out"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("out"), vec![sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("<="), sym("out"), 0], vec![sym("u>"), sym("out"), -4096]],
                                        vec![
                                            sym("progn"),
                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                            vec![sym("ret")]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("is_mmap"), 1]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("=="), 1, 1],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("nread"), sym("i64"), vec![sym("sys"), sym("getdents64"), sym("fd"), sym("dbuf"), 4096]]],
                                    vec![sym("if"), vec![sym("=="), sym("nread"), -4], vec![sym("continue")]],
                                    vec![sym("if"), vec![sym("<="), sym("nread"), 0], vec![sym("break")]],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("pos"), sym("i64"), 0]],
                                        vec![
                                            sym("while"),
                                            vec![sym("<"), sym("pos"), sym("nread")],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("ent"), sym("i64"), vec![sym("+"), sym("dbuf"), sym("pos")]],
                                                    vec![
                                                        sym("b0"),
                                                        sym("i64"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ent")], 16]]
                                                    ],
                                                    vec![
                                                        sym("b1"),
                                                        sym("i64"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ent")], 17]]
                                                    ],
                                                    vec![sym("reclen"), sym("i64"), vec![sym("or"), sym("b0"), vec![sym("shl"), sym("b1"), 8]]]
                                                ],
                                                vec![sym("if"), vec![sym("<="), sym("reclen"), 0], vec![sym("break")]],
                                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), sym("reclen")]],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![sym("name_p"), sym("i64"), vec![sym("+"), sym("ent"), 19]],
                                                        vec![
                                                            sym("c0"),
                                                            sym("i64"),
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("name_p")], 0]]
                                                        ],
                                                        vec![sym("skip"), sym("i64"), 0]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("c0"), 46],
                                                        vec![
                                                            sym("let"),
                                                            vec![
                                                                vec![
                                                                    sym("c1"),
                                                                    sym("i64"),
                                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("name_p")], 1]]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("=="), sym("c1"), 0],
                                                                vec![sym("set!"), sym("skip"), 1],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![
                                                                        sym("and"),
                                                                        vec![sym("=="), sym("c1"), 46],
                                                                        vec![
                                                                            sym("=="),
                                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("name_p")], 2]],
                                                                            0
                                                                        ]
                                                                    ],
                                                                    vec![sym("set!"), sym("skip"), 1]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("skip"), 0],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("nlen"), sym("i64"), 0]],
                                                            vec![
                                                                sym("while"),
                                                                vec![
                                                                    sym("!="),
                                                                    vec![
                                                                        sym("zext"),
                                                                        sym("i64"),
                                                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("name_p")], sym("nlen")]
                                                                    ],
                                                                    0
                                                                ],
                                                                vec![sym("set!"), sym("nlen"), vec![sym("+"), sym("nlen"), 1]]
                                                            ],
                                                            vec![
                                                                sym("let"),
                                                                vec![vec![sym("need"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("used"), sym("nlen")], 1]]],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("u>"), sym("need"), sym("cap")],
                                                                    vec![
                                                                        sym("let"),
                                                                        vec![vec![sym("ncap"), sym("i64"), vec![sym("shl"), sym("cap"), 1]]],
                                                                        vec![
                                                                            sym("while"),
                                                                            vec![sym("u<"), sym("ncap"), sym("need")],
                                                                            vec![sym("set!"), sym("ncap"), vec![sym("shl"), sym("ncap"), 1]]
                                                                        ],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym("u>"), sym("ncap"), 268435456],
                                                                            vec![
                                                                                sym("progn"),
                                                                                vec![
                                                                                    sym("if"),
                                                                                    vec![sym("!="), sym("is_mmap"), 0],
                                                                                    vec![sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                                                                ],
                                                                                vec![sym("sys-void"), sym("close"), sym("fd")],
                                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                                                                vec![sym("ret")]
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("let"),
                                                                            vec![vec![sym("nout"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("ncap"), 3, 34, -1, 0]]],
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![sym("or"), vec![sym("<="), sym("nout"), 0], vec![sym("u>"), sym("nout"), -4096]],
                                                                                vec![
                                                                                    sym("progn"),
                                                                                    vec![
                                                                                        sym("if"),
                                                                                        vec![sym("!="), sym("is_mmap"), 0],
                                                                                        vec![sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                                                                    ],
                                                                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                                                                    vec![sym("ret")]
                                                                                ]
                                                                            ],
                                                                            vec![sym("call-void"), "rt_acr_dio_memcpy", sym("nout"), sym("out"), sym("used")],
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![sym("!="), sym("is_mmap"), 0],
                                                                                vec![sym("sys-void"), sym("munmap"), sym("out"), sym("cap")]
                                                                            ],
                                                                            vec![sym("set!"), sym("out"), sym("nout")],
                                                                            vec![sym("set!"), sym("cap"), sym("ncap")],
                                                                            vec![sym("set!"), sym("is_mmap"), 1]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("call-void"),
                                                                "rt_acr_dio_memcpy",
                                                                vec![sym("+"), sym("out"), sym("used")],
                                                                sym("name_p"),
                                                                vec![sym("+"), sym("nlen"), 1]
                                                            ],
                                                            vec![sym("set!"), sym("used"), vec![sym("+"), vec![sym("+"), sym("used"), sym("nlen")], 1]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("sys-void"), sym("close"), sym("fd")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("out")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, sym("used")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("job")],
                                72,
                                vec![sym("if"), vec![sym("!="), sym("is_mmap"), 0], sym("cap"), 0]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_exec_fail_job",
            vec![
                vec![sym("job"), sym("i64")],
                vec![sym("cmd0"), sym("i64")],
                vec![sym("in_rd"), sym("i64")],
                vec![sym("in_wr"), sym("i64")],
                vec![sym("out_rd"), sym("i64")],
                vec![sym("out_wr"), sym("i64")],
                vec![sym("err_rd"), sym("i64")],
                vec![sym("err_wr"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("sys-void"), sym("close"), sym("in_rd")],
            vec![sym("sys-void"), sym("close"), sym("in_wr")],
            vec![sym("sys-void"), sym("close"), sym("out_rd")],
            vec![sym("sys-void"), sym("close"), sym("out_wr")],
            vec![sym("sys-void"), sym("close"), sym("err_rd")],
            vec![sym("sys-void"), sym("close"), sym("err_wr")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ob"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", 65536, 0]],
                    vec![sym("eb"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", 65536, 0]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("ob"), 0], vec![sym("<="), sym("eb"), 0]],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("ob"), 0],
                            vec![sym("sys-void"), sym("munmap"), sym("ob"), 65536]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("eb"), 0],
                            vec![sym("sys-void"), sym("munmap"), sym("eb"), 65536]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("el"),
                            sym("i64"),
                            vec![sym("call"), "rt_w1s_exec_fail_text", sym("eb"), 65536, sym("cmd0")]
                        ],
                        vec![sym("jp"), sym("ptr"), vec![sym("i64->ptr"), sym("job")]]
                    ],
                    vec![sym("store"), sym("i64"), sym("jp"), 56, 127],
                    vec![sym("store"), sym("i64"), sym("jp"), 64, sym("ob")],
                    vec![sym("store"), sym("i64"), sym("jp"), 72, 0],
                    vec![sym("store"), sym("i64"), sym("jp"), 80, 65536],
                    vec![sym("store"), sym("i64"), sym("jp"), 96, sym("eb")],
                    vec![sym("store"), sym("i64"), sym("jp"), 104, sym("el")],
                    vec![sym("store"), sym("i64"), sym("jp"), 112, 65536],
                    vec![sym("store"), sym("i64"), sym("jp"), 88, 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_exec_sys_exec",
            vec![vec![sym("job"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("av_buf"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24]
                    ],
                    vec![
                        sym("in_buf"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32]
                    ],
                    vec![
                        sym("sin_len"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40]
                    ],
                    vec![
                        sym("sb_rem"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48]
                    ],
                    vec![sym("p1"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("p2"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("p3"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("r1"), sym("i64"), vec![sym("sys"), sym("pipe2"), sym("p1"), 524288]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("r1"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("r2"), sym("i64"), vec![sym("sys"), sym("pipe2"), sym("p2"), 524288]]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("r2"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("sys-void"),
                                sym("close"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p1")], 0]]
                            ],
                            vec![
                                sym("sys-void"),
                                sym("close"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p1")], 4]]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                            vec![sym("ret")]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("r3"), sym("i64"), vec![sym("sys"), sym("pipe2"), sym("p3"), 524288]]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("r3"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("sys-void"),
                                sym("close"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p1")], 0]]
                            ],
                            vec![
                                sym("sys-void"),
                                sym("close"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p1")], 4]]
                            ],
                            vec![
                                sym("sys-void"),
                                sym("close"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p2")], 0]]
                            ],
                            vec![
                                sym("sys-void"),
                                sym("close"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p2")], 4]]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                            vec![sym("ret")]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("in_rd"),
                            sym("i64"),
                            vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p1")], 0]]
                        ],
                        vec![
                            sym("in_wr"),
                            sym("i64"),
                            vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p1")], 4]]
                        ],
                        vec![
                            sym("out_rd"),
                            sym("i64"),
                            vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p2")], 0]]
                        ],
                        vec![
                            sym("out_wr"),
                            sym("i64"),
                            vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p2")], 4]]
                        ],
                        vec![
                            sym("err_rd"),
                            sym("i64"),
                            vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p3")], 0]]
                        ],
                        vec![
                            sym("err_wr"),
                            sym("i64"),
                            vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p3")], 4]]
                        ],
                        vec![sym("pid"), sym("i64"), vec![sym("sys"), sym("clone"), 17, 0, 0, 0, 0]]
                    ],
                    vec![
                        sym("impl"),
                        vec![
                            sym("darwin"),
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("cmd0"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("av_buf")], 0]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("pid"),
                                    vec![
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
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("call"), "rt_w1s_exec_fail_p", sym("pid")], 0],
                                    vec![
                                        sym("progn"),
                                        vec![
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
                                        vec![sym("ret")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("portable")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("pid"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("sys-void"), sym("close"), sym("in_rd")],
                            vec![sym("sys-void"), sym("close"), sym("in_wr")],
                            vec![sym("sys-void"), sym("close"), sym("out_rd")],
                            vec![sym("sys-void"), sym("close"), sym("out_wr")],
                            vec![sym("sys-void"), sym("close"), sym("err_rd")],
                            vec![sym("sys-void"), sym("close"), sym("err_wr")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("pid"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("cmd0"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("av_buf")], 0]
                                ],
                                vec![
                                    sym("envp"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_envp"]], 0]
                                ],
                                vec![sym("pbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 512]]]
                            ],
                            vec![sym("call-void"), "rt_w1s_sig_dfl_child"],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("in_rd"), 0],
                                vec![sym("sys-void"), sym("dup3"), sym("in_rd"), 0, 0],
                                vec![sym("sys-void"), sym("fcntl"), 0, 2, 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("out_wr"), 1],
                                vec![sym("sys-void"), sym("dup3"), sym("out_wr"), 1, 0],
                                vec![sym("sys-void"), sym("fcntl"), 1, 2, 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("err_wr"), 2],
                                vec![sym("sys-void"), sym("dup3"), sym("err_wr"), 2, 0],
                                vec![sym("sys-void"), sym("fcntl"), 2, 2, 0]
                            ],
                            vec![sym("call-void"), "rt_w1s_close_gt2", sym("in_rd")],
                            vec![sym("call-void"), "rt_w1s_close_gt2", sym("in_wr")],
                            vec![sym("call-void"), "rt_w1s_close_gt2", sym("out_rd")],
                            vec![sym("call-void"), "rt_w1s_close_gt2", sym("out_wr")],
                            vec![sym("call-void"), "rt_w1s_close_gt2", sym("err_rd")],
                            vec![sym("call-void"), "rt_w1s_close_gt2", sym("err_wr")],
                            vec![
                                sym("let"),
                                vec![vec![sym("has_slash"), sym("i64"), 0], vec![sym("clen"), sym("i64"), 0]],
                                vec![
                                    sym("while"),
                                    vec![
                                        sym("and"),
                                        vec![sym("<"), sym("clen"), 480],
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("cmd0")], sym("clen")]
                                            ],
                                            0
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("=="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("cmd0")], sym("clen")]
                                            ],
                                            47
                                        ],
                                        vec![sym("set!"), sym("has_slash"), 1]
                                    ],
                                    vec![sym("set!"), sym("clen"), vec![sym("+"), sym("clen"), 1]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("has_slash"), 0],
                                    vec![sym("sys-void"), sym("execve"), sym("cmd0"), sym("av_buf"), sym("envp")],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("clen"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("call-void"),
                                                "rt_w1s_exec_try_pfx",
                                                vec![sym("data"), "acr_d_dio_usrbin"],
                                                sym("cmd0"),
                                                sym("pbuf"),
                                                sym("av_buf"),
                                                sym("envp")
                                            ],
                                            vec![
                                                sym("call-void"),
                                                "rt_w1s_exec_try_pfx",
                                                vec![sym("data"), "acr_d_dio_bin"],
                                                sym("cmd0"),
                                                sym("pbuf"),
                                                sym("av_buf"),
                                                sym("envp")
                                            ],
                                            vec![
                                                sym("call-void"),
                                                "rt_w1s_exec_try_pfx",
                                                vec![sym("data"), "acr_d_dio_usrlocbin"],
                                                sym("cmd0"),
                                                sym("pbuf"),
                                                sym("av_buf"),
                                                sym("envp")
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "acr_d_dio_sexec_pre"]],
                                vec![sym("call-void"), "rt_write_all", 2, sym("cmd0"), sym("clen")],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("has_slash"), 0],
                                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "acr_d_dio_sexec_post2"]],
                                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "acr_d_dio_sexec_post"]]
                                ],
                                vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "acr_d_dio_nl"]],
                                vec![sym("sys-void"), sym("exit_group"), 127]
                            ]
                        ]
                    ],
                    vec![sym("call"), "rt_acr_dio_publish_child", sym("job"), sym("pid")],
                    vec![sym("sys-void"), sym("close"), sym("in_rd")],
                    vec![sym("sys-void"), sym("close"), sym("out_wr")],
                    vec![sym("sys-void"), sym("close"), sym("err_wr")],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("sin_off"), sym("i64"), 0],
                            vec![sym("in_open"), sym("i64"), 0],
                            vec![sym("out_open"), sym("i64"), 1],
                            vec![sym("err_open"), sym("i64"), 1],
                            vec![sym("out_buf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", 65536, 0]],
                            vec![sym("out_used"), sym("i64"), 0],
                            vec![sym("out_cap"), sym("i64"), 65536],
                            vec![sym("err_buf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", 65536, 0]],
                            vec![sym("err_used"), sym("i64"), 0],
                            vec![sym("err_cap"), sym("i64"), 65536],
                            vec![sym("grow_rc"), sym("i64"), 0],
                            vec![sym("blocked"), sym("i64"), 0],
                            vec![sym("scnt"), sym("i64"), vec![sym("sym-addr"), "acr_dio_slow"]],
                            vec![sym("pfd"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 24]]],
                            vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                            vec![sym("wst"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("sin_len"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("fcntl"), sym("in_wr"), 4, 2048],
                                vec![sym("set!"), sym("in_open"), 1]
                            ],
                            vec![sym("sys-void"), sym("close"), sym("in_wr")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("out_buf"), 0], vec![sym("<="), sym("err_buf"), 0]],
                            vec![sym("set!"), sym("grow_rc"), -1],
                            vec![
                                sym("while"),
                                vec![
                                    sym("!="),
                                    vec![sym("or"), vec![sym("or"), sym("out_open"), sym("err_open")], sym("in_open")],
                                    0
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                                    vec![sym("break")]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("pfd")],
                                    0,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("if"), vec![sym("!="), sym("out_open"), 0], sym("out_rd"), -1]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i16"),
                                    vec![sym("i64->ptr"), sym("pfd")],
                                    4,
                                    vec![sym("trunc"), sym("i16"), vec![sym("if"), vec![sym("!="), sym("out_open"), 0], 1, 0]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i16"),
                                    vec![sym("i64->ptr"), sym("pfd")],
                                    6,
                                    vec![sym("trunc"), sym("i16"), 0]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("pfd")],
                                    8,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("if"), vec![sym("!="), sym("err_open"), 0], sym("err_rd"), -1]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i16"),
                                    vec![sym("i64->ptr"), sym("pfd")],
                                    12,
                                    vec![sym("trunc"), sym("i16"), vec![sym("if"), vec![sym("!="), sym("err_open"), 0], 1, 0]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i16"),
                                    vec![sym("i64->ptr"), sym("pfd")],
                                    14,
                                    vec![sym("trunc"), sym("i16"), 0]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("pfd")],
                                    16,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("if"), vec![sym("!="), sym("in_open"), 0], sym("in_wr"), -1]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i16"),
                                    vec![sym("i64->ptr"), sym("pfd")],
                                    20,
                                    vec![sym("trunc"), sym("i16"), vec![sym("if"), vec![sym("!="), sym("in_open"), 0], 4, 0]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i16"),
                                    vec![sym("i64->ptr"), sym("pfd")],
                                    22,
                                    vec![sym("trunc"), sym("i16"), 0]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 0, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 8, 20000000],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("prc"), sym("i64"), vec![sym("sys"), sym("ppoll"), sym("pfd"), 3, sym("ts"), 0, 8]]],
                                    vec![sym("if"), vec![sym("=="), sym("prc"), -4], vec![sym("continue")]],
                                    vec![sym("if"), vec![sym("<"), sym("prc"), 0], vec![sym("break")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("prc"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("blocked"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("set!"), sym("blocked"), 1],
                                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, 1]
                                                ]
                                            ],
                                            vec![sym("call-void"), "rt_acr_dio_maybe_grow"],
                                            vec![sym("continue")]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("in_open"), 0],
                                            vec![
                                                sym("!="),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("pfd")], 22]],
                                                    65535
                                                ],
                                                0
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("rem_in"), sym("i64"), vec![sym("-"), sym("sin_len"), sym("sin_off")]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("<="), sym("rem_in"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("sys-void"), sym("close"), sym("in_wr")],
                                                    vec![sym("set!"), sym("in_open"), 0]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("wrc"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("sys"),
                                                                sym("write"),
                                                                sym("in_wr"),
                                                                vec![sym("+"), sym("in_buf"), sym("sin_off")],
                                                                sym("rem_in")
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("and"), vec![sym("!="), sym("wrc"), -4], vec![sym("!="), sym("wrc"), -11]],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<="), sym("wrc"), 0],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("sys-void"), sym("close"), sym("in_wr")],
                                                                vec![sym("set!"), sym("in_open"), 0]
                                                            ],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("set!"), sym("sin_off"), vec![sym("+"), sym("sin_off"), sym("wrc")]],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("u>="), sym("sin_off"), sym("sin_len")],
                                                                    vec![
                                                                        sym("progn"),
                                                                        vec![sym("sys-void"), sym("close"), sym("in_wr")],
                                                                        vec![sym("set!"), sym("in_open"), 0]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("out_open"), 0],
                                            vec![
                                                sym("!="),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("pfd")], 6]],
                                                    65535
                                                ],
                                                0
                                            ]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![sym("u>"), vec![sym("+"), sym("out_used"), 4096], sym("out_cap")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("nb"),
                                                            sym("i64"),
                                                            vec![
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
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<="), sym("nb"), 0],
                                                        vec![sym("progn"), vec![sym("set!"), sym("grow_rc"), sym("nb")], vec![sym("break")]]
                                                    ],
                                                    vec![sym("set!"), sym("out_buf"), sym("nb")],
                                                    vec![sym("set!"), sym("out_cap"), vec![sym("shl"), sym("out_cap"), 1]]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("rrc"),
                                                        sym("i64"),
                                                        vec![sym("sys"), sym("read"), sym("out_rd"), vec![sym("+"), sym("out_buf"), sym("out_used")], 4096]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("rrc"), -4],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<="), sym("rrc"), 0],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("sys-void"), sym("close"), sym("out_rd")],
                                                            vec![sym("set!"), sym("out_open"), 0]
                                                        ],
                                                        vec![sym("set!"), sym("out_used"), vec![sym("+"), sym("out_used"), sym("rrc")]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("err_open"), 0],
                                            vec![
                                                sym("!="),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("pfd")], 14]],
                                                    65535
                                                ],
                                                0
                                            ]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![sym("u>"), vec![sym("+"), sym("err_used"), 4096], sym("err_cap")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("nb"),
                                                            sym("i64"),
                                                            vec![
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
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<="), sym("nb"), 0],
                                                        vec![sym("progn"), vec![sym("set!"), sym("grow_rc"), sym("nb")], vec![sym("break")]]
                                                    ],
                                                    vec![sym("set!"), sym("err_buf"), sym("nb")],
                                                    vec![sym("set!"), sym("err_cap"), vec![sym("shl"), sym("err_cap"), 1]]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("rrc"),
                                                        sym("i64"),
                                                        vec![sym("sys"), sym("read"), sym("err_rd"), vec![sym("+"), sym("err_buf"), sym("err_used")], 4096]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("rrc"), -4],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<="), sym("rrc"), 0],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("sys-void"), sym("close"), sym("err_rd")],
                                                            vec![sym("set!"), sym("err_open"), 0]
                                                        ],
                                                        vec![sym("set!"), sym("err_used"), vec![sym("+"), sym("err_used"), sym("rrc")]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("blocked"), 0],
                            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, -1]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("in_open"), 0],
                            vec![sym("sys-void"), sym("close"), sym("in_wr")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("out_open"), 0],
                            vec![sym("sys-void"), sym("close"), sym("out_rd")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("err_open"), 0],
                            vec![sym("sys-void"), sym("close"), sym("err_rd")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("grow_rc"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("kill"), sym("pid"), 9],
                                vec![sym("call"), "rt_acr_dio_reap_child", sym("job"), sym("pid"), sym("wst"), -1],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("out_buf"), 0],
                                    vec![sym("sys-void"), sym("munmap"), sym("out_buf"), sym("out_cap")]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("err_buf"), 0],
                                    vec![sym("sys-void"), sym("munmap"), sym("err_buf"), sym("err_cap")]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("job")],
                                    88,
                                    vec![sym("if"), vec![sym("=="), sym("grow_rc"), -2], 2, 1]
                                ],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wst")], 0, 0],
                        vec![sym("call"), "rt_acr_dio_reap_child", sym("job"), sym("pid"), sym("wst"), -1],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("status"),
                                    sym("i64"),
                                    vec![
                                        sym("and"),
                                        vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("wst")], 0]],
                                        65535
                                    ]
                                ],
                                vec![sym("sig"), sym("i64"), vec![sym("and"), sym("status"), 127]],
                                vec![
                                    sym("code"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("sig"), 0],
                                        vec![sym("and"), vec![sym("shr"), sym("status"), 8], 255],
                                        vec![sym("-"), 0, sym("sig")]
                                    ]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("code")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, sym("out_buf")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, sym("out_used")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 80, sym("out_cap")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 96, sym("err_buf")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 104, sym("err_used")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 112, sym("err_cap")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_publish_child",
            vec![vec![sym("job"), sym("i64")], vec![sym("pid"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("act"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 8]],
                    vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]],
                    vec![sym("marked"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 120, sym("pid")],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2],
                    vec![sym("set!"), sym("marked"), 1]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("mlk")],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("marked"), 0],
                    vec![sym("sys-void"), sym("kill"), sym("pid"), 9]
                ],
                vec![sym("ret"), sym("marked")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_cancelled",
            vec![vec![sym("job"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("act"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 8]]],
                vec![sym("if"), vec![sym("=="), sym("act"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2],
                        1,
                        0
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_unpublish_child",
            vec![vec![sym("job"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 120, -1],
            vec![
                sym("let"),
                vec![vec![sym("act"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 8]]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("act"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]]],
                        vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                        vec![sym("call-void"), "rt_spin_unlock", sym("mlk")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_reap_child",
            vec![
                vec![sym("job"), sym("i64")],
                vec![sym("pid"), sym("i64")],
                vec![sym("wst"), sym("i64")],
                vec![sym("slot"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("si"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]],
                    vec![sym("wrc"), sym("i64"), 0]
                ],
                vec![
                    sym("impl"),
                    vec![
                        sym("apple"),
                        vec![
                            sym("store"),
                            sym("i32"),
                            vec![sym("i64->ptr"), sym("si")],
                            0,
                            vec![sym("trunc"), sym("i32"), 0]
                        ],
                        vec![
                            sym("store"),
                            sym("i32"),
                            vec![sym("i64->ptr"), sym("si")],
                            12,
                            vec![sym("trunc"), sym("i32"), 0]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("nh"),
                                    sym("i64"),
                                    vec![sym("call"), "rt_pal_waitid_exited_nowait_nohang", sym("pid"), sym("si")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), sym("nh"), -4],
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), sym("nh"), 0],
                                        vec![
                                            sym("=="),
                                            vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("si")], 12],
                                            vec![sym("trunc"), sym("i32"), 0]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("scnt"), sym("i64"), vec![sym("sym-addr"), "acr_dio_slow"]]],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, 1],
                                    vec![sym("call-void"), "rt_acr_dio_maybe_grow"],
                                    vec![
                                        sym("while"),
                                        vec![sym("=="), vec![sym("call"), "rt_pal_waitid_exited_nowait", sym("pid"), sym("si")], -4],
                                        vec![sym("set!"), sym("pid"), sym("pid")]
                                    ],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, -1]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("store"),
                            sym("i32"),
                            vec![sym("i64->ptr"), sym("si")],
                            0,
                            vec![sym("trunc"), sym("i32"), 0]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("nh"), sym("i64"), vec![sym("sys"), sym("waitid"), 1, sym("pid"), sym("si"), 16777221, 0]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), sym("nh"), -4],
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), sym("nh"), 0],
                                        vec![
                                            sym("=="),
                                            vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("si")], 0],
                                            vec![sym("trunc"), sym("i32"), 0]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("scnt"), sym("i64"), vec![sym("sym-addr"), "acr_dio_slow"]]],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, 1],
                                    vec![sym("call-void"), "rt_acr_dio_maybe_grow"],
                                    vec![
                                        sym("while"),
                                        vec![sym("=="), vec![sym("sys"), sym("waitid"), 1, sym("pid"), sym("si"), 16777220, 0], -4],
                                        vec![sym("set!"), sym("pid"), sym("pid")]
                                    ],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, -1]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_dio_unpublish_child", sym("job")],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("slot"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("ref_addr"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("sym-addr"), "acr_dio_proc_refs"], vec![sym("shl"), sym("slot"), 3]]
                            ],
                            vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 0, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 8, 1000000],
                        vec![
                            sym("while"),
                            vec![sym(">"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("ref_addr")], 0], 0],
                            vec![sym("sys-void"), sym("nanosleep"), sym("ts"), 0]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![sym("set!"), sym("wrc"), vec![sym("sys"), sym("wait4"), sym("pid"), sym("wst"), 0, 0]],
                    vec![sym("if"), vec![sym("!="), sym("wrc"), -4], vec![sym("break")]]
                ],
                vec![sym("ret"), sym("wrc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_exec_proc_spawn",
            vec![vec![sym("job"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("av_buf"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24]
                    ],
                    vec![sym("slot_idx"), sym("i64"), -1],
                    vec![sym("handle_i"), sym("i64"), 0],
                    vec![sym("tab"), sym("i64"), vec![sym("sym-addr"), "rt_proc_tab"]]
                ],
                vec![sym("call-void"), "rt_w1s_proc_lock"],
                vec![
                    sym("let"),
                    vec![vec![sym("i"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), 64],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("i"), 5]]],
                                    0
                                ],
                                0
                            ],
                            vec![sym("progn"), vec![sym("set!"), sym("slot_idx"), sym("i")], vec![sym("break")]]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("slot_idx"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_w1s_proc_unlock"],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 4],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("gp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_proc_generation"]]],
                        vec![sym("gen"), sym("i64"), vec![sym("load"), sym("i64"), sym("gp"), 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>="), sym("gen"), 281474976710655],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_w1s_proc_unlock"],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 4],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![sym("set!"), sym("gen"), vec![sym("+"), sym("gen"), 1]],
                    vec![sym("store"), sym("i64"), sym("gp"), 0, sym("gen")],
                    vec![
                        sym("set!"),
                        sym("handle_i"),
                        vec![sym("or"), vec![sym("shl"), sym("gen"), 6], sym("slot_idx")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sp"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("slot_idx"), 5]]]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), sym("sp"), 0, -1],
                        vec![sym("store"), sym("i64"), sym("sp"), 8, 0],
                        vec![sym("store"), sym("i64"), sym("sp"), 16, -1],
                        vec![sym("store"), sym("i64"), sym("sp"), 24, -1]
                    ]
                ],
                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("p_in"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                        vec![sym("p_out"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                        vec![sym("r1"), sym("i64"), vec![sym("sys"), sym("pipe2"), sym("p_in"), 524288]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("r1"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_w1s_proc_lock"],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("slot_idx"), 5]]],
                                0,
                                0
                            ],
                            vec![sym("call-void"), "rt_w1s_proc_unlock"],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("r2"), sym("i64"), vec![sym("sys"), sym("pipe2"), sym("p_out"), 524288]]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("r2"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("sys-void"),
                                    sym("close"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_in")], 0]]
                                ],
                                vec![
                                    sym("sys-void"),
                                    sym("close"),
                                    vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_in")], 4]]
                                ],
                                vec![sym("call-void"), "rt_w1s_proc_lock"],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("slot_idx"), 5]]],
                                    0,
                                    0
                                ],
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                vec![sym("ret")]
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("in_rd"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_in")], 0]]
                            ],
                            vec![
                                sym("in_wr"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_in")], 4]]
                            ],
                            vec![
                                sym("out_rd"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_out")], 0]]
                            ],
                            vec![
                                sym("out_wr"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p_out")], 4]]
                            ],
                            vec![sym("pid"), sym("i64"), vec![sym("sys"), sym("clone"), 17, 0, 0, 0, 0]]
                        ],
                        vec![
                            sym("impl"),
                            vec![
                                sym("darwin"),
                                vec![
                                    sym("set!"),
                                    sym("pid"),
                                    vec![
                                        sym("call"),
                                        "rt_pal_spawn_exec_search",
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("av_buf")], 0],
                                        sym("av_buf"),
                                        0,
                                        sym("in_rd"),
                                        sym("out_wr"),
                                        -1
                                    ]
                                ]
                            ],
                            vec![sym("portable")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("pid"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("close"), sym("in_rd")],
                                vec![sym("sys-void"), sym("close"), sym("in_wr")],
                                vec![sym("sys-void"), sym("close"), sym("out_rd")],
                                vec![sym("sys-void"), sym("close"), sym("out_wr")],
                                vec![sym("call-void"), "rt_w1s_proc_lock"],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("slot_idx"), 5]]],
                                    0,
                                    0
                                ],
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("pid"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("cmd0"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("av_buf")], 0]
                                    ],
                                    vec![
                                        sym("envp"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_envp"]], 0]
                                    ],
                                    vec![sym("pbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 512]]]
                                ],
                                vec![sym("call-void"), "rt_w1s_sig_dfl_child"],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("in_rd"), 0],
                                    vec![sym("sys-void"), sym("fcntl"), 0, 2, 0],
                                    vec![sym("sys-void"), sym("dup3"), sym("in_rd"), 0, 0]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("out_wr"), 1],
                                    vec![sym("sys-void"), sym("fcntl"), 1, 2, 0],
                                    vec![sym("sys-void"), sym("dup3"), sym("out_wr"), 1, 0]
                                ],
                                vec![sym("call-void"), "rt_w1s_close_gt2", sym("in_rd")],
                                vec![sym("call-void"), "rt_w1s_close_gt2", sym("in_wr")],
                                vec![sym("call-void"), "rt_w1s_close_gt2", sym("out_rd")],
                                vec![sym("call-void"), "rt_w1s_close_gt2", sym("out_wr")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("has_slash"), sym("i64"), 0], vec![sym("clen"), sym("i64"), 0]],
                                    vec![
                                        sym("while"),
                                        vec![
                                            sym("and"),
                                            vec![sym("<"), sym("clen"), 480],
                                            vec![
                                                sym("!="),
                                                vec![
                                                    sym("zext"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("cmd0")], sym("clen")]
                                                ],
                                                0
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("=="),
                                                vec![
                                                    sym("zext"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("cmd0")], sym("clen")]
                                                ],
                                                47
                                            ],
                                            vec![sym("set!"), sym("has_slash"), 1]
                                        ],
                                        vec![sym("set!"), sym("clen"), vec![sym("+"), sym("clen"), 1]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("has_slash"), 0],
                                        vec![sym("sys-void"), sym("execve"), sym("cmd0"), sym("av_buf"), sym("envp")],
                                        vec![
                                            sym("if"),
                                            vec![sym(">"), sym("clen"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("call-void"),
                                                    "rt_w1s_exec_try_pfx",
                                                    vec![sym("data"), "acr_d_dio_usrbin"],
                                                    sym("cmd0"),
                                                    sym("pbuf"),
                                                    sym("av_buf"),
                                                    sym("envp")
                                                ],
                                                vec![
                                                    sym("call-void"),
                                                    "rt_w1s_exec_try_pfx",
                                                    vec![sym("data"), "acr_d_dio_bin"],
                                                    sym("cmd0"),
                                                    sym("pbuf"),
                                                    sym("av_buf"),
                                                    sym("envp")
                                                ],
                                                vec![
                                                    sym("call-void"),
                                                    "rt_w1s_exec_try_pfx",
                                                    vec![sym("data"), "acr_d_dio_usrlocbin"],
                                                    sym("cmd0"),
                                                    sym("pbuf"),
                                                    sym("av_buf"),
                                                    sym("envp")
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "acr_d_dio_pspawn_pre"]],
                                    vec![sym("call-void"), "rt_write_all", 2, sym("cmd0"), sym("clen")],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("has_slash"), 0],
                                        vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "acr_d_dio_sexec_post2"]],
                                        vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "acr_d_dio_sexec_post"]]
                                    ],
                                    vec![sym("call-void"), "rt_write_cstr", 2, vec![sym("data"), "acr_d_dio_nl"]],
                                    vec![sym("sys-void"), sym("exit_group"), 127]
                                ]
                            ]
                        ],
                        vec![sym("sys-void"), sym("close"), sym("in_rd")],
                        vec![sym("sys-void"), sym("close"), sym("out_wr")],
                        vec![sym("sys-void"), sym("fcntl"), sym("in_wr"), 4, 2048],
                        vec![sym("sys-void"), sym("fcntl"), sym("out_rd"), 4, 2048],
                        vec![sym("call-void"), "rt_w1s_proc_lock"],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("sp"),
                                    sym("ptr"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), vec![sym("shl"), sym("slot_idx"), 5]]]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), sym("sp"), 8, sym("pid")],
                            vec![sym("store"), sym("i64"), sym("sp"), 16, sym("in_wr")],
                            vec![sym("store"), sym("i64"), sym("sp"), 24, sym("out_rd")],
                            vec![sym("store"), sym("i64"), sym("sp"), 0, sym("handle_i")],
                            vec![
                                sym("xadd"),
                                sym("i64"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("+"), vec![sym("sym-addr"), "acr_dio_proc_refs"], vec![sym("shl"), sym("slot_idx"), 3]]
                                ],
                                0,
                                1
                            ]
                        ],
                        vec![sym("call-void"), "rt_w1s_proc_unlock"],
                        vec![sym("call"), "rt_acr_dio_publish_child", sym("job"), sym("pid")],
                        vec![sym("call-void"), "rt_acr_dio_unpublish_child", sym("job")],
                        vec![
                            sym("xadd"),
                            sym("i64"),
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), vec![sym("sym-addr"), "acr_dio_proc_refs"], vec![sym("shl"), sym("slot_idx"), 3]]
                            ],
                            0,
                            -1
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("handle_i")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_acr_dio_cancel_proc", sym("job"), sym("handle_i")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 6]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_exec_proc_write",
            vec![vec![sym("job"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("hi"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24]],
                    vec![sym("dbuf"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32]],
                    vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40]],
                    vec![sym("slot"), sym("i64"), vec![sym("and"), sym("hi"), 63]],
                    vec![
                        sym("sp_i"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("sym-addr"), "rt_proc_tab"], vec![sym("shl"), sym("slot"), 5]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("dlen"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_w1s_proc_lock"],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 0], sym("hi")],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 5],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("old_fd"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 16]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 16, -1],
                            vec![sym("call-void"), "rt_w1s_proc_unlock"],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("old_fd"), 0],
                                vec![sym("sys-void"), sym("close"), sym("old_fd")]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                            vec![sym("ret")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_w1s_proc_lock"],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 0], sym("hi")],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_w1s_proc_unlock"],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 5],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("fd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 16]],
                        vec![sym("pid"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 8]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("fd"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_w1s_proc_unlock"],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("dupfd"), sym("i64"), vec![sym("sys"), sym("fcntl"), sym("fd"), 1030, 0]]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("dupfd"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("xadd"),
                            sym("i64"),
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), vec![sym("sym-addr"), "acr_dio_proc_refs"], vec![sym("shl"), sym("slot"), 3]]
                            ],
                            0,
                            1
                        ],
                        vec![sym("call-void"), "rt_w1s_proc_unlock"],
                        vec![sym("call"), "rt_acr_dio_publish_child", sym("job"), sym("pid")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![sym("call"), "rt_acr_dio_write_all", sym("dupfd"), sym("dbuf"), sym("dlen"), sym("job")]
                                ]
                            ],
                            vec![sym("sys-void"), sym("close"), sym("dupfd")],
                            vec![sym("call-void"), "rt_acr_dio_unpublish_child", sym("job")],
                            vec![
                                sym("xadd"),
                                sym("i64"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("+"), vec![sym("sym-addr"), "acr_dio_proc_refs"], vec![sym("shl"), sym("slot"), 3]]
                                ],
                                0,
                                -1
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("job")],
                                88,
                                vec![sym("if"), vec![sym("<"), sym("rc"), 0], 1, 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_acr_dio_cancel_proc", sym("job"), sym("hi")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 6]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_exec_proc_read_line",
            vec![vec![sym("job"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("hi"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24]],
                    vec![
                        sym("sb_rem"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32]
                    ],
                    vec![sym("slot"), sym("i64"), vec![sym("and"), sym("hi"), 63]],
                    vec![
                        sym("sp_i"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("sym-addr"), "rt_proc_tab"], vec![sym("shl"), sym("slot"), 5]]
                    ]
                ],
                vec![sym("call-void"), "rt_w1s_proc_lock"],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 0], sym("hi")],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_w1s_proc_unlock"],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 5],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("fd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 24]],
                        vec![sym("pid"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 8]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("fd"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_w1s_proc_unlock"],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("shr"), sym("fd"), 32], 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_w1s_proc_unlock"],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 3],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("dupfd"), sym("i64"), vec![sym("sys"), sym("fcntl"), sym("fd"), 1030, 0]]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("dupfd"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_w1s_proc_unlock"],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("xadd"),
                            sym("i64"),
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), vec![sym("sym-addr"), "acr_dio_proc_refs"], vec![sym("shl"), sym("slot"), 3]]
                            ],
                            0,
                            1
                        ],
                        vec![sym("call-void"), "rt_w1s_proc_unlock"],
                        vec![sym("call"), "rt_acr_dio_publish_child", sym("job"), sym("pid")],
                        vec![
                            sym("call-void"),
                            "rt_acr_dio_fd_read_line",
                            sym("dupfd"),
                            sym("hi"),
                            sym("sb_rem"),
                            sym("job")
                        ],
                        vec![sym("sys-void"), sym("close"), sym("dupfd")],
                        vec![sym("call-void"), "rt_acr_dio_unpublish_child", sym("job")],
                        vec![
                            sym("xadd"),
                            sym("i64"),
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), vec![sym("sym-addr"), "acr_dio_proc_refs"], vec![sym("shl"), sym("slot"), 3]]
                            ],
                            0,
                            -1
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88], 0],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("rbuf"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]],
                                            vec![sym("rcap"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym("!="), sym("rbuf"), 0], vec![sym(">"), sym("rcap"), 0]],
                                            vec![sym("sys-void"), sym("munmap"), sym("rbuf"), sym("rcap")]
                                        ]
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 80, 0],
                                vec![sym("call-void"), "rt_acr_dio_cancel_proc", sym("job"), sym("hi")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 6]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_write_nonblock",
            vec![vec![sym("fd"), sym("i64")], vec![sym("buf"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("off"), sym("i64"), 0]],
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
                                    sym("write"),
                                    sym("fd"),
                                    vec![sym("+"), sym("buf"), sym("off")],
                                    vec![sym("-"), sym("n"), sym("off")]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                        vec![sym("if"), vec![sym("=="), sym("rc"), -11], vec![sym("ret"), 1, sym("off")]],
                        vec![sym("if"), vec![sym("<="), sym("rc"), 0], vec![sym("ret"), -1, sym("off")]],
                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                vec![sym("ret"), 0, sym("off")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_write_all",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("buf"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("job"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("off"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("off"), sym("n")],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                        vec![sym("ret"), -1]
                    ],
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
                                    vec![sym("+"), sym("buf"), sym("off")],
                                    vec![sym("-"), sym("n"), sym("off")]
                                ]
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
                                    vec![sym("=="), vec![sym("call"), "rt_acr_dio_wait_fd", sym("fd"), 4, sym("job")], 0],
                                    vec![sym("ret"), -1]
                                ],
                                vec![sym("continue")]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<="), sym("rc"), 0], vec![sym("ret"), -1]],
                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_cancel_proc",
            vec![vec![sym("job"), sym("i64")], vec![sym("hi"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("a0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24]],
                    vec![sym("r0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]],
                    vec![sym("e0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("hi")],
                vec![sym("call-void"), "rt_acr_dio_exec_proc_wait", sym("job")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("a0")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("r0")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, sym("e0")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_exec_proc_wait",
            vec![vec![sym("job"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("hi"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24]],
                    vec![sym("slot"), sym("i64"), vec![sym("and"), sym("hi"), 63]],
                    vec![
                        sym("sp_i"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("sym-addr"), "rt_proc_tab"], vec![sym("shl"), sym("slot"), 5]]
                    ]
                ],
                vec![sym("call-void"), "rt_w1s_proc_lock"],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 0], sym("hi")],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_w1s_proc_unlock"],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 5],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("pid"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 8]],
                        vec![sym("in_w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 16]],
                        vec![
                            sym("out_raw"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 24]
                        ],
                        vec![
                            sym("out_r"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("<"), sym("out_raw"), 0], -1, vec![sym("and"), sym("out_raw"), 2147483647]]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 0, -1],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 8, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 16, -1],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 24, -1],
                    vec![sym("call-void"), "rt_w1s_proc_unlock"],
                    vec![sym("call"), "rt_acr_dio_publish_child", sym("job"), sym("pid")],
                    vec![sym("if"), vec![sym(">="), sym("in_w"), 0], vec![sym("sys-void"), sym("close"), sym("in_w")]],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("out_r"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("dbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 2048]]]],
                            vec![
                                sym("while"),
                                vec![sym("=="), 1, 1],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                                    vec![sym("break")]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("read"), sym("out_r"), sym("dbuf"), 2048]]],
                                    vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("rc"), -11],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("call"), "rt_acr_dio_wait_fd", sym("out_r"), 1, sym("job")], 0],
                                                vec![sym("break")]
                                            ],
                                            vec![sym("continue")]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("<="), sym("rc"), 0], vec![sym("break")]]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("wst"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                            vec![sym("wrc"), sym("i64"), 0]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wst")], 0, 0],
                        vec![
                            sym("set!"),
                            sym("wrc"),
                            vec![sym("call"), "rt_acr_dio_reap_child", sym("job"), sym("pid"), sym("wst"), sym("slot")]
                        ],
                        vec![sym("if"), vec![sym(">="), sym("out_r"), 0], vec![sym("sys-void"), sym("close"), sym("out_r")]],
                        vec![sym("call-void"), "rt_w1s_proc_lock"],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sp_i")], 0, 0],
                        vec![sym("call-void"), "rt_w1s_proc_unlock"],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("wrc"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("status"),
                                    sym("i64"),
                                    vec![
                                        sym("and"),
                                        vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("wst")], 0]],
                                        65535
                                    ]
                                ],
                                vec![sym("sig"), sym("i64"), vec![sym("and"), sym("status"), 127]],
                                vec![
                                    sym("code"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("sig"), 0],
                                        vec![sym("and"), vec![sym("shr"), sym("status"), 8], 255],
                                        vec![sym("+"), 128, sym("sig")]
                                    ]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("code")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_exec_write_slow",
            vec![vec![sym("job"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("fd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24]],
                    vec![sym("buf"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32]],
                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40]],
                    vec![
                        sym("mflags"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48]
                    ],
                    vec![sym("cpath"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 96]],
                    vec![
                        sym("oflags"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 104]
                    ],
                    vec![sym("mode"), sym("i64"), vec![sym("and"), sym("mflags"), 4095]],
                    vec![sym("scnt"), sym("i64"), vec![sym("sym-addr"), "acr_dio_slow"]],
                    vec![sym("qcnt"), sym("i64"), vec![sym("sym-addr"), "acr_dio_queued"]],
                    vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                    vec![sym("pfd"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("blocked"), sym("i64"), 0],
                    vec![sym("off"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("fd"), 0],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("blocked"), 0],
                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, -1]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("ofd"),
                                sym("i64"),
                                vec![sym("sys"), sym("openat"), -100, sym("cpath"), sym("oflags"), sym("mode")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("ofd"), 0],
                            vec![sym("progn"), vec![sym("set!"), sym("fd"), sym("ofd")], vec![sym("break")]]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("ofd"), -4], vec![sym("continue")]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("ofd"), -6],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("blocked"), 0],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, -1]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("blocked"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("blocked"), 1],
                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, 1]
                            ]
                        ],
                        vec![sym("call-void"), "rt_acr_dio_maybe_grow"],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 0, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 8, 20000000],
                        vec![sym("sys-void"), sym("nanosleep"), sym("ts"), 0],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("blocked"), 0],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, -1]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("qcnt")], 0], 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("ofd2"),
                                        sym("i64"),
                                        vec![sym("sys"), sym("openat"), -100, sym("cpath"), sym("oflags"), sym("mode")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("ofd2"), 0],
                                    vec![sym("progn"), vec![sym("set!"), sym("fd"), sym("ofd2")], vec![sym("break")]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("ofd2"), -6], vec![sym("!="), sym("ofd2"), -4]],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("blocked"), 0],
                                            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, -1]
                                        ],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                        vec![sym("ret")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("blocked"), 0],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, -1]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, -1],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 8],
                                vec![sym("ret")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("off"), sym("n")],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("blocked"), 0],
                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, -1]
                            ],
                            vec![sym("sys-void"), sym("close"), sym("fd")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                            vec![sym("ret")]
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
                                    sym("write"),
                                    sym("fd"),
                                    vec![sym("+"), sym("buf"), sym("off")],
                                    vec![sym("-"), sym("n"), sym("off")]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("rc"), -11],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("pfd")],
                                    0,
                                    vec![sym("trunc"), sym("i32"), sym("fd")]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i16"),
                                    vec![sym("i64->ptr"), sym("pfd")],
                                    4,
                                    vec![sym("trunc"), sym("i16"), 4]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i16"),
                                    vec![sym("i64->ptr"), sym("pfd")],
                                    6,
                                    vec![sym("trunc"), sym("i16"), 0]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 0, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 8, 20000000],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("prc"), sym("i64"), vec![sym("sys"), sym("ppoll"), sym("pfd"), 1, sym("ts"), 0, 8]]],
                                    vec![sym("if"), vec![sym(">"), sym("prc"), 0], vec![sym("continue")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("prc"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("blocked"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("set!"), sym("blocked"), 1],
                                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, 1]
                                                ]
                                            ],
                                            vec![sym("call-void"), "rt_acr_dio_maybe_grow"],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("blocked"), 0],
                                                        vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, -1]
                                                    ],
                                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                                    vec![sym("ret")]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym(">"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("qcnt")], 0], 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("blocked"), 0],
                                                        vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, -1]
                                                    ],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("fd")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, sym("off")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 8],
                                                    vec![sym("ret")]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("continue")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<="), sym("rc"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("blocked"), 0],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, -1]
                                ],
                                vec![sym("sys-void"), sym("close"), sym("fd")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("blocked"), 0],
                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, -1]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                    vec![
                        sym("progn"),
                        vec![sym("sys-void"), sym("close"), sym("fd")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("mflags"), 65536], 0],
                    vec![sym("sys-void"), sym("fchmod"), sym("fd"), sym("mode")]
                ],
                vec![sym("sys-void"), sym("close"), sym("fd")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0]
            ]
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
                                vec![sym("or"), 526336, vec![sym("if"), vec![sym("=="), sym("sb"), 2], sym("nofollow"), 0]]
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
                                        vec![
                                            sym("or"),
                                            vec![sym("=="), sym("sb"), 2],
                                            vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                            vec![sym("ret")]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("fd")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 7],
                                    vec![sym("ret")]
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
                                        vec![sym("call"), "rt_acr_dio_read_stream", sym("fd"), sym("arg1")],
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
                                sym("if"),
                                vec![sym("and"), vec![sym("<="), sym("fsize"), 4096], vec![sym("!="), sym("arg1"), 0]],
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
                                                        vec![sym("+"), sym("arg1"), sym("off")],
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
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("arg1")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, sym("off")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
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
                            vec![sym("base_fl"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("op"), 2], 526913, 527425]],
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
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), sym("fd"), -6],
                                        vec![sym("!="), sym("sb"), 2],
                                        vec![sym("=="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("st_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 48]]],
                                            vec![sym("src"), sym("i64"), vec![sym("call"), "rt_acr_dio_stat_path", sym("arg0"), sym("st_i")]],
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
                                                sym("and"),
                                                vec![sym(">="), sym("src"), 0],
                                                vec![sym("=="), vec![sym("and"), sym("mode"), 61440], 4096]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, -1],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("job")],
                                                    104,
                                                    vec![sym("and"), sym("oflags"), -65]
                                                ],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 7],
                                                vec![sym("ret")]
                                            ]
                                        ]
                                    ]
                                ],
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
                            sym("let-mv"),
                            vec![vec![sym("wst"), sym("i64")], vec![sym("woff"), sym("i64")]],
                            vec![sym("call"), "rt_acr_dio_write_nonblock", sym("fd"), sym("arg1"), sym("arg2")],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("wst"), 1],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("=="), sym("sb"), 2],
                                            vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                            vec![sym("ret")]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("fd")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, sym("woff")],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("job")],
                                        104,
                                        vec![sym("and"), sym("oflags"), -65]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 7],
                                    vec![sym("ret")]
                                ]
                            ],
                            vec![sym("sys-void"), sym("close"), sym("fd")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("job")],
                                88,
                                vec![sym("if"), vec![sym("<"), sym("wst"), 0], 1, 0]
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
                                vec![sym("or"), 526913, vec![sym("if"), vec![sym("=="), sym("sb"), 2], sym("nofollow"), 0]]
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
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("=="), sym("fd"), -6],
                                        vec![sym("!="), sym("sb"), 2],
                                        vec![sym("=="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("st_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 48]]],
                                            vec![sym("src"), sym("i64"), vec![sym("call"), "rt_acr_dio_stat_path", sym("arg0"), sym("st_i")]],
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
                                                sym("and"),
                                                vec![sym(">="), sym("src"), 0],
                                                vec![sym("=="), vec![sym("and"), sym("st_mode"), 61440], 4096]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, -1],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("job")],
                                                    104,
                                                    vec![sym("and"), sym("oflags"), -65]
                                                ],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 7],
                                                vec![sym("ret")]
                                            ]
                                        ]
                                    ]
                                ],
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
                            sym("let-mv"),
                            vec![vec![sym("wst"), sym("i64")], vec![sym("woff"), sym("i64")]],
                            vec![sym("call"), "rt_acr_dio_write_nonblock", sym("fd"), sym("arg1"), sym("arg2")],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("wst"), 1],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("=="), sym("sb"), 2],
                                            vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                            vec![sym("ret")]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("fd")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, sym("woff")],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("job")],
                                        104,
                                        vec![sym("and"), sym("oflags"), -65]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 7],
                                    vec![sym("ret")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("wst"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                    vec![sym("ret")]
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
                        sym("impl"),
                        vec![
                            sym("apple"),
                            vec![
                                sym("let"),
                                vec![vec![sym("pfd_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("pfd_i")],
                                    0,
                                    vec![sym("trunc"), sym("i32"), sym("arg0")]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i16"),
                                    vec![sym("i64->ptr"), sym("pfd_i")],
                                    4,
                                    vec![sym("trunc"), sym("i16"), sym("arg1")]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i16"),
                                    vec![sym("i64->ptr"), sym("pfd_i")],
                                    6,
                                    vec![sym("trunc"), sym("i16"), 0]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("rc"), sym("i64"), 0]],
                                    vec![
                                        sym("while"),
                                        vec![sym("=="), 1, 1],
                                        vec![sym("set!"), sym("rc"), vec![sym("call"), "rt_pal_poll", sym("pfd_i"), 1, sym("arg2")]],
                                        vec![sym("if"), vec![sym("!="), sym("rc"), -4], vec![sym("break")]]
                                    ],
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
                                                    sym("and"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("pfd_i")], 6]],
                                                    65535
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
                        ],
                        vec![
                            sym("portable"),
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
                    sym("if"),
                    vec![sym("=="), sym("op"), 10],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("st_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 48]]],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![sym("call"), "rt_acr_dio_stat_at", -100, sym("arg0"), 2304, 256, sym("st_i")]
                            ]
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
                    vec![sym("=="), sym("op"), 11],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![sym("sys"), sym("readlinkat"), -100, sym("arg0"), sym("arg1"), 4096]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("rc")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 12],
                    vec![
                        sym("let"),
                        vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("getcwd"), sym("arg0"), 4096]]],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("rc")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 13],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_dio_exec_readdir", sym("arg0"), sym("arg1"), sym("job")],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 14],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_dio_fd_read_line", 0, 0, sym("arg0"), sym("job")],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("impl"),
                    vec![
                        sym("android"),
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("=="), sym("op"), 15], vec![sym("=="), sym("op"), 16]],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                                vec![sym("ret")]
                            ]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("op"), 15],
                            vec![sym("progn"), vec![sym("call-void"), "rt_acr_dio_exec_sys_exec", sym("job")], vec![sym("ret")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("op"), 16],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_acr_dio_exec_proc_spawn", sym("job")],
                                vec![sym("ret")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 17],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_dio_exec_proc_write", sym("job")],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 18],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_dio_exec_proc_read_line", sym("job")],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 19],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_dio_exec_proc_wait", sym("job")],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 20],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("wst"), sym("i64"), 0],
                            vec![sym("spin"), sym("i64"), 4000],
                            vec![sym("scnt"), sym("i64"), vec![sym("sym-addr"), "acr_dio_fast_slow"]],
                            vec![sym("blocked"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]],
                                    vec![
                                        sym("slice_dl"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![sym("<"), sym("now"), 0],
                                                vec![sym("<"), vec![sym("-"), sym("arg1"), sym("now")], 100000000]
                                            ],
                                            sym("arg1"),
                                            vec![sym("+"), sym("now"), 100000000]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("wst"),
                                    vec![sym("call"), "rt_w1s_shm_call_wait", sym("arg0"), sym("spin"), sym("slice_dl")]
                                ],
                                vec![sym("set!"), sym("spin"), 0],
                                vec![sym("if"), vec![sym("!="), sym("wst"), 0], vec![sym("break")]],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("now2"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("<"), sym("now2"), 0], vec![sym(">="), sym("now2"), sym("arg1")]],
                                        vec![sym("break")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                                    vec![sym("break")]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("blocked"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("blocked"), 1],
                                        vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, 1]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_acr_dio_fast_maybe_grow"]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("blocked"), 0],
                            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("scnt")], 0, -1]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("wst")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 21],
                    vec![
                        sym("let-mv"),
                        vec![
                            vec![sym("b"), sym("i64")],
                            vec![sym("n"), sym("i64")],
                            vec![sym("c"), sym("i64")],
                            vec![sym("e"), sym("i64")]
                        ],
                        vec![sym("call"), "rt_acr_dio_read_stream_slow", sym("arg0"), sym("arg1"), sym("job")],
                        vec![sym("sys-void"), sym("close"), sym("arg0")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, sym("b")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, sym("n")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, sym("c")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, sym("e")],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 22],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_dio_exec_write_slow", sym("job")],
                        vec![sym("ret")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_op_is_fast",
            vec![vec![sym("op"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("ret"),
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("and"), vec![sym(">="), sym("op"), 1], vec![sym("<="), sym("op"), 8]],
                        vec![
                            sym("or"),
                            vec![sym("and"), vec![sym(">="), sym("op"), 10], vec![sym("<="), sym("op"), 13]],
                            vec![sym("=="), sym("op"), 20]
                        ]
                    ],
                    1,
                    0
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_spawn_worker",
            vec![vec![sym("wid"), sym("i64")], vec![sym("lane"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                            vec![sym("tid_out"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                            vec![
                                sym("entry"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("lane"), 0],
                                    vec![sym("sym-addr"), "rt_acr_dio_fast_worker_entry"],
                                    vec![sym("sym-addr"), "rt_acr_dio_worker_entry"]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("tc"), 0], vec![sym("ret"), -1]],
                        vec![
                            sym("if"),
                            vec![
                                sym("<"),
                                vec![sym("call"), "rt_pal_thread_spawn_tc", sym("entry"), sym("wid"), sym("tc"), sym("tid_out")],
                                0
                            ],
                            vec![sym("progn"), vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072], vec![sym("ret"), -1]]
                        ],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("android"),
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                            vec![sym("tid_out"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                            vec![
                                sym("entry"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("lane"), 0],
                                    vec![sym("sym-addr"), "rt_acr_dio_fast_worker_entry"],
                                    vec![sym("sym-addr"), "rt_acr_dio_worker_entry"]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("tc"), 0], vec![sym("ret"), -1]],
                        vec![
                            sym("if"),
                            vec![
                                sym("<"),
                                vec![sym("call"), "rt_pal_thread_spawn_tc", sym("entry"), sym("wid"), sym("tc"), sym("tid_out")],
                                0
                            ],
                            vec![sym("progn"), vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072], vec![sym("ret"), -1]]
                        ],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![vec![sym("stk"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 524288, 3, 34, -1, 0]]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("stk"), 0], vec![sym("u>"), sym("stk"), -4096]],
                            vec![sym("ret"), -1]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), vec![sym("sys"), sym("mprotect"), sym("stk"), 4096, 0], 0],
                            vec![sym("progn"), vec![sym("sys-void"), sym("munmap"), sym("stk"), 524288], vec![sym("ret"), -1]]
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
                                vec![sym("progn"), vec![sym("sys-void"), sym("munmap"), sym("stk"), 524288], vec![sym("ret"), -1]]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("entry"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("lane"), 0],
                                            vec![sym("sym-addr"), "rt_acr_dio_fast_worker_entry"],
                                            vec![sym("sym-addr"), "rt_acr_dio_worker_entry"]
                                        ]
                                    ],
                                    vec![
                                        sym("tid"),
                                        sym("i64"),
                                        vec![
                                            sym("call"),
                                            "rt_clone_thread",
                                            sym("entry"),
                                            sym("wid"),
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
                                        vec![sym("ret"), -1]
                                    ]
                                ],
                                vec![sym("ret"), 0]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_maybe_grow",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("nw"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_nworkers"]],
                            0
                        ]
                    ],
                    vec![
                        sym("q"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_queued"]], 0]
                    ],
                    vec![
                        sym("r"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_running"]],
                            0
                        ]
                    ],
                    vec![
                        sym("s"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_slow"]], 0]
                    ],
                    vec![
                        sym("b"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_readers"]],
                            0
                        ]
                    ],
                    vec![
                        sym("base"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_base"]], 0]
                    ],
                    vec![
                        sym("lim"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("b"), 56],
                                vec![sym("<"), vec![sym("+"), sym("base"), sym("s")], 64]
                            ],
                            64,
                            vec![sym("+"), sym("base"), sym("s")]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("<="), sym("q"), 0],
                        vec![sym("<="), vec![sym("+"), sym("q"), sym("r")], sym("nw")],
                        vec![sym(">="), sym("nw"), sym("lim")],
                        vec![sym(">="), sym("nw"), 64]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_dio_init_lock"]]],
                    vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                    vec![
                        sym("set!"),
                        sym("nw"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_nworkers"]],
                            0
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("q"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_queued"]], 0]
                    ],
                    vec![
                        sym("set!"),
                        sym("r"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_running"]],
                            0
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("s"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_slow"]], 0]
                    ],
                    vec![
                        sym("set!"),
                        sym("b"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_readers"]],
                            0
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("lim"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("b"), 56],
                                vec![sym("<"), vec![sym("+"), sym("base"), sym("s")], 64]
                            ],
                            64,
                            vec![sym("+"), sym("base"), sym("s")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym(">"), sym("q"), 0],
                            vec![sym(">"), vec![sym("+"), sym("q"), sym("r")], sym("nw")],
                            vec![sym("<"), sym("nw"), sym("lim")],
                            vec![sym("<"), sym("nw"), 64]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("call"), "rt_acr_dio_spawn_worker", sym("nw"), 0], 0],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_nworkers"]],
                                0,
                                vec![sym("+"), sym("nw"), 1]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_fast_maybe_grow",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("nw"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_nworkers"]],
                            0
                        ]
                    ],
                    vec![
                        sym("q"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_queued"]],
                            0
                        ]
                    ],
                    vec![
                        sym("r"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_running"]],
                            0
                        ]
                    ],
                    vec![
                        sym("s"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_slow"]],
                            0
                        ]
                    ],
                    vec![
                        sym("b"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_readers"]],
                            0
                        ]
                    ],
                    vec![
                        sym("base"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_base"]],
                            0
                        ]
                    ],
                    vec![
                        sym("lim"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("b"), 24],
                                vec![sym("<"), vec![sym("+"), sym("base"), sym("s")], 25]
                            ],
                            25,
                            vec![sym("+"), sym("base"), sym("s")]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("<="), sym("q"), 0],
                        vec![sym("<="), vec![sym("+"), sym("q"), sym("r")], sym("nw")],
                        vec![sym(">="), sym("nw"), sym("lim")],
                        vec![sym(">="), sym("nw"), 32]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_dio_fast_init_lock"]]],
                    vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                    vec![
                        sym("set!"),
                        sym("nw"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_nworkers"]],
                            0
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("q"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_queued"]],
                            0
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("r"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_running"]],
                            0
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("s"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_slow"]],
                            0
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("b"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_readers"]],
                            0
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("lim"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("b"), 24],
                                vec![sym("<"), vec![sym("+"), sym("base"), sym("s")], 25]
                            ],
                            25,
                            vec![sym("+"), sym("base"), sym("s")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym(">"), sym("q"), 0],
                            vec![sym(">"), vec![sym("+"), sym("q"), sym("r")], sym("nw")],
                            vec![sym("<"), sym("nw"), sym("lim")],
                            vec![sym("<"), sym("nw"), 32]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("call"), "rt_acr_dio_spawn_worker", sym("nw"), 1], 0],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_nworkers"]],
                                0,
                                vec![sym("+"), sym("nw"), 1]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_job_blocking",
            vec![vec![sym("job"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("op"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16]]],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("op"), 14],
                            vec![
                                sym("or"),
                                vec![sym("=="), sym("op"), 18],
                                vec![
                                    sym("or"),
                                    vec![sym("=="), sym("op"), 19],
                                    vec![sym("or"), vec![sym("=="), sym("op"), 20], vec![sym("=="), sym("op"), 21]]
                                ]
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
            "rt_acr_dio_cancel_job",
            vec![vec![sym("job"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("op"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16]],
                    vec![sym("arg0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("op"), 21], vec![sym("=="), sym("op"), 22]],
                    vec![
                        sym("progn"),
                        vec![sym("if"), vec![sym(">="), sym("arg0"), 0], vec![sym("sys-void"), sym("close"), sym("arg0")]],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 18],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 80, 0],
                        vec![sym("call-void"), "rt_acr_dio_cancel_proc", sym("job"), sym("arg0")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 6],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 19],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_dio_exec_proc_wait", sym("job")],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 20],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                        vec![sym("ret")]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 80, 0],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("job")],
                    88,
                    vec![sym("if"), vec![sym("=="), sym("op"), 14], 0, 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_worker_loop",
            vec![vec![sym("lane"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("qlk"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("lane"), 0],
                            vec![sym("sym-addr"), "acr_dio_fast_q_lock"],
                            vec![sym("sym-addr"), "acr_dio_q_lock"]
                        ]
                    ],
                    vec![
                        sym("qhd"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("lane"), 0],
                            vec![sym("sym-addr"), "acr_dio_fast_q_head"],
                            vec![sym("sym-addr"), "acr_dio_q_head"]
                        ]
                    ],
                    vec![
                        sym("qtl"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("lane"), 0],
                            vec![sym("sym-addr"), "acr_dio_fast_q_tail"],
                            vec![sym("sym-addr"), "acr_dio_q_tail"]
                        ]
                    ],
                    vec![
                        sym("qft"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("lane"), 0],
                            vec![sym("sym-addr"), "acr_dio_fast_q_futex"],
                            vec![sym("sym-addr"), "acr_dio_q_futex"]
                        ]
                    ],
                    vec![
                        sym("qcnt"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("lane"), 0],
                            vec![sym("sym-addr"), "acr_dio_fast_queued"],
                            vec![sym("sym-addr"), "acr_dio_queued"]
                        ]
                    ],
                    vec![
                        sym("rcnt"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("lane"), 0],
                            vec![sym("sym-addr"), "acr_dio_fast_running"],
                            vec![sym("sym-addr"), "acr_dio_running"]
                        ]
                    ],
                    vec![
                        sym("bcnt"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("lane"), 0],
                            vec![sym("sym-addr"), "acr_dio_fast_readers"],
                            vec![sym("sym-addr"), "acr_dio_readers"]
                        ]
                    ],
                    vec![sym("bcap"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("lane"), 0], 24, 56]],
                    vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("job"), sym("i64"), 0],
                            vec![sym("prev"), sym("i64"), 0],
                            vec![sym("blk"), sym("i64"), 0],
                            vec![sym("can_cancel"), sym("i64"), 0],
                            vec![sym("skipped"), sym("i64"), 0],
                            vec![sym("seq"), sym("i64"), 0]
                        ],
                        vec![sym("call-void"), "rt_spin_lock", sym("qlk")],
                        vec![sym("set!"), sym("job"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("qhd")], 0]],
                        vec![
                            sym("while"),
                            vec![sym("!="), sym("job"), 0],
                            vec![sym("set!"), sym("blk"), vec![sym("call"), "rt_acr_dio_job_blocking", sym("job")]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("blk"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                                    vec![sym("progn"), vec![sym("set!"), sym("can_cancel"), 1], vec![sym("break")]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("<"),
                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("bcnt")], 0],
                                            sym("bcap")
                                        ],
                                        vec![sym("break")],
                                        vec![sym("set!"), sym("skipped"), 1]
                                    ]
                                ],
                                vec![sym("break")]
                            ],
                            vec![sym("set!"), sym("prev"), sym("job")],
                            vec![sym("set!"), sym("job"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("job"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 0]]],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 0, 0],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("prev"), 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("qhd")], 0, sym("nxt")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prev")], 0, sym("nxt")]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("nxt"), 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("qtl")], 0, sym("prev")]
                                ],
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("qcnt")],
                                    0,
                                    vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("qcnt")], 0], 1]
                                ],
                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("rcnt")], 0, 1],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("blk"), 0], vec![sym("=="), sym("can_cancel"), 0]],
                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("bcnt")], 0, 1]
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
                                vec![
                                    sym("impl"),
                                    vec![
                                        sym("acr-lib"),
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("!="),
                                                vec![
                                                    sym("load-acq"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_lib_stopping"]],
                                                    0
                                                ],
                                                0
                                            ],
                                            vec![sym("break")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("skipped"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 0, 0],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 8, 20000000],
                                        vec![sym("sys-void"), sym("futex"), sym("qft"), 128, sym("seq"), sym("ts"), 0, 0]
                                    ],
                                    vec![sym("sys-void"), sym("futex"), sym("qft"), 128, sym("seq"), 0, 0, 0]
                                ],
                                vec![sym("continue")]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("act"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 8]]],
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 120, -1],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("can_cancel"), 0],
                                vec![sym("call-void"), "rt_acr_dio_cancel_job", sym("job")],
                                vec![sym("call-void"), "rt_acr_dio_exec_job", sym("job")]
                            ],
                            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("rcnt")], 0, -1],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("blk"), 0], vec![sym("=="), sym("can_cancel"), 0]],
                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("bcnt")], 0, -1]
                            ],
                            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 208, 1],
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 120, 1],
                            vec![sym("call-void"), "rt_acr_wake_from_io", sym("act")],
                            vec![sym("call-void"), "rt_acr_desc_release", sym("act")]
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
            vec![sym("tailcall"), "rt_acr_dio_worker_loop", 0]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_fast_worker_entry",
            vec![vec![sym("wid"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_acr_dio_worker_loop", 1]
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
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_base"]],
                        0,
                        sym("nw")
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
                            sym("if"),
                            vec![sym("!="), vec![sym("call"), "rt_acr_dio_spawn_worker", sym("i"), 0], 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_dio_init_err"]],
                                vec![sym("ret")]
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
            "rt_acr_dio_fast_ensure",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_inited"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret")]
            ],
            vec![sym("call-void"), "rt_w2p_enter_multicore"],
            vec![
                sym("let"),
                vec![vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_dio_fast_init_lock"]]],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_inited"]],
                            0
                        ],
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
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_base"]],
                        0,
                        sym("nw")
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_nworkers"]],
                        0,
                        sym("nw")
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), sym("nw")],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("call"), "rt_acr_dio_spawn_worker", sym("i"), 1], 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_dio_init_err"]],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_dio_fast_inited"]],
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
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("fast"),
                        sym("i64"),
                        vec![
                            sym("call"),
                            "rt_acr_dio_op_is_fast",
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("fast"), 0],
                    vec![sym("call-void"), "rt_acr_dio_fast_ensure"],
                    vec![sym("call-void"), "rt_acr_dio_ensure"]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 8, sym("act")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 120, 0],
                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 216, 0],
                vec![
                    sym("let"),
                    vec![vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]], vec![sym("tc"), sym("i64"), 0]],
                    vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                    vec![sym("set!"), sym("tc"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("tc"), 0],
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122984]],
                            0,
                            sym("job")
                        ]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("mlk")]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("qlk"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("fast"), 0],
                                vec![sym("sym-addr"), "acr_dio_fast_q_lock"],
                                vec![sym("sym-addr"), "acr_dio_q_lock"]
                            ]
                        ],
                        vec![
                            sym("qhd"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("fast"), 0],
                                vec![sym("sym-addr"), "acr_dio_fast_q_head"],
                                vec![sym("sym-addr"), "acr_dio_q_head"]
                            ]
                        ],
                        vec![
                            sym("qtl"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("fast"), 0],
                                vec![sym("sym-addr"), "acr_dio_fast_q_tail"],
                                vec![sym("sym-addr"), "acr_dio_q_tail"]
                            ]
                        ],
                        vec![
                            sym("qft"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("fast"), 0],
                                vec![sym("sym-addr"), "acr_dio_fast_q_futex"],
                                vec![sym("sym-addr"), "acr_dio_q_futex"]
                            ]
                        ],
                        vec![
                            sym("qcnt"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("fast"), 0],
                                vec![sym("sym-addr"), "acr_dio_fast_queued"],
                                vec![sym("sym-addr"), "acr_dio_queued"]
                            ]
                        ]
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
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("qcnt")],
                        0,
                        vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("qcnt")], 0], 1]
                    ],
                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("qft")], 0, 1],
                    vec![sym("call-void"), "rt_spin_unlock", sym("qlk")],
                    vec![sym("sys-void"), sym("futex"), sym("qft"), 129, 1, 0, 0, 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("fast"), 0],
                    vec![sym("call-void"), "rt_acr_dio_fast_maybe_grow"],
                    vec![sym("call-void"), "rt_acr_dio_maybe_grow"]
                ],
                vec![
                    sym("while"),
                    vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 120], 1],
                    vec![sym("call-void"), "rt_acr_park_wait_io", sym("act")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("mlk"), sym("i64"), vec![sym("+"), sym("act"), 64]], vec![sym("tc"), sym("i64"), 0]],
                    vec![sym("call-void"), "rt_spin_lock", sym("mlk")],
                    vec![sym("set!"), sym("tc"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 32]],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("tc"), 0],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122984]], 0],
                                sym("job")
                            ],
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122984]], 0, 0]
                        ]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("mlk")]
                ]
            ]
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
                    vec![sym("rstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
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
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, sym("rstack")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, sym("sb")],
                    vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88], 7],
                        vec![
                            sym("let"),
                            vec![vec![sym("sfd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("close"), sym("sfd")],
                                    vec![sym("call-void"), "rt_w1s_io_err"],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 21],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("sfd")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, sym("rstack")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, sym("sb")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                            vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88], 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("rbuf"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]],
                            vec![sym("rlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64]],
                            vec![sym("rcap"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72]]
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
                                vec![sym("out"), sym("val"), vec![sym("call"), "rt_w1s_str_alloc_large", sym("rlen"), 0]],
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
            "rt_acr_dio_finish_write_handoff",
            vec![
                vec![sym("act"), sym("i64")],
                vec![sym("job"), sym("i64")],
                vec![sym("pbuf"), sym("i64")],
                vec![sym("dbuf"), sym("i64")],
                vec![sym("dlen"), sym("i64")],
                vec![sym("mflags"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("sfd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]],
                    vec![sym("soff"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64]],
                    vec![
                        sym("oflags"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 104]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0],
                        vec![
                            sym("progn"),
                            vec![sym("if"), vec![sym(">="), sym("sfd"), 0], vec![sym("sys-void"), sym("close"), sym("sfd")]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1],
                            vec![sym("ret")]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 22],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("sfd")],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("job")],
                        32,
                        vec![sym("+"), sym("dbuf"), sym("soff")]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("job")],
                        40,
                        vec![sym("-"), sym("dlen"), sym("soff")]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, sym("mflags")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, -1],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 96, sym("pbuf")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 104, sym("oflags")],
                    vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    vec![
                        sym("let"),
                        vec![vec![sym("err"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88]]],
                        vec![sym("if"), vec![sym("!="), sym("err"), 8], vec![sym("ret")]],
                        vec![sym("set!"), sym("sfd"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]],
                        vec![
                            sym("set!"),
                            sym("soff"),
                            vec![sym("+"), sym("soff"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64]]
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
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                        vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88], 7],
                            vec![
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
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                        vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88], 7],
                            vec![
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
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                                vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88], 7],
                                    vec![
                                        sym("call-void"),
                                        "rt_acr_dio_finish_write_handoff",
                                        sym("act"),
                                        sym("job"),
                                        sym("pbuf"),
                                        sym("dbuf"),
                                        sym("dlen"),
                                        vec![sym("or"), sym("m"), 65536]
                                    ]
                                ],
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
        ],
        vec![
            sym("routine"),
            "rt_acr_io_sys_lstat",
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
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 10],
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
            "rt_acr_io_sys_readlink",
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
                    vec![sym("ostack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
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
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 11],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, sym("ostack")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0],
                    vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                    vec![
                        sym("let"),
                        vec![vec![sym("rc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("rc"), 0], vec![sym(">="), sym("rc"), 4096]],
                            vec![sym("ret"), vec![None]]
                        ],
                        vec![sym("ret"), vec![sym("call"), "rt_w1s_str_from_buf", sym("ostack"), sym("rc")]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_sys_getcwd",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 2],
            vec![
                sym("let*"),
                vec![
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![sym("ostack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 12],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("ostack")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0],
                vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                vec![
                    sym("let"),
                    vec![vec![sym("rc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("rc"), 2],
                            vec![
                                sym("!="),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ostack")], 0]],
                                47
                            ]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("ret"),
                        vec![sym("call"), "rt_w1s_str_from_buf", sym("ostack"), vec![sym("-"), sym("rc"), 1]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_sys_readdir",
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
                    vec![sym("ostack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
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
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 13],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("pbuf")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, sym("ostack")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0],
                    vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("err"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88]],
                            vec![sym("rbuf"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]],
                            vec![sym("rused"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64]],
                            vec![sym("rcap"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("err"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("acc"), sym("val"), vec![None]], vec![sym("off"), sym("i64"), 0]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("off"), sym("rused")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("nlen"), sym("i64"), 0],
                                        vec![sym("np"), sym("i64"), vec![sym("+"), sym("rbuf"), sym("off")]]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("np")], sym("nlen")]
                                            ],
                                            0
                                        ],
                                        vec![sym("set!"), sym("nlen"), vec![sym("+"), sym("nlen"), 1]]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("s"), sym("val"), vec![sym("call"), "rt_w1s_str_from_buf", sym("np"), sym("nlen")]]],
                                        vec![sym("set!"), sym("acc"), vec![sym("call"), "rt_b_cons", sym("s"), sym("acc")]]
                                    ],
                                    vec![sym("set!"), sym("off"), vec![sym("+"), vec![sym("+"), sym("off"), sym("nlen")], 1]]
                                ]
                            ],
                            vec![sym("call-void"), "rt_acr_dio_free_buf", sym("rbuf"), sym("rcap")],
                            vec![sym("ret"), sym("acc")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_dio_finish_read_line",
            vec![vec![sym("job"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("err"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88]],
                    vec![sym("buf"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]],
                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64]],
                    vec![sym("cap"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72]],
                    vec![sym("got"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 80]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("err"), 5],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_dio_proc_handle"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("err"), 3],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_dio_rl_toolarge"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("err"), 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_sandbox_mem_err"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("err"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("got"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_dio_free_buf", sym("buf"), sym("cap")],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym(">"), sym("n"), 0],
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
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
                                vec![
                                    sym("u>"),
                                    vec![sym("+"), sym("cap"), vec![sym("and"), vec![sym("+"), sym("n"), 24], -8]],
                                    vec![sym("-"), sym("mlft"), sym("used_sb")]
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_acr_dio_free_buf", sym("buf"), sym("cap")],
                                vec![sym("call-void"), "rt_sandbox_mem_err"],
                                vec![sym("ret"), vec![None]]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("s"),
                            sym("val"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("n"), 0],
                                vec![sym("data"), "acr_d_dio_empty"],
                                vec![sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("n")]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_acr_dio_free_buf", sym("buf"), sym("cap")],
                    vec![sym("ret"), sym("s")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_read_line",
            None,
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 1],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_rl_stdin_poison"]], 0],
                    0
                ],
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_dio_rl_toolarge"]],
                    vec![sym("ret"), vec![None]]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![sym("sb_rem"), sym("i64"), vec![sym("call"), "rt_acr_dio_sb_rem"]],
                    vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 14],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("sb_rem")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 80, 0],
                vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                vec![sym("ret"), vec![sym("call"), "rt_acr_dio_finish_read_line", sym("job")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_sys_exec",
            vec![vec![sym("argv"), sym("val")], vec![sym("stdin_str"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 16],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("stdin_str")], 7], 2],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![sym("so"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("stdin_str")], 2]],
                    vec![sym("sin_len"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 8]],
                    vec![sym("sb_rem"), sym("i64"), vec![sym("call"), "rt_acr_dio_sb_rem"]],
                    vec![sym("avstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![sym("instack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("av_buf"), sym("i64")], vec![sym("av_cap"), sym("i64")]],
                    vec![sym("call"), "rt_acr_dio_detach_argv", sym("argv"), sym("avstack")],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("av_buf"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("in_buf"), sym("i64")], vec![sym("in_cap"), sym("i64")]],
                        vec![
                            sym("call"),
                            "rt_acr_dio_detach_bytes",
                            vec![sym("+"), sym("so"), 16],
                            sym("sin_len"),
                            sym("instack")
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("in_buf"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_acr_dio_free_buf", sym("av_buf"), sym("av_cap")],
                                vec![sym("call-void"), "rt_w1s_io_err"],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 15],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("av_buf")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, sym("in_buf")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, sym("sin_len")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, sym("sb_rem")],
                        vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        vec![sym("call-void"), "rt_acr_dio_free_buf", sym("in_buf"), sym("in_cap")],
                        vec![sym("call-void"), "rt_acr_dio_free_buf", sym("av_buf"), sym("av_cap")],
                        vec![
                            sym("let"),
                            vec![vec![sym("err"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("err"), 2],
                                vec![sym("progn"), vec![sym("call-void"), "rt_w1s_fatal_sb_mem"], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("err"), 0],
                                vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("code"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]],
                                    vec![
                                        sym("out_buf"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64]
                                    ],
                                    vec![
                                        sym("out_used"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72]
                                    ],
                                    vec![
                                        sym("out_cap"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 80]
                                    ],
                                    vec![
                                        sym("err_buf"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 96]
                                    ],
                                    vec![
                                        sym("err_used"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 104]
                                    ],
                                    vec![
                                        sym("err_cap"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 112]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("u>"), sym("out_used"), 536870880],
                                        vec![sym("u>"), sym("err_used"), 536870880]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_acr_dio_free_buf", sym("out_buf"), sym("out_cap")],
                                        vec![sym("call-void"), "rt_acr_dio_free_buf", sym("err_buf"), sym("err_cap")],
                                        vec![sym("call-void"), "rt_prim_oob"],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                                            vec![sym("need"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("out_used"), sym("err_used")], 256]],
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
                                                vec![sym("u>"), sym("need"), vec![sym("-"), sym("mlft"), sym("used_sb")]]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![sym("call-void"), "rt_acr_dio_free_buf", sym("out_buf"), sym("out_cap")],
                                                vec![sym("call-void"), "rt_acr_dio_free_buf", sym("err_buf"), sym("err_cap")],
                                                vec![sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                                vec![sym("ret"), vec![None]]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("out_s"),
                                            sym("val"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("out_used"), 0],
                                                vec![sym("data"), "acr_d_dio_empty"],
                                                vec![sym("call"), "rt_w1s_str_from_buf", sym("out_buf"), sym("out_used")]
                                            ]
                                        ]
                                    ],
                                    vec![sym("call-void"), "rt_acr_dio_free_buf", sym("out_buf"), sym("out_cap")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("err_s"),
                                                sym("val"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("err_used"), 0],
                                                    vec![sym("data"), "acr_d_dio_empty"],
                                                    vec![sym("call"), "rt_w1s_str_from_buf", sym("err_buf"), sym("err_used")]
                                                ]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_acr_dio_free_buf", sym("err_buf"), sym("err_cap")],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("l1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("err_s"), vec![None]]],
                                                vec![sym("l2"), sym("val"), vec![sym("call"), "rt_b_cons", sym("out_s"), sym("l1")]]
                                            ],
                                            vec![
                                                sym("tailcall"),
                                                "rt_b_cons",
                                                vec![sym("fix-word"), vec![sym("shl"), sym("code"), 3]],
                                                sym("l2")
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
        vec![
            sym("routine"),
            "rt_acr_io_proc_spawn",
            vec![vec![sym("argv"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 16],
            vec![
                sym("let*"),
                vec![
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![sym("avstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                    vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                ],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("av_buf"), sym("i64")], vec![sym("av_cap"), sym("i64")]],
                    vec![sym("call"), "rt_acr_dio_detach_argv", sym("argv"), sym("avstack")],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("av_buf"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 16],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("av_buf")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0],
                    vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                    vec![sym("call-void"), "rt_acr_dio_free_buf", sym("av_buf"), sym("av_cap")],
                    vec![
                        sym("let"),
                        vec![vec![sym("err"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("err"), 4],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_dio_proc_full"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("err"), 0],
                            vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![
                            sym("ret"),
                            vec![
                                sym("fix-word"),
                                vec![sym("shl"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56], 3]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_proc_write",
            vec![vec![sym("h"), sym("val")], vec![sym("data"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 16],
            vec![
                sym("let"),
                vec![
                    vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]],
                    vec![sym("dw"), sym("i64"), vec![sym("val->i64"), sym("data")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_dio_proc_handle"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("hw"), 3]]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("hi"), 64],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_dio_proc_handle"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                            vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("dw"), 7],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 17],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("hi")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, -1],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0],
                                vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("err"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("err"), 5],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_dio_proc_handle"]],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("err"), 0],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                                    ],
                                    vec![sym("ret"), vec![sym("true")]]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("dw"), 7], 2],
                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("so"), sym("i64"), vec![sym("-"), sym("dw"), 2]],
                                vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 8]],
                                vec![sym("dstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]]
                            ],
                            vec![
                                sym("let-mv"),
                                vec![vec![sym("dbuf"), sym("i64")], vec![sym("dcap"), sym("i64")]],
                                vec![
                                    sym("call"),
                                    "rt_acr_dio_detach_bytes",
                                    vec![sym("+"), sym("so"), 16],
                                    sym("slen"),
                                    sym("dstack")
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("dbuf"), 0],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 17],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("hi")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, sym("dbuf")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, sym("slen")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0],
                                vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                                vec![sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("err"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("err"), 5],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_dio_proc_handle"]],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("err"), 0],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                                    ],
                                    vec![sym("ret"), vec![sym("true")]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_proc_read_line",
            vec![vec![sym("h"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 16],
            vec![
                sym("let"),
                vec![vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_dio_proc_handle"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("hw"), 3]]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("hi"), 64],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_dio_proc_handle"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                            vec![sym("sb_rem"), sym("i64"), vec![sym("call"), "rt_acr_dio_sb_rem"]],
                            vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 18],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("hi")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, sym("sb_rem")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 80, 0],
                        vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        vec![sym("ret"), vec![sym("call"), "rt_acr_dio_finish_read_line", sym("job")]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_proc_wait",
            vec![vec![sym("h"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 16],
            vec![
                sym("let"),
                vec![vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_dio_proc_handle"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("hi"), sym("i64"), vec![sym("sar"), sym("hw"), 3]]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("hi"), 64],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_dio_proc_handle"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                            vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 19],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("hi")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0],
                        vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                        vec![
                            sym("let"),
                            vec![vec![sym("err"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("err"), 5],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_dio_proc_handle"]],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("err"), 0],
                                vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("fix-word"),
                                    vec![sym("shl"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56], 3]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_shm_ring_call",
            vec![vec![sym("h"), sym("val")], vec![sym("req"), sym("val")], vec![sym("timeout_ms"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![
                        sym("idx"),
                        sym("i64"),
                        vec![sym("call"), "rt_w1s_shm_call_begin", sym("h"), sym("req"), sym("timeout_ms")]
                    ]
                ],
                vec![sym("if"), vec![sym("<"), sym("idx"), 0], vec![sym("ret"), vec![None]]],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("dl"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_w1s_shm_deadline",
                                vec![sym("sar"), vec![sym("val->i64"), sym("timeout_ms")], 3]
                            ]
                        ],
                        vec![sym("wst"), sym("i64"), vec![sym("call"), "rt_w1s_shm_call_wait", sym("idx"), 256, -1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("=="), sym("wst"), 0], vec![sym(">="), sym("dl"), 0]],
                        vec![
                            sym("let"),
                            vec![vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, 20],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("idx")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, sym("dl")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 0],
                            vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                            vec![sym("set!"), sym("wst"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]]
                        ]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1s_shm_call_finish",
                        vec![sym("sar"), vec![sym("val->i64"), sym("h")], 3],
                        sym("idx"),
                        sym("wst")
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
        vec!["rt_acr_dio_read_stream", vec!["i64", "i64"], vec!["i64", "i64", "i64", "i64"]],
        vec!["rt_acr_dio_read_stream_slow", vec!["i64", "i64", "i64"], vec!["i64", "i64", "i64", "i64"]],
        vec!["rt_acr_dio_stat_at", vec!["i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_stat_fd", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_stat_path", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_sb_rem", None, vec!["i64"]],
        vec!["rt_acr_dio_detach_argv", vec!["val", "i64"], vec!["i64", "i64"]],
        vec!["rt_acr_dio_grow_buf", vec!["i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_wait_fd", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_rl_lookahead", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_stdin_mode", None, vec!["i64"]],
        vec!["rt_acr_dio_stdin_read1", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_rl_poison", vec!["i64"], None],
        vec!["rt_acr_dio_fd_read_line", vec!["i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_dio_exec_readdir", vec!["i64", "i64", "i64"], None],
        vec!["rt_acr_dio_exec_fail_job", vec!["i64", "i64", "i64", "i64", "i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_dio_exec_sys_exec", vec!["i64"], None],
        vec!["rt_acr_dio_publish_child", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_cancelled", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_dio_unpublish_child", vec!["i64"], None],
        vec!["rt_acr_dio_reap_child", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_write_nonblock", vec!["i64", "i64", "i64"], vec!["i64", "i64"]],
        vec!["rt_acr_dio_write_all", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_cancel_proc", vec!["i64", "i64"], None],
        vec!["rt_acr_dio_exec_proc_spawn", vec!["i64"], None],
        vec!["rt_acr_dio_exec_proc_write", vec!["i64"], None],
        vec!["rt_acr_dio_exec_proc_read_line", vec!["i64"], None],
        vec!["rt_acr_dio_exec_proc_wait", vec!["i64"], None],
        vec!["rt_acr_dio_exec_write_slow", vec!["i64"], None],
        vec!["rt_acr_dio_exec_job", vec!["i64"], None],
        vec!["rt_acr_dio_op_is_fast", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_dio_spawn_worker", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_maybe_grow", None, None],
        vec!["rt_acr_dio_fast_maybe_grow", None, None],
        vec!["rt_acr_dio_job_blocking", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_dio_cancel_job", vec!["i64"], None],
        vec!["rt_acr_dio_worker_loop", vec!["i64"], None],
        vec!["rt_acr_dio_worker_entry", vec!["i64"], None],
        vec!["rt_acr_dio_fast_worker_entry", vec!["i64"], None],
        vec!["rt_acr_dio_ensure", None, None],
        vec!["rt_acr_dio_fast_ensure", None, None],
        vec!["rt_acr_dio_submit_and_wait", vec!["i64", "i64"], None],
        vec!["rt_acr_epoll_wait_fd", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_io_read_file", vec!["val"], vec!["val"]],
        vec!["rt_acr_dio_finish_write_handoff", vec!["i64", "i64", "i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_io_write_file", vec!["val", "val"], vec!["val"]],
        vec!["rt_acr_io_append_file", vec!["val", "val"], vec!["val"]],
        vec!["rt_acr_io_bytes_write_file", vec!["val", "val", "val"], vec!["val"]],
        vec!["rt_acr_io_sys_stat", vec!["val"], vec!["val"]],
        vec!["rt_acr_io_sys_mkdir", vec!["val"], vec!["val"]],
        vec!["rt_acr_io_sys_rename", vec!["val", "val"], vec!["val"]],
        vec!["rt_acr_io_sys_unlink", vec!["val"], vec!["val"]],
        vec!["rt_acr_io_sys_lstat", vec!["val"], vec!["val"]],
        vec!["rt_acr_io_sys_readlink", vec!["val"], vec!["val"]],
        vec!["rt_acr_io_sys_getcwd", None, vec!["val"]],
        vec!["rt_acr_io_sys_readdir", vec!["val"], vec!["val"]],
        vec!["rt_acr_dio_finish_read_line", vec!["i64"], vec!["val"]],
        vec!["rt_acr_io_read_line", None, vec!["val"]],
        vec!["rt_acr_io_sys_exec", vec!["val", "val"], vec!["val"]],
        vec!["rt_acr_io_proc_spawn", vec!["val"], vec!["val"]],
        vec!["rt_acr_io_proc_write", vec!["val", "val"], vec!["val"]],
        vec!["rt_acr_io_proc_read_line", vec!["val"], vec!["val"]],
        vec!["rt_acr_io_proc_wait", vec!["val"], vec!["val"]],
        vec!["rt_acr_io_shm_ring_call", vec!["val", "val", "val"], vec!["val"]]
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
    let __th_9 = xa_sb_put("__acr_b_sys_unlink", vec!["rt_acr_io_sys_unlink", "rt_acr_clo_io_sys_unlink", 1], __th_8);
    let __th_10 = xa_sb_put("__acr_b_read_line", vec!["rt_acr_io_read_line", "rt_acr_clo_io_read_line", 0], __th_9);
    let __th_11 = xa_sb_put("__acr_b_sys_exec", vec!["rt_acr_io_sys_exec", "rt_acr_clo_io_sys_exec", 2], __th_10);
    let __th_12 = xa_sb_put(
        "__acr_b_proc_spawn",
        vec!["rt_acr_io_proc_spawn", "rt_acr_clo_io_proc_spawn", 1],
        __th_11
    );
    let __th_13 = xa_sb_put(
        "__acr_b_proc_write",
        vec!["rt_acr_io_proc_write", "rt_acr_clo_io_proc_write", 2],
        __th_12
    );
    let __th_14 = xa_sb_put(
        "__acr_b_proc_read_line",
        vec!["rt_acr_io_proc_read_line", "rt_acr_clo_io_proc_read_line", 1],
        __th_13
    );
    let __th_15 = xa_sb_put("__acr_b_proc_wait", vec!["rt_acr_io_proc_wait", "rt_acr_clo_io_proc_wait", 1], __th_14);
    let __th_16 = xa_sb_put("__acr_b_sys_lstat", vec!["rt_acr_io_sys_lstat", "rt_acr_clo_io_sys_lstat", 1], __th_15);
    let __th_17 = xa_sb_put(
        "__acr_b_sys_readlink",
        vec!["rt_acr_io_sys_readlink", "rt_acr_clo_io_sys_readlink", 1],
        __th_16
    );
    let __th_18 = xa_sb_put(
        "__acr_b_sys_getcwd",
        vec!["rt_acr_io_sys_getcwd", "rt_acr_clo_io_sys_getcwd", 0],
        __th_17
    );
    let __th_19 = xa_sb_put(
        "__acr_b_sys_readdir",
        vec!["rt_acr_io_sys_readdir", "rt_acr_clo_io_sys_readdir", 1],
        __th_18
    );
    xa_sb_put(
        "__acr_b_shm_ring_call",
        vec!["rt_acr_io_shm_ring_call", "rt_acr_clo_io_shm_ring_call", 3],
        __th_19
    )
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
    if (!al_truthy(&(xa_acr_ok_p(vr)))) {
        panic!("{}", concat("acr-dio-selftest: manifest validation failed: ", tail(vr)));
    } else {
        let vv = tail(vr);
        let opt_data = nth(0, vv);
        let opt_rforms = nth(1, vv);
        let opt_sigs = nth(2, vv);
        let stock_raw = xa_air_rt_full_raw_and_lbl_map();
        let merged_sigs = {
            let __th_1 = xa_acr_merge_map(opt_sigs, nth(2, stock_raw));
            let __th_2 = xa_sb_put("rt_acr_reactor_ensure", None, __th_1);
            let __th_3 = xa_sb_put("rt_acr_node_send_remote", vec!["val"], __th_2);
            let __th_4 = xa_sb_put("rt_acr_node_send_mon_req", vec!["i64"], __th_3);
            let __th_5 = xa_sb_put("rt_acr_node_send_down_async", None, __th_4);
            xa_sb_put("rt_acr_node_send_demon_async", None, __th_5)
        };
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

