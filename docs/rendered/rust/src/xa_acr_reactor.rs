// [Alien pure view (rust) | 30 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default

/// Tail-recursively reverse-prepend elements of rxs onto acc.
// local
fn xa_acr_reactor_rev_prepend(rxs: Val, acc: Val) -> Val {
    if rxs.is_none() {
        acc
    } else {
        xa_acr_reactor_rev_prepend(tail(rxs), cons(head(rxs), acc))
    }
}

/// Tail-recursively fold a list of form groups into a single reversed accumulator.
// local
fn xa_acr_reactor_concat_rev(groups: Val, acc: Val) -> Val {
    if groups.is_none() {
        acc
    } else {
        xa_acr_reactor_concat_rev(tail(groups), xa_acr_reactor_rev_prepend(head(groups), acc))
    }
}

/// Flatten a list of Alien-S v2 form groups preserving declaration order.
// local
fn xa_acr_reactor_concat(groups: Val) -> Val {
    reverse(xa_acr_reactor_concat_rev(groups, None))
}

/// Emit forward normalized static .data IR for reactor state, 8 unix-* closures, and 2 node closures.
pub fn xa_acr_reactor_data_ir() -> Val {
    reverse(
        {
            let __th_1 = xa_asm(
                None,
                align8(),
                label("acr_reactor_inited"),
                quad_data(0),
                label("acr_reactor_init_lock"),
                quad_data(0),
                label("acr_reactor_nshards"),
                quad_data(0),
                label("acr_reactor_shard_base"),
                quad_data(0),
                label("acr_reactor_fdst"),
                quad_data(0),
                label("acr_reactor_rspin"),
                quad_data(0),
                label("acr_reactor_k2n"),
                quad_data(0),
                label("acr_reactor_no_pwait2"),
                quad_data(0),
                label("acr_reactor_home_rr"),
                quad_data(0),
                label("acr_tcp_fd_lock"),
                quad_data(0),
                label("acr_tcp_fd_locks"),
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
                label("acr_tcp_fd_tbl"),
                quad_data(0),
                label("acr_node_listen_claimed"),
                quad_data(0),
                label("acr_ctrl_inited"),
                quad_data(0),
                label("acr_ctrl_init_lock"),
                quad_data(0),
                label("acr_ctrl_q_lock"),
                quad_data(0),
                label("acr_ctrl_q_head"),
                quad_data(0),
                label("acr_ctrl_q_tail"),
                quad_data(0),
                label("acr_ctrl_q_futex"),
                quad_data(0),
                label("acr_ctrl_q_len"),
                quad_data(0),
                label("acr_ctrl_fl_lock"),
                quad_data(0),
                label("acr_ctrl_fl_head"),
                quad_data(0)
            );
            let __th_2 = xa_rt_data_bclo("rt_acr_clo_unix_listen", "rt_acr_unix_listen", 1, __th_1);
            let __th_3 = xa_rt_data_bclo("rt_acr_clo_unix_connect", "rt_acr_unix_connect", 1, __th_2);
            let __th_4 = xa_rt_data_bclo("rt_acr_clo_unix_accept", "rt_acr_unix_accept", 1, __th_3);
            let __th_5 = xa_rt_data_bclo("rt_acr_clo_unix_read_line", "rt_acr_unix_read_line", 1, __th_4);
            let __th_6 = xa_rt_data_bclo("rt_acr_clo_unix_read_line_bounded", "rt_acr_unix_read_line_bounded", 3, __th_5);
            let __th_7 = xa_rt_data_bclo("rt_acr_clo_unix_write", "rt_acr_unix_write", 2, __th_6);
            let __th_8 = xa_rt_data_bclo("rt_acr_clo_unix_write_bounded", "rt_acr_unix_write_bounded", 3, __th_7);
            let __th_9 = xa_rt_data_bclo("rt_acr_clo_unix_close", "rt_acr_unix_close", 1, __th_8);
            let __th_10 = xa_rt_data_bclo("rt_acr_clo_node_listen", "rt_acr_node_listen", 2, __th_9);
            xa_rt_data_bclo("rt_acr_clo_node_connect", "rt_acr_node_connect", 3, __th_10)
        }
    )
}

/// Return the exact list of static .data labels defined by xa-acr-reactor-data-ir.
pub fn xa_acr_reactor_data_labels() -> Val {
    vec![
        "acr_reactor_inited",
        "acr_reactor_init_lock",
        "acr_reactor_nshards",
        "acr_reactor_shard_base",
        "acr_reactor_fdst",
        "acr_reactor_rspin",
        "acr_reactor_k2n",
        "acr_reactor_no_pwait2",
        "acr_reactor_home_rr",
        "acr_tcp_fd_lock",
        "acr_tcp_fd_locks",
        "acr_tcp_fd_tbl",
        "acr_node_listen_claimed",
        "acr_ctrl_inited",
        "acr_ctrl_init_lock",
        "acr_ctrl_q_lock",
        "acr_ctrl_q_head",
        "acr_ctrl_q_tail",
        "acr_ctrl_q_futex",
        "acr_ctrl_q_len",
        "acr_ctrl_fl_lock",
        "acr_ctrl_fl_head",
        "rt_acr_clo_unix_listen",
        "rt_acr_clo_unix_connect",
        "rt_acr_clo_unix_accept",
        "rt_acr_clo_unix_read_line",
        "rt_acr_clo_unix_read_line_bounded",
        "rt_acr_clo_unix_write",
        "rt_acr_clo_unix_write_bounded",
        "rt_acr_clo_unix_close",
        "rt_acr_clo_node_listen",
        "rt_acr_clo_node_connect"
    ]
}

/// Return the exact quad-label relocation targets referenced by xa-acr-reactor-data-ir.
pub fn xa_acr_reactor_reloc_targets() -> Val {
    vec![
        "rt_acr_unix_listen",
        "rt_acr_unix_connect",
        "rt_acr_unix_accept",
        "rt_acr_unix_read_line",
        "rt_acr_unix_read_line_bounded",
        "rt_acr_unix_write",
        "rt_acr_unix_write_bounded",
        "rt_acr_unix_close",
        "rt_acr_node_listen",
        "rt_acr_node_connect"
    ]
}

/// Emit forward normalized x86-64 ASM IR for raw Linux epoll/eventfd2/getsockname/sendmsg syscalls.
/// Linux x86-64 numbers: epoll_create1=291, epoll_ctl=233, epoll_pwait=281, eventfd2=290, getsockname=51,
/// sendmsg=46, sendfile=40, splice=275, io_uring setup/enter/register=425/426/427, epoll_pwait2=441.
/// SysV 4th arg is rcx (reg 1); Linux syscall ABI expects 4th arg in r10 (reg 10), 5th in r8, 6th in r9.
pub fn xa_acr_reactor_x64_asm_ir() -> Val {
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
            label("rt_acr_sys_epoll_pwait"),
            mov_rr(10, 1),
            mov_ri(0, 281),
            syscall(),
            ret(),
            label("rt_acr_sys_eventfd2"),
            mov_ri(0, 290),
            syscall(),
            ret(),
            label("rt_acr_sys_getsockname"),
            mov_ri(0, 51),
            syscall(),
            ret(),
            label("rt_acr_sys_sendmsg"),
            mov_ri(0, 46),
            syscall(),
            ret(),
            label("rt_acr_sys_sendfile"),
            mov_rr(10, 1),
            mov_ri(0, 40),
            syscall(),
            ret(),
            label("rt_acr_sys_splice"),
            mov_rr(10, 1),
            mov_ri(0, 275),
            syscall(),
            ret(),
            label("rt_acr_sys_io_uring_setup"),
            mov_ri(0, 425),
            syscall(),
            ret(),
            label("rt_acr_sys_io_uring_enter"),
            mov_rr(10, 1),
            mov_ri(0, 426),
            syscall(),
            ret(),
            label("rt_acr_sys_io_uring_register"),
            mov_rr(10, 1),
            mov_ri(0, 427),
            syscall(),
            ret(),
            label("rt_acr_sys_epoll_pwait2"),
            mov_rr(10, 1),
            mov_ri(0, 441),
            syscall(),
            ret()
        )
    )
}

/// Emit forward AArch64 ASM IR for raw Linux epoll/eventfd2/getsockname/sendmsg syscalls.
/// Linux AArch64 numbers: epoll_create1=20, epoll_ctl=21, epoll_pwait=22, eventfd2=19, getsockname=204,
/// sendmsg=211, sendfile=71, splice=76, io_uring setup/enter/register=425/426/427, epoll_pwait2=441.
/// On AArch64 Linux syscall ABI, arguments 0..5 are already in x0..x5.
pub fn xa_acr_reactor_a64_asm_ir() -> Val {
    vec![
        vec![sym("lbl"), "rt_acr_sys_epoll_create1"],
        vec![sym("movz"), 8, 20, 0],
        vec![sym("svc"), 0],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_acr_sys_epoll_ctl"],
        vec![sym("movz"), 8, 21, 0],
        vec![sym("svc"), 0],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_acr_sys_epoll_pwait"],
        vec![sym("movz"), 8, 22, 0],
        vec![sym("svc"), 0],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_acr_sys_eventfd2"],
        vec![sym("movz"), 8, 19, 0],
        vec![sym("svc"), 0],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_acr_sys_getsockname"],
        vec![sym("movz"), 8, 204, 0],
        vec![sym("svc"), 0],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_acr_sys_sendmsg"],
        vec![sym("movz"), 8, 211, 0],
        vec![sym("svc"), 0],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_acr_sys_sendfile"],
        vec![sym("movz"), 8, 71, 0],
        vec![sym("svc"), 0],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_acr_sys_splice"],
        vec![sym("movz"), 8, 76, 0],
        vec![sym("svc"), 0],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_acr_sys_io_uring_setup"],
        vec![sym("movz"), 8, 425, 0],
        vec![sym("svc"), 0],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_acr_sys_io_uring_enter"],
        vec![sym("movz"), 8, 426, 0],
        vec![sym("svc"), 0],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_acr_sys_io_uring_register"],
        vec![sym("movz"), 8, 427, 0],
        vec![sym("svc"), 0],
        vec![sym("ret")],
        vec![sym("lbl"), "rt_acr_sys_epoll_pwait2"],
        vec![sym("movz"), 8, 441, 0],
        vec![sym("svc"), 0],
        vec![sym("ret")]
    ]
}

/// Declare handwritten ASM root signatures checked by xa-acr-c-check-asm-calls.
pub fn xa_acr_reactor_asm_roots() -> Val {
    vec![
        vec!["rt_acr_sys_epoll_create1", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_sys_epoll_ctl", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_epoll_pwait", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_eventfd2", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_getsockname", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_sendmsg", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_sendfile", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_splice", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_io_uring_setup", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_io_uring_enter", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_io_uring_register", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_epoll_pwait2", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]]
    ]
}

/// Return static AIR (data ...) forms for reactor empty string, localhost, and fatal error message.
// local
fn xa_acr_reactor_data_forms() -> Val {
    vec![
        vec![sym("data"), "acr_d_reactor_empty", "string", ""],
        vec![sym("data"), "acr_d_reactor_localhost", "raw", "localhost"],
        vec![
            sym("data"),
            "acr_d_msg_reactor_init_err",
            "string",
            "ACR epoll reactor initialization error\n"
        ],
        vec![sym("data"), "acr_d_env_reactors", "raw", "ALIEN_ACR_REACTORS="],
        vec![sym("data"), "acr_d_env_rspin", "raw", "ALIEN_ACR_REACTOR_SPIN="],
        vec![sym("data"), "acr_d_env_uring", "raw", "ALIEN_ACR_IO_URING="],
        vec![sym("data"), "acr_d_env_uring_test_gen", "raw", "ALIEN_ACR_TEST_URING_GEN="],
        vec![sym("data"), "acr_d_env_uring_test_fail", "raw", "ALIEN_ACR_TEST_URING_FAIL_AFTER="],
        vec![sym("data"), "acr_d_r_env_workers", "raw", "ALIEN_ACR_WORKERS="]
    ]
}

/// Return the optional ring backend; the reactor thread is the sole SQ producer and CQ consumer.
// local
fn xa_acr_reactor_uring_routines() -> Val {
    vec![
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
                    vec![sym("es"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 24]]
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
                vec![sym("sys-void"), sym("munmap"), sym("r"), 4096]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_uring_open",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("test_gen"),
                        sym("i64"),
                        vec![
                            sym("call"),
                            "rt_acr_parse_env_u64",
                            vec![sym("val->i64"), vec![sym("data"), "acr_d_env_uring_test_gen"]],
                            25,
                            0,
                            0,
                            2147483646
                        ]
                    ],
                    vec![
                        sym("test_fail"),
                        sym("i64"),
                        vec![
                            sym("call"),
                            "rt_acr_parse_env_u64",
                            vec![sym("val->i64"), vec![sym("data"), "acr_d_env_uring_test_fail"]],
                            32,
                            0,
                            0,
                            2147483646
                        ]
                    ],
                    vec![sym("p"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 120]]],
                    vec![sym("probe"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 80]]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), 120],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("p")], sym("i"), 0],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("fd"), sym("i64"), vec![sym("call"), "rt_acr_sys_io_uring_setup", 256, sym("p")]],
                        vec![
                            sym("feat"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 20]]
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), 0]],
                    vec![sym("set!"), sym("i"), 0],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), 80],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("probe")], sym("i"), 0],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("feat"), 258], 258],
                            vec![sym("<"), vec![sym("call"), "rt_acr_sys_io_uring_register", sym("fd"), 8, sym("probe"), 8], 0],
                            vec![
                                sym("<"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("probe")], 0]],
                                7
                            ],
                            vec![
                                sym("<"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("probe")], 1]],
                                8
                            ],
                            vec![
                                sym("!="),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("probe")], 64]],
                                6
                            ],
                            vec![
                                sym("!="),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("probe")], 72]],
                                7
                            ],
                            vec![
                                sym("=="),
                                vec![
                                    sym("and"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("probe")], 66]
                                    ],
                                    1
                                ],
                                0
                            ],
                            vec![
                                sym("=="),
                                vec![
                                    sym("and"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("probe")], 74]
                                    ],
                                    1
                                ],
                                0
                            ],
                            vec![sym("<"), vec![sym("call"), "rt_acr_sys_io_uring_enter", sym("fd"), 0, 0, 0, 0, 0], 0]
                        ],
                        vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("fd")], vec![sym("ret"), 0]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("ne"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 0]]
                            ],
                            vec![
                                sym("nc"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 4]]
                            ],
                            vec![
                                sym("arr"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 64]]
                            ],
                            vec![
                                sym("cqe"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 100]]
                            ],
                            vec![sym("sl"), sym("i64"), vec![sym("+"), sym("arr"), vec![sym("*"), sym("ne"), 4]]],
                            vec![sym("cl"), sym("i64"), vec![sym("+"), sym("cqe"), vec![sym("*"), sym("nc"), 16]]],
                            vec![sym("one"), sym("i64"), vec![sym("and"), sym("feat"), 1]],
                            vec![
                                sym("slen"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("one"), 0], vec![sym(">"), sym("cl"), sym("sl")]],
                                    sym("cl"),
                                    sym("sl")
                                ]
                            ],
                            vec![sym("elen"), sym("i64"), vec![sym("*"), sym("ne"), 64]],
                            vec![sym("r"), sym("i64"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("<="), sym("ne"), 0],
                                vec![sym(">"), sym("ne"), 256],
                                vec![sym("!="), vec![sym("and"), sym("ne"), vec![sym("-"), sym("ne"), 1]], 0],
                                vec![sym("<"), sym("nc"), sym("ne")],
                                vec![sym("!="), vec![sym("and"), sym("nc"), vec![sym("-"), sym("nc"), 1]], 0]
                            ],
                            vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("fd")], vec![sym("ret"), 0]]
                        ],
                        vec![sym("set!"), sym("r"), vec![sym("sys"), sym("mmap"), 0, 4096, 3, 34, -1, 0]],
                        vec![
                            sym("if"),
                            vec![sym("<="), sym("r"), 0],
                            vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("fd")], vec![sym("ret"), 0]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 0, sym("fd")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 32, sym("slen")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 40, sym("cl")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 48, sym("elen")],
                        vec![
                            sym("let"),
                            vec![vec![sym("sq"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("slen"), 3, 1, sym("fd"), 0]]],
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("sq"), 0],
                                vec![sym("progn"), vec![sym("call-void"), "rt_acr_uring_dispose", sym("r")], vec![sym("ret"), 0]]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 8, sym("sq")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("cq"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("one"), 0],
                                            sym("sq"),
                                            vec![sym("sys"), sym("mmap"), 0, sym("cl"), 3, 1, sym("fd"), 134217728]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<="), sym("cq"), 0],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_acr_uring_dispose", sym("r")], vec![sym("ret"), 0]]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 16, sym("cq")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("es"),
                                            sym("i64"),
                                            vec![sym("sys"), sym("mmap"), 0, sym("elen"), 3, 1, sym("fd"), 268435456]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<="), sym("es"), 0],
                                        vec![sym("progn"), vec![sym("call-void"), "rt_acr_uring_dispose", sym("r")], vec![sym("ret"), 0]]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 24, sym("es")]
                                ]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("cq"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 16]],
                                    vec![
                                        sym("sm"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![
                                                sym("load"),
                                                sym("i32"),
                                                vec![
                                                    sym("i64->ptr"),
                                                    vec![
                                                        sym("+"),
                                                        sym("sq"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 48]]
                                                    ]
                                                ],
                                                0
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("cm"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![
                                                sym("load"),
                                                sym("i32"),
                                                vec![
                                                    sym("i64->ptr"),
                                                    vec![
                                                        sym("+"),
                                                        sym("cq"),
                                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 88]]
                                                    ]
                                                ],
                                                0
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("!="), sym("sm"), vec![sym("-"), sym("ne"), 1]],
                                        vec![sym("!="), sym("cm"), vec![sym("-"), sym("nc"), 1]],
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i32"),
                                                    vec![
                                                        sym("i64->ptr"),
                                                        vec![
                                                            sym("+"),
                                                            sym("sq"),
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 52]]
                                                        ]
                                                    ],
                                                    0
                                                ]
                                            ],
                                            sym("ne")
                                        ],
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i32"),
                                                    vec![
                                                        sym("i64->ptr"),
                                                        vec![
                                                            sym("+"),
                                                            sym("cq"),
                                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 92]]
                                                        ]
                                                    ],
                                                    0
                                                ]
                                            ],
                                            sym("nc")
                                        ]
                                    ],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_acr_uring_dispose", sym("r")], vec![sym("ret"), 0]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("r")],
                                    56,
                                    vec![
                                        sym("+"),
                                        sym("sq"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 40]]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("r")],
                                    64,
                                    vec![
                                        sym("+"),
                                        sym("sq"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 44]]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("r")],
                                    72,
                                    vec![sym("+"), sym("sq"), sym("arr")]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 80, sym("sm")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 88, sym("ne")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("r")],
                                    96,
                                    vec![
                                        sym("+"),
                                        sym("cq"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 80]]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("r")],
                                    104,
                                    vec![
                                        sym("+"),
                                        sym("cq"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 84]]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("r")],
                                    112,
                                    vec![sym("+"), sym("cq"), sym("cqe")]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 120, sym("cm")],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("r")],
                                    136,
                                    vec![
                                        sym("+"),
                                        sym("cq"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 96]]
                                    ]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 128, sym("test_gen")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 160, sym("test_fail")],
                            vec![sym("ret"), sym("r")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_uring_init_shards",
            vec![vec![sym("shards"), sym("i64")], vec![sym("ns"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("i"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("ns")],
                    vec![
                        sym("let"),
                        vec![vec![sym("ring"), sym("i64"), vec![sym("call"), "rt_acr_uring_open"]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("ring"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("while"),
                                    vec![sym(">"), sym("i"), 0],
                                    vec![sym("set!"), sym("i"), vec![sym("-"), sym("i"), 1]],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("sb"), sym("i64"), vec![sym("+"), sym("shards"), vec![sym("shl"), sym("i"), 7]]]],
                                        vec![
                                            sym("call-void"),
                                            "rt_acr_uring_dispose",
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 40]
                                        ],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 40, 0]
                                    ]
                                ],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("shards"), vec![sym("shl"), sym("i"), 7]]],
                            40,
                            sym("ring")
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_uring_queue_locked",
            vec![vec![sym("sb"), sym("i64")], vec![sym("w"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("last"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 56]]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 96, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 56, sym("w")],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("last"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 8]],
                            vec![sym("fd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 16]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 48, sym("w")],
                        vec![sym("store"), sym("i64"), sym("buf"), 0, 1],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![sym("sys"), sym("write"), sym("fd"), vec![sym("ptr->i64"), sym("buf")], 8]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("=="), sym("rc"), -4],
                                vec![
                                    sym("set!"),
                                    sym("rc"),
                                    vec![sym("sys"), sym("write"), sym("fd"), vec![sym("ptr->i64"), sym("buf")], 8]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("last")], 96, sym("w")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_uring_cancel_locked",
            vec![vec![sym("sb"), sym("i64")], vec![sym("w"), sym("i64")], vec![sym("res"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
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
            "rt_acr_uring_cancel_slot",
            vec![vec![sym("r"), sym("i64")], vec![sym("id"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("slot"), sym("i64"), vec![sym("+"), sym("r"), 144]]],
                vec![
                    sym("while"),
                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0], 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104], sym("id")],
                            vec![sym("ret"), sym("slot")]
                        ],
                        vec![sym("set!"), sym("slot"), sym("w")]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_uring_cancel_done",
            vec![vec![sym("slot"), sym("i64")], vec![sym("clear"), sym("i64")], vec![sym("wake"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 0]],
                    vec![
                        sym("state"),
                        sym("i64"),
                        vec![
                            sym("and"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72],
                            vec![sym("xor"), sym("clear"), -1]
                        ]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72, sym("state")],
                vec![sym("if"), vec![sym("!="), sym("state"), 0], vec![sym("ret"), sym("wake")]],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("slot")],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0, sym("wake")],
                vec![sym("ret"), sym("w")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_uring_sqe",
            vec![
                vec![sym("r"), sym("i64")],
                vec![sym("tail"), sym("i64")],
                vec![sym("op"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("arg"), sym("i64")],
                vec![sym("id"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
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
                    ],
                    vec![
                        sym("arr"),
                        sym("ptr"),
                        vec![
                            sym("i64->ptr"),
                            vec![
                                sym("+"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 72],
                                vec![sym("shl"), sym("slot"), 2]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("p"),
                    0,
                    vec![sym("or"), sym("op"), vec![sym("shl"), sym("fd"), 32]]
                ],
                vec![sym("store"), sym("i64"), sym("p"), 8, 0],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("p"),
                    16,
                    vec![sym("if"), vec![sym("=="), sym("op"), 7], sym("arg"), 0]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    sym("p"),
                    24,
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("op"), 6],
                        vec![sym("shl"), vec![sym("and"), sym("arg"), 65535], 32],
                        0
                    ]
                ],
                vec![sym("store"), sym("i64"), sym("p"), 32, sym("id")],
                vec![sym("store"), sym("i64"), sym("p"), 40, 0],
                vec![sym("store"), sym("i64"), sym("p"), 48, 0],
                vec![sym("store"), sym("i64"), sym("p"), 56, 0],
                vec![sym("store"), sym("i32"), sym("arr"), 0, vec![sym("trunc"), sym("i32"), sym("slot")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_uring_find_locked",
            vec![vec![sym("whd"), sym("i64")], vec![sym("id"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("fd"), sym("i64"), vec![sym("-"), vec![sym("and"), sym("id"), 4294967295], 1]]],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("call"), "rt_acr_reactor_shard_ptr", sym("fd")],
                        vec![sym("-"), sym("whd"), 24]
                    ],
                    vec![sym("ret"), 0]
                ],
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
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104], sym("id")],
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
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_uring_token_locked",
            vec![vec![sym("sb"), sym("i64")], vec![sym("r"), sym("i64")], vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("gen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 128]]],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![sym("set!"), sym("gen"), vec![sym("+"), sym("gen"), 1]],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("gen"), 2147483646],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("gen"), 1],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 152, 1]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("token"),
                                sym("i64"),
                                vec![sym("or"), vec![sym("shl"), sym("gen"), 32], vec![sym("+"), sym("fd"), 1]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 152], 0],
                                vec![
                                    sym("and"),
                                    vec![
                                        sym("=="),
                                        vec![sym("call"), "rt_acr_uring_find_locked", vec![sym("+"), sym("sb"), 24], sym("token")],
                                        0
                                    ],
                                    vec![
                                        sym("=="),
                                        vec![sym("call"), "rt_acr_uring_cancel_slot", sym("r"), vec![sym("xor"), sym("token"), -1]],
                                        0
                                    ]
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 128, sym("gen")],
                                vec![sym("ret"), sym("token")]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_expire_locked",
            vec![vec![sym("sb"), sym("i64")], vec![sym("now"), sym("i64")], vec![sym("wake0"), sym("i64")]],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("hint"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 64], 0],
                            32,
                            40
                        ]
                    ],
                    vec![sym("whd"), sym("i64"), vec![sym("+"), sym("sb"), 24]],
                    vec![sym("hp"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 96]],
                    vec![sym("wake"), sym("i64"), sym("wake0")],
                    vec![sym("cnt"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 104], 0],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym(">="), sym("cnt"), 256],
                            vec![sym(">"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hp")], 0], sym("now")]
                        ],
                        vec![sym("break")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hp")], 8]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 144], 0],
                                vec![sym("<"), sym("now"), 4611686018427387904]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("w")],
                                    32,
                                    vec![sym("+"), sym("now"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 144]]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 144, 0],
                                vec![sym("call-void"), "rt_acr_reactor_heap_remove", sym("sb"), sym("w")],
                                vec![sym("call"), "rt_acr_reactor_heap_push", sym("sb"), sym("w")],
                                vec![sym("set!"), sym("hp"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 96]],
                                vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]],
                                vec![sym("continue")]
                            ]
                        ],
                        vec![sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 112], 0],
                            vec![sym("call-void"), "rt_acr_uring_cancel_locked", sym("sb"), sym("w"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("fd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16]]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("call"), "rt_acr_reactor_fd_et_locked", sym("fd")], 0],
                                    vec![
                                        sym("call-void"),
                                        "rt_acr_reactor_rearm_or_del_locked",
                                        sym("whd"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 8],
                                        sym("fd")
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48, 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0, sym("wake")],
                                vec![sym("set!"), sym("wake"), sym("w")]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("cnt"), vec![sym("+"), sym("cnt"), 1]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("next"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym(">"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 104], 0],
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hp")], 0],
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("sb"), sym("hint")]],
                        0,
                        sym("next")
                    ],
                    vec![sym("ret"), sym("next"), sym("wake")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_uring_stage_locked",
            vec![
                vec![sym("sb"), sym("i64")],
                vec![sym("r"), sym("i64")],
                vec![sym("tail0"), sym("i64")],
                vec![sym("arm"), sym("i64")],
                vec![sym("wake0"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64"), sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("tail"), sym("i64"), sym("tail0")],
                    vec![sym("wake"), sym("i64"), sym("wake0")],
                    vec![sym("left"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 88]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("arm"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("call-void"),
                            "rt_acr_uring_sqe",
                            sym("r"),
                            sym("tail"),
                            6,
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 8],
                            1,
                            0
                        ],
                        vec![sym("set!"), sym("tail"), vec![sym("+"), sym("tail"), 1]],
                        vec![sym("set!"), sym("left"), vec![sym("-"), sym("left"), 1]]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("left"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 48]]],
                        vec![sym("if"), vec![sym("=="), sym("w"), 0], vec![sym("break")]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 96]],
                                vec![sym("id"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104]]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 48, sym("n")],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("n"), 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 56, 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("id"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("id"), -1],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0, sym("wake")],
                                        vec![sym("set!"), sym("wake"), sym("w")]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("slot"), sym("i64"), vec![sym("call"), "rt_acr_uring_cancel_slot", sym("r"), sym("id")]]],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("=="),
                                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72], 1],
                                                0
                                            ],
                                            vec![
                                                sym("set!"),
                                                sym("wake"),
                                                vec![sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 6, sym("wake")]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("call-void"),
                                                    "rt_acr_uring_sqe",
                                                    sym("r"),
                                                    sym("tail"),
                                                    7,
                                                    -1,
                                                    vec![sym("xor"), sym("id"), -1],
                                                    sym("id")
                                                ],
                                                vec![sym("set!"), sym("tail"), vec![sym("+"), sym("tail"), 1]],
                                                vec![sym("set!"), sym("left"), vec![sym("-"), sym("left"), 1]],
                                                vec![
                                                    sym("set!"),
                                                    sym("wake"),
                                                    vec![sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 4, sym("wake")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("fd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16]],
                                        vec![
                                            sym("token"),
                                            sym("i64"),
                                            vec![sym("call"), "rt_acr_uring_token_locked", sym("sb"), sym("r"), sym("fd")]
                                        ],
                                        vec![sym("inject"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 160]]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104, sym("token")],
                                    vec![
                                        sym("call-void"),
                                        "rt_acr_uring_sqe",
                                        sym("r"),
                                        sym("tail"),
                                        6,
                                        sym("fd"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 24],
                                        sym("token")
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("inject"), 0],
                                        vec![
                                            sym("store"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("r")],
                                            160,
                                            vec![sym("if"), vec![sym("=="), sym("inject"), 1], -1, vec![sym("-"), sym("inject"), 1]]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("tail"), vec![sym("+"), sym("tail"), 1]],
                                    vec![sym("set!"), sym("left"), vec![sym("-"), sym("left"), 1]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("store-rel"),
                    sym("i32"),
                    vec![sym("i64->ptr"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 64]],
                    0,
                    vec![sym("trunc"), sym("i32"), sym("tail")]
                ],
                vec![
                    sym("ret"),
                    vec![sym("-"), sym("tail"), sym("tail0")],
                    sym("wake"),
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 48], 0],
                        0,
                        1
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_uring_fail",
            vec![vec![sym("sb"), sym("i64")], vec![sym("r"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("whd"), sym("i64"), vec![sym("+"), sym("sb"), 24]], vec![sym("wake"), sym("i64"), 0]],
                vec![sym("call-void"), "rt_spin_lock", sym("sb")],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 48]]],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("w"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 96]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104], -1],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0, sym("wake")],
                                    vec![sym("set!"), sym("wake"), sym("w")]
                                ]
                            ],
                            vec![sym("set!"), sym("w"), sym("n")]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 144]]],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("w"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0]]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0, sym("wake")],
                            vec![sym("set!"), sym("wake"), sym("w")],
                            vec![sym("set!"), sym("w"), sym("n")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_uring_dispose", sym("r")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 48, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 56, 0],
                vec![
                    sym("let"),
                    vec![vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("whd")], 0]]],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("w"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 112], 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 112, 0],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("rc"),
                                                sym("i64"),
                                                vec![sym("call"), "rt_acr_reactor_epoll_link_locked", sym("sb"), sym("w"), 1]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("rc"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48, sym("rc")],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0, sym("wake")],
                                                vec![sym("set!"), sym("wake"), sym("w")]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 32], 0],
                                                vec![sym("call"), "rt_acr_reactor_heap_push", sym("sb"), sym("w")]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("w"), sym("n")]
                        ]
                    ]
                ],
                vec![
                    sym("store-rel"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("sb")],
                    32,
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 104], 0],
                        0,
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 96]],
                            0
                        ]
                    ]
                ],
                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 40, 0],
                vec![sym("call-void"), "rt_spin_unlock", sym("sb")],
                vec![sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_uring_entry",
            vec![vec![sym("sb"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("r"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 40]],
                    vec![sym("fd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 0]],
                    vec![sym("epfd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 8]],
                    vec![sym("whd"), sym("i64"), vec![sym("+"), sym("sb"), 24]],
                    vec![sym("sh"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 56]],
                    vec![sym("st"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 64]],
                    vec![sym("ch"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 96]],
                    vec![sym("ct"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 104]],
                    vec![sym("cq"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 112]],
                    vec![sym("cm"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 120]],
                    vec![
                        sym("overflow"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 136]
                    ],
                    vec![sym("evbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 1024]]],
                    vec![sym("drain_buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("arg"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 24]]],
                    vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                    vec![sym("retry_ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                    vec![sym("arm"), sym("i64"), 1],
                    vec![sym("retries"), sym("i64"), 0],
                    vec![sym("failed"), sym("i64"), 0]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("retry_ts")], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("retry_ts")], 8, 1000000],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("arg")], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("arg")], 8, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("arg")], 16, sym("ts")],
                vec![
                    sym("while"),
                    vec![sym("=="), sym("failed"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("wake"), sym("i64"), 0],
                            vec![sym("submit"), sym("i64"), 0],
                            vec![sym("more"), sym("i64"), 0],
                            vec![sym("next"), sym("i64"), 0]
                        ],
                        vec![sym("call-void"), "rt_spin_lock", sym("sb")],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("load-acq"), sym("i32"), vec![sym("i64->ptr"), sym("overflow")], 0],
                                vec![sym("trunc"), sym("i32"), 0]
                            ],
                            vec![sym("set!"), sym("failed"), 1]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("h"),
                                    sym("i64"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("ch")], 0]]
                                ],
                                vec![
                                    sym("t0"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load-acq"), sym("i32"), vec![sym("i64->ptr"), sym("ct")], 0]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("!="), sym("h"), sym("t0")], vec![sym("set!"), sym("retries"), 0]],
                            vec![
                                sym("while"),
                                vec![sym("and"), vec![sym("=="), sym("failed"), 0], vec![sym("!="), sym("h"), sym("t0")]],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("p"),
                                            sym("ptr"),
                                            vec![
                                                sym("i64->ptr"),
                                                vec![sym("+"), sym("cq"), vec![sym("shl"), vec![sym("and"), sym("h"), sym("cm")], 4]]
                                            ]
                                        ],
                                        vec![sym("id"), sym("i64"), vec![sym("load"), sym("i64"), sym("p"), 0]],
                                        vec![
                                            sym("res"),
                                            sym("i64"),
                                            vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), sym("p"), 8]]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("id"), 0],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("res"), 0],
                                            vec![sym("set!"), sym("failed"), 1],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("n"),
                                                        sym("i64"),
                                                        vec![sym("call"), "rt_acr_sys_epoll_pwait", sym("epfd"), sym("evbuf"), 64, 0, 0, 8]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">"), sym("n"), 0],
                                                    vec![
                                                        sym("let-mv"),
                                                        vec![vec![sym("ready"), sym("i64")], vec![sym("info"), sym("i64")]],
                                                        vec![sym("call"), "rt_acr_reactor_dispatch_locked", sym("sb"), sym("evbuf"), sym("n"), sym("wake")],
                                                        vec![sym("set!"), sym("wake"), sym("ready")],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), vec![sym("and"), sym("info"), 1], 0],
                                                            vec![
                                                                sym("let"),
                                                                vec![
                                                                    vec![
                                                                        sym("rc"),
                                                                        sym("i64"),
                                                                        vec![
                                                                            sym("sys"),
                                                                            sym("read"),
                                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 16],
                                                                            sym("drain_buf"),
                                                                            8
                                                                        ]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("while"),
                                                                    vec![sym("=="), sym("rc"), -4],
                                                                    vec![
                                                                        sym("set!"),
                                                                        sym("rc"),
                                                                        vec![
                                                                            sym("sys"),
                                                                            sym("read"),
                                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 16],
                                                                            sym("drain_buf"),
                                                                            8
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("and"), vec![sym("<"), sym("n"), 0], vec![sym("!="), sym("n"), -4]],
                                                        vec![sym("set!"), sym("failed"), 1]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("arm"), 1]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("id"), 0],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("<"), sym("res"), 0],
                                                    vec![sym("!="), sym("res"), -2],
                                                    vec![sym("!="), sym("res"), -114]
                                                ],
                                                vec![sym("set!"), sym("failed"), 1],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("slot"), sym("i64"), vec![sym("call"), "rt_acr_uring_cancel_slot", sym("r"), sym("id")]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("slot"), 0],
                                                        vec![
                                                            sym("set!"),
                                                            sym("wake"),
                                                            vec![sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 2, sym("wake")]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("w"), sym("i64"), vec![sym("call"), "rt_acr_uring_find_locked", sym("whd"), sym("id")]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("w"), 0],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<"), sym("res"), 0],
                                                        vec![sym("set!"), sym("failed"), 1],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("w")],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48, sym("res")],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0, sym("wake")],
                                                            vec![sym("set!"), sym("wake"), sym("w")]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("slot"),
                                                                sym("i64"),
                                                                vec![sym("call"), "rt_acr_uring_cancel_slot", sym("r"), vec![sym("xor"), sym("id"), -1]]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("slot"), 0],
                                                            vec![
                                                                sym("set!"),
                                                                sym("wake"),
                                                                vec![sym("call"), "rt_acr_uring_cancel_done", sym("slot"), 1, sym("wake")]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("h"), vec![sym("and"), vec![sym("+"), sym("h"), 1], 4294967295]]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("ch")],
                                0,
                                vec![sym("trunc"), sym("i32"), sym("h")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("failed"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 32], 0],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]],
                                            vec![
                                                sym("sample"),
                                                sym("i64"),
                                                vec![sym("if"), vec![sym("<"), sym("now"), 0], 9223372036854775807, sym("now")]
                                            ]
                                        ],
                                        vec![
                                            sym("while"),
                                            vec![sym("=="), 1, 1],
                                            vec![
                                                sym("let-mv"),
                                                vec![vec![sym("deadline"), sym("i64")], vec![sym("ready"), sym("i64")]],
                                                vec![sym("call"), "rt_acr_reactor_expire_locked", sym("sb"), sym("sample"), sym("wake")],
                                                vec![sym("set!"), sym("next"), sym("deadline")],
                                                vec![sym("set!"), sym("wake"), sym("ready")]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("or"), vec![sym("=="), sym("next"), 0], vec![sym(">"), sym("next"), sym("sample")]],
                                                vec![sym("break")]
                                            ],
                                            vec![sym("call-void"), "rt_spin_unlock", sym("sb")],
                                            vec![sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")],
                                            vec![sym("set!"), sym("wake"), 0],
                                            vec![sym("call-void"), "rt_spin_lock", sym("sb")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("tail"),
                                            sym("i64"),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("st")], 0]]
                                        ],
                                        vec![
                                            sym("head"),
                                            sym("i64"),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load-acq"), sym("i32"), vec![sym("i64->ptr"), sym("sh")], 0]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("head"), sym("tail")],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 160], 0],
                                            vec![sym("set!"), sym("failed"), 1],
                                            vec![
                                                sym("let-mv"),
                                                vec![
                                                    vec![sym("count"), sym("i64")],
                                                    vec![sym("ready"), sym("i64")],
                                                    vec![sym("backlog"), sym("i64")]
                                                ],
                                                vec![
                                                    sym("call"),
                                                    "rt_acr_uring_stage_locked",
                                                    sym("sb"),
                                                    sym("r"),
                                                    sym("tail"),
                                                    sym("arm"),
                                                    sym("wake")
                                                ],
                                                vec![sym("set!"), sym("submit"), sym("count")],
                                                vec![sym("set!"), sym("wake"), sym("ready")],
                                                vec![
                                                    sym("set!"),
                                                    sym("more"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("r")], 160], 0],
                                                        1,
                                                        sym("backlog")
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("arm"), 0]
                                            ]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("set!"),
                                                sym("submit"),
                                                vec![sym("and"), vec![sym("-"), sym("tail"), sym("head")], 4294967295]
                                            ],
                                            vec![sym("set!"), sym("more"), 1]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_spin_unlock", sym("sb")],
                        vec![sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("failed"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("flags"), sym("i64"), 1],
                                    vec![sym("ap"), sym("i64"), 0],
                                    vec![sym("alen"), sym("i64"), 0],
                                    vec![sym("minc"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("more"), 0], 1, 0]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), sym("minc"), 0], vec![sym("!="), sym("next"), 0]],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("ns"), sym("i64"), vec![sym("-"), sym("next"), vec![sym("call"), "rt_w1s_now_ns"]]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("<="), sym("ns"), 0],
                                            vec![sym("set!"), sym("minc"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("ts")],
                                                    0,
                                                    vec![sym("sdiv"), sym("ns"), 1000000000]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("ts")],
                                                    8,
                                                    vec![sym("urem"), sym("ns"), 1000000000]
                                                ],
                                                vec![sym("set!"), sym("flags"), 9],
                                                vec![sym("set!"), sym("ap"), sym("arg")],
                                                vec![sym("set!"), sym("alen"), 24]
                                            ]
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
                                                sym("call"),
                                                "rt_acr_sys_io_uring_enter",
                                                sym("fd"),
                                                sym("submit"),
                                                sym("minc"),
                                                sym("flags"),
                                                sym("ap"),
                                                sym("alen")
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("=="), sym("rc"), -11], vec![sym("=="), sym("rc"), -16]],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("retries"), vec![sym("+"), sym("retries"), 1]],
                                            vec![
                                                sym("if"),
                                                vec![sym(">="), sym("retries"), 64],
                                                vec![sym("set!"), sym("failed"), 1],
                                                vec![sym("sys-void"), sym("nanosleep"), sym("retry_ts"), 0]
                                            ]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("retries"), 0],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("<"), sym("rc"), 0],
                                                    vec![sym("!="), sym("rc"), -4],
                                                    vec![sym("!="), sym("rc"), -62]
                                                ],
                                                vec![sym("set!"), sym("failed"), 1]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_uring_fail", sym("sb"), sym("r")],
                vec![sym("tailcall"), "rt_acr_reactor_entry", sym("sb")]
            ]
        ]
    ]
}

/// Return Alien-S v2 routines shared by the sharded reactor threads.
// local
fn xa_acr_reactor_core_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_monotonic_ns",
            vec![vec![sym("unused"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 1],
            vec![
                sym("let"),
                vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym(">="), sym("now"), 0],
                        vec![sym("=="), vec![sym("sar"), vec![sym("shl"), sym("now"), 3], 3], sym("now")]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("now"), 3]]]
                ],
                vec![
                    sym("ret"),
                    vec![sym("call-rt"), "rt_u64_to_val", vec![sym("if"), vec![sym("<"), sym("now"), 0], 0, sym("now")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_shard_ptr",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("hp"), sym("i64"), vec![sym("call"), "rt_acr_reactor_fdsh_ptr", sym("fd")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("hp"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("h"),
                                sym("i64"),
                                vec![sym("and"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("hp")], 0], 255]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("h"), 0],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("+"),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_wshards"]],
                                        0
                                    ],
                                    vec![sym("shl"), vec![sym("-"), sym("h"), 1], 7]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![sym("tailcall"), "rt_acr_reactor_default_shard", sym("fd")]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_default_shard",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("ns"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_nshards"]],
                            0
                        ]
                    ],
                    vec![
                        sym("base"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_shard_base"]],
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("ns"), 0], vec![sym("=="), sym("base"), 0]],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("mask"), sym("i64"), vec![sym("-"), sym("ns"), 1]],
                        vec![sym("nfd"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("fd"), 0], 0, sym("fd")]],
                        vec![
                            sym("idx"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("ns"), sym("mask")], 0],
                                vec![sym("and"), sym("nfd"), sym("mask")],
                                vec![sym("urem"), sym("nfd"), sym("ns")]
                            ]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("+"), sym("base"), vec![sym("shl"), sym("idx"), 7]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_fdsh_ptr",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("fd"), 0], vec![sym(">="), sym("fd"), 65536]],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tbl"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_fdst"]],
                            0
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tbl"), 0], vec![sym("ret"), 0]],
                vec![sym("ret"), vec![sym("+"), vec![sym("+"), sym("tbl"), 16], vec![sym("shl"), sym("fd"), 6]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_lock_home",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("while"),
                vec![sym("=="), 1, 1],
                vec![
                    sym("let"),
                    vec![vec![sym("sp"), sym("i64"), vec![sym("call"), "rt_acr_reactor_shard_ptr", sym("fd")]]],
                    vec![sym("call-void"), "rt_spin_lock", sym("sp")],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("call"), "rt_acr_reactor_shard_ptr", sym("fd")], sym("sp")],
                        vec![sym("ret"), sym("sp")]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("sp")]
                ]
            ],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_rehome",
            vec![
                vec![sym("sp"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("hp"), sym("i64")],
                vec![sym("cell"), sym("i64")],
                vec![sym("want"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("base"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_wshards"]],
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("base"), 0],
                        vec![
                            sym(">"),
                            sym("want"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_nwshards"]],
                                0
                            ]
                        ]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 64], 0],
                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 40], 0]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("call"), "rt_acr_reactor_fdwt_ptr", sym("fd")]],
                            0
                        ],
                        0
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("stp"), sym("i64"), vec![sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]],
                        vec![
                            sym("st"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("stp")], 0]]
                        ],
                        vec![
                            sym("nsb"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("want"), 0],
                                vec![sym("call"), "rt_acr_reactor_default_shard", sym("fd")],
                                vec![sym("+"), sym("base"), vec![sym("shl"), vec![sym("-"), sym("want"), 1], 7]]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("and"), sym("st"), 128], 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("nws"),
                                    sym("i64"),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_nwshards"]],
                                        0
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("=="), sym("want"), 0], vec![sym("<="), sym("nws"), 1]],
                                vec![
                                    sym("progn"),
                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("hp")], 0, sym("want")],
                                    vec![sym("ret"), 1]
                                ]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("hp")],
                                0,
                                vec![
                                    sym("+"),
                                    vec![
                                        sym("urem"),
                                        vec![
                                            sym("xadd"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_home_rr"]],
                                            0,
                                            1
                                        ],
                                        sym("nws")
                                    ],
                                    1
                                ]
                            ],
                            vec![sym("ret"), 2]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("want"), 0],
                            vec![sym("<"), vec![sym("shr"), sym("cell"), 8], 1]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("hp")],
                                0,
                                vec![sym("+"), sym("cell"), 256]
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("held"), sym("i64"), 0]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("want"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_spin_lock", sym("nsb")],
                                vec![sym("set!"), sym("held"), 1]
                            ],
                            vec![
                                sym("let-mv"),
                                vec![vec![sym("_seen"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("nsb")], 0, 0, 1],
                                vec![sym("if"), sym("ok"), vec![sym("set!"), sym("held"), 1]]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("held"), 0], vec![sym("ret"), 0]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("ev"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                                vec![
                                    sym("g1"),
                                    sym("i64"),
                                    vec![sym("and"), vec![sym("+"), vec![sym("shr"), sym("st"), 8], 1], 16777215]
                                ],
                                vec![sym("gen"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("g1"), 0], 1, sym("g1")]],
                                vec![sym("epfd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("nsb")], 8]]
                            ],
                            vec![
                                sym("call-void"),
                                "rt_acr_reactor_pack_ev",
                                sym("ev"),
                                2147491847,
                                vec![sym("or"), vec![sym("shl"), sym("gen"), 32], vec![sym("+"), sym("fd"), 1]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("rc"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1, sym("fd"), sym("ev")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("rc"), -17],
                                    vec![
                                        sym("set!"),
                                        sym("rc"),
                                        vec![sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 3, sym("fd"), sym("ev")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("rc"), 0],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("nsb")], vec![sym("ret"), 0]]
                                ]
                            ],
                            vec![
                                sym("call"),
                                "rt_acr_sys_epoll_ctl",
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 8],
                                2,
                                sym("fd"),
                                0
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("stp")],
                                0,
                                vec![
                                    sym("trunc"),
                                    sym("i32"),
                                    vec![sym("or"), vec![sym("shl"), sym("gen"), 8], vec![sym("and"), sym("st"), 255]]
                                ]
                            ]
                        ],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("hp")], 0, sym("want")],
                        vec![sym("call-void"), "rt_spin_unlock", sym("nsb")],
                        vec![sym("ret"), 1]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_lock_route",
            vec![vec![sym("fd"), sym("i64")], vec![sym("persist"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("hp"), sym("i64"), vec![sym("call"), "rt_acr_reactor_fdsh_ptr", sym("fd")]],
                    vec![
                        sym("cw"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("persist"), 0],
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122896]],
                                0
                            ],
                            0
                        ]
                    ],
                    vec![sym("moves"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("tag"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("hp"), 0],
                                    0,
                                    vec![sym("and"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("hp")], 0], 255]
                                ]
                            ],
                            vec![
                                sym("shs"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("tag"), 0],
                                    0,
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_wshards"]],
                                        0
                                    ]
                                ]
                            ],
                            vec![
                                sym("sp"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("tag"), 0],
                                    vec![sym("call"), "rt_acr_reactor_default_shard", sym("fd")],
                                    vec![sym("+"), sym("shs"), vec![sym("shl"), vec![sym("-"), sym("tag"), 1], 7]]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_spin_lock", sym("sp")],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("cell"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("hp"), 0],
                                        0,
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("hp")], 0]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), vec![sym("and"), sym("cell"), 255], sym("tag")],
                                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 64], sym("tag")]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("=="), sym("hp"), 0],
                                            vec![sym(">="), sym("moves"), 2],
                                            vec![sym("=="), sym("persist"), 0]
                                        ],
                                        vec![sym("ret"), sym("sp")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("cw"), 0],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("workers"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("load-acq"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_workers_ptr"]],
                                                        0
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("=="), sym("tag"), 1],
                                                    vec![sym("!="), sym("workers"), 0],
                                                    vec![
                                                        sym("=="),
                                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nworkers"]], 0],
                                                        1
                                                    ],
                                                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("workers")], 176], 0],
                                                    vec![
                                                        sym("!="),
                                                        vec![sym("call"), "rt_acr_reactor_rehome", sym("sp"), sym("fd"), sym("hp"), sym("cell"), 0],
                                                        0
                                                    ]
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("set!"), sym("moves"), vec![sym("+"), sym("moves"), 1]],
                                                    vec![sym("call-void"), "rt_spin_unlock", sym("sp")],
                                                    vec![sym("continue")]
                                                ],
                                                vec![sym("ret"), sym("sp")]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("want"),
                                                sym("i64"),
                                                vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cw")], 72], 1]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("want"), sym("tag")],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("cell"), sym("tag")],
                                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("hp")], 0, sym("tag")]
                                                ],
                                                vec![sym("ret"), sym("sp")]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("rh"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_acr_reactor_rehome",
                                                        sym("sp"),
                                                        sym("fd"),
                                                        sym("hp"),
                                                        sym("cell"),
                                                        sym("want")
                                                    ]
                                                ]
                                            ],
                                            vec![sym("if"), vec![sym("=="), sym("rh"), 0], vec![sym("ret"), sym("sp")]],
                                            vec![
                                                sym("set!"),
                                                sym("moves"),
                                                vec![sym("if"), vec![sym("=="), sym("rh"), 2], 2, vec![sym("+"), sym("moves"), 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_spin_unlock", sym("sp")]
                    ]
                ]
            ],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_pack_ev",
            vec![
                vec![sym("ev_ptr"), sym("i64")],
                vec![sym("ev_mask"), sym("i64")],
                vec![sym("data_val"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("store"),
                sym("i32"),
                vec![sym("i64->ptr"), sym("ev_ptr")],
                0,
                vec![sym("trunc"), sym("i32"), sym("ev_mask")]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("arch-id")], 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ev_ptr")], 4, sym("data_val")],
                vec![
                    sym("progn"),
                    vec![
                        sym("store"),
                        sym("i32"),
                        vec![sym("i64->ptr"), sym("ev_ptr")],
                        4,
                        vec![sym("trunc"), sym("i32"), 0]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ev_ptr")], 8, sym("data_val")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_fdwt_ptr",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("fd"), 0], vec![sym(">="), sym("fd"), 65536]],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tbl"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_fdst"]],
                            0
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tbl"), 0], vec![sym("ret"), 0]],
                vec![sym("ret"), vec![sym("+"), vec![sym("+"), sym("tbl"), 8], vec![sym("shl"), sym("fd"), 6]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_heap_place",
            vec![
                vec![sym("hp"), sym("i64")],
                vec![sym("i"), sym("i64")],
                vec![sym("dl"), sym("i64")],
                vec![sym("w"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("e"), sym("i64"), vec![sym("+"), sym("hp"), vec![sym("shl"), sym("i"), 4]]]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 0, sym("dl")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("e")], 8, sym("w")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 88, vec![sym("+"), sym("i"), 1]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_heap_up",
            vec![
                vec![sym("hp"), sym("i64")],
                vec![sym("i0"), sym("i64")],
                vec![sym("dl"), sym("i64")],
                vec![sym("w"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("i"), sym("i64"), sym("i0")]],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("i"), 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("p"), sym("i64"), vec![sym("shr"), vec![sym("-"), sym("i"), 1], 1]],
                            vec![sym("pe"), sym("i64"), vec![sym("+"), sym("hp"), vec![sym("shl"), sym("p"), 4]]],
                            vec![sym("pdl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pe")], 0]]
                        ],
                        vec![sym("if"), vec![sym("<="), sym("pdl"), sym("dl")], vec![sym("break")]],
                        vec![
                            sym("call-void"),
                            "rt_acr_reactor_heap_place",
                            sym("hp"),
                            sym("i"),
                            sym("pdl"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pe")], 8]
                        ],
                        vec![sym("set!"), sym("i"), sym("p")]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_reactor_heap_place", sym("hp"), sym("i"), sym("dl"), sym("w")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_heap_down",
            vec![
                vec![sym("hp"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("i0"), sym("i64")],
                vec![sym("dl"), sym("i64")],
                vec![sym("w"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("i"), sym("i64"), sym("i0")]],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let"),
                        vec![vec![sym("c"), sym("i64"), vec![sym("+"), vec![sym("shl"), sym("i"), 1], 1]]],
                        vec![sym("if"), vec![sym(">="), sym("c"), sym("n")], vec![sym("break")]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("cdl"),
                                    sym("i64"),
                                    vec![
                                        sym("load"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("hp"), vec![sym("shl"), sym("c"), 4]]],
                                        0
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("+"), sym("c"), 1], sym("n")],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("rdl"),
                                            sym("i64"),
                                            vec![
                                                sym("load"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("hp"), vec![sym("shl"), vec![sym("+"), sym("c"), 1], 4]]],
                                                0
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("rdl"), sym("cdl")],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 1]],
                                            vec![sym("set!"), sym("cdl"), sym("rdl")]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym("<="), sym("dl"), sym("cdl")], vec![sym("break")]],
                            vec![
                                sym("call-void"),
                                "rt_acr_reactor_heap_place",
                                sym("hp"),
                                sym("i"),
                                sym("cdl"),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("hp"), vec![sym("shl"), sym("c"), 4]]],
                                    8
                                ]
                            ],
                            vec![sym("set!"), sym("i"), sym("c")]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_reactor_heap_place", sym("hp"), sym("i"), sym("dl"), sym("w")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_heap_push",
            vec![vec![sym("sb"), sym("i64")], vec![sym("w"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 104]],
                    vec![sym("cap"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 112]],
                    vec![sym("hp"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 96]]
                ],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("n"), sym("cap")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("ncap"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("=="), sym("cap"), 0], 256, vec![sym("shl"), sym("cap"), 1]]
                            ]
                        ],
                        vec![sym("if"), vec![sym(">"), sym("ncap"), 268435456], vec![sym("ret"), -12]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("nb"),
                                    sym("i64"),
                                    vec![sym("sys"), sym("mmap"), 0, vec![sym("shl"), sym("ncap"), 4], 3, 34, -1, 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<="), sym("nb"), 0], vec![sym("u>"), sym("nb"), -4096]],
                                vec![sym("ret"), -12]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("n"), 0],
                                vec![
                                    sym("memcpy"),
                                    vec![sym("i64->ptr"), sym("nb")],
                                    vec![sym("i64->ptr"), sym("hp")],
                                    vec![sym("shl"), sym("n"), 4]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("hp"), 0],
                                vec![sym("sys-void"), sym("munmap"), sym("hp"), vec![sym("shl"), sym("cap"), 4]]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 96, sym("nb")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 112, sym("ncap")],
                            vec![sym("set!"), sym("hp"), sym("nb")]
                        ]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 104, vec![sym("+"), sym("n"), 1]],
                vec![
                    sym("call-void"),
                    "rt_acr_reactor_heap_up",
                    sym("hp"),
                    sym("n"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 32],
                    sym("w")
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_heap_remove",
            vec![vec![sym("sb"), sym("i64")], vec![sym("w"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("hi"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 88]],
                    vec![sym("cnt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 104]],
                    vec![sym("hp"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 96]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 88, 0],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<="), sym("hi"), 0], vec![sym(">"), sym("hi"), sym("cnt")]],
                    vec![sym("ret")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("hp"), vec![sym("shl"), vec![sym("-"), sym("hi"), 1], 4]]],
                            8
                        ],
                        sym("w")
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("i"), sym("i64"), vec![sym("-"), sym("hi"), 1]],
                        vec![sym("n"), sym("i64"), vec![sym("-"), sym("cnt"), 1]]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 104, sym("n")],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("n"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("hint"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 64], 0],
                                        32,
                                        40
                                    ]
                                ]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("sb"), sym("hint")]],
                                0,
                                0
                            ]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("i"), sym("n")], vec![sym("ret")]],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("le"), sym("i64"), vec![sym("+"), sym("hp"), vec![sym("shl"), sym("n"), 4]]],
                            vec![sym("ldl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("le")], 0]],
                            vec![sym("lw"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("le")], 8]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("i"), 0],
                                vec![
                                    sym("<"),
                                    sym("ldl"),
                                    vec![
                                        sym("load"),
                                        sym("i64"),
                                        vec![
                                            sym("i64->ptr"),
                                            vec![sym("+"), sym("hp"), vec![sym("shl"), vec![sym("shr"), vec![sym("-"), sym("i"), 1], 1], 4]]
                                        ],
                                        0
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_acr_reactor_heap_up", sym("hp"), sym("i"), sym("ldl"), sym("lw")],
                            vec![
                                sym("call-void"),
                                "rt_acr_reactor_heap_down",
                                sym("hp"),
                                sym("n"),
                                sym("i"),
                                sym("ldl"),
                                sym("lw")
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_link_locked",
            vec![vec![sym("whd"), sym("i64")], vec![sym("w"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("old_hd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("whd")], 0]]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0, sym("old_hd")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8, 0],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("old_hd"), 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("old_hd")], 8, sym("w")]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("whd")], 0, sym("w")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 120, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 128, 0],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("wp"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_reactor_fdwt_ptr",
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("wp"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("fh"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wp")], 0]]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 120, sym("fh")],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("fh"), 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fh")], 128, sym("w")]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wp")], 0, sym("w")]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sb"), sym("i64"), vec![sym("-"), sym("whd"), 24]],
                    vec![sym("owner"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 64]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("owner"), 0],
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
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("cw"), 0],
                                vec![
                                    sym("=="),
                                    vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cw")], 72], 1],
                                    sym("owner")
                                ]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("sb")],
                                32,
                                vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 32], 1]
                            ],
                            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 32, 1]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_unlink_locked",
            vec![vec![sym("whd"), sym("i64")], vec![sym("w"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 88], 0],
                vec![sym("call-void"), "rt_acr_reactor_heap_remove", vec![sym("-"), sym("whd"), 24], sym("w")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0]],
                    vec![sym("prv"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8]],
                    vec![
                        sym("wp"),
                        sym("i64"),
                        vec![
                            sym("call"),
                            "rt_acr_reactor_fdwt_ptr",
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("prv"), 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("prv")], 0, sym("nxt")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("whd")], 0, sym("nxt")]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("nxt"), 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("nxt")], 8, sym("prv")]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("wp"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("fn"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 120]],
                            vec![sym("fp"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 128]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("fp"), 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fp")], 120, sym("fn")],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wp")], 0], sym("w")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wp")], 0, sym("fn")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("fn"), 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fn")], 128, sym("fp")]
                        ]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 8, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 120, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 128, 0]
            ],
            vec![
                sym("let"),
                vec![vec![sym("sb"), sym("i64"), vec![sym("-"), sym("whd"), 24]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 64], 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("remaining"),
                                sym("i64"),
                                vec![sym("-"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 32], 1]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("remaining"), 0],
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 80, 0]
                        ],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 32, sym("remaining")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_fd_iter",
            vec![vec![sym("whd"), sym("i64")], vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("wp"), sym("i64"), vec![sym("call"), "rt_acr_reactor_fdwt_ptr", sym("fd")]]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("wp"), 0],
                    vec![sym("ret"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("whd")], 0], 0]
                ],
                vec![sym("ret"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wp")], 0], 120]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_rearm_or_del_locked",
            vec![vec![sym("whd"), sym("i64")], vec![sym("epfd"), sym("i64")], vec![sym("fd"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let-mv"),
                vec![vec![sym("c0"), sym("i64")], vec![sym("noff"), sym("i64")]],
                vec![sym("call"), "rt_acr_reactor_fd_iter", sym("whd"), sym("fd")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("cur"), sym("i64"), sym("c0")],
                        vec![sym("mask"), sym("i64"), 0],
                        vec![sym("rep"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16], sym("fd")],
                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 112], 0]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("set!"),
                                    sym("mask"),
                                    vec![sym("or"), sym("mask"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("rep"), 0], vec![sym("set!"), sym("rep"), sym("cur")]]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("cur"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), sym("noff")]], 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("rep"), 0],
                        vec![sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 2, sym("fd"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("ev_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]],
                            vec![
                                sym("call-void"),
                                "rt_acr_reactor_pack_ev",
                                sym("ev_i"),
                                vec![sym("or"), sym("mask"), 1073741824],
                                vec![
                                    sym("or"),
                                    vec![sym("shl"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("rep")], 136], 32],
                                    vec![sym("+"), sym("fd"), 1]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("rc"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 3, sym("fd"), sym("ev_i")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("rc"), -2],
                                    vec![sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1, sym("fd"), sym("ev_i")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_fdst_ptr",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("fd"), 0], vec![sym(">="), sym("fd"), 65536]],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tbl"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_fdst"]],
                            0
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tbl"), 0], vec![sym("ret"), 0]],
                vec![sym("ret"), vec![sym("+"), sym("tbl"), vec![sym("shl"), sym("fd"), 6]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_fdep_ptr",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("fd"), 0], vec![sym(">="), sym("fd"), 65536]],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tbl"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_fdst"]],
                            0
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tbl"), 0], vec![sym("ret"), 0]],
                vec![sym("ret"), vec![sym("+"), vec![sym("+"), sym("tbl"), 4], vec![sym("shl"), sym("fd"), 6]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_fd_et_locked",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("sp"), sym("i64"), vec![sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]]],
                vec![sym("if"), vec![sym("=="), sym("sp"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("sp")], 0]],
                                128
                            ],
                            0
                        ],
                        1,
                        0
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_wake_list",
            vec![vec![sym("wake_head"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("cur"), sym("i64"), sym("wake_head")]],
                vec![
                    sym("while"),
                    vec![sym("!="), sym("cur"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]],
                            vec![sym("act"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 40]]
                        ],
                        vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 208, 1],
                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 56, 1],
                        vec![sym("call-void"), "rt_acr_wake_from_io", sym("act")],
                        vec![sym("call-void"), "rt_acr_desc_release", sym("act")],
                        vec![sym("set!"), sym("cur"), sym("nxt")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_timeout_ns",
            vec![vec![sym("dl"), sym("i64")], vec![sym("now"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("dl"), 0], vec![sym("ret"), -1]],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("now"), 0], vec![sym("<="), sym("dl"), sym("now")]],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![vec![sym("d"), sym("i64"), vec![sym("-"), sym("dl"), sym("now")]]],
                vec![sym("ret"), vec![sym("if"), vec![sym(">="), sym("d"), 1000000000], 1000000000, sym("d")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_epoll_wait",
            vec![
                vec![sym("epfd"), sym("i64")],
                vec![sym("buf"), sym("i64")],
                vec![sym("ns"), sym("i64")],
                vec![sym("ts"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("<="), sym("ns"), 0],
                vec![sym("tailcall"), "rt_acr_sys_epoll_pwait", sym("epfd"), sym("buf"), 64, sym("ns"), 0, 8]
            ],
            vec![
                sym("let"),
                vec![vec![sym("disabled"), sym("i64"), vec![sym("sym-addr"), "acr_reactor_no_pwait2"]]],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("disabled")], 0], 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("sec"), sym("i64"), vec![sym("if"), vec![sym(">="), sym("ns"), 1000000000], 1, 0]]],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 0, sym("sec")],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("ts")],
                            8,
                            vec![sym("-"), sym("ns"), vec![sym("*"), sym("sec"), 1000000000]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![sym("call"), "rt_acr_sys_epoll_pwait2", sym("epfd"), sym("buf"), 64, sym("ts"), 0, 8]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("rc"), -38],
                                    vec![sym("!="), sym("rc"), -1],
                                    vec![sym("!="), sym("rc"), -13]
                                ],
                                vec![sym("ret"), sym("rc")]
                            ],
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("disabled")], 0, 1]
                        ]
                    ]
                ]
            ],
            vec![
                sym("tailcall"),
                "rt_acr_sys_epoll_pwait",
                sym("epfd"),
                sym("buf"),
                64,
                vec![sym("sdiv"), vec![sym("+"), sym("ns"), 999999], 1000000],
                0,
                8
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_poll_shard_ex",
            vec![
                vec![sym("w"), sym("i64")],
                vec![sym("sid"), sym("i64")],
                vec![sym("blocking"), sym("i64")],
                vec![sym("timer_dl"), sym("i64")],
                vec![sym("take_first"), sym("i64")],
                vec![sym("out_act"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("shs"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_wshards"]],
                            0
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("shs"), 0], vec![sym("ret")]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("nsh"),
                            sym("i64"),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_nwshards"]],
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("sid"), 0], vec![sym(">="), sym("sid"), sym("nsh")]],
                        vec![sym("ret")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("sh"), sym("i64"), vec![sym("+"), sym("shs"), vec![sym("shl"), sym("sid"), 7]]]],
                        vec![
                            sym("if"),
                            vec![sym("<="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 32], 0],
                            vec![sym("ret")]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("held"), sym("i64"), 0]],
                            vec![
                                sym("while"),
                                vec![sym("=="), sym("held"), 0],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("_old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                    vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 88, 0, 1],
                                    vec![
                                        sym("if"),
                                        sym("ok"),
                                        vec![sym("set!"), sym("held"), 1],
                                        vec![sym("if"), vec![sym("=="), sym("blocking"), 0], vec![sym("ret")], vec![sym("spin-hint")]]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("first_act"), sym("i64"), 0],
                                vec![
                                    sym("ndl"),
                                    sym("i64"),
                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 40]
                                ],
                                vec![
                                    sym("now"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("!="), sym("ndl"), 0],
                                            vec![sym("and"), vec![sym("!="), sym("blocking"), 0], vec![sym(">"), sym("timer_dl"), 0]]
                                        ],
                                        vec![sym("call"), "rt_w1s_now_ns"],
                                        0
                                    ]
                                ],
                                vec![sym("ns"), sym("i64"), 0],
                                vec![sym("do_wait"), sym("i64"), 1]
                            ],
                            vec![
                                sym("while"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("ndl"), 0],
                                    vec![sym("or"), vec![sym("<"), sym("now"), 0], vec![sym(">="), sym("now"), sym("ndl")]]
                                ],
                                vec![sym("call-void"), "rt_spin_lock", sym("sh")],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("next"), sym("i64")], vec![sym("wake"), sym("i64")]],
                                    vec![
                                        sym("call"),
                                        "rt_acr_reactor_expire_locked",
                                        sym("sh"),
                                        vec![sym("if"), vec![sym("<"), sym("now"), 0], 9223372036854775807, sym("now")],
                                        0
                                    ],
                                    vec![sym("call-void"), "rt_spin_unlock", sym("sh")],
                                    vec![sym("set!"), sym("ndl"), sym("next")],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("wake"), 0],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("first"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_acr_wake_batch_on_worker",
                                                        sym("w"),
                                                        sym("wake"),
                                                        vec![sym("if"), vec![sym("=="), sym("first_act"), 0], sym("take_first"), 0]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("if"), vec![sym("!="), sym("first"), 0], vec![sym("set!"), sym("first_act"), sym("first")]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("first_act"), 0],
                                    vec![sym("!="), sym("do_wait"), 0],
                                    vec![sym("!="), sym("blocking"), 0]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("early"),
                                            sym("i64"),
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym(">"), sym("timer_dl"), 0],
                                                    vec![sym("or"), vec![sym("=="), sym("ndl"), 0], vec![sym("<"), sym("timer_dl"), sym("ndl")]]
                                                ],
                                                sym("timer_dl"),
                                                sym("ndl")
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("ns"),
                                        vec![sym("call"), "rt_acr_reactor_timeout_ns", sym("early"), sym("now")]
                                    ],
                                    vec![
                                        sym("xchg"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("sh")],
                                        72,
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("ns"), 0],
                                            0,
                                            vec![
                                                sym("+"),
                                                sym("now"),
                                                vec![sym("*"), vec![sym("sdiv"), vec![sym("+"), sym("ns"), 999999], 1000000], 1000000]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("ndl2"),
                                                sym("i64"),
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 40]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), sym("ndl2"), 0],
                                                vec![sym("or"), vec![sym("=="), sym("early"), 0], vec![sym("<"), sym("ndl2"), sym("early")]]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("now"), 0],
                                                    vec![sym("set!"), sym("now"), vec![sym("call"), "rt_w1s_now_ns"]]
                                                ],
                                                vec![
                                                    sym("set!"),
                                                    sym("ns"),
                                                    vec![sym("call"), "rt_acr_reactor_timeout_ns", sym("ndl2"), sym("now")]
                                                ],
                                                vec![
                                                    sym("xchg"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("sh")],
                                                    72,
                                                    vec![
                                                        sym("+"),
                                                        sym("now"),
                                                        vec![sym("*"), vec![sym("sdiv"), vec![sym("+"), sym("ns"), 999999], 1000000], 1000000]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 176], 2],
                                        vec![sym("set!"), sym("do_wait"), 0]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("=="), sym("first_act"), 0], vec![sym("!="), sym("do_wait"), 0]],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("ev_buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 1024]]],
                                        vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                                        vec![
                                            sym("n"),
                                            sym("i64"),
                                            vec![
                                                sym("call"),
                                                "rt_acr_reactor_epoll_wait",
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 8],
                                                sym("ev_buf"),
                                                sym("ns"),
                                                sym("ts")
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("n"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_spin_lock", sym("sh")],
                                            vec![
                                                sym("let-mv"),
                                                vec![vec![sym("wake"), sym("i64")], vec![sym("info"), sym("i64")]],
                                                vec![sym("call"), "rt_acr_reactor_dispatch_locked", sym("sh"), sym("ev_buf"), sym("n"), 0],
                                                vec![sym("call-void"), "rt_spin_unlock", sym("sh")],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("!="), vec![sym("and"), sym("info"), 1], 0],
                                                        vec![sym("=="), sym("sid"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72]]
                                                    ],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![sym("buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                                                            vec![sym("evfd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 16]]
                                                        ],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("read"), sym("evfd"), sym("buf"), 8]]],
                                                            vec![
                                                                sym("while"),
                                                                vec![sym("=="), sym("rc"), -4],
                                                                vec![sym("set!"), sym("rc"), vec![sym("sys"), sym("read"), sym("evfd"), sym("buf"), 8]]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("wake"), 0],
                                                    vec![
                                                        sym("set!"),
                                                        sym("first_act"),
                                                        vec![sym("call"), "rt_acr_wake_batch_on_worker", sym("w"), sym("wake"), sym("take_first")]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("blocking"), 0],
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 72, 0]
                            ],
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 88, 0],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("out_act"), 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("out_act")], 0, sym("first_act")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_poll_shard",
            vec![
                vec![sym("w"), sym("i64")],
                vec![sym("blocking"), sym("i64")],
                vec![sym("timer_dl"), sym("i64")],
                vec![sym("take_first"), sym("i64")],
                vec![sym("out_act"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_acr_reactor_poll_shard_ex",
                sym("w"),
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72],
                sym("blocking"),
                sym("timer_dl"),
                sym("take_first"),
                sym("out_act")
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_peer_stalled",
            vec![vec![sym("w"), sym("i64")], vec![sym("sid"), sym("i64")], vec![sym("own"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("snap"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48], 125440],
                            vec![sym("shl"), vec![sym("and"), sym("sid"), 63], 4]
                        ]
                    ],
                    vec![
                        sym("tk"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("own")], 144]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("tk"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("snap")], 0]],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("snap")], 0, sym("tk")],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("snap")], 8, 0],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]],
                        vec![sym("t0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("snap")], 8]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("t0"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("snap")],
                                8,
                                vec![sym("if"), vec![sym("<="), sym("now"), 0], 1, sym("now")]
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("<"), sym("now"), sym("t0")],
                                vec![sym(">="), vec![sym("-"), sym("now"), sym("t0")], 200000]
                            ],
                            1,
                            0
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_steal_poll_peers",
            vec![
                vec![sym("w"), sym("i64")],
                vec![sym("take_first"), sym("i64")],
                vec![sym("out_act"), sym("i64")],
                vec![sym("out_dl"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("shs"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_wshards"]],
                            0
                        ]
                    ],
                    vec![
                        sym("nsh"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_nwshards"]],
                            0
                        ]
                    ],
                    vec![
                        sym("warr"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_workers_ptr"]],
                            0
                        ]
                    ],
                    vec![
                        sym("nw"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nworkers"]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("shs"), 0],
                        vec![sym("<="), sym("nsh"), 1],
                        vec![sym("=="), sym("warr"), 0],
                        vec![sym("<="), sym("nw"), 1]
                    ],
                    vec![sym("ret")]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("wid"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72]],
                        vec![
                            sym("lim"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("<"), sym("nsh"), sym("nw")], sym("nsh"), sym("nw")]
                        ],
                        vec![sym("now_p"), sym("i64"), 0],
                        vec![sym("sid"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("sid"), sym("lim")],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("sid"), sym("wid")],
                            vec![
                                sym("let"),
                                vec![vec![sym("sh"), sym("i64"), vec![sym("+"), sym("shs"), vec![sym("shl"), sym("sid"), 7]]]],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 32], 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("own"), sym("i64"), vec![sym("+"), sym("warr"), vec![sym("*"), sym("sid"), 192]]]],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("own")], 176], 2],
                                                vec![
                                                    sym("!="),
                                                    vec![sym("call"), "rt_acr_reactor_peer_stalled", sym("w"), sym("sid"), sym("own")],
                                                    0
                                                ]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("call-void"),
                                                    "rt_acr_reactor_poll_shard_ex",
                                                    sym("w"),
                                                    sym("sid"),
                                                    0,
                                                    0,
                                                    sym("take_first"),
                                                    sym("out_act")
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("!="), sym("out_act"), 0],
                                                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("out_act")], 0], 0]
                                                    ],
                                                    vec![sym("ret")]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), sym("out_dl"), 0],
                                                vec![sym(">"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 32], 0],
                                                vec![
                                                    sym("or"),
                                                    vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("own")], 176], 2],
                                                    vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 80], 0]
                                                ]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("now_p"), 0],
                                                    vec![sym("set!"), sym("now_p"), vec![sym("call"), "rt_w1s_now_ns"]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">"), sym("now_p"), 0],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![
                                                                sym("sdl"),
                                                                sym("i64"),
                                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sh")], 40]
                                                            ],
                                                            vec![sym("cap_dl"), sym("i64"), vec![sym("+"), sym("now_p"), 2000000]],
                                                            vec![
                                                                sym("want"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("if"),
                                                                    vec![
                                                                        sym("and"),
                                                                        vec![sym(">"), sym("sdl"), sym("now_p")],
                                                                        vec![sym("<"), sym("sdl"), sym("cap_dl")]
                                                                    ],
                                                                    sym("sdl"),
                                                                    sym("cap_dl")
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("cur_d"),
                                                                sym("i64"),
                                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("out_dl")], 0]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("or"), vec![sym("=="), sym("cur_d"), 0], vec![sym("<"), sym("want"), sym("cur_d")]],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("out_dl")], 0, sym("want")]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("sid"), vec![sym("+"), sym("sid"), 1]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_del_fd",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_inited"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sp"), sym("i64"), vec![sym("call"), "rt_acr_reactor_lock_home", sym("fd")]],
                    vec![
                        sym("epfd"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 8]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("rlk"), sym("i64"), sym("sp")],
                        vec![sym("whd"), sym("i64"), vec![sym("+"), sym("sp"), 24]],
                        vec![sym("wake_head"), sym("i64"), 0]
                    ],
                    vec![sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 2, sym("fd"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("sp"), sym("i64"), vec![sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("sp"), 0],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("sp")],
                                0,
                                vec![
                                    sym("trunc"),
                                    sym("i32"),
                                    vec![
                                        sym("and"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("sp")], 0]],
                                        -256
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("c0"), sym("i64")], vec![sym("noff"), sym("i64")]],
                        vec![sym("call"), "rt_acr_reactor_fd_iter", sym("whd"), sym("fd")],
                        vec![
                            sym("let"),
                            vec![vec![sym("cur"), sym("i64"), sym("c0")]],
                            vec![
                                sym("while"),
                                vec![sym("!="), sym("cur"), 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("nxt"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), sym("noff")]], 0]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16], sym("fd")],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("cur")],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 112], 0],
                                                vec![sym("call-void"), "rt_acr_uring_cancel_locked", sym("sp"), sym("cur"), -9],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 48, -9],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, sym("wake_head")],
                                                    vec![sym("set!"), sym("wake_head"), sym("cur")]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("cur"), sym("nxt")]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("hp"), sym("i64"), vec![sym("call"), "rt_acr_reactor_fdsh_ptr", sym("fd")]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("hp"), 0],
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("hp")], 0, 0]
                        ]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("rlk")],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("wake_head"), 0],
                        vec![sym("call-void"), "rt_acr_reactor_wake_list", sym("wake_head")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_cancel_where",
            vec![vec![sym("off"), sym("i64")], vec![sym("key"), sym("i64")], vec![sym("res"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_inited"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("ns"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_nshards"]],
                            0
                        ]
                    ],
                    vec![
                        sym("base"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_shard_base"]],
                            0
                        ]
                    ],
                    vec![sym("si"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym(">"), sym("ns"), 0], vec![sym("!="), sym("base"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("si"), sym("ns")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("sb"), sym("i64"), vec![sym("+"), sym("base"), vec![sym("shl"), sym("si"), 7]]],
                                vec![sym("rlk"), sym("i64"), sym("sb")],
                                vec![
                                    sym("epfd"),
                                    sym("i64"),
                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 8]
                                ],
                                vec![sym("whd"), sym("i64"), vec![sym("+"), sym("sb"), 24]],
                                vec![sym("wake_head"), sym("i64"), 0]
                            ],
                            vec![sym("call-void"), "rt_spin_lock", sym("rlk")],
                            vec![
                                sym("let"),
                                vec![vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("whd")], 0]]],
                                vec![
                                    sym("while"),
                                    vec![sym("!="), sym("cur"), 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![
                                                    sym("=="),
                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), sym("off")]], 0],
                                                    sym("key")
                                                ],
                                                vec![
                                                    sym("and"),
                                                    vec![sym("=="), sym("off"), 64],
                                                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 80], sym("key")]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("wfd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 16]]],
                                                vec![sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("cur")],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 112], 0],
                                                    vec![sym("call-void"), "rt_acr_uring_cancel_locked", sym("sb"), sym("cur"), sym("res")],
                                                    vec![
                                                        sym("progn"),
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), vec![sym("call"), "rt_acr_reactor_fd_et_locked", sym("wfd")], 0],
                                                            vec![sym("call-void"), "rt_acr_reactor_rearm_or_del_locked", sym("whd"), sym("epfd"), sym("wfd")]
                                                        ],
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 48, sym("res")],
                                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, sym("wake_head")],
                                                        vec![sym("set!"), sym("wake_head"), sym("cur")]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![sym("set!"), sym("cur"), sym("nxt")]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_spin_unlock", sym("rlk")],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("wake_head"), 0],
                                vec![sym("call-void"), "rt_acr_reactor_wake_list", sym("wake_head")]
                            ]
                        ],
                        vec![sym("set!"), sym("si"), vec![sym("+"), sym("si"), 1]]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("wshs"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_wshards"]],
                            0
                        ]
                    ],
                    vec![
                        sym("nwsh"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_nwshards"]],
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("wshs"), 0], vec![sym(">"), sym("nwsh"), 0]],
                    vec![
                        sym("let"),
                        vec![vec![sym("ws"), sym("i64"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("ws"), sym("nwsh")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("sh"), sym("i64"), vec![sym("+"), sym("wshs"), vec![sym("shl"), sym("ws"), 7]]],
                                    vec![sym("wh2"), sym("i64"), 0]
                                ],
                                vec![sym("call-void"), "rt_spin_lock", sym("sh")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("swhd"), sym("i64"), vec![sym("+"), sym("sh"), 24]],
                                        vec![sym("cur"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("swhd")], 0]]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym("!="), sym("cur"), 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0]]],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("or"),
                                                    vec![
                                                        sym("=="),
                                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("cur"), sym("off")]], 0],
                                                        sym("key")
                                                    ],
                                                    vec![
                                                        sym("and"),
                                                        vec![sym("=="), sym("off"), 64],
                                                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 80], sym("key")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("call-void"), "rt_acr_reactor_unlink_locked", sym("swhd"), sym("cur")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 48, sym("res")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, sym("wh2")],
                                                    vec![sym("set!"), sym("wh2"), sym("cur")]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("cur"), sym("nxt")]
                                        ]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_spin_unlock", sym("sh")],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("wh2"), 0],
                                    vec![sym("call-void"), "rt_acr_reactor_wake_list", sym("wh2")]
                                ]
                            ],
                            vec![sym("set!"), sym("ws"), vec![sym("+"), sym("ws"), 1]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_cancel_key",
            vec![vec![sym("close_key"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("!="), sym("close_key"), 0],
                vec![sym("call-void"), "rt_acr_reactor_cancel_where", 64, sym("close_key"), -9]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_cancel_key_fd",
            vec![vec![sym("close_key"), sym("i64")], vec![sym("fd"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("close_key"), 0], vec![sym("ret")]],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_inited"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![vec![sym("wp"), sym("i64"), vec![sym("call"), "rt_acr_reactor_fdwt_ptr", sym("fd")]]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("wp"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_reactor_cancel_where", 64, sym("close_key"), -9],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("sp"), sym("i64"), vec![sym("call"), "rt_acr_reactor_lock_home", sym("fd")]],
                        vec![sym("rlk"), sym("i64"), sym("sp")],
                        vec![
                            sym("epfd"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 8]
                        ],
                        vec![sym("whd"), sym("i64"), vec![sym("+"), sym("sp"), 24]],
                        vec![sym("wake_head"), sym("i64"), 0],
                        vec![sym("hit"), sym("i64"), 0],
                        vec![sym("cur"), sym("i64"), 0]
                    ],
                    vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wp")], 0]],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("nxt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 120]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![
                                        sym("=="),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 64],
                                        sym("close_key")
                                    ],
                                    vec![
                                        sym("=="),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 80],
                                        sym("close_key")
                                    ]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("cur")],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 112], 0],
                                        vec![sym("call-void"), "rt_acr_uring_cancel_locked", sym("sp"), sym("cur"), -9],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 48, -9],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0, sym("wake_head")],
                                            vec![sym("set!"), sym("wake_head"), sym("cur")],
                                            vec![sym("set!"), sym("hit"), 1]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("cur"), sym("nxt")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("hit"), 0],
                            vec![sym("=="), vec![sym("call"), "rt_acr_reactor_fd_et_locked", sym("fd")], 0]
                        ],
                        vec![sym("call-void"), "rt_acr_reactor_rearm_or_del_locked", sym("whd"), sym("epfd"), sym("fd")]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("rlk")],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("wake_head"), 0],
                        vec![sym("call-void"), "rt_acr_reactor_wake_list", sym("wake_head")]
                    ],
                    vec![sym("fence")],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_k2n"]],
                                0
                            ],
                            0
                        ],
                        vec![sym("call-void"), "rt_acr_reactor_cancel_where", 64, sym("close_key"), -9]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_cancel_actor",
            vec![vec![sym("act"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("!="), sym("act"), 0],
                vec![sym("call-void"), "rt_acr_reactor_cancel_where", 40, sym("act"), -4]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_expire",
            vec![vec![sym("sb"), sym("i64")], vec![sym("now"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("while"),
                vec![sym("=="), 1, 1],
                vec![sym("call-void"), "rt_spin_lock", sym("sb")],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("next"), sym("i64")], vec![sym("wake"), sym("i64")]],
                    vec![sym("call"), "rt_acr_reactor_expire_locked", sym("sb"), sym("now"), 0],
                    vec![sym("call-void"), "rt_spin_unlock", sym("sb")],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("wake"), 0],
                        vec![sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("next"), 0], vec![sym(">"), sym("next"), sym("now")]],
                        vec![sym("ret"), sym("next")]
                    ]
                ]
            ],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_dispatch_locked",
            vec![
                vec![sym("sb"), sym("i64")],
                vec![sym("ev_buf"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("wake0"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("epfd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 8]],
                    vec![sym("whd"), sym("i64"), vec![sym("+"), sym("sb"), 24]],
                    vec![sym("stride"), sym("i64"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], 12, 16]],
                    vec![sym("data_off"), sym("i64"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], 4, 8]],
                    vec![
                        sym("tbl"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_fdst"]],
                            0
                        ]
                    ],
                    vec![sym("owner"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 64]],
                    vec![sym("w_ready"), sym("i64"), sym("wake0")],
                    vec![sym("drain"), sym("i64"), 0],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ep"), sym("i64"), vec![sym("+"), sym("ev_buf"), vec![sym("*"), sym("i"), sym("stride")]]],
                            vec![
                                sym("rev"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("ep")], 0]],
                                    4294967295
                                ]
                            ],
                            vec![
                                sym("dat"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], sym("data_off")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("dat"), 0],
                            vec![sym("set!"), sym("drain"), 1],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("wfd"), sym("i64"), vec![sym("-"), vec![sym("and"), sym("dat"), 4294967295], 1]],
                                    vec![
                                        sym("slot"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("u<"), sym("wfd"), 65536],
                                            vec![sym("+"), sym("tbl"), vec![sym("shl"), sym("wfd"), 6]],
                                            0
                                        ]
                                    ],
                                    vec![
                                        sym("tag"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("slot"), 0],
                                            0,
                                            vec![sym("and"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 16], 255]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym(">"), sym("dat"), 0],
                                        vec![sym(">="), sym("wfd"), 0],
                                        vec![sym("=="), sym("tag"), sym("owner")]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("egen"), sym("i64"), vec![sym("shr"), sym("dat"), 32]],
                                            vec![sym("sp"), sym("i64"), sym("slot")],
                                            vec![
                                                sym("st"),
                                                sym("i64"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("sp"), 0],
                                                    0,
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("sp")], 0]]
                                                ]
                                            ],
                                            vec![sym("et"), sym("i64"), vec![sym("and"), sym("st"), 128]],
                                            vec![sym("taken"), sym("i64"), 0]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("et"), 0],
                                                vec![sym("=="), sym("egen"), vec![sym("shr"), sym("st"), 8]],
                                                vec![sym(">="), sym("egen"), 1073741824]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("c2"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), sym("slot"), 0],
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("whd")], 0],
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("slot")], 8]
                                                        ]
                                                    ],
                                                    vec![sym("noff"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("slot"), 0], 0, 120]]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("matched"), sym("i64"), 0]],
                                                    vec![
                                                        sym("while"),
                                                        vec![sym("!="), sym("c2"), 0],
                                                        vec![
                                                            sym("let"),
                                                            vec![
                                                                vec![
                                                                    sym("n2"),
                                                                    sym("i64"),
                                                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("c2"), sym("noff")]], 0]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![
                                                                    sym("and"),
                                                                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c2")], 16], sym("wfd")],
                                                                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c2")], 112], 0],
                                                                    vec![
                                                                        sym("or"),
                                                                        vec![sym("!="), sym("et"), 0],
                                                                        vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c2")], 136], sym("egen")]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("let"),
                                                                    vec![vec![sym("em"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("c2")], 24]]],
                                                                    vec![sym("set!"), sym("matched"), 1],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![
                                                                            sym("or"),
                                                                            vec![sym("!="), vec![sym("and"), sym("em"), sym("rev")], 0],
                                                                            vec![sym("!="), vec![sym("and"), sym("rev"), 8216], 0]
                                                                        ],
                                                                        vec![
                                                                            sym("progn"),
                                                                            vec![sym("set!"), sym("taken"), vec![sym("or"), sym("taken"), sym("em")]],
                                                                            vec![sym("call-void"), "rt_acr_reactor_unlink_locked", sym("whd"), sym("c2")],
                                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("c2")], 48, sym("rev")],
                                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("c2")], 0, sym("w_ready")],
                                                                            vec![sym("set!"), sym("w_ready"), sym("c2")]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![sym("set!"), sym("c2"), sym("n2")]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("!="), sym("et"), 0],
                                                            vec![sym("!="), vec![sym("and"), sym("rev"), 8219], 0]
                                                        ],
                                                        vec![
                                                            sym("let*"),
                                                            vec![
                                                                vec![sym("epp"), sym("i64"), vec![sym("+"), sym("slot"), 4]],
                                                                vec![
                                                                    sym("e1"),
                                                                    sym("i64"),
                                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("epp")], 0]]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("store-rel"),
                                                                sym("i32"),
                                                                vec![sym("i64->ptr"), sym("epp")],
                                                                0,
                                                                vec![
                                                                    sym("trunc"),
                                                                    sym("i32"),
                                                                    vec![
                                                                        sym("or"),
                                                                        vec![
                                                                            sym("or"),
                                                                            vec![sym("and"), vec![sym("+"), sym("e1"), 1], 2147483647],
                                                                            vec![sym("and"), sym("e1"), 2147483648]
                                                                        ],
                                                                        vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("rev"), 8218], 0], 2147483648, 0]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("et"), 0],
                                                        vec![
                                                            sym("store"),
                                                            sym("i32"),
                                                            vec![sym("i64->ptr"), sym("sp")],
                                                            0,
                                                            vec![
                                                                sym("trunc"),
                                                                sym("i32"),
                                                                vec![
                                                                    sym("or"),
                                                                    vec![
                                                                        sym("or"),
                                                                        sym("st"),
                                                                        vec![sym("if"), vec![sym("=="), sym("taken"), 0], vec![sym("and"), sym("rev"), 24], 0]
                                                                    ],
                                                                    vec![sym("and"), vec![sym("and"), sym("rev"), 5], vec![sym("xor"), sym("taken"), -1]]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("matched"), 0],
                                                            vec![sym("call-void"), "rt_acr_reactor_rearm_or_del_locked", sym("whd"), sym("epfd"), sym("wfd")]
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
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), sym("w_ready"), sym("drain")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_dispatch",
            vec![vec![sym("sb"), sym("i64")], vec![sym("ev_buf"), sym("i64")], vec![sym("n"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-void"), "rt_spin_lock", sym("sb")],
            vec![
                sym("let-mv"),
                vec![vec![sym("wake"), sym("i64")], vec![sym("info"), sym("i64")]],
                vec![sym("call"), "rt_acr_reactor_dispatch_locked", sym("sb"), sym("ev_buf"), sym("n"), 0],
                vec![sym("call-void"), "rt_spin_unlock", sym("sb")],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("wake"), 0],
                    vec![sym("call-void"), "rt_acr_reactor_wake_list", sym("wake")]
                ],
                vec![sym("ret"), sym("info")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_entry",
            vec![vec![sym("sb"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("evfd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 16]],
                    vec![sym("epfd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 8]],
                    vec![sym("ev_buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 1024]]],
                    vec![sym("drain_buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                    vec![sym("need_drain"), sym("i64"), 0],
                    vec![sym("spin"), sym("i64"), 0],
                    vec![
                        sym("rspin"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_rspin"]],
                            0
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("need_drain"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("let"),
                                vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("read"), sym("evfd"), sym("drain_buf"), 8]]],
                                vec![
                                    sym("while"),
                                    vec![sym("=="), sym("rc"), -4],
                                    vec![sym("set!"), sym("rc"), vec![sym("sys"), sym("read"), sym("evfd"), sym("drain_buf"), 8]]
                                ]
                            ],
                            vec![sym("set!"), sym("need_drain"), 0]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("next"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 32]
                            ],
                            vec![
                                sym("now"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("=="), sym("next"), 0], 0, vec![sym("call"), "rt_w1s_now_ns"]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("next"), 0],
                                vec![sym("or"), vec![sym("<"), sym("now"), 0], vec![sym("<="), sym("next"), sym("now")]]
                            ],
                            vec![
                                sym("set!"),
                                sym("next"),
                                vec![
                                    sym("call"),
                                    "rt_acr_reactor_expire",
                                    sym("sb"),
                                    vec![sym("if"), vec![sym("<"), sym("now"), 0], 9223372036854775807, sym("now")]
                                ]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("ns"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("spin"), 0],
                                        0,
                                        vec![sym("call"), "rt_acr_reactor_timeout_ns", sym("next"), sym("now")]
                                    ]
                                ],
                                vec![
                                    sym("n"),
                                    sym("i64"),
                                    vec![sym("call"), "rt_acr_reactor_epoll_wait", sym("epfd"), sym("ev_buf"), sym("ns"), sym("ts")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("<"), sym("n"), 0], vec![sym("!="), sym("n"), -4]],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 0, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 8, 1000000],
                                    vec![sym("sys-void"), sym("nanosleep"), sym("ts"), 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("n"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("set!"),
                                        sym("need_drain"),
                                        vec![
                                            sym("and"),
                                            vec![sym("call"), "rt_acr_reactor_dispatch", sym("sb"), sym("ev_buf"), sym("n")],
                                            1
                                        ]
                                    ],
                                    vec![sym("set!"), sym("spin"), sym("rspin")]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("spin"), 0],
                                    vec![sym("set!"), sym("spin"), vec![sym("-"), sym("spin"), 1]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_ensure",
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
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_inited"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret")]
            ],
            vec![sym("call-void"), "rt_w2p_enter_multicore"],
            vec![
                sym("let"),
                vec![vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_reactor_init_lock"]]],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_inited"]],
                            0
                        ],
                        0
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret")]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("uring_req"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                vec![sym("val->i64"), vec![sym("data"), "acr_d_env_uring"]],
                                19,
                                0,
                                0,
                                1
                            ]
                        ],
                        vec![
                            sym("nshards"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_parse_env_u64",
                                vec![sym("val->i64"), vec![sym("data"), "acr_d_env_reactors"]],
                                19,
                                vec![sym("if"), vec![sym("!="), sym("uring_req"), 0], 4, 1],
                                1,
                                16
                            ]
                        ],
                        vec![
                            sym("sim_on"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![
                                        sym("!="),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_sim_seed"]], 0],
                                        0
                                    ],
                                    vec![sym("!="), vec![sym("call"), "rt_acr_parse_sim_seed"], 0]
                                ],
                                1,
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("shards"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 4096, 3, 34, -1, 0]]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<="), sym("shards"), 0], vec![sym("u>"), sym("shards"), -4096]],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_reactor_init_err"]],
                                vec![sym("ret")]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("fst"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 4194304, 3, 34, -1, 0]]],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<="), sym("fst"), 0], vec![sym("u>"), sym("fst"), -4096]],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("munmap"), sym("shards"), 4096],
                                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_reactor_init_err"]],
                                    vec![sym("ret")]
                                ]
                            ],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_fdst"]],
                                0,
                                sym("fst")
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("rspin_n"),
                                        sym("i64"),
                                        vec![
                                            sym("call"),
                                            "rt_acr_parse_env_u64",
                                            vec![sym("val->i64"), vec![sym("data"), "acr_d_env_rspin"]],
                                            23,
                                            0,
                                            0,
                                            4096
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_rspin"]],
                                    0,
                                    sym("rspin_n")
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("si"), sym("i64"), 0],
                                    vec![sym("ev_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("si"), sym("nshards")],
                                    vec![
                                        sym("impl"),
                                        vec![
                                            sym("apple"),
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("sb"), sym("i64"), vec![sym("+"), sym("shards"), vec![sym("shl"), sym("si"), 7]]],
                                                    vec![sym("epfd"), sym("i64"), vec![sym("call"), "rt_acr_sys_epoll_create1", 524288]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("<"), sym("epfd"), 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_reactor_init_err"]],
                                                        vec![sym("ret")]
                                                    ]
                                                ],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 8, sym("epfd")],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 16, -1]
                                            ]
                                        ],
                                        vec![
                                            sym("portable"),
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![sym("sb"), sym("i64"), vec![sym("+"), sym("shards"), vec![sym("shl"), sym("si"), 7]]],
                                                    vec![sym("epfd"), sym("i64"), vec![sym("call"), "rt_acr_sys_epoll_create1", 524288]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("<"), sym("epfd"), 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_reactor_init_err"]],
                                                        vec![sym("ret")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("evfd"), sym("i64"), vec![sym("call"), "rt_acr_sys_eventfd2", 0, 526336]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<"), sym("evfd"), 0],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("sys-void"), sym("close"), sym("epfd")],
                                                            vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_reactor_init_err"]],
                                                            vec![sym("ret")]
                                                        ]
                                                    ],
                                                    vec![sym("call-void"), "rt_acr_reactor_pack_ev", sym("ev_i"), 1, 0],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("<"),
                                                            vec![sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1, sym("evfd"), sym("ev_i")],
                                                            0
                                                        ],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("sys-void"), sym("close"), sym("evfd")],
                                                            vec![sym("sys-void"), sym("close"), sym("epfd")],
                                                            vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_reactor_init_err"]],
                                                            vec![sym("ret")]
                                                        ]
                                                    ],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 8, sym("epfd")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 16, sym("evfd")]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("si"), vec![sym("+"), sym("si"), 1]]
                                ],
                                vec![
                                    sym("impl"),
                                    vec![sym("apple"), vec![sym("progn")]],
                                    vec![
                                        sym("portable"),
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("uring_req"), 0],
                                            vec![sym("call-void"), "rt_acr_uring_init_shards", sym("shards"), sym("nshards")]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("si"), 0],
                                vec![
                                    sym("while"),
                                    vec![sym("<"), sym("si"), sym("nshards")],
                                    vec![
                                        sym("impl"),
                                        vec![
                                            sym("apple"),
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("sb"), sym("i64"), vec![sym("+"), sym("shards"), vec![sym("shl"), sym("si"), 7]]],
                                                    vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                    vec![sym("tid_out"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("tc"), 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_reactor_init_err"]],
                                                        vec![sym("ret")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("<"),
                                                        vec![
                                                            sym("call"),
                                                            "rt_pal_thread_spawn_tc",
                                                            vec![sym("sym-addr"), "rt_acr_reactor_entry"],
                                                            sym("sb"),
                                                            sym("tc"),
                                                            sym("tid_out")
                                                        ],
                                                        0
                                                    ],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                        vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_reactor_init_err"]],
                                                        vec![sym("ret")]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("portable"),
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("sb"), sym("i64"), vec![sym("+"), sym("shards"), vec![sym("shl"), sym("si"), 7]]],
                                                    vec![sym("stk"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 524288, 3, 34, -1, 0]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("or"), vec![sym("<="), sym("stk"), 0], vec![sym("u>"), sym("stk"), -4096]],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_reactor_init_err"]],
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
                                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_reactor_init_err"]],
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
                                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_reactor_init_err"]],
                                                            vec![sym("ret")]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![sym("ring"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 40]],
                                                            vec![
                                                                sym("entry"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("=="), sym("ring"), 0],
                                                                    vec![sym("sym-addr"), "rt_acr_reactor_entry"],
                                                                    vec![sym("sym-addr"), "rt_acr_uring_entry"]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("tid"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("call"),
                                                                    "rt_clone_thread",
                                                                    sym("entry"),
                                                                    sym("sb"),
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
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("!="), sym("ring"), 0],
                                                                    vec![sym("call-void"), "rt_acr_uring_dispose", sym("ring")]
                                                                ],
                                                                vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                                vec![sym("sys-void"), sym("munmap"), sym("stk"), 524288],
                                                                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_reactor_init_err"]],
                                                                vec![sym("ret")]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("si"), vec![sym("+"), sym("si"), 1]]
                                ],
                                vec![
                                    sym("impl"),
                                    vec![sym("apple"), vec![sym("progn")]],
                                    vec![
                                        sym("portable"),
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), sym("sim_on"), 0],
                                                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("shards")], 40], 0]
                                            ],
                                            vec![
                                                sym("let*"),
                                                vec![
                                                    vec![
                                                        sym("nw0"),
                                                        sym("i64"),
                                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_nworkers"]], 0]
                                                    ],
                                                    vec![
                                                        sym("ncpu_r"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("if"),
                                                            vec![sym(">"), sym("nw0"), 0],
                                                            sym("nw0"),
                                                            vec![sym("call"), "rt_w2p_count_online_cpus"]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("def_wr"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<="), sym("ncpu_r"), 0],
                                                            1,
                                                            vec![sym("if"), vec![sym(">"), sym("ncpu_r"), 4], 4, sym("ncpu_r")]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("nw_sh"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("if"),
                                                            vec![sym(">"), sym("nw0"), 0],
                                                            sym("nw0"),
                                                            vec![
                                                                sym("call"),
                                                                "rt_acr_parse_env_u64",
                                                                vec![sym("val->i64"), vec![sym("data"), "acr_d_r_env_workers"]],
                                                                18,
                                                                sym("def_wr"),
                                                                1,
                                                                64
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("wbytes"),
                                                        sym("i64"),
                                                        vec![sym("and"), vec![sym("+"), vec![sym("shl"), sym("nw_sh"), 7], 4095], -4096]
                                                    ],
                                                    vec![sym("wshs"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("wbytes"), 3, 34, -1, 0]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("and"), vec![sym(">"), sym("wshs"), 0], vec![sym("u<="), sym("wshs"), -4096]],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("wi"), sym("i64"), 0], vec![sym("ok_w"), sym("i64"), 1]],
                                                        vec![
                                                            sym("while"),
                                                            vec![sym("<"), sym("wi"), sym("nw_sh")],
                                                            vec![
                                                                sym("let*"),
                                                                vec![
                                                                    vec![sym("wsh"), sym("i64"), vec![sym("+"), sym("wshs"), vec![sym("shl"), sym("wi"), 7]]],
                                                                    vec![sym("wep"), sym("i64"), vec![sym("call"), "rt_acr_sys_epoll_create1", 524288]],
                                                                    vec![
                                                                        sym("wev"),
                                                                        sym("i64"),
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym(">="), sym("wep"), 0],
                                                                            vec![sym("call"), "rt_acr_sys_eventfd2", 0, 526336],
                                                                            -1
                                                                        ]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("or"), vec![sym("<"), sym("wep"), 0], vec![sym("<"), sym("wev"), 0]],
                                                                    vec![
                                                                        sym("progn"),
                                                                        vec![sym("if"), vec![sym(">="), sym("wep"), 0], vec![sym("sys-void"), sym("close"), sym("wep")]],
                                                                        vec![sym("set!"), sym("ok_w"), 0],
                                                                        vec![sym("break")]
                                                                    ]
                                                                ],
                                                                vec![sym("call-void"), "rt_acr_reactor_pack_ev", sym("ev_i"), 1, 0],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("<"), vec![sym("call"), "rt_acr_sys_epoll_ctl", sym("wep"), 1, sym("wev"), sym("ev_i")], 0],
                                                                    vec![
                                                                        sym("progn"),
                                                                        vec![sym("sys-void"), sym("close"), sym("wev")],
                                                                        vec![sym("sys-void"), sym("close"), sym("wep")],
                                                                        vec![sym("set!"), sym("ok_w"), 0],
                                                                        vec![sym("break")]
                                                                    ]
                                                                ],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wsh")], 8, sym("wep")],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wsh")], 16, sym("wev")],
                                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wsh")], 64, vec![sym("+"), sym("wi"), 1]]
                                                            ],
                                                            vec![sym("set!"), sym("wi"), vec![sym("+"), sym("wi"), 1]]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("ok_w"), 0],
                                                            vec![
                                                                sym("progn"),
                                                                vec![
                                                                    sym("store-rel"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_nwshards"]],
                                                                    0,
                                                                    sym("nw_sh")
                                                                ],
                                                                vec![
                                                                    sym("store-rel"),
                                                                    sym("i64"),
                                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_wshards"]],
                                                                    0,
                                                                    sym("wshs")
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("let"),
                                                                vec![vec![sym("ci"), sym("i64"), 0]],
                                                                vec![
                                                                    sym("while"),
                                                                    vec![sym("<"), sym("ci"), sym("wi")],
                                                                    vec![
                                                                        sym("let"),
                                                                        vec![vec![sym("wsh"), sym("i64"), vec![sym("+"), sym("wshs"), vec![sym("shl"), sym("ci"), 7]]]],
                                                                        vec![
                                                                            sym("sys-void"),
                                                                            sym("close"),
                                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wsh")], 16]
                                                                        ],
                                                                        vec![
                                                                            sym("sys-void"),
                                                                            sym("close"),
                                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("wsh")], 8]
                                                                        ]
                                                                    ],
                                                                    vec![sym("set!"), sym("ci"), vec![sym("+"), sym("ci"), 1]]
                                                                ],
                                                                vec![sym("sys-void"), sym("munmap"), sym("wshs"), sym("wbytes")]
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_nshards"]],
                                    0,
                                    sym("nshards")
                                ],
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_shard_base"]],
                                    0,
                                    sym("shards")
                                ],
                                vec![
                                    sym("store-rel"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_inited"]],
                                    0,
                                    1
                                ],
                                vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_uring_shards",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_inited"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("base"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_shard_base"]],
                            0
                        ]
                    ],
                    vec![
                        sym("ns"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_nshards"]],
                            0
                        ]
                    ],
                    vec![sym("i"), sym("i64"), 0],
                    vec![sym("n"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("ns")],
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("load-acq"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("base"), vec![sym("shl"), sym("i"), 7]]],
                                40
                            ],
                            0
                        ],
                        vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), 1]]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), sym("n")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_wait_fd_key",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("events_mask"), sym("i64")],
                vec![sym("timeout_ms"), sym("i64")],
                vec![sym("close_key"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), -9]],
            vec![
                sym("if"),
                vec![sym("=="), sym("timeout_ms"), 0],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("pfd"), sym("ptr"), vec![sym("alloca"), 8]],
                        vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]]
                    ],
                    vec![sym("store"), sym("i32"), sym("pfd"), 0, vec![sym("trunc"), sym("i32"), sym("fd")]],
                    vec![sym("store"), sym("i16"), sym("pfd"), 4, vec![sym("trunc"), sym("i16"), sym("events_mask")]],
                    vec![sym("store"), sym("i16"), sym("pfd"), 6, vec![sym("trunc"), sym("i16"), 0]],
                    vec![sym("store"), sym("i64"), sym("ts"), 0, 0],
                    vec![sym("store"), sym("i64"), sym("ts"), 8, 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("prc"),
                                sym("i64"),
                                vec![
                                    sym("sys"),
                                    sym("ppoll"),
                                    vec![sym("ptr->i64"), sym("pfd")],
                                    1,
                                    vec![sym("ptr->i64"), sym("ts")],
                                    0,
                                    8
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("prc"), 0],
                            vec![
                                sym("ret"),
                                vec![sym("and"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("pfd"), 6]], 65535]
                            ],
                            vec![sym("ret"), sym("prc")]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("dl"), sym("i64"), 0]],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("timeout_ms"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                        vec![sym("if"), vec![sym("<"), sym("now"), 0], vec![sym("ret"), sym("now")]],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("tc"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym(">"), sym("timeout_ms"), 86400000], 86400000, sym("timeout_ms")]
                                ]
                            ],
                            vec![sym("set!"), sym("dl"), vec![sym("+"), sym("now"), vec![sym("*"), sym("tc"), 1000000]]]
                        ]
                    ]
                ],
                vec![
                    sym("tailcall"),
                    "rt_acr_reactor_wait_impl",
                    sym("fd"),
                    sym("events_mask"),
                    sym("dl"),
                    sym("close_key"),
                    0,
                    0
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_wait_fd_dl",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("events_mask"), sym("i64")],
                vec![sym("dl_ns"), sym("i64")],
                vec![sym("close_key"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), -9]],
            vec![
                sym("tailcall"),
                "rt_acr_reactor_wait_impl",
                sym("fd"),
                sym("events_mask"),
                vec![sym("if"), vec![sym("<"), sym("dl_ns"), 0], 0, sym("dl_ns")],
                sym("close_key"),
                0,
                1
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_wait_fd_tok",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("events_mask"), sym("i64")],
                vec![sym("dl_ns"), sym("i64")],
                vec![sym("close_key"), sym("i64")],
                vec![sym("dtok"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), -9]],
            vec![
                sym("tailcall"),
                "rt_acr_reactor_wait_impl",
                sym("fd"),
                sym("events_mask"),
                vec![sym("if"), vec![sym("<"), sym("dl_ns"), 0], 0, sym("dl_ns")],
                sym("close_key"),
                0,
                vec![sym("or"), 1, vec![sym("shl"), sym("dtok"), 1]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_wait_fd_rel",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("events_mask"), sym("i64")],
                vec![sym("rel_p"), sym("i64")],
                vec![sym("close_key"), sym("i64")],
                vec![sym("dtok"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), -9]],
            vec![
                sym("tailcall"),
                "rt_acr_reactor_wait_impl",
                sym("fd"),
                sym("events_mask"),
                vec![sym("-"), 0, sym("rel_p")],
                sym("close_key"),
                0,
                vec![sym("or"), 1, vec![sym("shl"), sym("dtok"), 1]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_wait_op",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("events_mask"), sym("i64")],
                vec![sym("deadline"), sym("i64")],
                vec![sym("tmo_ms"), sym("i64")],
                vec![sym("close_key"), sym("i64")],
                vec![sym("key2"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), -9, sym("deadline")]],
            vec![
                sym("if"),
                vec![sym("<"), sym("tmo_ms"), 0],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("r0"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_reactor_wait_impl",
                                sym("fd"),
                                sym("events_mask"),
                                0,
                                sym("close_key"),
                                sym("key2"),
                                1
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("r0"), sym("deadline")]
                ]
            ],
            vec![
                sym("let-mv"),
                vec![vec![sym("d2"), sym("i64")], vec![sym("w2"), sym("i64")]],
                vec![sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                vec![sym("if"), vec![sym("<"), sym("w2"), 0], vec![sym("ret"), 0, sym("deadline")]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("r2"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_acr_reactor_wait_impl",
                                sym("fd"),
                                sym("events_mask"),
                                sym("w2"),
                                sym("close_key"),
                                sym("key2"),
                                1
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("r2"), sym("d2")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_epoll_link_locked",
            vec![vec![sym("sb"), sym("i64")], vec![sym("w"), sym("i64")], vec![sym("persist"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("epfd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 8]],
                    vec![sym("whd"), sym("i64"), vec![sym("+"), sym("sb"), 24]],
                    vec![sym("fd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16]],
                    vec![sym("events"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 24]],
                    vec![sym("ev"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), sym("persist"), 0],
                        vec![sym("!="), vec![sym("call"), "rt_acr_reactor_fd_et_locked", sym("fd")], 0]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("sp"), sym("i64"), vec![sym("call"), "rt_acr_reactor_fdst_ptr", sym("fd")]],
                            vec![
                                sym("st"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sp"), 0],
                                    0,
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("sp")], 0]]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("sp"), 0], vec![sym("ret"), -9]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("st"), 128], 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("g1"),
                                        sym("i64"),
                                        vec![sym("and"), vec![sym("+"), vec![sym("shr"), sym("st"), 8], 1], 16777215]
                                    ],
                                    vec![sym("gen"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("g1"), 0], 1, sym("g1")]]
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_acr_reactor_pack_ev",
                                    sym("ev"),
                                    2147491847,
                                    vec![sym("or"), vec![sym("shl"), sym("gen"), 32], vec![sym("+"), sym("fd"), 1]]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("rc"),
                                            sym("i64"),
                                            vec![sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1, sym("fd"), sym("ev")]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("rc"), -17],
                                        vec![
                                            sym("set!"),
                                            sym("rc"),
                                            vec![sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 3, sym("fd"), sym("ev")]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("ret"), sym("rc")]]
                                ],
                                vec![
                                    sym("store-rel"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("sp")],
                                    4,
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![
                                            sym("and"),
                                            vec![
                                                sym("+"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("sp")], 4]],
                                                1
                                            ],
                                            2147483647
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("st"), vec![sym("or"), vec![sym("shl"), sym("gen"), 8], 128]],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("sp")],
                                    0,
                                    vec![sym("trunc"), sym("i32"), sym("st")]
                                ]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("mask"), sym("i64"), vec![sym("or"), vec![sym("and"), sym("events"), 5], 24]],
                                vec![sym("ready"), sym("i64"), vec![sym("and"), sym("st"), sym("mask")]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("ready"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("store"),
                                        sym("i32"),
                                        vec![sym("i64->ptr"), sym("sp")],
                                        0,
                                        vec![sym("trunc"), sym("i32"), vec![sym("and"), sym("st"), vec![sym("xor"), sym("mask"), -1]]]
                                    ],
                                    vec![sym("ret"), sym("ready")]
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_acr_reactor_link_locked", sym("whd"), sym("w")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("comb"), sym("i64"), sym("events")], vec![sym("gen"), sym("i64"), 0]],
                        vec![
                            sym("let-mv"),
                            vec![vec![sym("s0"), sym("i64")], vec![sym("noff"), sym("i64")]],
                            vec![sym("call"), "rt_acr_reactor_fd_iter", sym("whd"), sym("fd")],
                            vec![
                                sym("let"),
                                vec![vec![sym("scan"), sym("i64"), sym("s0")]],
                                vec![
                                    sym("while"),
                                    vec![sym("!="), sym("scan"), 0],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("scan")], 16], sym("fd")],
                                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("scan")], 112], 0]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("set!"),
                                                sym("comb"),
                                                vec![sym("or"), sym("comb"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("scan")], 24]]
                                            ],
                                            vec![
                                                sym("set!"),
                                                sym("gen"),
                                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("scan")], 136]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("scan"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("scan"), sym("noff")]], 0]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("gen"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("set!"),
                                    sym("gen"),
                                    vec![
                                        sym("or"),
                                        vec![
                                            sym("and"),
                                            vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 120], 1],
                                            1073741823
                                        ],
                                        1073741824
                                    ]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 120, sym("gen")]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 136, sym("gen")],
                        vec![
                            sym("call-void"),
                            "rt_acr_reactor_pack_ev",
                            sym("ev"),
                            vec![sym("or"), sym("comb"), 1073741824],
                            vec![sym("or"), vec![sym("shl"), sym("gen"), 32], vec![sym("+"), sym("fd"), 1]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 1, sym("fd"), sym("ev")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("rc"), -17],
                                vec![
                                    sym("set!"),
                                    sym("rc"),
                                    vec![sym("call"), "rt_acr_sys_epoll_ctl", sym("epfd"), 3, sym("fd"), sym("ev")]
                                ]
                            ],
                            vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("ret"), sym("rc")]]
                        ],
                        vec![sym("call-void"), "rt_acr_reactor_link_locked", sym("whd"), sym("w")]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_wait_impl",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("events_mask"), sym("i64")],
                vec![sym("dl0"), sym("i64")],
                vec![sym("close_key"), sym("i64")],
                vec![sym("key2"), sym("i64")],
                vec![sym("persist"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), sym("key2"), 0],
                vec![
                    sym("tailcall"),
                    "rt_acr_reactor_wait_park",
                    sym("fd"),
                    sym("events_mask"),
                    sym("dl0"),
                    sym("close_key"),
                    0,
                    sym("persist")
                ]
            ],
            vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_k2n"]], 0, 1],
            vec![sym("fence")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("r"),
                        sym("i64"),
                        vec![
                            sym("call"),
                            "rt_acr_reactor_wait_park",
                            sym("fd"),
                            sym("events_mask"),
                            sym("dl0"),
                            sym("close_key"),
                            sym("key2"),
                            sym("persist")
                        ]
                    ]
                ],
                vec![
                    sym("xadd"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_reactor_k2n"]],
                    0,
                    -1
                ],
                vec![sym("ret"), sym("r")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_publish_wait",
            vec![
                vec![sym("sb"), sym("i64")],
                vec![sym("owner"), sym("i64")],
                vec![sym("dl"), sym("i64")],
                vec![sym("on_ring"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("earlier"), sym("i64"), 0],
                    vec![sym("kick"), sym("i64"), 0],
                    vec![sym("target"), sym("i64"), 0],
                    vec![sym("mode"), sym("i64"), 0],
                    vec![sym("wake_peer"), sym("i64"), 0]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("cw"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("owner"), 0],
                                0,
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122896]],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("local"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("cw"), 0],
                                    vec![
                                        sym("=="),
                                        vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cw")], 72], 1],
                                        sym("owner")
                                    ]
                                ],
                                1,
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("dl"), 0],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("hint"),
                                    sym("ptr"),
                                    vec![
                                        sym("i64->ptr"),
                                        vec![sym("+"), sym("sb"), vec![sym("if"), vec![sym("=="), sym("owner"), 0], 32, 40]]
                                    ]
                                ],
                                vec![sym("old"), sym("i64"), vec![sym("load"), sym("i64"), sym("hint"), 0]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("=="), sym("old"), 0], vec![sym("<"), sym("dl"), sym("old")]],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("earlier"), 1],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("=="), sym("owner"), 0], vec![sym("!="), sym("local"), 0]],
                                        vec![sym("store-rel"), sym("i64"), sym("hint"), 0, sym("dl")],
                                        vec![sym("xchg"), sym("i64"), sym("hint"), 0, sym("dl")]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("owner"), 0],
                        vec![
                            sym("set!"),
                            sym("kick"),
                            vec![sym("if"), vec![sym("=="), sym("on_ring"), 0], sym("earlier"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("local"), 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("warr"),
                                        sym("i64"),
                                        vec![
                                            sym("load-acq"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_workers_ptr"]],
                                            0
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("warr"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("set!"),
                                            sym("target"),
                                            vec![sym("+"), sym("warr"), vec![sym("*"), vec![sym("-"), sym("owner"), 1], 192]]
                                        ],
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 80, 1],
                                        vec![sym("set!"), sym("wake_peer"), 1],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("sleep_mode"),
                                                    sym("i64"),
                                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("target")], 176]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("sleep_mode"), 1],
                                                vec![sym("set!"), sym("mode"), vec![sym("call"), "rt_acr_claim_worker_wake_ex", sym("target")]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("sleep_mode"), 2],
                                                    vec![sym("set!"), sym("kick"), sym("earlier")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("sb")],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("mode"), 0],
                    vec![sym("call-void"), "rt_acr_signal_worker", sym("target"), sym("mode")]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("wake_peer"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("fence")],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_steal_enabled"]],
                                        0
                                    ],
                                    0
                                ],
                                vec![
                                    sym("!="),
                                    vec![
                                        sym("load-acq"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_idle_sleepers"]],
                                        0
                                    ],
                                    0
                                ]
                            ],
                            vec![sym("call-void"), "rt_acr_signal_sleeping_peer", sym("target")]
                        ]
                    ]
                ],
                vec![
                    sym("impl"),
                    vec![
                        sym("apple"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("kick"), 0],
                            vec![
                                sym("call-void"),
                                "rt_acr_kqueue_wake",
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 8]
                            ]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("kick"), 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("one"), sym("ptr"), vec![sym("alloca"), 8]],
                                    vec![sym("fd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 16]]
                                ],
                                vec![sym("store"), sym("i64"), sym("one"), 0, 1],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("rc"),
                                            sym("i64"),
                                            vec![sym("sys"), sym("write"), sym("fd"), vec![sym("ptr->i64"), sym("one")], 8]
                                        ]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym("=="), sym("rc"), -4],
                                        vec![
                                            sym("set!"),
                                            sym("rc"),
                                            vec![sym("sys"), sym("write"), sym("fd"), vec![sym("ptr->i64"), sym("one")], 8]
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
            "rt_acr_reactor_wait_park",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("events_mask"), sym("i64")],
                vec![sym("dl0"), sym("i64")],
                vec![sym("close_key"), sym("i64")],
                vec![sym("key2"), sym("i64")],
                vec![sym("persist0"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-void"), "rt_acr_reactor_ensure"],
            vec![
                sym("let*"),
                vec![
                    vec![sym("persist"), sym("i64"), vec![sym("and"), sym("persist0"), 1]],
                    vec![sym("dtok"), sym("i64"), vec![sym("shr"), sym("persist0"), 1]],
                    vec![
                        sym("rel_p"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("<"), sym("dl0"), 0], vec![sym("-"), 0, sym("dl0")], 0]
                    ],
                    vec![
                        sym("tns"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("rel_p"), 0],
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("rel_p")], 0],
                            0
                        ]
                    ],
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![sym("dl"), sym("i64"), vec![sym("if"), vec![sym("<="), sym("dl0"), 0], 0, sym("dl0")]],
                    vec![
                        sym("sb"),
                        sym("i64"),
                        vec![sym("call"), "rt_acr_reactor_lock_route", sym("fd"), sym("persist")]
                    ],
                    vec![sym("owner"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 64]],
                    vec![sym("whd"), sym("i64"), vec![sym("+"), sym("sb"), 24]],
                    vec![sym("w"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 152]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("rel_p"), 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("rel_p")], 0, 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("sb")], vec![sym("ret"), -4]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("close_key"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("ux_bit"), sym("i64"), vec![sym("shl"), 1, 62]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("close_key"), sym("ux_bit")], 0],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("<"), sym("close_key"), 4097],
                                    vec![sym("u>"), sym("close_key"), 1152921504606846976],
                                    vec![sym("=="), vec![sym("call"), "rt_acr_tcp_fd_live_p", vec![sym("-"), sym("close_key"), 1]], 0]
                                ],
                                vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("sb")], vec![sym("ret"), -9]]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("uh"),
                                        sym("i64"),
                                        vec![sym("-"), vec![sym("and"), sym("close_key"), vec![sym("-"), sym("ux_bit"), 1]], 1]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("<"), sym("uh"), 4096],
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("load-acq"),
                                                sym("i64"),
                                                vec![
                                                    sym("i64->ptr"),
                                                    vec![
                                                        sym("+"),
                                                        vec![sym("sym-addr"), "rt_unix_fd_tab"],
                                                        vec![sym("shl"), vec![sym("and"), sym("uh"), 4095], 3]
                                                    ]
                                                ],
                                                0
                                            ],
                                            sym("uh")
                                        ]
                                    ],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("sb")], vec![sym("ret"), -9]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("key2"), 0],
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("key2"), 4097],
                            vec![sym("u>"), sym("key2"), 1152921504606846976],
                            vec![sym("=="), vec![sym("call"), "rt_acr_tcp_fd_live_p", vec![sym("-"), sym("key2"), 1]], 0]
                        ]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("sb")], vec![sym("ret"), -9]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("dtok"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("epp"), sym("i64"), vec![sym("call"), "rt_acr_reactor_fdep_ptr", sym("fd")]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), sym("epp"), 0],
                                vec![
                                    sym("!="),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("epp")], 0]],
                                    vec![sym("-"), sym("dtok"), 1]
                                ]
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("sb")], vec![sym("ret"), 1]]
                        ]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 144, 0],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("rel_p"), 0],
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
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("owner"), 0],
                                vec![sym("!="), sym("cw"), 0],
                                vec![
                                    sym("=="),
                                    vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cw")], 72], 1],
                                    sym("owner")
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("dl"), 1],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 144, sym("tns")]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("now"), 0],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("sb")], vec![sym("ret"), 0]]
                                ],
                                vec![sym("set!"), sym("dl"), vec![sym("+"), sym("now"), sym("tns")]]
                            ]
                        ]
                    ]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 16, sym("fd")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 24, sym("events_mask")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 32, sym("dl")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 40, sym("act")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 56, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 64, sym("close_key")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 72, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 80, sym("key2")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 88, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 104, 0],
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
                    sym("let"),
                    vec![
                        vec![
                            sym("on_ring"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("owner"), 0],
                                    vec![sym("!="), sym("persist"), 0],
                                    vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sb")], 40], 0]
                                ],
                                1,
                                0
                            ]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 112, sym("on_ring")],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("on_ring"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_acr_reactor_link_locked", sym("whd"), sym("w")],
                            vec![sym("call-void"), "rt_acr_uring_queue_locked", sym("sb"), sym("w")]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("rc"),
                                    sym("i64"),
                                    vec![sym("call"), "rt_acr_reactor_epoll_link_locked", sym("sb"), sym("w"), sym("persist")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("rc"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_acr_reactor_heap_remove", sym("sb"), sym("w")],
                                    vec![sym("call-void"), "rt_spin_unlock", sym("sb")],
                                    vec![sym("ret"), sym("rc")]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_acr_reactor_publish_wait",
                        sym("sb"),
                        sym("owner"),
                        sym("dl"),
                        sym("on_ring")
                    ]
                ],
                vec![sym("call-void"), "rt_acr_park_wait_io", sym("act")],
                vec![
                    sym("while"),
                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 56], 0],
                    vec![sym("call-void"), "rt_acr_park_wait_io", sym("act")]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("rel_p"), 0],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("rel_p")],
                        0,
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 144], 0],
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 32],
                            0
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_wait_fd",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("events_mask"), sym("i64")],
                vec![sym("timeout_ms"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_acr_reactor_wait_fd_key",
                sym("fd"),
                sym("events_mask"),
                sym("timeout_ms"),
                0
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_epoll_wait_fd",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("events"), sym("i64")],
                vec![sym("timeout_ms"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_acr_reactor_wait_fd", sym("fd"), sym("events"), sym("timeout_ms")]
        ]
    ]
}

/// Return Alien-S v2 routines for all 8 non-blocking green-actor unix-* builtins.
// local
fn xa_acr_reactor_unix_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_ux_lstat",
            vec![vec![sym("cpath"), sym("i64")], vec![sym("out_i"), sym("i64")]],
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
                            vec![sym("sys"), sym("statx"), -100, sym("cpath"), 2304, 2047, vec![sym("ptr->i64"), sym("buf")]]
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
                                24,
                                vec![sym("load"), sym("i64"), sym("buf"), 32]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("out_i")],
                                32,
                                vec![
                                    sym("or"),
                                    vec![sym("shl"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("buf"), 136]], 32],
                                    vec![
                                        sym("and"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("buf"), 140]],
                                        4294967295
                                    ]
                                ]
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
                                vec![sym("sys"), sym("newfstatat"), -100, sym("cpath"), vec![sym("ptr->i64"), sym("buf")], 256]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("rc"), 0],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("st_dev"), sym("i64"), vec![sym("load"), sym("i64"), sym("buf"), 0]],
                                        vec![
                                            sym("maj"),
                                            sym("i64"),
                                            vec![
                                                sym("or"),
                                                vec![sym("and"), vec![sym("shr"), sym("st_dev"), 8], 4095],
                                                vec![sym("and"), vec![sym("shr"), sym("st_dev"), 32], 4294963200]
                                            ]
                                        ],
                                        vec![
                                            sym("min"),
                                            sym("i64"),
                                            vec![
                                                sym("or"),
                                                vec![sym("and"), sym("st_dev"), 255],
                                                vec![sym("and"), vec![sym("shr"), sym("st_dev"), 12], 4294967040]
                                            ]
                                        ],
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
                                        24,
                                        vec![sym("load"), sym("i64"), sym("buf"), 8]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("out_i")],
                                        32,
                                        vec![sym("or"), vec![sym("shl"), sym("maj"), 32], sym("min")]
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
            "rt_acr_unix_listen",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("path")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("slen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 2]], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("slen"), 1], vec![sym(">"), sym("slen"), 107]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
                    vec![
                        sym("let"),
                        vec![vec![sym("sfd"), sym("i64"), vec![sym("sys"), sym("socket"), 1, 526337, 0]]],
                        vec![sym("if"), vec![sym("<"), sym("sfd"), 0], vec![sym("ret"), vec![None]]],
                        vec![
                            sym("if"),
                            vec![sym("u>="), sym("sfd"), 4096],
                            vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("sfd")], vec![sym("ret"), vec![None]]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("sa"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 112]]],
                                vec![sym("st_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 48]]]
                            ],
                            vec![sym("call-void"), "rt_w1s_fill_sockaddr", sym("sa"), sym("path")],
                            vec![
                                sym("let"),
                                vec![vec![sym("path_cstr"), sym("i64"), vec![sym("+"), sym("sa"), 2]]],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), vec![sym("sys"), sym("bind"), sym("sfd"), sym("sa"), 110], 0],
                                    vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("sfd")], vec![sym("ret"), vec![None]]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), vec![sym("call"), "rt_acr_ux_lstat", sym("path_cstr"), sym("st_i")], 0],
                                    vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("sfd")], vec![sym("ret"), vec![None]]]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("mode"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 0]],
                                        vec![sym("ino"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 24]],
                                        vec![sym("dev"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 32]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("mode"), 61440], 49152],
                                        vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("sfd")], vec![sym("ret"), vec![None]]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("<"), vec![sym("sys"), sym("fchmodat"), -100, sym("path_cstr"), 384, 0], 0],
                                            vec![sym("<"), vec![sym("sys"), sym("listen"), sym("sfd"), 128], 0]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("call"), "rt_acr_ux_lstat", sym("path_cstr"), sym("st_i")], 0],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("cur_mode"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 0]
                                                        ],
                                                        vec![
                                                            sym("cur_ino"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 24]
                                                        ],
                                                        vec![
                                                            sym("cur_dev"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 32]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("=="), vec![sym("and"), sym("cur_mode"), 61440], 49152],
                                                            vec![sym("=="), sym("cur_ino"), sym("ino")],
                                                            vec![sym("=="), sym("cur_dev"), sym("dev")]
                                                        ],
                                                        vec![sym("sys-void"), sym("unlinkat"), -100, sym("path_cstr"), 0]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("sys-void"), sym("close"), sym("sfd")],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("pub"), sym("val"), vec![sym("call"), "rt_w1s_ux_fd_publish", sym("sfd")]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("val->i64"), sym("pub")], 7],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("call"), "rt_acr_ux_lstat", sym("path_cstr"), sym("st_i")], 0],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("cur_mode"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 0]
                                                        ],
                                                        vec![
                                                            sym("cur_ino"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 24]
                                                        ],
                                                        vec![
                                                            sym("cur_dev"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("st_i")], 32]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("and"),
                                                            vec![sym("=="), vec![sym("and"), sym("cur_mode"), 61440], 49152],
                                                            vec![sym("=="), sym("cur_ino"), sym("ino")],
                                                            vec![sym("=="), sym("cur_dev"), sym("dev")]
                                                        ],
                                                        vec![sym("sys-void"), sym("unlinkat"), -100, sym("path_cstr"), 0]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![sym("ret"), sym("pub")]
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
            "rt_acr_unix_connect",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("path")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("slen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("w"), 2]], 8]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("slen"), 1], vec![sym(">"), sym("slen"), 107]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
                    vec![
                        sym("let"),
                        vec![vec![sym("sfd"), sym("i64"), vec![sym("sys"), sym("socket"), 1, 526337, 0]]],
                        vec![sym("if"), vec![sym("<"), sym("sfd"), 0], vec![sym("ret"), vec![None]]],
                        vec![
                            sym("if"),
                            vec![sym("u>="), sym("sfd"), 4096],
                            vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("sfd")], vec![sym("ret"), vec![None]]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("sa"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 112]]],
                                vec![sym("retries"), sym("i64"), 0]
                            ],
                            vec![sym("call-void"), "rt_w1s_fill_sockaddr", sym("sa"), sym("path")],
                            vec![
                                sym("while"),
                                vec![sym("=="), 1, 1],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("connect"), sym("sfd"), sym("sa"), 110]]],
                                    vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                                    vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("rc"), -115],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("ev"), sym("i64"), vec![sym("call"), "rt_acr_reactor_wait_fd", sym("sfd"), 4, -1]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("<="), sym("ev"), 0],
                                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("sfd")], vec![sym("ret"), vec![None]]]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("so_err"), sym("ptr"), vec![sym("alloca"), 8]],
                                                    vec![sym("optlen"), sym("ptr"), vec![sym("alloca"), 8]]
                                                ],
                                                vec![sym("store"), sym("i32"), sym("so_err"), 0, vec![sym("trunc"), sym("i32"), 0]],
                                                vec![sym("store"), sym("i32"), sym("optlen"), 0, vec![sym("trunc"), sym("i32"), 4]],
                                                vec![
                                                    sym("impl"),
                                                    vec![
                                                        sym("apple"),
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("or"),
                                                                vec![
                                                                    sym("<"),
                                                                    vec![
                                                                        sym("call"),
                                                                        "rt_pal_getsockopt",
                                                                        sym("sfd"),
                                                                        1,
                                                                        4,
                                                                        vec![sym("ptr->i64"), sym("so_err")],
                                                                        vec![sym("ptr->i64"), sym("optlen")]
                                                                    ],
                                                                    0
                                                                ],
                                                                vec![sym("!="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("so_err"), 0]], 0]
                                                            ],
                                                            vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("sfd")], vec![sym("ret"), vec![None]]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("portable"),
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("or"),
                                                                vec![
                                                                    sym("<"),
                                                                    vec![
                                                                        sym("sys"),
                                                                        sym("getsockopt"),
                                                                        sym("sfd"),
                                                                        1,
                                                                        4,
                                                                        vec![sym("ptr->i64"), sym("so_err")],
                                                                        vec![sym("ptr->i64"), sym("optlen")]
                                                                    ],
                                                                    0
                                                                ],
                                                                vec![sym("!="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("so_err"), 0]], 0]
                                                            ],
                                                            vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("sfd")], vec![sym("ret"), vec![None]]]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("break")]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("rc"), -11],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("retries"), vec![sym("+"), sym("retries"), 1]],
                                            vec![
                                                sym("if"),
                                                vec![sym(">"), sym("retries"), 500],
                                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("sfd")], vec![sym("ret"), vec![None]]]
                                            ],
                                            vec![sym("call"), "rt_acr_reactor_wait_fd", sym("sfd"), 4, 10],
                                            vec![sym("continue")]
                                        ]
                                    ],
                                    vec![sym("sys-void"), sym("close"), sym("sfd")],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_w1s_ux_fd_publish", sym("sfd")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_unix_accept",
            vec![vec![sym("h"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![
                sym("let"),
                vec![vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("lfd"),
                            sym("i64"),
                            vec![sym("call"), "rt_w1s_ux_fd_get", vec![sym("sar"), sym("hw"), 3], 0]
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("lfd"), 0], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("let"),
                        vec![vec![sym("cfd"), sym("i64"), -1]],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![sym("set!"), sym("cfd"), vec![sym("sys"), sym("accept4"), sym("lfd"), 0, 0, 526336]],
                            vec![sym("if"), vec![sym("=="), sym("cfd"), -4], vec![sym("continue")]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("cfd"), -11],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("ev"),
                                            sym("i64"),
                                            vec![
                                                sym("call"),
                                                "rt_acr_reactor_wait_fd_key",
                                                sym("lfd"),
                                                1,
                                                -1,
                                                vec![sym("or"), vec![sym("shl"), 1, 62], vec![sym("+"), vec![sym("sar"), sym("hw"), 3], 1]]
                                            ]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym(">"), sym("ev"), 0], vec![sym("continue")]],
                                    vec![sym("set!"), sym("cfd"), -1],
                                    vec![sym("break")]
                                ]
                            ],
                            vec![sym("break")]
                        ],
                        vec![sym("call-void"), "rt_acr_reactor_del_fd", sym("lfd")],
                        vec![sym("sys-void"), sym("close"), sym("lfd")],
                        vec![sym("if"), vec![sym("<"), sym("cfd"), 0], vec![sym("ret"), vec![None]]],
                        vec![sym("tailcall"), "rt_w1s_ux_fd_publish", sym("cfd")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_ux_read_line_impl",
            vec![vec![sym("h"), sym("val")], vec![sym("max_b"), sym("i64")], vec![sym("tmo_ms"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![
                sym("let"),
                vec![vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("fd"),
                            sym("i64"),
                            vec![sym("call"), "rt_w1s_ux_fd_get", vec![sym("sar"), sym("hw"), 3], 0]
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                            vec![sym("deadline"), sym("i64"), -1]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]],
                            0,
                            vec![sym("+"), sym("fd"), 1]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("tmo_ms"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("now"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("dl"), sym("i64")], vec![sym("ovf"), sym("b1")]],
                                    vec![sym("add-ovf"), sym("now"), vec![sym("*"), sym("tmo_ms"), 1000000]],
                                    vec![
                                        sym("if"),
                                        sym("ovf"),
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("deadline"), sym("dl")]
                                ]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("cap"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym(">="), sym("tmo_ms"), 0], vec![sym("+"), sym("max_b"), 1], sym("max_b")]
                                ],
                                vec![sym("buf"), sym("i64"), vec![sym("call"), "rt_w1s_mmap_anon", sym("cap"), 1]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("buf"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, sym("buf")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, sym("cap")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("n"), sym("i64"), 0],
                                    vec![sym("got"), sym("i64"), 0],
                                    vec![sym("failed"), sym("i64"), 0],
                                    vec![sym("peek_buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]]
                                ],
                                vec![
                                    sym("while"),
                                    vec![sym("=="), 1, 1],
                                    vec![
                                        sym("if"),
                                        vec![sym(">="), sym("deadline"), 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("left"), sym("i64"), vec![sym("-"), sym("deadline"), vec![sym("call"), "rt_w1s_now_ns"]]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("<="), sym("left"), 0],
                                                vec![sym("progn"), vec![sym("set!"), sym("failed"), 1], vec![sym("break")]]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("u>="), sym("n"), sym("cap")],
                                        vec![sym("progn"), vec![sym("set!"), sym("failed"), 1], vec![sym("break")]]
                                    ],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("rem_cap"), sym("i64"), vec![sym("-"), sym("cap"), sym("n")]],
                                            vec![
                                                sym("want"),
                                                sym("i64"),
                                                vec![sym("if"), vec![sym(">"), sym("rem_cap"), 4096], 4096, sym("rem_cap")]
                                            ],
                                            vec![
                                                sym("rc"),
                                                sym("i64"),
                                                vec![sym("sys"), sym("recvfrom"), sym("fd"), sym("peek_buf"), sym("want"), 66, 0, 0]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("rc"), -11],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("wms"), sym("i64"), -1]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">="), sym("deadline"), 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("left"), sym("i64"), vec![sym("-"), sym("deadline"), vec![sym("call"), "rt_w1s_now_ns"]]]],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<="), sym("left"), 0],
                                                            vec![sym("progn"), vec![sym("set!"), sym("failed"), 1], vec![sym("break")]]
                                                        ],
                                                        vec![sym("set!"), sym("wms"), vec![sym("sdiv"), vec![sym("+"), sym("left"), 999999], 1000000]],
                                                        vec![sym("if"), vec![sym("<"), sym("wms"), 1], vec![sym("set!"), sym("wms"), 1]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("ev"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("call"),
                                                                "rt_acr_reactor_wait_fd_key",
                                                                sym("fd"),
                                                                1,
                                                                sym("wms"),
                                                                vec![sym("or"), vec![sym("shl"), 1, 62], vec![sym("+"), vec![sym("sar"), sym("hw"), 3], 1]]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("if"), vec![sym(">"), sym("ev"), 0], vec![sym("continue")]],
                                                    vec![sym("set!"), sym("failed"), 1],
                                                    vec![sym("break")]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("rc"), 0],
                                            vec![sym("progn"), vec![sym("set!"), sym("failed"), 1], vec![sym("break")]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("rc"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("if"), vec![sym(">="), sym("deadline"), 0], vec![sym("set!"), sym("failed"), 1]],
                                                vec![sym("break")]
                                            ]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("j"), sym("i64"), 0], vec![sym("found_nl"), sym("i64"), 0]],
                                            vec![
                                                sym("while"),
                                                vec![sym("<"), sym("j"), sym("rc")],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("=="),
                                                        vec![
                                                            sym("zext"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("peek_buf")], sym("j")]
                                                        ],
                                                        10
                                                    ],
                                                    vec![sym("progn"), vec![sym("set!"), sym("found_nl"), 1], vec![sym("break")]]
                                                ],
                                                vec![sym("set!"), sym("j"), vec![sym("+"), sym("j"), 1]]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("consume"),
                                                        sym("i64"),
                                                        vec![sym("if"), vec![sym("!="), sym("found_nl"), 0], vec![sym("+"), sym("j"), 1], sym("rc")]
                                                    ],
                                                    vec![sym("off"), sym("i64"), 0],
                                                    vec![sym("c_err"), sym("i64"), 0]
                                                ],
                                                vec![
                                                    sym("while"),
                                                    vec![sym("<"), sym("off"), sym("consume")],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![
                                                                sym("crc"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("sys"),
                                                                    sym("recvfrom"),
                                                                    sym("fd"),
                                                                    vec![sym("+"), vec![sym("+"), sym("buf"), sym("n")], sym("off")],
                                                                    vec![sym("-"), sym("consume"), sym("off")],
                                                                    64,
                                                                    0,
                                                                    0
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), sym("crc"), -4],
                                                            vec![
                                                                sym("progn"),
                                                                vec![
                                                                    sym("if"),
                                                                    vec![
                                                                        sym("and"),
                                                                        vec![sym(">="), sym("deadline"), 0],
                                                                        vec![sym("<="), vec![sym("-"), sym("deadline"), vec![sym("call"), "rt_w1s_now_ns"]], 0]
                                                                    ],
                                                                    vec![sym("progn"), vec![sym("set!"), sym("c_err"), 1], vec![sym("break")]]
                                                                ],
                                                                vec![sym("continue")]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("=="), sym("crc"), -11],
                                                            vec![
                                                                sym("let"),
                                                                vec![vec![sym("wms"), sym("i64"), -1]],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym(">="), sym("deadline"), 0],
                                                                    vec![
                                                                        sym("let"),
                                                                        vec![vec![sym("left"), sym("i64"), vec![sym("-"), sym("deadline"), vec![sym("call"), "rt_w1s_now_ns"]]]],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym("<="), sym("left"), 0],
                                                                            vec![sym("progn"), vec![sym("set!"), sym("c_err"), 1], vec![sym("break")]]
                                                                        ],
                                                                        vec![sym("set!"), sym("wms"), vec![sym("sdiv"), vec![sym("+"), sym("left"), 999999], 1000000]],
                                                                        vec![sym("if"), vec![sym("<"), sym("wms"), 1], vec![sym("set!"), sym("wms"), 1]]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("let"),
                                                                    vec![
                                                                        vec![
                                                                            sym("ev"),
                                                                            sym("i64"),
                                                                            vec![
                                                                                sym("call"),
                                                                                "rt_acr_reactor_wait_fd_key",
                                                                                sym("fd"),
                                                                                1,
                                                                                sym("wms"),
                                                                                vec![sym("or"), vec![sym("shl"), 1, 62], vec![sym("+"), vec![sym("sar"), sym("hw"), 3], 1]]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    vec![sym("if"), vec![sym(">"), sym("ev"), 0], vec![sym("continue")]],
                                                                    vec![sym("set!"), sym("c_err"), 1],
                                                                    vec![sym("break")]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<="), sym("crc"), 0],
                                                            vec![sym("progn"), vec![sym("set!"), sym("c_err"), 1], vec![sym("break")]]
                                                        ],
                                                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("crc")]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("c_err"), 0],
                                                    vec![sym("progn"), vec![sym("set!"), sym("failed"), 1], vec![sym("break")]]
                                                ],
                                                vec![sym("set!"), sym("got"), 1],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("found_nl"), 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), sym("j")]],
                                                        vec![sym("break")]
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("n"), vec![sym("+"), sym("n"), sym("consume")]]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_acr_reactor_del_fd", sym("fd")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65520]], 0, 0],
                                vec![sym("sys-void"), sym("close"), sym("fd")],
                                vec![
                                    sym("if"),
                                    vec![sym("or"), vec![sym("!="), sym("failed"), 0], vec![sym("=="), sym("got"), 0]],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                                        vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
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
                                    ],
                                    vec![sym("set!"), sym("n"), vec![sym("-"), sym("n"), 1]]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("s"), sym("val"), vec![sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("n")]]],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 88]], 0, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 312]], 0, 0],
                                    vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("cap")],
                                    vec![sym("ret"), sym("s")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_unix_read_line",
            vec![vec![sym("h"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_acr_ux_read_line_impl", sym("h"), 16777216, -1]
        ],
        vec![
            sym("routine"),
            "rt_acr_unix_read_line_bounded",
            vec![
                vec![sym("h"), sym("val")],
                vec![sym("max_bytes"), sym("val")],
                vec![sym("timeout_ms"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![
                sym("let"),
                vec![
                    vec![sym("mw"), sym("i64"), vec![sym("val->i64"), sym("max_bytes")]],
                    vec![sym("tw"), sym("i64"), vec![sym("val->i64"), sym("timeout_ms")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("mw"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("tw"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("mb"), sym("i64"), vec![sym("sar"), sym("mw"), 3]],
                        vec![sym("tm"), sym("i64"), vec![sym("sar"), sym("tw"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("mb"), 1],
                            vec![sym(">"), sym("mb"), 16777216],
                            vec![sym("<"), sym("tm"), 1],
                            vec![sym(">"), sym("tm"), 60000]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![sym("tailcall"), "rt_acr_ux_read_line_impl", sym("h"), sym("mb"), sym("tm")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_ux_write_impl",
            vec![vec![sym("h"), sym("val")], vec![sym("s"), sym("val")], vec![sym("tmo_ms"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]],
                    vec![sym("sw"), sym("i64"), vec![sym("val->i64"), sym("s")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("sw"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("fd"),
                            sym("i64"),
                            vec![sym("call"), "rt_w1s_ux_fd_get", vec![sym("sar"), sym("hw"), 3], 0]
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("let"),
                        vec![vec![sym("deadline"), sym("i64"), -1]],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("tmo_ms"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("now"), 0],
                                    vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("fd")], vec![sym("ret"), vec![None]]]
                                ],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("dl"), sym("i64")], vec![sym("ovf"), sym("b1")]],
                                    vec![sym("add-ovf"), sym("now"), vec![sym("*"), sym("tmo_ms"), 1000000]],
                                    vec![
                                        sym("if"),
                                        sym("ovf"),
                                        vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("fd")], vec![sym("ret"), vec![None]]]
                                    ],
                                    vec![sym("set!"), sym("deadline"), sym("dl")]
                                ]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("slen"),
                                    sym("i64"),
                                    vec![
                                        sym("load"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2]],
                                        8
                                    ]
                                ],
                                vec![sym("off"), sym("i64"), 0],
                                vec![sym("ok"), sym("i64"), 1]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("off"), sym("slen")],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("deadline"), 0],
                                    vec![
                                        sym("if"),
                                        vec![sym("<="), vec![sym("-"), sym("deadline"), vec![sym("call"), "rt_w1s_now_ns"]], 0],
                                        vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                    ]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("p"),
                                            sym("i64"),
                                            vec![sym("+"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("s")], 2], 16], sym("off")]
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
                                            vec![vec![sym("wms"), sym("i64"), -1]],
                                            vec![
                                                sym("if"),
                                                vec![sym(">="), sym("deadline"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("left"), sym("i64"), vec![sym("-"), sym("deadline"), vec![sym("call"), "rt_w1s_now_ns"]]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<="), sym("left"), 0],
                                                        vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                                    ],
                                                    vec![sym("set!"), sym("wms"), vec![sym("sdiv"), vec![sym("+"), sym("left"), 999999], 1000000]],
                                                    vec![sym("if"), vec![sym("<"), sym("wms"), 1], vec![sym("set!"), sym("wms"), 1]]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("ev"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("call"),
                                                            "rt_acr_reactor_wait_fd_key",
                                                            sym("fd"),
                                                            4,
                                                            sym("wms"),
                                                            vec![sym("or"), vec![sym("shl"), 1, 62], vec![sym("+"), vec![sym("sar"), sym("hw"), 3], 1]]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("if"), vec![sym(">"), sym("ev"), 0], vec![sym("continue")]],
                                                vec![sym("set!"), sym("ok"), 0],
                                                vec![sym("break")]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<="), sym("rc"), 0],
                                        vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                    ],
                                    vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                                ]
                            ],
                            vec![sym("call-void"), "rt_acr_reactor_del_fd", sym("fd")],
                            vec![sym("sys-void"), sym("close"), sym("fd")],
                            vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("ok"), 0], vec![sym("true")], vec![None]]]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_unix_write",
            vec![vec![sym("h"), sym("val")], vec![sym("s"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![sym("tailcall"), "rt_acr_ux_write_impl", sym("h"), sym("s"), -1]
        ],
        vec![
            sym("routine"),
            "rt_acr_unix_write_bounded",
            vec![vec![sym("h"), sym("val")], vec![sym("s"), sym("val")], vec![sym("timeout_ms"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![
                sym("let"),
                vec![vec![sym("tw"), sym("i64"), vec![sym("val->i64"), sym("timeout_ms")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("tw"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("tm"), sym("i64"), vec![sym("sar"), sym("tw"), 3]]],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("tm"), 1], vec![sym(">"), sym("tm"), 60000]],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![sym("tailcall"), "rt_acr_ux_write_impl", sym("h"), sym("s"), sym("tm")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_unix_close",
            vec![vec![sym("h"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_ux_sb_chk"],
            vec![
                sym("let"),
                vec![vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("h")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("uh"), sym("i64"), vec![sym("sar"), sym("hw"), 3]],
                        vec![sym("fd"), sym("i64"), vec![sym("call"), "rt_w1s_ux_fd_get", sym("uh"), 1]]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                    vec![sym("sys-void"), sym("shutdown"), sym("fd"), 2],
                    vec![
                        sym("call-void"),
                        "rt_acr_reactor_cancel_key",
                        vec![sym("or"), vec![sym("shl"), 1, 62], vec![sym("+"), sym("uh"), 1]]
                    ],
                    vec![sym("call-void"), "rt_acr_reactor_del_fd", sym("fd")],
                    vec![sym("sys-void"), sym("close"), sym("fd")],
                    vec![sym("ret"), vec![sym("true")]]
                ]
            ]
        ]
    ]
}

/// Return Alien-S v2 routines for the owned TCP handle table and all 6 non-blocking IPv4 TCP primitives.
// local
fn xa_acr_reactor_tcp_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_tcp_fd_lock_ptr",
            vec![vec![sym("h"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("ret"),
                vec![
                    sym("+"),
                    vec![sym("sym-addr"), "acr_tcp_fd_locks"],
                    vec![sym("shl"), vec![sym("and"), sym("h"), 7], 6]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_fd_publish",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_acr_tcp_fd_publish_kind", sym("fd"), 0]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_fd_publish_stream",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_acr_tcp_fd_publish_kind", sym("fd"), 1]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_fd_publish_kind",
            vec![vec![sym("fd"), sym("i64")], vec![sym("kind"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("fd"), 0], vec![sym("u>="), sym("fd"), 65536]],
                vec![
                    sym("progn"),
                    vec![sym("if"), vec![sym(">="), sym("fd"), 0], vec![sym("sys-void"), sym("close"), sym("fd")]],
                    vec![sym("ret"), vec![None]]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("init_lk"), sym("i64"), vec![sym("sym-addr"), "acr_tcp_fd_lock"]],
                    vec![sym("tp"), sym("i64"), vec![sym("sym-addr"), "acr_tcp_fd_tbl"]]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("init_lk")],
                vec![
                    sym("let"),
                    vec![vec![sym("tbl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tp")], 0]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("tbl"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("tbl"), vec![sym("sys"), sym("mmap"), 0, 262144, 3, 34, -1, 0]],
                            vec![
                                sym("if"),
                                vec![sym("or"), vec![sym("<="), sym("tbl"), 0], vec![sym("u>"), sym("tbl"), -4096]],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_spin_unlock", sym("init_lk")],
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("tp")], 0, sym("tbl")]
                        ]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("init_lk")],
                    vec![
                        sym("let"),
                        vec![vec![sym("i"), sym("i64"), 0], vec![sym("h"), sym("i64"), -1]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("i"), 4096],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("lk"), sym("i64"), vec![sym("call"), "rt_acr_tcp_fd_lock_ptr", sym("i")]],
                                    vec![sym("ep"), sym("i64"), vec![sym("+"), sym("tbl"), vec![sym("shl"), sym("i"), 6]]]
                                ],
                                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8], 0],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("gen"),
                                                sym("i64"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("+"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0], 1],
                                                    281474976710655
                                                ]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym("=="), sym("gen"), 0], vec![sym("set!"), sym("gen"), 1]],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0, sym("gen")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 16, 0],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 24, sym("kind")],
                                        vec![
                                            sym("store-rel"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("ep")],
                                            8,
                                            vec![sym("+"), sym("fd"), 1]
                                        ],
                                        vec![sym("set!"), sym("h"), vec![sym("or"), sym("i"), vec![sym("shl"), sym("gen"), 12]]]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
                            ],
                            vec![sym("if"), vec![sym(">="), sym("h"), 0], vec![sym("break")]],
                            vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("h"), 0],
                            vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("fd")], vec![sym("ret"), vec![None]]]
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("h"), 3]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_fd_slot_locked",
            vec![vec![sym("h"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("h"), 4096], vec![sym("u>="), sym("h"), 1152921504606846976]],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tbl"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_fd_tbl"]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tbl"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("ep"),
                            sym("i64"),
                            vec![sym("+"), sym("tbl"), vec![sym("shl"), vec![sym("and"), sym("h"), 4095], 6]]
                        ],
                        vec![sym("st"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), vec![sym("and"), sym("st"), 131071], 0],
                            vec![sym("!="), vec![sym("and"), sym("st"), 131072], 0],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0],
                                vec![sym("shr"), sym("h"), 12]
                            ]
                        ],
                        vec![sym("ret"), 0]
                    ],
                    vec![sym("ret"), sym("ep")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_fd_live_p",
            vec![vec![sym("h"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("h"), 4096], vec![sym("u>="), sym("h"), 1152921504606846976]],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tbl"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_fd_tbl"]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tbl"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("ep"),
                            sym("i64"),
                            vec![sym("+"), sym("tbl"), vec![sym("shl"), vec![sym("and"), sym("h"), 4095], 6]]
                        ],
                        vec![sym("st"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8]],
                        vec![sym("gen"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0]]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), vec![sym("and"), sym("st"), 131071], 0],
                                vec![sym("=="), vec![sym("and"), sym("st"), 131072], 0],
                                vec![sym("=="), sym("gen"), vec![sym("shr"), sym("h"), 12]]
                            ],
                            1,
                            0
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_fd_get",
            vec![vec![sym("h"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("h"), 4096], vec![sym("u>="), sym("h"), 1152921504606846976]],
                vec![sym("ret"), -1]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tbl"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_fd_tbl"]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tbl"), 0], vec![sym("ret"), -1]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("ep"),
                            sym("i64"),
                            vec![sym("+"), sym("tbl"), vec![sym("shl"), vec![sym("and"), sym("h"), 4095], 6]]
                        ],
                        vec![sym("want_gen"), sym("i64"), vec![sym("shr"), sym("h"), 12]],
                        vec![sym("fd_res"), sym("i64"), -1],
                        vec![sym("done"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("=="), sym("done"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("st"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), vec![sym("and"), sym("st"), 131071], 0],
                                    vec![sym("!="), vec![sym("and"), sym("st"), 131072], 0],
                                    vec![sym(">="), vec![sym("and"), vec![sym("shr"), sym("st"), 20], 4294967295], 4294967294]
                                ],
                                vec![sym("ret"), -1]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0],
                                    sym("want_gen")
                                ],
                                vec![sym("ret"), -1]
                            ],
                            vec![
                                sym("let-mv"),
                                vec![vec![sym("seen"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                vec![
                                    sym("cas"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("ep")],
                                    8,
                                    sym("st"),
                                    vec![sym("+"), sym("st"), 1048576]
                                ],
                                vec![
                                    sym("if"),
                                    sym("ok"),
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("g2"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("g2"), sym("want_gen")],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("fd_res"), vec![sym("-"), vec![sym("and"), sym("st"), 131071], 1]],
                                                vec![sym("set!"), sym("done"), 1]
                                            ],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("call-void"),
                                                    "rt_acr_tcp_fd_put",
                                                    vec![sym("or"), vec![sym("and"), sym("h"), 4095], vec![sym("shl"), sym("g2"), 12]]
                                                ],
                                                vec![sym("ret"), -1]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("fd_res")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_fd_take",
            vec![vec![sym("h"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("lk"), sym("i64"), vec![sym("call"), "rt_acr_tcp_fd_lock_ptr", sym("h")]]],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("ep"), sym("i64"), 0],
                        vec![sym("fd_res"), sym("i64"), -1],
                        vec![sym("done"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("=="), sym("done"), 0],
                        vec![sym("set!"), sym("ep"), vec![sym("call"), "rt_acr_tcp_fd_slot_locked", sym("h")]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("ep"), 0],
                            vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret"), -1]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("st"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8]]],
                            vec![
                                sym("let-mv"),
                                vec![vec![sym("seen"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                vec![
                                    sym("cas"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("ep")],
                                    8,
                                    sym("st"),
                                    vec![sym("+"), vec![sym("or"), sym("st"), 131072], 1048576]
                                ],
                                vec![
                                    sym("if"),
                                    sym("ok"),
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("fd_res"), vec![sym("-"), vec![sym("and"), sym("st"), 131071], 1]],
                                        vec![sym("set!"), sym("done"), 1]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                    vec![sym("ret"), sym("fd_res")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_fd_put",
            vec![vec![sym("h"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("h"), 4096], vec![sym("u>="), sym("h"), 1152921504606846976]],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("tbl"),
                        sym("i64"),
                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_fd_tbl"]], 0]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("tbl"), 0], vec![sym("ret")]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("ep"),
                            sym("i64"),
                            vec![sym("+"), sym("tbl"), vec![sym("shl"), vec![sym("and"), sym("h"), 4095], 6]]
                        ],
                        vec![sym("want_gen"), sym("i64"), vec![sym("shr"), sym("h"), 12]],
                        vec![sym("done"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("=="), sym("done"), 0],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("st"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8]],
                                vec![sym("refs"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("st"), 20], 4294967295]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("=="), vec![sym("and"), sym("st"), 131071], 0],
                                    vec![sym("=="), sym("refs"), 0],
                                    vec![
                                        sym("!="),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0],
                                        sym("want_gen")
                                    ]
                                ],
                                vec![sym("ret")]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), vec![sym("and"), sym("st"), 131072], 0],
                                    vec![sym("=="), sym("refs"), 1]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("lk"), sym("i64"), vec![sym("call"), "rt_acr_tcp_fd_lock_ptr", sym("h")]],
                                        vec![sym("cfd"), sym("i64"), -1]
                                    ],
                                    vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![sym("st2"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8]],
                                            vec![sym("refs2"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("st2"), 20], 4294967295]]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("or"),
                                                vec![sym("=="), vec![sym("and"), sym("st2"), 131071], 0],
                                                vec![sym("=="), sym("refs2"), 0],
                                                vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 0], sym("want_gen")]
                                            ],
                                            vec![sym("set!"), sym("done"), 1],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym("!="), vec![sym("and"), sym("st2"), 131072], 0],
                                                    vec![sym("=="), sym("refs2"), 1]
                                                ],
                                                vec![
                                                    sym("let-mv"),
                                                    vec![vec![sym("seen"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                                    vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("ep")], 8, sym("st2"), 0],
                                                    vec![
                                                        sym("if"),
                                                        sym("ok"),
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("set!"), sym("cfd"), vec![sym("-"), vec![sym("and"), sym("st2"), 131071], 1]],
                                                            vec![sym("set!"), sym("done"), 1]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let-mv"),
                                                    vec![vec![sym("seen"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                                    vec![
                                                        sym("cas"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), sym("ep")],
                                                        8,
                                                        sym("st2"),
                                                        vec![sym("-"), sym("st2"), 1048576]
                                                    ],
                                                    vec![sym("if"), sym("ok"), vec![sym("set!"), sym("done"), 1]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                    vec![
                                        sym("if"),
                                        vec![sym(">="), sym("cfd"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_acr_reactor_del_fd", sym("cfd")],
                                            vec![sym("sys-void"), sym("close"), sym("cfd")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("seen"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                    vec![
                                        sym("cas"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("ep")],
                                        8,
                                        sym("st"),
                                        vec![sym("-"), sym("st"), 1048576]
                                    ],
                                    vec![sym("if"), sym("ok"), vec![sym("set!"), sym("done"), 1]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_net_wait_dl",
            vec![vec![sym("deadline"), sym("i64")], vec![sym("tmo_ms"), sym("i64")]],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                vec![sym("if"), vec![sym("<"), sym("now"), 0], vec![sym("ret"), -1, -1]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("dl0"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("deadline"), 0],
                                vec![
                                    sym("+"),
                                    sym("now"),
                                    vec![
                                        sym("*"),
                                        vec![sym("if"), vec![sym(">"), sym("tmo_ms"), 86400000], 86400000, sym("tmo_ms")],
                                        1000000
                                    ]
                                ],
                                sym("deadline")
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("left"), sym("i64"), vec![sym("-"), sym("dl0"), sym("now")]]],
                        vec![sym("if"), vec![sym("<="), sym("left"), 0], vec![sym("ret"), -1, -1]],
                        vec![
                            sym("let"),
                            vec![vec![sym("wms"), sym("i64"), vec![sym("sdiv"), vec![sym("+"), sym("left"), 999999], 1000000]]],
                            vec![
                                sym("ret"),
                                sym("dl0"),
                                vec![
                                    sym("+"),
                                    sym("now"),
                                    vec![sym("*"), vec![sym("if"), vec![sym("<"), sym("wms"), 1], 1, sym("wms")], 1000000]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_connect_wait",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("tmo_ms"), sym("i64")],
                vec![sym("deadline"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("so_err"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("optlen"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("pfd"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("let"),
                        vec![vec![sym("wms"), sym("i64"), -1]],
                        vec![sym("if"), vec![sym("=="), sym("tmo_ms"), 0], vec![sym("ret"), 0]],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("tmo_ms"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("left"), sym("i64"), vec![sym("-"), sym("deadline"), vec![sym("call"), "rt_w1s_now_ns"]]]],
                                vec![sym("if"), vec![sym("<="), sym("left"), 0], vec![sym("ret"), 0]],
                                vec![sym("set!"), sym("wms"), vec![sym("sdiv"), vec![sym("+"), sym("left"), 999999], 1000000]],
                                vec![sym("if"), vec![sym("<"), sym("wms"), 1], vec![sym("set!"), sym("wms"), 1]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<="), vec![sym("call"), "rt_acr_reactor_wait_fd", sym("fd"), 4, sym("wms")], 0],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("store"),
                            sym("i32"),
                            vec![sym("i64->ptr"), sym("so_err")],
                            0,
                            vec![sym("trunc"), sym("i32"), 0]
                        ],
                        vec![
                            sym("store"),
                            sym("i32"),
                            vec![sym("i64->ptr"), sym("optlen")],
                            0,
                            vec![sym("trunc"), sym("i32"), 4]
                        ],
                        vec![
                            sym("impl"),
                            vec![
                                sym("apple"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![
                                            sym("<"),
                                            vec![sym("call"), "rt_pal_getsockopt", sym("fd"), 1, 4, sym("so_err"), sym("optlen")],
                                            0
                                        ],
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("so_err")], 0]
                                            ],
                                            0
                                        ]
                                    ],
                                    vec![sym("ret"), 0]
                                ]
                            ],
                            vec![
                                sym("portable"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![
                                            sym("<"),
                                            vec![sym("sys"), sym("getsockopt"), sym("fd"), 1, 4, sym("so_err"), sym("optlen")],
                                            0
                                        ],
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("so_err")], 0]
                                            ],
                                            0
                                        ]
                                    ],
                                    vec![sym("ret"), 0]
                                ]
                            ]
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
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 8, 0],
                        vec![
                            sym("if"),
                            vec![sym(">"), vec![sym("sys"), sym("ppoll"), sym("pfd"), 1, sym("ts"), 0, 8], 0],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("rev"),
                                        sym("i64"),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("pfd")], 6]]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("rev"), 24], 0], vec![sym("ret"), 0]],
                                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("rev"), 4], 0], vec![sym("ret"), 1]]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_listen",
            vec![vec![sym("port_val"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![
                sym("let"),
                vec![vec![sym("pw"), sym("i64"), vec![sym("val->i64"), sym("port_val")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("pw"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("raw_p"), sym("i64"), vec![sym("sar"), sym("pw"), 3]],
                        vec![sym("bind_ip"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("raw_p"), 0], 0, 16777343]],
                        vec![
                            sym("port"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("<"), sym("raw_p"), 0], vec![sym("-"), 0, sym("raw_p")], sym("raw_p")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("port"), 0], vec![sym(">"), sym("port"), 65535]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("lfd"), sym("i64"), vec![sym("sys"), sym("socket"), 2, 526337, 0]]],
                        vec![sym("if"), vec![sym("<"), sym("lfd"), 0], vec![sym("ret"), vec![None]]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("one_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                                vec![sym("sa_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                                vec![sym("sa_out_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                                vec![sym("alen_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("one_i")],
                                0,
                                vec![sym("trunc"), sym("i32"), 1]
                            ],
                            vec![sym("sys-void"), sym("setsockopt"), sym("lfd"), 1, 2, sym("one_i"), 4],
                            vec![sym("memset"), vec![sym("i64->ptr"), sym("sa_i")], 0, 16],
                            vec![
                                sym("store"),
                                sym("i16"),
                                vec![sym("i64->ptr"), sym("sa_i")],
                                0,
                                vec![sym("trunc"), sym("i16"), 2]
                            ],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("sa_i")],
                                2,
                                vec![sym("trunc"), sym("i8"), vec![sym("and"), vec![sym("shr"), sym("port"), 8], 255]]
                            ],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("sa_i")],
                                3,
                                vec![sym("trunc"), sym("i8"), vec![sym("and"), sym("port"), 255]]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("sa_i")],
                                4,
                                vec![sym("trunc"), sym("i32"), sym("bind_ip")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("sys"), sym("bind"), sym("lfd"), sym("sa_i"), 16], 0],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("lfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("sys"), sym("listen"), sym("lfd"), 1024], 0],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("lfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![sym("memset"), vec![sym("i64->ptr"), sym("sa_out_i")], 0, 16],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("alen_i")],
                                0,
                                vec![sym("trunc"), sym("i32"), 16]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("<"),
                                    vec![sym("call"), "rt_acr_sys_getsockname", sym("lfd"), sym("sa_out_i"), sym("alen_i")],
                                    0
                                ],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("lfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("hi"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sa_out_i")], 2]
                                        ]
                                    ],
                                    vec![
                                        sym("lo"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sa_out_i")], 3]
                                        ]
                                    ],
                                    vec![sym("bport"), sym("i64"), vec![sym("or"), vec![sym("shl"), sym("hi"), 8], sym("lo")]],
                                    vec![sym("pub"), sym("val"), vec![sym("call"), "rt_acr_tcp_fd_publish", sym("lfd")]]
                                ],
                                vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("pub")], 7], vec![sym("ret"), vec![None]]],
                                vec![
                                    sym("tailcall"),
                                    "rt_b_cons",
                                    sym("pub"),
                                    vec![sym("fix-word"), vec![sym("shl"), sym("bport"), 3]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_listen_reuseport",
            vec![vec![sym("port_val"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![
                sym("let"),
                vec![vec![sym("pw"), sym("i64"), vec![sym("val->i64"), sym("port_val")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("pw"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("raw_p"), sym("i64"), vec![sym("sar"), sym("pw"), 3]],
                        vec![sym("bind_ip"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("raw_p"), 0], 0, 16777343]],
                        vec![
                            sym("port"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("<"), sym("raw_p"), 0], vec![sym("-"), 0, sym("raw_p")], sym("raw_p")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("port"), 0], vec![sym(">"), sym("port"), 65535]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("lfd"), sym("i64"), vec![sym("sys"), sym("socket"), 2, 526337, 0]]],
                        vec![sym("if"), vec![sym("<"), sym("lfd"), 0], vec![sym("ret"), vec![None]]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("one_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                                vec![sym("sa_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                                vec![sym("sa_out_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                                vec![sym("alen_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("one_i")],
                                0,
                                vec![sym("trunc"), sym("i32"), 1]
                            ],
                            vec![sym("sys-void"), sym("setsockopt"), sym("lfd"), 1, 2, sym("one_i"), 4],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("sys"), sym("setsockopt"), sym("lfd"), 1, 15, sym("one_i"), 4], 0],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("lfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![sym("memset"), vec![sym("i64->ptr"), sym("sa_i")], 0, 16],
                            vec![
                                sym("store"),
                                sym("i16"),
                                vec![sym("i64->ptr"), sym("sa_i")],
                                0,
                                vec![sym("trunc"), sym("i16"), 2]
                            ],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("sa_i")],
                                2,
                                vec![sym("trunc"), sym("i8"), vec![sym("and"), vec![sym("shr"), sym("port"), 8], 255]]
                            ],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("sa_i")],
                                3,
                                vec![sym("trunc"), sym("i8"), vec![sym("and"), sym("port"), 255]]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("sa_i")],
                                4,
                                vec![sym("trunc"), sym("i32"), sym("bind_ip")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("sys"), sym("bind"), sym("lfd"), sym("sa_i"), 16], 0],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("lfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("sys"), sym("listen"), sym("lfd"), 1024], 0],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("lfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![sym("memset"), vec![sym("i64->ptr"), sym("sa_out_i")], 0, 16],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("alen_i")],
                                0,
                                vec![sym("trunc"), sym("i32"), 16]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("<"),
                                    vec![sym("call"), "rt_acr_sys_getsockname", sym("lfd"), sym("sa_out_i"), sym("alen_i")],
                                    0
                                ],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("lfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("hi"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sa_out_i")], 2]
                                        ]
                                    ],
                                    vec![
                                        sym("lo"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sa_out_i")], 3]
                                        ]
                                    ],
                                    vec![sym("bport"), sym("i64"), vec![sym("or"), vec![sym("shl"), sym("hi"), 8], sym("lo")]],
                                    vec![sym("pub"), sym("val"), vec![sym("call"), "rt_acr_tcp_fd_publish", sym("lfd")]]
                                ],
                                vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("pub")], 7], vec![sym("ret"), vec![None]]],
                                vec![
                                    sym("tailcall"),
                                    "rt_b_cons",
                                    sym("pub"),
                                    vec![sym("fix-word"), vec![sym("shl"), sym("bport"), 3]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp6_listen_reuseport",
            vec![vec![sym("port_val"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![
                sym("let"),
                vec![vec![sym("pw"), sym("i64"), vec![sym("val->i64"), sym("port_val")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("pw"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("raw_p"), sym("i64"), vec![sym("sar"), sym("pw"), 3]],
                        vec![sym("loopback"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("raw_p"), 0], 0, 1]],
                        vec![
                            sym("port"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("<"), sym("raw_p"), 0], vec![sym("-"), 0, sym("raw_p")], sym("raw_p")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("port"), 0], vec![sym(">"), sym("port"), 65535]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("lfd"), sym("i64"), vec![sym("sys"), sym("socket"), 10, 526337, 0]]],
                        vec![sym("if"), vec![sym("<"), sym("lfd"), 0], vec![sym("ret"), vec![None]]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("one_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                                vec![sym("sa_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]],
                                vec![sym("sa_out_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]],
                                vec![sym("alen_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("one_i")],
                                0,
                                vec![sym("trunc"), sym("i32"), 1]
                            ],
                            vec![sym("sys-void"), sym("setsockopt"), sym("lfd"), 1, 2, sym("one_i"), 4],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("sys"), sym("setsockopt"), sym("lfd"), 1, 15, sym("one_i"), 4], 0],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("lfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![sym("memset"), vec![sym("i64->ptr"), sym("sa_i")], 0, 28],
                            vec![
                                sym("store"),
                                sym("i16"),
                                vec![sym("i64->ptr"), sym("sa_i")],
                                0,
                                vec![sym("trunc"), sym("i16"), 10]
                            ],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("sa_i")],
                                2,
                                vec![sym("trunc"), sym("i8"), vec![sym("and"), vec![sym("shr"), sym("port"), 8], 255]]
                            ],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("sa_i")],
                                3,
                                vec![sym("trunc"), sym("i8"), vec![sym("and"), sym("port"), 255]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("loopback"), 0],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("sa_i")],
                                    23,
                                    vec![sym("trunc"), sym("i8"), 1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("sys"), sym("bind"), sym("lfd"), sym("sa_i"), 28], 0],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("lfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("sys"), sym("listen"), sym("lfd"), 1024], 0],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("lfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![sym("memset"), vec![sym("i64->ptr"), sym("sa_out_i")], 0, 28],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("alen_i")],
                                0,
                                vec![sym("trunc"), sym("i32"), 28]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("<"),
                                    vec![sym("call"), "rt_acr_sys_getsockname", sym("lfd"), sym("sa_out_i"), sym("alen_i")],
                                    0
                                ],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("lfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("hi"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sa_out_i")], 2]
                                        ]
                                    ],
                                    vec![
                                        sym("lo"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sa_out_i")], 3]
                                        ]
                                    ],
                                    vec![sym("bport"), sym("i64"), vec![sym("or"), vec![sym("shl"), sym("hi"), 8], sym("lo")]],
                                    vec![sym("pub"), sym("val"), vec![sym("call"), "rt_acr_tcp_fd_publish", sym("lfd")]]
                                ],
                                vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("pub")], 7], vec![sym("ret"), vec![None]]],
                                vec![
                                    sym("tailcall"),
                                    "rt_b_cons",
                                    sym("pub"),
                                    vec![sym("fix-word"), vec![sym("shl"), sym("bport"), 3]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_accept",
            vec![vec![sym("lfd_val"), sym("val")], vec![sym("timeout_ms_val"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![
                sym("let"),
                vec![
                    vec![sym("lw"), sym("i64"), vec![sym("val->i64"), sym("lfd_val")]],
                    vec![sym("tw"), sym("i64"), vec![sym("val->i64"), sym("timeout_ms_val")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("lw"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("tw"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("lh"), sym("i64"), vec![sym("sar"), sym("lw"), 3]],
                        vec![sym("lfd"), sym("i64"), vec![sym("call"), "rt_acr_tcp_fd_get", sym("lh")]],
                        vec![sym("tmo_ms"), sym("i64"), vec![sym("sar"), sym("tw"), 3]],
                        vec![sym("deadline"), sym("i64"), -1],
                        vec![sym("cfd"), sym("i64"), -1]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("lfd"), 0], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("while"),
                        vec![sym("=="), 1, 1],
                        vec![sym("set!"), sym("cfd"), vec![sym("sys"), sym("accept4"), sym("lfd"), 0, 0, 526336]],
                        vec![sym("if"), vec![sym("=="), sym("cfd"), -4], vec![sym("continue")]],
                        vec![sym("if"), vec![sym(">="), sym("cfd"), 0], vec![sym("break")]],
                        vec![sym("if"), vec![sym("!="), sym("cfd"), -11], vec![sym("break")]],
                        vec![sym("if"), vec![sym("=="), sym("tmo_ms"), 0], vec![sym("break")]],
                        vec![
                            sym("let"),
                            vec![vec![sym("wdl"), sym("i64"), -1]],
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
                                vec![sym("break")]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("<="),
                                    vec![
                                        sym("call"),
                                        "rt_acr_reactor_wait_fd_dl",
                                        sym("lfd"),
                                        1,
                                        sym("wdl"),
                                        vec![sym("+"), sym("lh"), 1]
                                    ],
                                    0
                                ],
                                vec![sym("break")]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("lh")],
                    vec![sym("if"), vec![sym("<"), sym("cfd"), 0], vec![sym("ret"), vec![None]]],
                    vec![
                        sym("let"),
                        vec![vec![sym("one_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]],
                        vec![
                            sym("store"),
                            sym("i32"),
                            vec![sym("i64->ptr"), sym("one_i")],
                            0,
                            vec![sym("trunc"), sym("i32"), 1]
                        ],
                        vec![sym("sys-void"), sym("setsockopt"), sym("cfd"), 6, 1, sym("one_i"), 4],
                        vec![sym("tailcall"), "rt_acr_tcp_fd_publish_stream", sym("cfd")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_connect",
            vec![
                vec![sym("host_str"), sym("val")],
                vec![sym("port_val"), sym("val")],
                vec![sym("timeout_ms_val"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![
                sym("let"),
                vec![
                    vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("host_str")]],
                    vec![sym("pw"), sym("i64"), vec![sym("val->i64"), sym("port_val")]],
                    vec![sym("tw"), sym("i64"), vec![sym("val->i64"), sym("timeout_ms_val")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("pw"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("tw"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("ho"), sym("i64"), vec![sym("-"), sym("hw"), 2]],
                        vec![sym("hlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ho")], 8]],
                        vec![sym("port"), sym("i64"), vec![sym("sar"), sym("pw"), 3]],
                        vec![sym("tmo_ms"), sym("i64"), vec![sym("sar"), sym("tw"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("port"), 1], vec![sym(">"), sym("port"), 65535]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("ip"),
                                sym("i64"),
                                vec![sym("call"), "rt_w2p_parse_ipv4", vec![sym("+"), sym("ho"), 16], sym("hlen")]
                            ]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("ip"), 0], vec![sym("ret"), vec![None]]],
                        vec![
                            sym("let"),
                            vec![vec![sym("fd"), sym("i64"), vec![sym("sys"), sym("socket"), 2, 526337, 0]]],
                            vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("one_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                                    vec![sym("sa_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                                    vec![sym("deadline"), sym("i64"), -1]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("one_i")],
                                    0,
                                    vec![sym("trunc"), sym("i32"), 1]
                                ],
                                vec![sym("sys-void"), sym("setsockopt"), sym("fd"), 6, 1, sym("one_i"), 4],
                                vec![sym("memset"), vec![sym("i64->ptr"), sym("sa_i")], 0, 16],
                                vec![
                                    sym("store"),
                                    sym("i16"),
                                    vec![sym("i64->ptr"), sym("sa_i")],
                                    0,
                                    vec![sym("trunc"), sym("i16"), 2]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("sa_i")],
                                    2,
                                    vec![sym("trunc"), sym("i8"), vec![sym("and"), vec![sym("shr"), sym("port"), 8], 255]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("sa_i")],
                                    3,
                                    vec![sym("trunc"), sym("i8"), vec![sym("and"), sym("port"), 255]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("sa_i")],
                                    4,
                                    vec![sym("trunc"), sym("i32"), sym("ip")]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("tmo_ms"), 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("now"), 0],
                                            vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("fd")], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("tc"),
                                                    sym("i64"),
                                                    vec![sym("if"), vec![sym(">"), sym("tmo_ms"), 86400000], 86400000, sym("tmo_ms")]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("deadline"), vec![sym("+"), sym("now"), vec![sym("*"), sym("tc"), 1000000]]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("connect"), sym("fd"), sym("sa_i"), 16]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("rc"), 0],
                                        vec![sym("tailcall"), "rt_acr_tcp_fd_publish_stream", sym("fd")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("=="), sym("rc"), -115],
                                            vec![sym("=="), sym("rc"), -114],
                                            vec![sym("=="), sym("rc"), -4]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("=="),
                                                    vec![sym("call"), "rt_acr_connect_wait", sym("fd"), sym("tmo_ms"), sym("deadline")],
                                                    0
                                                ],
                                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("fd")], vec![sym("ret"), vec![None]]]
                                            ],
                                            vec![sym("tailcall"), "rt_acr_tcp_fd_publish_stream", sym("fd")]
                                        ]
                                    ],
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_read",
            vec![
                vec![sym("fd_val"), sym("val")],
                vec![sym("max_bytes_val"), sym("val")],
                vec![sym("timeout_ms_val"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![
                sym("let"),
                vec![
                    vec![sym("fw"), sym("i64"), vec![sym("val->i64"), sym("fd_val")]],
                    vec![sym("mw"), sym("i64"), vec![sym("val->i64"), sym("max_bytes_val")]],
                    vec![sym("tw"), sym("i64"), vec![sym("val->i64"), sym("timeout_ms_val")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("fw"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("mw"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("tw"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("max_b"), sym("i64"), vec![sym("sar"), sym("mw"), 3]],
                        vec![sym("tmo_ms"), sym("i64"), vec![sym("sar"), sym("tw"), 3]],
                        vec![sym("th"), sym("i64"), vec![sym("sar"), sym("fw"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("max_b"), 0], vec![sym(">"), sym("max_b"), 16777216]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("fd"), sym("i64"), vec![sym("call"), "rt_acr_tcp_fd_get", sym("th")]]],
                        vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("max_b"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                vec![sym("ret"), vec![sym("data"), "acr_d_reactor_empty"]]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("sbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                                vec![sym("buf"), sym("i64"), 0],
                                vec![sym("mcap"), sym("i64"), 0],
                                vec![sym("deadline"), sym("i64"), -1],
                                vec![sym("rc"), sym("i64"), -1],
                                vec![
                                    sym("tslot"),
                                    sym("i64"),
                                    vec![
                                        sym("+"),
                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_tcp_fd_tbl"]], 0],
                                        vec![sym("shl"), vec![sym("and"), sym("th"), 4095], 6]
                                    ]
                                ],
                                vec![sym("epp"), sym("i64"), vec![sym("call"), "rt_acr_reactor_fdep_ptr", sym("fd")]],
                                vec![
                                    sym("dtok"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tslot")], 16]
                                ],
                                vec![
                                    sym("wtok"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("dtok"), 0],
                                            vec![sym("!="), sym("epp"), 0],
                                            vec![sym("!="), sym("tmo_ms"), 0]
                                        ],
                                        sym("dtok"),
                                        0
                                    ]
                                ],
                                vec![sym("dlp"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                                vec![sym("rel_used"), sym("i64"), 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("dtok"), 0],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tslot")], 16, 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("max_b"), 4096],
                                vec![sym("set!"), sym("buf"), sym("sbuf")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("cap"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("max_b"), 4095], -4096]],
                                        vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("buf"), sym("m")],
                                    vec![sym("set!"), sym("mcap"), sym("cap")]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("=="), 1, 1],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("e0"),
                                            sym("i64"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("epp"), 0],
                                                0,
                                                vec![
                                                    sym("zext"),
                                                    sym("i64"),
                                                    vec![sym("load-acq"), sym("i32"), vec![sym("i64->ptr"), sym("epp")], 0]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("rc"),
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("wtok"), 0],
                                            -11,
                                            vec![sym("sys"), sym("recvfrom"), sym("fd"), sym("buf"), sym("max_b"), 64, 0, 0]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("rc"), -11],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("and"),
                                                    vec![sym(">"), sym("rc"), 0],
                                                    vec![sym("<"), sym("rc"), sym("max_b")],
                                                    vec![sym("!="), sym("epp"), 0],
                                                    vec![sym("<"), sym("e0"), 2147483648],
                                                    vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tslot")], 24], 1]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("tslot")],
                                                    16,
                                                    vec![sym("+"), sym("e0"), 1]
                                                ]
                                            ],
                                            vec![sym("break")]
                                        ]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("tmo_ms"), 0], vec![sym("break")]],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("wdl"), sym("i64"), -1],
                                        vec![sym("tk"), sym("i64"), sym("wtok")],
                                        vec![sym("relp"), sym("i64"), 0]
                                    ],
                                    vec![sym("set!"), sym("wtok"), 0],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("tmo_ms"), 0],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("rel_used"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("rel_used"), 1],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("dlp")],
                                                    0,
                                                    vec![
                                                        sym("*"),
                                                        vec![sym("if"), vec![sym(">"), sym("tmo_ms"), 86400000], 86400000, sym("tmo_ms")],
                                                        1000000
                                                    ]
                                                ],
                                                vec![sym("set!"), sym("relp"), sym("dlp")]
                                            ],
                                            vec![
                                                sym("let-mv"),
                                                vec![vec![sym("d2"), sym("i64")], vec![sym("w2"), sym("i64")]],
                                                vec![sym("call"), "rt_acr_net_wait_dl", sym("deadline"), sym("tmo_ms")],
                                                vec![sym("set!"), sym("deadline"), sym("d2")],
                                                vec![sym("set!"), sym("wdl"), sym("w2")]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym(">"), sym("tmo_ms"), 0],
                                            vec![sym("=="), sym("relp"), 0],
                                            vec![sym("<"), sym("wdl"), 0]
                                        ],
                                        vec![sym("break")]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("wr"),
                                                sym("i64"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("!="), sym("relp"), 0],
                                                    vec![
                                                        sym("call"),
                                                        "rt_acr_reactor_wait_fd_rel",
                                                        sym("fd"),
                                                        1,
                                                        sym("relp"),
                                                        vec![sym("+"), sym("th"), 1],
                                                        sym("tk")
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("tk"), 0],
                                                        vec![
                                                            sym("call"),
                                                            "rt_acr_reactor_wait_fd_dl",
                                                            sym("fd"),
                                                            1,
                                                            sym("wdl"),
                                                            vec![sym("+"), sym("th"), 1]
                                                        ],
                                                        vec![
                                                            sym("call"),
                                                            "rt_acr_reactor_wait_fd_tok",
                                                            sym("fd"),
                                                            1,
                                                            sym("wdl"),
                                                            vec![sym("+"), sym("th"), 1],
                                                            sym("tk")
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("relp"), 0],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("d"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dlp")], 0]]],
                                                vec![sym("if"), vec![sym(">"), sym("d"), 0], vec![sym("set!"), sym("deadline"), sym("d")]]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym("<="), sym("wr"), 0], vec![sym("break")]]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("rc"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("mcap"), 0],
                                        vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]
                                    ],
                                    vec![
                                        sym("ret"),
                                        vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("data"), "acr_d_reactor_empty"], vec![None]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("out"), sym("val"), vec![sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("rc")]]],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("mcap"), 0],
                                    vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]
                                ],
                                vec![sym("ret"), sym("out")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_write",
            vec![
                vec![sym("fd_val"), sym("val")],
                vec![sym("data_str"), sym("val")],
                vec![sym("timeout_ms_val"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![
                sym("let"),
                vec![
                    vec![sym("fw"), sym("i64"), vec![sym("val->i64"), sym("fd_val")]],
                    vec![sym("dw"), sym("i64"), vec![sym("val->i64"), sym("data_str")]],
                    vec![sym("tw"), sym("i64"), vec![sym("val->i64"), sym("timeout_ms_val")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("fw"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("tw"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("and"), sym("dw"), 7], 5],
                    vec![sym("tailcall"), "rt_acr_tcp_xfer", sym("fd_val"), sym("data_str"), sym("timeout_ms_val"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("dw"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("th"), sym("i64"), vec![sym("sar"), sym("fw"), 3]],
                        vec![sym("fd"), sym("i64"), vec![sym("call"), "rt_acr_tcp_fd_get", sym("th")]],
                        vec![sym("tmo_ms"), sym("i64"), vec![sym("sar"), sym("tw"), 3]],
                        vec![
                            sym("slen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("dw"), 2]], 8]
                        ],
                        vec![sym("deadline"), sym("i64"), -1],
                        vec![sym("off"), sym("i64"), 0],
                        vec![sym("ok"), sym("i64"), 1]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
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
                                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("data_str")], 2], 16],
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
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("tmo_ms"), 0],
                                        vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                    ],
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
                                        vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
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
                                        vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                    ],
                                    vec![sym("continue")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("rc"), 0],
                                vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                            ],
                            vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                        ]
                    ],
                    vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                    vec![
                        sym("ret"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("ok"), 0],
                            vec![sym("fix-word"), vec![sym("shl"), sym("off"), 3]],
                            vec![None]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_sendfile",
            vec![
                vec![sym("fd_val"), sym("val")],
                vec![sym("spec"), sym("val")],
                vec![sym("timeout_ms_val"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![sym("call-void"), "rt_w1s_chk_cap", 2],
            vec![
                sym("let"),
                vec![
                    vec![sym("fw"), sym("i64"), vec![sym("val->i64"), sym("fd_val")]],
                    vec![sym("sw"), sym("i64"), vec![sym("val->i64"), sym("spec")]],
                    vec![sym("tw"), sym("i64"), vec![sym("val->i64"), sym("timeout_ms_val")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("fw"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("tw"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("sw"), 7], 5],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![sym("tailcall"), "rt_acr_tcp_xfer", sym("fd_val"), sym("spec"), sym("timeout_ms_val"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_xfer_live",
            vec![vec![sym("act"), sym("i64")], vec![sym("deadline"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2],
                vec![sym("ret"), 0]
            ],
            vec![sym("if"), vec![sym("<"), sym("deadline"), 0], vec![sym("ret"), 1]],
            vec![
                sym("let"),
                vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                vec![
                    sym("ret"),
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("now"), 0], vec![sym(">="), sym("now"), sym("deadline")]],
                        0,
                        1
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_xfer_deadline",
            vec![vec![sym("tmo_ms"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("<="), sym("tmo_ms"), 0], vec![sym("ret"), -1]],
            vec![
                sym("let"),
                vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                vec![sym("if"), vec![sym("<"), sym("now"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("ret"),
                    vec![
                        sym("+"),
                        sym("now"),
                        vec![
                            sym("*"),
                            vec![sym("if"), vec![sym(">"), sym("tmo_ms"), 86400000], 86400000, sym("tmo_ms")],
                            1000000
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_xfer",
            vec![
                vec![sym("fd_val"), sym("val")],
                vec![sym("spec"), sym("val")],
                vec![sym("timeout_ms_val"), sym("val")],
                vec![sym("allow_file"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("fw"), sym("i64"), vec![sym("val->i64"), sym("fd_val")]],
                    vec![sym("sw"), sym("i64"), vec![sym("val->i64"), sym("spec")]],
                    vec![sym("tw"), sym("i64"), vec![sym("val->i64"), sym("timeout_ms_val")]],
                    vec![sym("so"), sym("i64"), vec![sym("-"), sym("sw"), 5]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 0], 248],
                            104
                        ],
                        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 8], 5]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("e0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 16]],
                        vec![sym("e1"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 24]],
                        vec![sym("e2"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 32]],
                        vec![sym("e3"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 40]],
                        vec![sym("e4"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 48]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("e0"), 7], 0],
                            vec![sym("!="), vec![sym("and"), sym("e1"), 7], 2],
                            vec![sym("!="), vec![sym("and"), sym("e2"), 7], 0],
                            vec![sym("!="), vec![sym("and"), sym("e3"), 7], 0],
                            vec![sym("!="), vec![sym("and"), sym("e4"), 7], 2]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("op"), sym("i64"), vec![sym("sar"), sym("e0"), 3]],
                            vec![sym("th"), sym("i64"), vec![sym("sar"), sym("fw"), 3]],
                            vec![sym("tmo_ms"), sym("i64"), vec![sym("sar"), sym("tw"), 3]],
                            vec![sym("a"), sym("i64"), vec![sym("sar"), sym("e2"), 3]],
                            vec![sym("b"), sym("i64"), vec![sym("sar"), sym("e3"), 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("if"), vec![sym("=="), sym("op"), 1], 1, 0], sym("allow_file")],
                            vec![sym("ret"), vec![None]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("op"), 3],
                            vec![
                                sym("ret"),
                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("call"), "rt_acr_uring_probe"], 3]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("op"), 4],
                            vec![
                                sym("ret"),
                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("call"), "rt_acr_uring_shards"], 3]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("op"), 1],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_w1s_chk_cap", 2],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("po"),
                                            sym("i64"),
                                            vec![
                                                sym("-"),
                                                vec![
                                                    sym("load"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("spec")], 5]],
                                                    24
                                                ],
                                                2
                                            ]
                                        ],
                                        vec![sym("plen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("po")], 8]],
                                        vec![sym("pstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("<"), sym("a"), 0],
                                            vec![sym("<="), sym("plen"), 0],
                                            vec![sym(">="), sym("plen"), 4096]
                                        ],
                                        vec![sym("ret"), vec![sym("fix-word"), -8]]
                                    ],
                                    vec![
                                        sym("let-mv"),
                                        vec![vec![sym("cpath"), sym("i64")], vec![sym("_pcap"), sym("i64")]],
                                        vec![
                                            sym("call"),
                                            "rt_acr_dio_detach_cstr",
                                            vec![sym("+"), sym("po"), 16],
                                            sym("plen"),
                                            sym("pstack")
                                        ],
                                        vec![sym("if"), vec![sym("=="), sym("cpath"), 0], vec![sym("ret"), vec![sym("fix-word"), -8]]],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("deadline"), sym("i64"), vec![sym("call"), "rt_acr_xfer_deadline", sym("tmo_ms")]],
                                                vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                                                vec![sym("fd"), sym("i64"), vec![sym("call"), "rt_acr_tcp_fd_get", sym("th")]]
                                            ],
                                            vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                                            vec![
                                                sym("let-mv"),
                                                vec![vec![sym("ffd"), sym("i64")], vec![sym("rem"), sym("i64")]],
                                                vec![sym("call"), "rt_acr_tcp_file_open", sym("cpath"), sym("a"), sym("b")],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("xlen"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("load"),
                                                                sym("i64"),
                                                                vec![
                                                                    sym("i64->ptr"),
                                                                    vec![
                                                                        sym("-"),
                                                                        vec![
                                                                            sym("load"),
                                                                            sym("i64"),
                                                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("spec")], 5]],
                                                                            48
                                                                        ],
                                                                        2
                                                                    ]
                                                                ],
                                                                8
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<"), sym("ffd"), 0],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                                            vec![sym("ret"), vec![sym("fix-word"), -8]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">="), vec![sym("+"), sym("rem"), sym("xlen")], 1152921504606846976],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("sys-void"), sym("close"), sym("ffd")],
                                                            vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                                            vec![sym("ret"), vec![sym("fix-word"), -8]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), vec![sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("sys-void"), sym("close"), sym("ffd")],
                                                            vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                                            vec![sym("ret"), vec![None]]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("let"),
                                                        vec![vec![sym("off"), sym("i64"), 0], vec![sym("ok"), sym("i64"), 1]],
                                                        vec![
                                                            sym("while"),
                                                            vec![sym("<"), sym("off"), sym("xlen")],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("=="), vec![sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0],
                                                                vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                                            ],
                                                            vec![
                                                                sym("let*"),
                                                                vec![
                                                                    vec![
                                                                        sym("xs"),
                                                                        sym("i64"),
                                                                        vec![
                                                                            sym("load"),
                                                                            sym("i64"),
                                                                            vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("spec")], 5]],
                                                                            48
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("p"),
                                                                        sym("i64"),
                                                                        vec![sym("+"), vec![sym("+"), vec![sym("-"), sym("xs"), 2], 16], sym("off")]
                                                                    ],
                                                                    vec![sym("left"), sym("i64"), vec![sym("-"), sym("xlen"), sym("off")]],
                                                                    vec![
                                                                        sym("chunk"),
                                                                        sym("i64"),
                                                                        vec![sym("if"), vec![sym(">"), sym("left"), 262144], 262144, sym("left")]
                                                                    ],
                                                                    vec![
                                                                        sym("rc"),
                                                                        sym("i64"),
                                                                        vec![
                                                                            sym("sys"),
                                                                            sym("sendto"),
                                                                            sym("fd"),
                                                                            sym("p"),
                                                                            sym("chunk"),
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![sym("or"), vec![sym(">"), sym("rem"), 0], vec![sym("<"), sym("chunk"), sym("left")]],
                                                                                49216,
                                                                                16448
                                                                            ],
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
                                                                                0
                                                                            ],
                                                                            vec![sym("set!"), sym("deadline"), sym("d2")],
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![sym("<="), sym("wr"), 0],
                                                                                vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                                                            ]
                                                                        ],
                                                                        vec![sym("continue")]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("<="), sym("rc"), 0],
                                                                    vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                                                ],
                                                                vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("stp"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 0, sym("a")],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 8, sym("deadline")],
                                                            vec![
                                                                sym("let"),
                                                                vec![
                                                                    vec![
                                                                        sym("sent"),
                                                                        sym("i64"),
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym("!="), sym("ok"), 0],
                                                                            vec![
                                                                                sym("call"),
                                                                                "rt_acr_tcp_sendfile_impl",
                                                                                sym("th"),
                                                                                sym("fd"),
                                                                                sym("ffd"),
                                                                                sym("rem"),
                                                                                sym("tmo_ms"),
                                                                                sym("stp")
                                                                            ],
                                                                            -1
                                                                        ]
                                                                    ]
                                                                ],
                                                                vec![sym("sys-void"), sym("close"), sym("ffd")],
                                                                vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                                                vec![
                                                                    sym("ret"),
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("<"), sym("sent"), 0],
                                                                        vec![None],
                                                                        vec![sym("fix-word"), vec![sym("shl"), vec![sym("+"), sym("off"), sym("sent")], 3]]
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
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("op"), 2],
                            vec![
                                sym("let"),
                                vec![vec![sym("fd"), sym("i64"), vec![sym("call"), "rt_acr_tcp_fd_get", sym("th")]]],
                                vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("sfd"),
                                            sym("i64"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("a"), sym("th")],
                                                -1,
                                                vec![sym("call"), "rt_acr_tcp_fd_get", sym("a")]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("sfd"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("tot"),
                                                sym("i64"),
                                                vec![
                                                    sym("call"),
                                                    "rt_acr_tcp_splice_impl",
                                                    sym("th"),
                                                    sym("fd"),
                                                    sym("a"),
                                                    sym("sfd"),
                                                    sym("b"),
                                                    sym("tmo_ms")
                                                ]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("a")],
                                        vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                        vec![
                                            sym("ret"),
                                            vec![
                                                sym("if"),
                                                vec![sym("<"), sym("tot"), 0],
                                                vec![None],
                                                vec![sym("fix-word"), vec![sym("shl"), sym("tot"), 3]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), vec![None]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_file_open",
            vec![vec![sym("cpath"), sym("i64")], vec![sym("off"), sym("i64")], vec![sym("cnt"), sym("i64")]],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("nofollow"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], 131072, 32768]
                    ],
                    vec![
                        sym("oflags"),
                        sym("i64"),
                        vec![
                            sym("or"),
                            526336,
                            vec![sym("if"), vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2], sym("nofollow"), 0]
                        ]
                    ],
                    vec![sym("ffd"), sym("i64"), vec![sym("sys"), sym("openat"), -100, sym("cpath"), sym("oflags"), 0]]
                ],
                vec![sym("if"), vec![sym("<"), sym("ffd"), 0], vec![sym("ret"), -1, 0]],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("st_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 48]]],
                        vec![sym("src"), sym("i64"), vec![sym("call"), "rt_acr_dio_stat_fd", sym("ffd"), sym("st_i")]],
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
                            vec![sym("!="), vec![sym("and"), sym("mode"), 61440], 32768],
                            vec![sym("<"), sym("fsize"), 0],
                            vec![sym(">="), sym("fsize"), 1152921504606846976],
                            vec![sym(">"), sym("off"), sym("fsize")],
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("cnt"), 0],
                                vec![sym(">"), sym("cnt"), vec![sym("-"), sym("fsize"), sym("off")]]
                            ]
                        ],
                        vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("ffd")], vec![sym("ret"), -1, 0]]
                    ],
                    vec![
                        sym("ret"),
                        sym("ffd"),
                        vec![sym("if"), vec![sym("<"), sym("cnt"), 0], vec![sym("-"), sym("fsize"), sym("off")], sym("cnt")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_sendfile_impl",
            vec![
                vec![sym("th"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("ffd"), sym("i64")],
                vec![sym("rem0"), sym("i64")],
                vec![sym("tmo_ms"), sym("i64")],
                vec![sym("stp"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("offp"), sym("i64"), sym("stp")],
                    vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
                    vec![sym("rem"), sym("i64"), sym("rem0")],
                    vec![sym("tot"), sym("i64"), 0],
                    vec![
                        sym("deadline"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("stp")], 8]
                    ],
                    vec![sym("ok"), sym("i64"), 1]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("rem"), 0],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0],
                        vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("call"),
                                    "rt_acr_sys_sendfile",
                                    sym("fd"),
                                    sym("ffd"),
                                    sym("offp"),
                                    vec![sym("if"), vec![sym(">"), sym("rem"), 1048576], 1048576, sym("rem")]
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
                                        0
                                    ],
                                    vec![sym("set!"), sym("deadline"), sym("d2")],
                                    vec![
                                        sym("if"),
                                        vec![sym("<="), sym("wr"), 0],
                                        vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                                    ]
                                ],
                                vec![sym("continue")]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("rc"), 0],
                            vec![sym("progn"), vec![sym("set!"), sym("ok"), 0], vec![sym("break")]]
                        ],
                        vec![sym("set!"), sym("tot"), vec![sym("+"), sym("tot"), sym("rc")]],
                        vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), sym("rc")]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("ok"), 0],
                        vec![sym("=="), vec![sym("call"), "rt_acr_xfer_live", sym("act"), sym("deadline")], 0]
                    ],
                    vec![sym("set!"), sym("ok"), 0]
                ],
                vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("ok"), 0], sym("tot"), -1]]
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
                sym("let*"),
                vec![
                    vec![sym("pfds"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("deadline"), sym("i64"), vec![sym("call"), "rt_acr_xfer_deadline", sym("tmo_ms")]],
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
                        vec![sym("tot"), sym("i64"), 0],
                        vec![sym("since"), sym("i64"), 0],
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
                        vec![sym("if"), vec![sym(">="), sym("since"), 65536], vec![sym("set!"), sym("since"), 0]],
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
                                            vec![sym("progn"), vec![sym("set!"), sym("eof"), 1], vec![sym("continue")]]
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
                                vec![sym("set!"), sym("since"), vec![sym("+"), sym("since"), sym("rc")]],
                                vec![sym("set!"), sym("tot"), vec![sym("+"), sym("tot"), sym("rc")]]
                            ]
                        ]
                    ],
                    vec![sym("sys-void"), sym("close"), sym("pr")],
                    vec![sym("sys-void"), sym("close"), sym("pw")],
                    vec![sym("ret"), vec![sym("if"), vec![sym("!="), sym("ok"), 0], sym("tot"), -1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_uring_probe",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("params"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), 128],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("params"), sym("i")]], 0, 0],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("rfd"), sym("i64"), vec![sym("call"), "rt_acr_sys_io_uring_setup", 4, sym("params")]]],
                    vec![sym("if"), vec![sym("<"), sym("rfd"), 0], vec![sym("ret"), sym("rfd")]],
                    vec![sym("sys-void"), sym("close"), sym("rfd")],
                    vec![sym("ret"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp_close",
            vec![vec![sym("fd_val"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![
                sym("let"),
                vec![vec![sym("fw"), sym("i64"), vec![sym("val->i64"), sym("fd_val")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("fw"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("th"), sym("i64"), vec![sym("sar"), sym("fw"), 3]],
                        vec![sym("fd"), sym("i64"), vec![sym("call"), "rt_acr_tcp_fd_take", sym("th")]]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                    vec![sym("call-void"), "rt_acr_reactor_cancel_key_fd", vec![sym("+"), sym("th"), 1], sym("fd")],
                    vec![sym("sys-void"), sym("shutdown"), sym("fd"), 2],
                    vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                    vec![sym("ret"), vec![sym("true")]]
                ]
            ]
        ]
    ]
}

/// Return Alien-S v2 routines for IPv6 parsing/formatting, IPv6 TCP, and non-blocking UDP.
// local
fn xa_acr_reactor_v6_udp_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_parse_ipv6",
            vec![vec![sym("s_ptr"), sym("i64")], vec![sym("slen"), sym("i64")], vec![sym("out16"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), sym("slen"), 9],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("lc"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "acr_d_reactor_localhost"]]],
                        vec![sym("eq_p"), sym("i64"), 1],
                        vec![sym("k"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("k"), 9],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("s_ptr")], sym("k")]
                                ],
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("lc")], sym("k")]
                                ]
                            ],
                            vec![sym("progn"), vec![sym("set!"), sym("eq_p"), 0], vec![sym("break")]]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("eq_p"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("memset"), vec![sym("i64->ptr"), sym("out16")], 0, 16],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("out16")],
                                15,
                                vec![sym("trunc"), sym("i8"), 1]
                            ],
                            vec![sym("ret"), 1]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("slen"), 2], vec![sym(">"), sym("slen"), 45]],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("groups"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                    vec![sym("ng"), sym("i64"), 0],
                    vec![sym("dc_idx"), sym("i64"), -1],
                    vec![sym("pos"), sym("i64"), 0]
                ],
                vec![sym("memset"), vec![sym("i64->ptr"), sym("groups")], 0, 16],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("s_ptr")], 0]],
                        58
                    ],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("s_ptr")], 1]],
                                58
                            ],
                            vec![sym("ret"), 0]
                        ],
                        vec![sym("set!"), sym("dc_idx"), 0],
                        vec![sym("set!"), sym("pos"), 2]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("pos"), sym("slen")],
                    vec![sym("if"), vec![sym(">="), sym("ng"), 8], vec![sym("ret"), 0]],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("gstart"), sym("i64"), sym("pos")],
                            vec![sym("gval"), sym("i64"), 0],
                            vec![sym("nd"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("pos"), sym("slen")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("c"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("s_ptr")], sym("pos")]
                                        ]
                                    ],
                                    vec![sym("d"), sym("i64"), -1]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym(">="), sym("c"), 48], vec![sym("<="), sym("c"), 57]],
                                    vec![sym("set!"), sym("d"), vec![sym("-"), sym("c"), 48]],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym(">="), sym("c"), 97], vec![sym("<="), sym("c"), 102]],
                                        vec![sym("set!"), sym("d"), vec![sym("-"), sym("c"), 87]],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym(">="), sym("c"), 65], vec![sym("<="), sym("c"), 70]],
                                            vec![sym("set!"), sym("d"), vec![sym("-"), sym("c"), 55]]
                                        ]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("<"), sym("d"), 0], vec![sym("break")]],
                                vec![sym("set!"), sym("gval"), vec![sym("or"), vec![sym("shl"), sym("gval"), 4], sym("d")]],
                                vec![sym("set!"), sym("nd"), vec![sym("+"), sym("nd"), 1]],
                                vec![sym("if"), vec![sym(">"), sym("nd"), 4], vec![sym("ret"), 0]],
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("nd"), 0], vec![sym("ret"), 0]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("<"), sym("pos"), sym("slen")],
                                vec![
                                    sym("=="),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("s_ptr")], sym("pos")]
                                    ],
                                    46
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("and"), vec![sym("=="), sym("ng"), 0], vec![sym("<"), sym("dc_idx"), 0]],
                                        vec![sym(">"), sym("ng"), 6]
                                    ],
                                    vec![sym("ret"), 0]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("ip4"),
                                            sym("i64"),
                                            vec![
                                                sym("call"),
                                                "rt_w2p_parse_ipv4",
                                                vec![sym("+"), sym("s_ptr"), sym("gstart")],
                                                vec![sym("-"), sym("slen"), sym("gstart")]
                                            ]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("<"), sym("ip4"), 0], vec![sym("ret"), 0]],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), sym("groups")],
                                        vec![sym("*"), sym("ng"), 2],
                                        vec![sym("trunc"), sym("i8"), vec![sym("and"), sym("ip4"), 255]]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), sym("groups")],
                                        vec![sym("+"), vec![sym("*"), sym("ng"), 2], 1],
                                        vec![sym("trunc"), sym("i8"), vec![sym("and"), vec![sym("shr"), sym("ip4"), 8], 255]]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), sym("groups")],
                                        vec![sym("+"), vec![sym("*"), sym("ng"), 2], 2],
                                        vec![sym("trunc"), sym("i8"), vec![sym("and"), vec![sym("shr"), sym("ip4"), 16], 255]]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), sym("groups")],
                                        vec![sym("+"), vec![sym("*"), sym("ng"), 2], 3],
                                        vec![sym("trunc"), sym("i8"), vec![sym("and"), vec![sym("shr"), sym("ip4"), 24], 255]]
                                    ],
                                    vec![sym("set!"), sym("ng"), vec![sym("+"), sym("ng"), 2]],
                                    vec![sym("set!"), sym("pos"), sym("slen")],
                                    vec![sym("break")]
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i8"),
                            vec![sym("i64->ptr"), sym("groups")],
                            vec![sym("*"), sym("ng"), 2],
                            vec![sym("trunc"), sym("i8"), vec![sym("and"), vec![sym("shr"), sym("gval"), 8], 255]]
                        ],
                        vec![
                            sym("store"),
                            sym("i8"),
                            vec![sym("i64->ptr"), sym("groups")],
                            vec![sym("+"), vec![sym("*"), sym("ng"), 2], 1],
                            vec![sym("trunc"), sym("i8"), vec![sym("and"), sym("gval"), 255]]
                        ],
                        vec![sym("set!"), sym("ng"), vec![sym("+"), sym("ng"), 1]],
                        vec![sym("if"), vec![sym("=="), sym("pos"), sym("slen")], vec![sym("break")]],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("s_ptr")], sym("pos")]
                                ],
                                58
                            ],
                            vec![sym("ret"), 0]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]],
                        vec![sym("if"), vec![sym("=="), sym("pos"), sym("slen")], vec![sym("ret"), 0]],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("s_ptr")], sym("pos")]
                                ],
                                58
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("if"), vec![sym(">="), sym("dc_idx"), 0], vec![sym("ret"), 0]],
                                vec![sym("set!"), sym("dc_idx"), sym("ng")],
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]],
                                vec![sym("if"), vec![sym("=="), sym("pos"), sym("slen")], vec![sym("break")]]
                            ]
                        ]
                    ]
                ],
                vec![sym("memset"), vec![sym("i64->ptr"), sym("out16")], 0, 16],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("dc_idx"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("if"), vec![sym("!="), sym("ng"), 8], vec![sym("ret"), 0]],
                        vec![
                            sym("let"),
                            vec![vec![sym("i"), sym("i64"), 0]],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), 16],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("out16")],
                                    sym("i"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("groups")], sym("i")]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ]
                        ],
                        vec![sym("ret"), 1]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("if"), vec![sym(">="), sym("ng"), 8], vec![sym("ret"), 0]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("head_b"), sym("i64"), vec![sym("*"), sym("dc_idx"), 2]],
                                vec![sym("zero_b"), sym("i64"), vec![sym("*"), vec![sym("-"), 8, sym("ng")], 2]],
                                vec![sym("tail_b"), sym("i64"), vec![sym("*"), vec![sym("-"), sym("ng"), sym("dc_idx")], 2]],
                                vec![sym("i"), sym("i64"), 0]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("head_b")],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("out16")],
                                    sym("i"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("groups")], sym("i")]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![sym("set!"), sym("i"), 0],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("i"), sym("tail_b")],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("out16")],
                                    vec![sym("+"), vec![sym("+"), sym("head_b"), sym("zero_b")], sym("i")],
                                    vec![
                                        sym("load"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), sym("groups")],
                                        vec![sym("+"), sym("head_b"), sym("i")]
                                    ]
                                ],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                            ],
                            vec![sym("ret"), 1]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_fmt_ipv4",
            vec![vec![sym("ip_ptr"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 24]]],
                    vec![sym("pos"), sym("i64"), 0],
                    vec![sym("oct"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("oct"), 4],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("oct"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("buf")],
                                sym("pos"),
                                vec![sym("trunc"), sym("i8"), 46]
                            ],
                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("v"),
                                sym("i64"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ip_ptr")], sym("oct")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("v"), 100],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("d0"), sym("i64"), vec![sym("sdiv"), sym("v"), 100]],
                                    vec![sym("r0"), sym("i64"), vec![sym("-"), sym("v"), vec![sym("*"), sym("d0"), 100]]],
                                    vec![sym("d1"), sym("i64"), vec![sym("sdiv"), sym("r0"), 10]],
                                    vec![sym("d2"), sym("i64"), vec![sym("-"), sym("r0"), vec![sym("*"), sym("d1"), 10]]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("buf")],
                                    sym("pos"),
                                    vec![sym("trunc"), sym("i8"), vec![sym("+"), 48, sym("d0")]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("buf")],
                                    vec![sym("+"), sym("pos"), 1],
                                    vec![sym("trunc"), sym("i8"), vec![sym("+"), 48, sym("d1")]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("buf")],
                                    vec![sym("+"), sym("pos"), 2],
                                    vec![sym("trunc"), sym("i8"), vec![sym("+"), 48, sym("d2")]]
                                ],
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 3]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("v"), 10],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("d1"), sym("i64"), vec![sym("sdiv"), sym("v"), 10]],
                                        vec![sym("d2"), sym("i64"), vec![sym("-"), sym("v"), vec![sym("*"), sym("d1"), 10]]]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), sym("buf")],
                                        sym("pos"),
                                        vec![sym("trunc"), sym("i8"), vec![sym("+"), 48, sym("d1")]]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), sym("buf")],
                                        vec![sym("+"), sym("pos"), 1],
                                        vec![sym("trunc"), sym("i8"), vec![sym("+"), 48, sym("d2")]]
                                    ],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 2]]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), sym("buf")],
                                        sym("pos"),
                                        vec![sym("trunc"), sym("i8"), vec![sym("+"), 48, sym("v")]]
                                    ],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("oct"), vec![sym("+"), sym("oct"), 1]]
                ],
                vec![sym("tailcall"), "rt_w1s_str_from_buf", sym("buf"), sym("pos")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_fmt_ipv6",
            vec![vec![sym("addr16"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ws"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 64]]],
                    vec![sym("buf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 48]]],
                    vec![sym("i"), sym("i64"), 0],
                    vec![sym("best_pos"), sym("i64"), -1],
                    vec![sym("best_len"), sym("i64"), 0],
                    vec![sym("cur_pos"), sym("i64"), -1],
                    vec![sym("cur_len"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), 8],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("hi"),
                                sym("i64"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("addr16")], vec![sym("*"), sym("i"), 2]]
                                ]
                            ],
                            vec![
                                sym("lo"),
                                sym("i64"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![
                                        sym("load"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), sym("addr16")],
                                        vec![sym("+"), vec![sym("*"), sym("i"), 2], 1]
                                    ]
                                ]
                            ],
                            vec![sym("w"), sym("i64"), vec![sym("or"), vec![sym("shl"), sym("hi"), 8], sym("lo")]]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("ws")],
                            vec![sym("*"), sym("i"), 8],
                            sym("w")
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("w"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("if"), vec![sym("<"), sym("cur_pos"), 0], vec![sym("set!"), sym("cur_pos"), sym("i")]],
                                vec![sym("set!"), sym("cur_len"), vec![sym("+"), sym("cur_len"), 1]],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym(">="), sym("cur_len"), 2],
                                        vec![sym(">"), sym("cur_len"), sym("best_len")]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("best_pos"), sym("cur_pos")],
                                        vec![sym("set!"), sym("best_len"), sym("cur_len")]
                                    ]
                                ]
                            ],
                            vec![sym("progn"), vec![sym("set!"), sym("cur_pos"), -1], vec![sym("set!"), sym("cur_len"), 0]]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("pos"), sym("i64"), 0]],
                    vec![sym("set!"), sym("i"), 0],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("i"), 8],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym(">="), sym("best_len"), 2], vec![sym("=="), sym("i"), sym("best_pos")]],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("buf")],
                                    sym("pos"),
                                    vec![sym("trunc"), sym("i8"), 58]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("buf")],
                                    vec![sym("+"), sym("pos"), 1],
                                    vec![sym("trunc"), sym("i8"), 58]
                                ],
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 2]],
                                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("best_len")]],
                                vec![sym("continue")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">"), sym("i"), 0],
                                vec![
                                    sym("not"),
                                    vec![
                                        sym("and"),
                                        vec![sym(">="), sym("best_len"), 2],
                                        vec![sym("=="), sym("i"), vec![sym("+"), sym("best_pos"), sym("best_len")]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("buf")],
                                    sym("pos"),
                                    vec![sym("trunc"), sym("i8"), 58]
                                ],
                                vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("w"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ws")], vec![sym("*"), sym("i"), 8]]
                                ],
                                vec![sym("started"), sym("i64"), 0],
                                vec![sym("sh"), sym("i64"), 12]
                            ],
                            vec![
                                sym("while"),
                                vec![sym(">="), sym("sh"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("nib"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("w"), sym("sh")], 15]]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("!="), sym("nib"), 0],
                                            vec![sym("!="), sym("started"), 0],
                                            vec![sym("=="), sym("sh"), 0]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("ch"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<"), sym("nib"), 10],
                                                        vec![sym("+"), 48, sym("nib")],
                                                        vec![sym("+"), 87, sym("nib")]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i8"),
                                                vec![sym("i64->ptr"), sym("buf")],
                                                sym("pos"),
                                                vec![sym("trunc"), sym("i8"), sym("ch")]
                                            ],
                                            vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]],
                                            vec![sym("set!"), sym("started"), 1]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("sh"), vec![sym("-"), sym("sh"), 4]]
                            ]
                        ],
                        vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                    ],
                    vec![sym("tailcall"), "rt_w1s_str_from_buf", sym("buf"), sym("pos")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp6_listen",
            vec![vec![sym("port_val"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![
                sym("let"),
                vec![vec![sym("pw"), sym("i64"), vec![sym("val->i64"), sym("port_val")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("pw"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("raw_p"), sym("i64"), vec![sym("sar"), sym("pw"), 3]],
                        vec![sym("loopback"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("raw_p"), 0], 0, 1]],
                        vec![
                            sym("port"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("<"), sym("raw_p"), 0], vec![sym("-"), 0, sym("raw_p")], sym("raw_p")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("port"), 0], vec![sym(">"), sym("port"), 65535]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("lfd"), sym("i64"), vec![sym("sys"), sym("socket"), 10, 526337, 0]]],
                        vec![sym("if"), vec![sym("<"), sym("lfd"), 0], vec![sym("ret"), vec![None]]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("one_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                                vec![sym("sa_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]],
                                vec![sym("sa_out_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]],
                                vec![sym("alen_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("one_i")],
                                0,
                                vec![sym("trunc"), sym("i32"), 1]
                            ],
                            vec![sym("sys-void"), sym("setsockopt"), sym("lfd"), 1, 2, sym("one_i"), 4],
                            vec![sym("memset"), vec![sym("i64->ptr"), sym("sa_i")], 0, 28],
                            vec![
                                sym("store"),
                                sym("i16"),
                                vec![sym("i64->ptr"), sym("sa_i")],
                                0,
                                vec![sym("trunc"), sym("i16"), 10]
                            ],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("sa_i")],
                                2,
                                vec![sym("trunc"), sym("i8"), vec![sym("and"), vec![sym("shr"), sym("port"), 8], 255]]
                            ],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("sa_i")],
                                3,
                                vec![sym("trunc"), sym("i8"), vec![sym("and"), sym("port"), 255]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("loopback"), 0],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("sa_i")],
                                    23,
                                    vec![sym("trunc"), sym("i8"), 1]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("sys"), sym("bind"), sym("lfd"), sym("sa_i"), 28], 0],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("lfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("sys"), sym("listen"), sym("lfd"), 1024], 0],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("lfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![sym("memset"), vec![sym("i64->ptr"), sym("sa_out_i")], 0, 28],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("alen_i")],
                                0,
                                vec![sym("trunc"), sym("i32"), 28]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("<"),
                                    vec![sym("call"), "rt_acr_sys_getsockname", sym("lfd"), sym("sa_out_i"), sym("alen_i")],
                                    0
                                ],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("lfd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("hi"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sa_out_i")], 2]
                                        ]
                                    ],
                                    vec![
                                        sym("lo"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sa_out_i")], 3]
                                        ]
                                    ],
                                    vec![sym("bport"), sym("i64"), vec![sym("or"), vec![sym("shl"), sym("hi"), 8], sym("lo")]],
                                    vec![sym("pub"), sym("val"), vec![sym("call"), "rt_acr_tcp_fd_publish", sym("lfd")]]
                                ],
                                vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("pub")], 7], vec![sym("ret"), vec![None]]],
                                vec![
                                    sym("tailcall"),
                                    "rt_b_cons",
                                    sym("pub"),
                                    vec![sym("fix-word"), vec![sym("shl"), sym("bport"), 3]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_tcp6_connect",
            vec![
                vec![sym("host_str"), sym("val")],
                vec![sym("port_val"), sym("val")],
                vec![sym("timeout_ms_val"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![
                sym("let"),
                vec![
                    vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("host_str")]],
                    vec![sym("pw"), sym("i64"), vec![sym("val->i64"), sym("port_val")]],
                    vec![sym("tw"), sym("i64"), vec![sym("val->i64"), sym("timeout_ms_val")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("pw"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("tw"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("ho"), sym("i64"), vec![sym("-"), sym("hw"), 2]],
                        vec![sym("hlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ho")], 8]],
                        vec![sym("port"), sym("i64"), vec![sym("sar"), sym("pw"), 3]],
                        vec![sym("tmo_ms"), sym("i64"), vec![sym("sar"), sym("tw"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("port"), 1], vec![sym(">"), sym("port"), 65535]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("sa_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]]],
                        vec![sym("memset"), vec![sym("i64->ptr"), sym("sa_i")], 0, 28],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("call"),
                                    "rt_acr_parse_ipv6",
                                    vec![sym("+"), sym("ho"), 16],
                                    sym("hlen"),
                                    vec![sym("+"), sym("sa_i"), 8]
                                ],
                                0
                            ],
                            vec![sym("ret"), vec![None]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("fd"), sym("i64"), vec![sym("sys"), sym("socket"), 10, 526337, 0]]],
                            vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("one_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                                    vec![sym("deadline"), sym("i64"), -1]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("one_i")],
                                    0,
                                    vec![sym("trunc"), sym("i32"), 1]
                                ],
                                vec![sym("sys-void"), sym("setsockopt"), sym("fd"), 6, 1, sym("one_i"), 4],
                                vec![
                                    sym("store"),
                                    sym("i16"),
                                    vec![sym("i64->ptr"), sym("sa_i")],
                                    0,
                                    vec![sym("trunc"), sym("i16"), 10]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("sa_i")],
                                    2,
                                    vec![sym("trunc"), sym("i8"), vec![sym("and"), vec![sym("shr"), sym("port"), 8], 255]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("sa_i")],
                                    3,
                                    vec![sym("trunc"), sym("i8"), vec![sym("and"), sym("port"), 255]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("tmo_ms"), 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("now"), 0],
                                            vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("fd")], vec![sym("ret"), vec![None]]]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("tc"),
                                                    sym("i64"),
                                                    vec![sym("if"), vec![sym(">"), sym("tmo_ms"), 86400000], 86400000, sym("tmo_ms")]
                                                ]
                                            ],
                                            vec![sym("set!"), sym("deadline"), vec![sym("+"), sym("now"), vec![sym("*"), sym("tc"), 1000000]]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("connect"), sym("fd"), sym("sa_i"), 28]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("rc"), 0],
                                        vec![sym("tailcall"), "rt_acr_tcp_fd_publish_stream", sym("fd")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym("=="), sym("rc"), -115],
                                            vec![sym("=="), sym("rc"), -114],
                                            vec![sym("=="), sym("rc"), -4]
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("=="),
                                                    vec![sym("call"), "rt_acr_connect_wait", sym("fd"), sym("tmo_ms"), sym("deadline")],
                                                    0
                                                ],
                                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("fd")], vec![sym("ret"), vec![None]]]
                                            ],
                                            vec![sym("tailcall"), "rt_acr_tcp_fd_publish_stream", sym("fd")]
                                        ]
                                    ],
                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_udp_bind",
            vec![vec![sym("host_str"), sym("val")], vec![sym("port_val"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![
                sym("let"),
                vec![
                    vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("host_str")]],
                    vec![sym("pw"), sym("i64"), vec![sym("val->i64"), sym("port_val")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("hw"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("pw"), 7], 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("ho"), sym("i64"), vec![sym("-"), sym("hw"), 2]],
                        vec![sym("hlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ho")], 8]],
                        vec![sym("port"), sym("i64"), vec![sym("sar"), sym("pw"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("port"), 0], vec![sym(">"), sym("port"), 65535]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("sa_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]],
                            vec![sym("sa_out_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]],
                            vec![sym("alen_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                            vec![sym("af"), sym("i64"), 0],
                            vec![sym("salen"), sym("i64"), 0]
                        ],
                        vec![sym("memset"), vec![sym("i64->ptr"), sym("sa_i")], 0, 28],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("hlen"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("af"), 2],
                                vec![sym("set!"), sym("salen"), 16],
                                vec![
                                    sym("store"),
                                    sym("i16"),
                                    vec![sym("i64->ptr"), sym("sa_i")],
                                    0,
                                    vec![sym("trunc"), sym("i16"), 2]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("sa_i")],
                                    2,
                                    vec![sym("trunc"), sym("i8"), vec![sym("and"), vec![sym("shr"), sym("port"), 8], 255]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), sym("sa_i")],
                                    3,
                                    vec![sym("trunc"), sym("i8"), vec![sym("and"), sym("port"), 255]]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("sa_i")],
                                    4,
                                    vec![sym("trunc"), sym("i32"), 0]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("ip4"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_w2p_parse_ipv4", vec![sym("+"), sym("ho"), 16], sym("hlen")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("ip4"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("af"), 2],
                                        vec![sym("set!"), sym("salen"), 16],
                                        vec![
                                            sym("store"),
                                            sym("i16"),
                                            vec![sym("i64->ptr"), sym("sa_i")],
                                            0,
                                            vec![sym("trunc"), sym("i16"), 2]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i8"),
                                            vec![sym("i64->ptr"), sym("sa_i")],
                                            2,
                                            vec![sym("trunc"), sym("i8"), vec![sym("and"), vec![sym("shr"), sym("port"), 8], 255]]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i8"),
                                            vec![sym("i64->ptr"), sym("sa_i")],
                                            3,
                                            vec![sym("trunc"), sym("i8"), vec![sym("and"), sym("port"), 255]]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), sym("sa_i")],
                                            4,
                                            vec![sym("trunc"), sym("i32"), sym("ip4")]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("!="),
                                            vec![
                                                sym("call"),
                                                "rt_acr_parse_ipv6",
                                                vec![sym("+"), sym("ho"), 16],
                                                sym("hlen"),
                                                vec![sym("+"), sym("sa_i"), 8]
                                            ],
                                            0
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("af"), 10],
                                            vec![sym("set!"), sym("salen"), 28],
                                            vec![
                                                sym("store"),
                                                sym("i16"),
                                                vec![sym("i64->ptr"), sym("sa_i")],
                                                0,
                                                vec![sym("trunc"), sym("i16"), 10]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i8"),
                                                vec![sym("i64->ptr"), sym("sa_i")],
                                                2,
                                                vec![sym("trunc"), sym("i8"), vec![sym("and"), vec![sym("shr"), sym("port"), 8], 255]]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i8"),
                                                vec![sym("i64->ptr"), sym("sa_i")],
                                                3,
                                                vec![sym("trunc"), sym("i8"), vec![sym("and"), sym("port"), 255]]
                                            ]
                                        ],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("fd"), sym("i64"), vec![sym("sys"), sym("socket"), sym("af"), 526338, 0]]],
                            vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                            vec![
                                sym("if"),
                                vec![sym("<"), vec![sym("sys"), sym("bind"), sym("fd"), sym("sa_i"), sym("salen")], 0],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("fd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![sym("memset"), vec![sym("i64->ptr"), sym("sa_out_i")], 0, 28],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("alen_i")],
                                0,
                                vec![sym("trunc"), sym("i32"), 28]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("<"),
                                    vec![sym("call"), "rt_acr_sys_getsockname", sym("fd"), sym("sa_out_i"), sym("alen_i")],
                                    0
                                ],
                                vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("fd")], vec![sym("ret"), vec![None]]]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("hi"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sa_out_i")], 2]
                                        ]
                                    ],
                                    vec![
                                        sym("lo"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sa_out_i")], 3]
                                        ]
                                    ],
                                    vec![sym("bport"), sym("i64"), vec![sym("or"), vec![sym("shl"), sym("hi"), 8], sym("lo")]],
                                    vec![sym("pub"), sym("val"), vec![sym("call"), "rt_acr_tcp_fd_publish", sym("fd")]]
                                ],
                                vec![sym("if"), vec![sym("=="), vec![sym("val->i64"), sym("pub")], 7], vec![sym("ret"), vec![None]]],
                                vec![
                                    sym("tailcall"),
                                    "rt_b_cons",
                                    sym("pub"),
                                    vec![sym("fix-word"), vec![sym("shl"), sym("bport"), 3]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_udp_send_to",
            vec![
                vec![sym("fd_val"), sym("val")],
                vec![sym("host_str"), sym("val")],
                vec![sym("port_val"), sym("val")],
                vec![sym("data_str"), sym("val")],
                vec![sym("timeout_ms_val"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![
                sym("let"),
                vec![
                    vec![sym("fw"), sym("i64"), vec![sym("val->i64"), sym("fd_val")]],
                    vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("host_str")]],
                    vec![sym("pw"), sym("i64"), vec![sym("val->i64"), sym("port_val")]],
                    vec![sym("dw"), sym("i64"), vec![sym("val->i64"), sym("data_str")]],
                    vec![sym("tw"), sym("i64"), vec![sym("val->i64"), sym("timeout_ms_val")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("fw"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("pw"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("tw"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("hw"), 7], 2],
                        vec![sym("!="), vec![sym("and"), sym("dw"), 7], 2]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("ho"), sym("i64"), vec![sym("-"), sym("hw"), 2]],
                        vec![sym("hlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ho")], 8]],
                        vec![sym("port"), sym("i64"), vec![sym("sar"), sym("pw"), 3]],
                        vec![sym("tmo_ms"), sym("i64"), vec![sym("sar"), sym("tw"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("port"), 1], vec![sym(">"), sym("port"), 65535]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("sa_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]],
                            vec![sym("salen"), sym("i64"), 0]
                        ],
                        vec![sym("memset"), vec![sym("i64->ptr"), sym("sa_i")], 0, 28],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("ip4"),
                                    sym("i64"),
                                    vec![sym("call"), "rt_w2p_parse_ipv4", vec![sym("+"), sym("ho"), 16], sym("hlen")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">="), sym("ip4"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("salen"), 16],
                                    vec![
                                        sym("store"),
                                        sym("i16"),
                                        vec![sym("i64->ptr"), sym("sa_i")],
                                        0,
                                        vec![sym("trunc"), sym("i16"), 2]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), sym("sa_i")],
                                        2,
                                        vec![sym("trunc"), sym("i8"), vec![sym("and"), vec![sym("shr"), sym("port"), 8], 255]]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i8"),
                                        vec![sym("i64->ptr"), sym("sa_i")],
                                        3,
                                        vec![sym("trunc"), sym("i8"), vec![sym("and"), sym("port"), 255]]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i32"),
                                        vec![sym("i64->ptr"), sym("sa_i")],
                                        4,
                                        vec![sym("trunc"), sym("i32"), sym("ip4")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("!="),
                                        vec![
                                            sym("call"),
                                            "rt_acr_parse_ipv6",
                                            vec![sym("+"), sym("ho"), 16],
                                            sym("hlen"),
                                            vec![sym("+"), sym("sa_i"), 8]
                                        ],
                                        0
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("salen"), 28],
                                        vec![
                                            sym("store"),
                                            sym("i16"),
                                            vec![sym("i64->ptr"), sym("sa_i")],
                                            0,
                                            vec![sym("trunc"), sym("i16"), 10]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i8"),
                                            vec![sym("i64->ptr"), sym("sa_i")],
                                            2,
                                            vec![sym("trunc"), sym("i8"), vec![sym("and"), vec![sym("shr"), sym("port"), 8], 255]]
                                        ],
                                        vec![
                                            sym("store"),
                                            sym("i8"),
                                            vec![sym("i64->ptr"), sym("sa_i")],
                                            3,
                                            vec![sym("trunc"), sym("i8"), vec![sym("and"), sym("port"), 255]]
                                        ]
                                    ],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("th"), sym("i64"), vec![sym("sar"), sym("fw"), 3]],
                                vec![sym("fd"), sym("i64"), vec![sym("call"), "rt_acr_tcp_fd_get", sym("th")]],
                                vec![sym("deadline"), sym("i64"), -1],
                                vec![sym("rc"), sym("i64"), -1]
                            ],
                            vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                            vec![
                                sym("while"),
                                vec![sym("=="), 1, 1],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("doff"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("data_str")], 2]],
                                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("doff")], 8]]
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("rc"),
                                        vec![
                                            sym("sys"),
                                            sym("sendto"),
                                            sym("fd"),
                                            vec![sym("+"), sym("doff"), 16],
                                            sym("slen"),
                                            16448,
                                            sym("sa_i"),
                                            sym("salen")
                                        ]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                vec![sym("if"), vec![sym("!="), sym("rc"), -11], vec![sym("break")]],
                                vec![sym("if"), vec![sym("=="), sym("tmo_ms"), 0], vec![sym("break")]],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("wdl"), sym("i64"), -1]],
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
                                        vec![sym("break")]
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
                                        vec![sym("break")]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("rc"), 0],
                                    vec![None],
                                    vec![sym("fix-word"), vec![sym("shl"), sym("rc"), 3]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_udp_recv_from",
            vec![
                vec![sym("fd_val"), sym("val")],
                vec![sym("max_bytes_val"), sym("val")],
                vec![sym("timeout_ms_val"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![
                sym("let"),
                vec![
                    vec![sym("fw"), sym("i64"), vec![sym("val->i64"), sym("fd_val")]],
                    vec![sym("mw"), sym("i64"), vec![sym("val->i64"), sym("max_bytes_val")]],
                    vec![sym("tw"), sym("i64"), vec![sym("val->i64"), sym("timeout_ms_val")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("fw"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("mw"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("tw"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("max_b"), sym("i64"), vec![sym("sar"), sym("mw"), 3]],
                        vec![sym("tmo_ms"), sym("i64"), vec![sym("sar"), sym("tw"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("<"), sym("max_b"), 0], vec![sym(">"), sym("max_b"), 16777216]],
                        vec![sym("ret"), vec![None]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("th"), sym("i64"), vec![sym("sar"), sym("fw"), 3]],
                            vec![sym("fd"), sym("i64"), vec![sym("call"), "rt_acr_tcp_fd_get", sym("th")]]
                        ],
                        vec![sym("if"), vec![sym("<"), sym("fd"), 0], vec![sym("ret"), vec![None]]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("sbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
                                vec![sym("sa_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]],
                                vec![sym("alen_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                                vec![sym("buf"), sym("i64"), 0],
                                vec![sym("mcap"), sym("i64"), 0],
                                vec![sym("deadline"), sym("i64"), -1],
                                vec![sym("rc"), sym("i64"), -1]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("max_b"), 4096],
                                vec![sym("set!"), sym("buf"), sym("sbuf")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("cap"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("max_b"), 4095], -4096]],
                                        vec![sym("m"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, sym("cap"), 3, 34, -1, 0]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("<="), sym("m"), 0], vec![sym("u>"), sym("m"), -4096]],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                                            vec![sym("ret"), vec![None]]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("buf"), sym("m")],
                                    vec![sym("set!"), sym("mcap"), sym("cap")]
                                ]
                            ],
                            vec![
                                sym("while"),
                                vec![sym("=="), 1, 1],
                                vec![sym("memset"), vec![sym("i64->ptr"), sym("sa_i")], 0, 128],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("alen_i")],
                                    0,
                                    vec![sym("trunc"), sym("i32"), 128]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("rc"),
                                    vec![
                                        sym("sys"),
                                        sym("recvfrom"),
                                        sym("fd"),
                                        sym("buf"),
                                        sym("max_b"),
                                        64,
                                        sym("sa_i"),
                                        sym("alen_i")
                                    ]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                vec![sym("if"), vec![sym("!="), sym("rc"), -11], vec![sym("break")]],
                                vec![sym("if"), vec![sym("=="), sym("tmo_ms"), 0], vec![sym("break")]],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("wdl"), sym("i64"), -1]],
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
                                        vec![sym("break")]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("<="),
                                            vec![
                                                sym("call"),
                                                "rt_acr_reactor_wait_fd_dl",
                                                sym("fd"),
                                                1,
                                                sym("wdl"),
                                                vec![sym("+"), sym("th"), 1]
                                            ],
                                            0
                                        ],
                                        vec![sym("break")]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_acr_tcp_fd_put", sym("th")],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("rc"), 0],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("mcap"), 0],
                                        vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]
                                    ],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("payload"),
                                        sym("val"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("rc"), 0],
                                            vec![sym("data"), "acr_d_reactor_empty"],
                                            vec![sym("call"), "rt_w1s_str_from_buf", sym("buf"), sym("rc")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("mcap"), 0],
                                    vec![sym("sys-void"), sym("munmap"), sym("buf"), sym("mcap")]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("fam"),
                                            sym("i64"),
                                            vec![
                                                sym("and"),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("sa_i")], 0]],
                                                65535
                                            ]
                                        ],
                                        vec![
                                            sym("phi"),
                                            sym("i64"),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sa_i")], 2]]
                                        ],
                                        vec![
                                            sym("plo"),
                                            sym("i64"),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sa_i")], 3]]
                                        ],
                                        vec![sym("pport"), sym("i64"), vec![sym("or"), vec![sym("shl"), sym("phi"), 8], sym("plo")]],
                                        vec![
                                            sym("peer_ip"),
                                            sym("val"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("fam"), 2],
                                                vec![sym("call"), "rt_acr_fmt_ipv4", vec![sym("+"), sym("sa_i"), 4]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("fam"), 10],
                                                    vec![sym("call"), "rt_acr_fmt_ipv6", vec![sym("+"), sym("sa_i"), 8]],
                                                    vec![sym("data"), "acr_d_reactor_empty"]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("l2"),
                                            sym("val"),
                                            vec![sym("call"), "rt_b_cons", vec![sym("fix-word"), vec![sym("shl"), sym("pport"), 3]], vec![None]]
                                        ],
                                        vec![sym("l1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("peer_ip"), sym("l2")]]
                                    ],
                                    vec![sym("tailcall"), "rt_b_cons", sym("payload"), sym("l1")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_udp_close",
            vec![vec![sym("fd_val"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_acr_tcp_close", sym("fd_val")]
        ]
    ]
}

/// Return additional static .data forms for distributed node diagnostics and ALNODE02 handshake labels.
// local
fn xa_acr_reactor_node_data_forms() -> Val {
    vec![
        vec![
            sym("data"),
            "acr_d_node_msg_cookie",
            "string",
            "node-listen/node-connect require env ALIEN_NODE_COOKIE (shared secret, 16..256 bytes)\n"
        ],
        vec![sym("data"), "acr_d_node_msg_net_err", "string", "ACR node network error\n"],
        vec![
            sym("data"),
            "acr_d_node_msg_no_peer",
            "string",
            "send: no node-connect connection to the destination node\n"
        ],
        vec![
            sym("data"),
            "acr_d_node_msg_send_err",
            "string",
            "send: remote node connection failed or stayed full for 1 s (dropped; node-connect again)\n"
        ],
        vec![
            sym("data"),
            "acr_d_node_msg_bind_err",
            "string",
            "node-listen: cannot bind or listen on the node port (address already in use?)\n"
        ],
        vec![
            sym("data"),
            "acr_d_node_msg_host",
            "string",
            "node-connect: host must be a dotted-quad IPv4 address or localhost\n"
        ],
        vec![
            sym("data"),
            "acr_d_node_msg_auth",
            "string",
            "node-connect: peer failed ALIEN_NODE_COOKIE authentication (wrong cookie, or not an Alien node)\n"
        ],
        vec![
            sym("data"),
            "acr_d_node_msg_nc_cap",
            "string",
            "node-connect: listener closed or refused the connection (listener at capacity, or not an Alien node); retry later\n"
        ],
        vec![
            sym("data"),
            "acr_d_node_msg_nc_to",
            "string",
            "node-connect: timed out waiting for the listener's handshake greeting (not an Alien node, or listener overloaded)\n"
        ],
        vec![
            sym("data"),
            "acr_d_node_msg_nc_sh",
            "string",
            "node-connect: truncated handshake greeting (listener closed the connection or timed out mid-greeting; not an Alien node?)\n"
        ],
        vec![
            sym("data"),
            "acr_d_node_msg_nc_rst",
            "string",
            "node-connect: network error during the handshake (connection reset)\n"
        ],
        vec![
            sym("data"),
            "acr_d_node_msg_nc_conn",
            "string",
            "node-connect: cannot reach the listener (connection refused, unreachable, or 10 s connect timeout)\n"
        ],
        vec![sym("data"), "acr_d_node_msg_clone_err", "string", "ACR node thread creation error\n"],
        vec![
            sym("data"),
            "acr_d_node_msg_relisten",
            "string",
            "node-listen: this node is already listening (a repeat call needs the same node-id and port 0 or the bound port)\n"
        ],
        vec![
            sym("data"),
            "acr_d_node_msg_id0",
            "string",
            "node-listen/node-connect: node ids 0 (the local alias of pids minted before node-listen) and 4294967295 (unroutable remote pids) are reserved; use 1..4294967294\n"
        ],
        vec![sym("data"), "acr_d_node_magic", "raw", vec![65, 76, 78, 79, 68, 69, 48, 50]],
        vec![sym("data"), "acr_d_node_lbl_c", "raw", vec![65, 76, 78, 79, 68, 69, 45, 67]],
        vec![sym("data"), "acr_d_node_lbl_s", "raw", vec![65, 76, 78, 79, 68, 69, 45, 83]]
    ]
}

/// Return Alien-S v2 routines for ACR distributed node-listen, node-connect and remote send primitives.
// local
fn xa_acr_reactor_node_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_node_backoff",
            vec![vec![sym("wake_ns"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                    vec![
                        sym("act"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122888]], 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("act"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]]],
                        vec![sym("store"), sym("i64"), sym("ts"), 0, 0],
                        vec![sym("store"), sym("i64"), sym("ts"), 8, 50000],
                        vec![sym("sys-void"), sym("nanosleep"), vec![sym("ptr->i64"), sym("ts")], 0],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("w"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122896]], 0]
                        ],
                        vec![
                            sym("sched_rsp"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 40]
                        ],
                        vec![
                            sym("sched_tc"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 48]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122928]], 0, 2],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 122936]],
                        0,
                        sym("wake_ns")
                    ],
                    vec![
                        sym("call-void"),
                        "rt_acr_ctx_switch",
                        vec![sym("+"), sym("act"), 24],
                        sym("sched_rsp"),
                        sym("sched_tc")
                    ],
                    vec![sym("call-void"), "rt_acr_finish_handoff"]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_lock_peer",
            vec![vec![sym("peer"), sym("i64")], vec![sym("dl_ns"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("lk"), sym("i64"), vec![sym("+"), sym("peer"), 16]]],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("lk")], 0], 0],
                        vec![
                            sym("let-mv"),
                            vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                            vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("lk")], 0, 0, 1],
                            vec![sym("if"), sym("ok"), vec![sym("ret"), 0]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("now"), 0], vec![sym(">="), sym("now"), sym("dl_ns")]],
                            vec![sym("ret"), -1]
                        ],
                        vec![sym("call-void"), "rt_acr_node_backoff", vec![sym("+"), sym("now"), 50000]]
                    ]
                ],
                vec![sym("ret"), -1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_wait_dl",
            vec![vec![sym("fd"), sym("i64")], vec![sym("events"), sym("i64")], vec![sym("dl_ns"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("now"), 0], vec![sym(">="), sym("now"), sym("dl_ns")]],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("wms"),
                            sym("i64"),
                            vec![sym("sdiv"), vec![sym("+"), vec![sym("-"), sym("dl_ns"), sym("now")], 999999], 1000000]
                        ]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_acr_reactor_wait_fd",
                        sym("fd"),
                        sym("events"),
                        vec![sym("if"), vec![sym("<"), sym("wms"), 1], 1, sym("wms")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_xfer",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("buf"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("is_write"), sym("i64")],
                vec![sym("dl_ns"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64"), sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("off"), sym("i64"), 0], vec![sym("rc"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("off"), sym("n")],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("is_write"), 0],
                        vec![
                            sym("set!"),
                            sym("rc"),
                            vec![
                                sym("sys"),
                                sym("sendto"),
                                sym("fd"),
                                vec![sym("+"), sym("buf"), sym("off")],
                                vec![sym("-"), sym("n"), sym("off")],
                                16448,
                                0,
                                0
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("rc"),
                            vec![
                                sym("sys"),
                                sym("recvfrom"),
                                sym("fd"),
                                vec![sym("+"), sym("buf"), sym("off")],
                                vec![sym("-"), sym("n"), sym("off")],
                                64,
                                0,
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("rc"), 0],
                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("rc"), -4],
                            vec![
                                sym("progn"),
                                vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("ret"), sym("off"), 0]],
                                vec![sym("if"), vec![sym("!="), sym("rc"), -11], vec![sym("ret"), sym("off"), sym("rc")]],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("wr"),
                                            sym("i64"),
                                            vec![
                                                sym("call"),
                                                "rt_acr_node_wait_dl",
                                                sym("fd"),
                                                vec![sym("if"), vec![sym("!="), sym("is_write"), 0], 4, 1],
                                                sym("dl_ns")
                                            ]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym("=="), sym("wr"), 0], vec![sym("ret"), sym("off"), -11]],
                                    vec![sym("if"), vec![sym("<"), sym("wr"), 0], vec![sym("ret"), sym("off"), sym("wr")]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("off"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_client_hs",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let-mv"),
                vec![vec![sym("ck_p"), sym("i64")], vec![sym("ck_l"), sym("i64")]],
                vec![sym("call"), "rt_w2p_cookie_get"],
                vec![sym("if"), vec![sym("=="), sym("ck_p"), 0], vec![sym("ret"), 0]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 40]]],
                    vec![sym("ns_p"), sym("i64"), vec![sym("+"), sym("sbuf"), 8]],
                    vec![sym("cbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 64]]],
                    vec![sym("cmac_p"), sym("i64"), vec![sym("+"), sym("cbuf"), 32]],
                    vec![sym("smac_rx"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]],
                    vec![sym("smac_exp"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]],
                    vec![sym("now1"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]
                ],
                vec![sym("if"), vec![sym("<"), sym("now1"), 0], vec![sym("ret"), 5]],
                vec![
                    sym("let-mv"),
                    vec![vec![sym("g1"), sym("i64")], vec![sym("s1"), sym("i64")]],
                    vec![
                        sym("call"),
                        "rt_acr_node_xfer",
                        sym("fd"),
                        sym("sbuf"),
                        40,
                        0,
                        vec![sym("+"), sym("now1"), 5000000000]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("s1"), 1],
                        vec![
                            sym("progn"),
                            vec![sym("if"), vec![sym(">"), sym("g1"), 0], vec![sym("ret"), 4]],
                            vec![sym("if"), vec![sym("=="), sym("s1"), 0], vec![sym("ret"), 2]],
                            vec![sym("if"), vec![sym("=="), sym("s1"), -11], vec![sym("ret"), 3]],
                            vec![sym("ret"), 5]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sbuf")], 0],
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("val->i64"), vec![sym("data"), "acr_d_node_magic"]]],
                            0
                        ]
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("sys"), sym("getrandom"), sym("cbuf"), 32, 0], 32],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![
                            sym("call"),
                            "rt_w2p_mac",
                            vec![sym("val->i64"), vec![sym("data"), "acr_d_node_lbl_c"]],
                            sym("ns_p"),
                            sym("cbuf"),
                            sym("cmac_p")
                        ],
                        0
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("now2"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                    vec![sym("if"), vec![sym("<"), sym("now2"), 0], vec![sym("ret"), 5]],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("g2"), sym("i64")], vec![sym("s2"), sym("i64")]],
                        vec![
                            sym("call"),
                            "rt_acr_node_xfer",
                            sym("fd"),
                            sym("cbuf"),
                            64,
                            1,
                            vec![sym("+"), sym("now2"), 5000000000]
                        ],
                        vec![sym("if"), vec![sym("!="), sym("s2"), 1], vec![sym("ret"), 5]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("now3"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                    vec![sym("if"), vec![sym("<"), sym("now3"), 0], vec![sym("ret"), 5]],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("g3"), sym("i64")], vec![sym("s3"), sym("i64")]],
                        vec![
                            sym("call"),
                            "rt_acr_node_xfer",
                            sym("fd"),
                            sym("smac_rx"),
                            32,
                            0,
                            vec![sym("+"), sym("now3"), 5000000000]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("s3"), 1],
                            vec![sym("ret"), vec![sym("if"), vec![sym(">"), sym("g3"), 0], 2, 0]]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![
                            sym("call"),
                            "rt_w2p_mac",
                            vec![sym("val->i64"), vec![sym("data"), "acr_d_node_lbl_s"]],
                            sym("cbuf"),
                            sym("ns_p"),
                            sym("smac_exp")
                        ],
                        0
                    ],
                    vec![sym("ret"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("call"), "rt_w2p_ct_eq", sym("smac_exp"), sym("smac_rx"), 32], 0],
                    vec![sym("ret"), 0]
                ],
                vec![sym("ret"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_dial",
            vec![vec![sym("fd"), sym("i64")], vec![sym("ip"), sym("i64")], vec![sym("pi"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("one"), sym("ptr"), vec![sym("alloca"), 8]],
                    vec![sym("sa"), sym("ptr"), vec![sym("alloca"), 16]]
                ],
                vec![sym("store"), sym("i32"), sym("one"), 0, vec![sym("trunc"), sym("i32"), 1]],
                vec![sym("sys-void"), sym("setsockopt"), sym("fd"), 6, 1, vec![sym("ptr->i64"), sym("one")], 4],
                vec![sym("memset"), sym("sa"), vec![sym("trunc"), sym("i8"), 0], 16],
                vec![sym("store"), sym("i16"), sym("sa"), 0, vec![sym("trunc"), sym("i16"), 2]],
                vec![
                    sym("store"),
                    sym("i8"),
                    sym("sa"),
                    2,
                    vec![sym("trunc"), sym("i8"), vec![sym("shr"), sym("pi"), 8]]
                ],
                vec![sym("store"), sym("i8"), sym("sa"), 3, vec![sym("trunc"), sym("i8"), sym("pi")]],
                vec![sym("store"), sym("i32"), sym("sa"), 4, vec![sym("trunc"), sym("i32"), sym("ip")]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("rc"),
                            sym("i64"),
                            vec![sym("sys"), sym("connect"), sym("fd"), vec![sym("ptr->i64"), sym("sa")], 16]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("rc"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("rc"), -115],
                                    vec![sym("!="), sym("rc"), -114],
                                    vec![sym("!="), sym("rc"), -4]
                                ],
                                vec![sym("ret"), 6]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                vec![sym("if"), vec![sym("<"), sym("now"), 0], vec![sym("ret"), 6]],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("=="),
                                        vec![sym("call"), "rt_acr_connect_wait", sym("fd"), 10000, vec![sym("+"), sym("now"), 10000000000]],
                                        0
                                    ],
                                    vec![sym("ret"), 6]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("tailcall"), "rt_acr_node_client_hs", sym("fd")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_peer_get",
            vec![vec![sym("ni"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("plk"), sym("i64"), vec![sym("sym-addr"), "rt_peer_lock"]],
                    vec![sym("bkt"), sym("i64"), vec![sym("and"), sym("ni"), 255]],
                    vec![sym("bkts_i"), sym("i64"), vec![sym("sym-addr"), "rt_peer_buckets"]],
                    vec![sym("peer"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("plk")],
                vec![sym("call-void"), "rt_w2p_tc_lock_set", 64],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("cur"),
                            sym("i64"),
                            vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8, 0]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 0], sym("ni")],
                            vec![sym("break")]
                        ],
                        vec![sym("set!"), sym("cur"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("cur")], 24]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("cur"), 0],
                        vec![sym("set!"), sym("peer"), sym("cur")],
                        vec![
                            sym("let"),
                            vec![vec![sym("new_p"), sym("i64"), vec![sym("call"), "rt_perm_alloc_try", 48]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("new_p"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("np"), sym("ptr"), vec![sym("i64->ptr"), sym("new_p")]]],
                                    vec![sym("store"), sym("i64"), sym("np"), 0, sym("ni")],
                                    vec![sym("store-rel"), sym("i64"), sym("np"), 8, -1],
                                    vec![sym("store"), sym("i64"), sym("np"), 16, 0],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        sym("np"),
                                        24,
                                        vec![sym("loadx"), sym("i64"), vec![sym("i64->ptr"), sym("bkts_i")], sym("bkt"), 8, 0]
                                    ],
                                    vec![sym("store-rel"), sym("i64"), sym("np"), 32, 0],
                                    vec![sym("store"), sym("i64"), sym("np"), 40, 0],
                                    vec![
                                        sym("storex"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("bkts_i")],
                                        sym("bkt"),
                                        8,
                                        0,
                                        sym("new_p")
                                    ],
                                    vec![sym("set!"), sym("peer"), sym("new_p")]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_w2p_tc_lock_clr", 64],
                vec![sym("call-void"), "rt_spin_unlock", sym("plk")],
                vec![sym("ret"), sym("peer")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_drop_fd_locked",
            vec![vec![sym("peer"), sym("i64")], vec![sym("fd"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8, -1],
            vec![sym("call-void"), "rt_acr_reactor_del_fd", sym("fd")],
            vec![sym("sys-void"), sym("shutdown"), sym("fd"), 2]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_write_frame",
            vec![
                vec![sym("peer"), sym("i64")],
                vec![sym("hdr"), sym("i64")],
                vec![sym("enc"), sym("i64")],
                vec![sym("plen"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("mh"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 56]]],
                    vec![sym("iov"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]],
                    vec![sym("lk"), sym("i64"), vec![sym("+"), sym("peer"), 16]],
                    vec![sym("total"), sym("i64"), vec![sym("+"), sym("plen"), 12]],
                    vec![sym("dl"), sym("i64"), 0],
                    vec![sym("off"), sym("i64"), 0],
                    vec![sym("got"), sym("i64"), 0],
                    vec![sym("fd"), sym("i64"), -1]
                ],
                vec![sym("memset"), vec![sym("i64->ptr"), sym("mh")], vec![sym("trunc"), sym("i8"), 0], 56],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("mh")], 16, sym("iov")],
                vec![
                    sym("while"),
                    vec![sym("=="), sym("got"), 0],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("lk")], 0], 0],
                        vec![
                            sym("let-mv"),
                            vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                            vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("lk")], 0, 0, 1],
                            vec![sym("if"), sym("ok"), vec![sym("set!"), sym("got"), 1]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("got"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                            vec![sym("if"), vec![sym("<"), sym("now"), 0], vec![sym("ret"), 1]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("dl"), 0],
                                vec![sym("set!"), sym("dl"), vec![sym("+"), sym("now"), 999999999]]
                            ],
                            vec![sym("if"), vec![sym(">="), sym("now"), sym("dl")], vec![sym("ret"), 1]],
                            vec![sym("call-void"), "rt_acr_node_backoff", vec![sym("+"), sym("now"), 50000]]
                        ]
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("fd"),
                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("fd"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret"), 1]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("off"), 12],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("iov")],
                                0,
                                vec![sym("+"), sym("hdr"), sym("off")]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("iov")], 8, vec![sym("-"), 12, sym("off")]],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("iov")],
                                16,
                                vec![sym("+"), sym("enc"), 24]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("iov")], 24, sym("plen")],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("mh")],
                                24,
                                vec![sym("if"), vec![sym(">"), sym("plen"), 0], 2, 1]
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("iov")],
                                0,
                                vec![sym("+"), vec![sym("+"), sym("enc"), 12], sym("off")]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("iov")],
                                8,
                                vec![sym("-"), sym("total"), sym("off")]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("mh")], 24, 1]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("rc"), sym("i64"), vec![sym("call"), "rt_acr_sys_sendmsg", sym("fd"), sym("mh"), 16448]]],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("rc"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]],
                                vec![
                                    sym("if"),
                                    vec![sym(">="), sym("off"), sym("total")],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret"), 0]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("rc"), -4],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("rc"), -11],
                                        vec![
                                            sym("progn"),
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("dl"), 0],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("now0"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                                    vec![
                                                        sym("set!"),
                                                        sym("dl"),
                                                        vec![sym("if"), vec![sym("<"), sym("now0"), 0], 1, vec![sym("+"), sym("now0"), 999999999]]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym(">"), vec![sym("call"), "rt_acr_node_wait_dl", sym("fd"), 4, sym("dl")], 0],
                                                vec![sym("continue")]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![sym("pnid"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 0]],
                                            vec![
                                                sym("cgen"),
                                                sym("i64"),
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 32]
                                            ]
                                        ],
                                        vec![sym("call-void"), "rt_acr_node_drop_fd_locked", sym("peer"), sym("fd")],
                                        vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                        vec![sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("pnid"), sym("cgen")],
                                        vec![sym("ret"), 1]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_send_remote",
            vec![
                vec![sym("raw_pid"), sym("i64")],
                vec![sym("dst_node"), sym("i64")],
                vec![sym("msg"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("peer"), sym("i64"), vec![sym("call"), "rt_w2p_peer_lookup", sym("dst_node")]]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("peer"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_no_peer"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_reactor_ensure"],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("enc"), sym("i64"), vec![sym("call"), "rt_wire_encode", sym("msg"), 1]],
                        vec![
                            sym("plen"),
                            sym("i64"),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("enc")], 16], 4294967295]
                        ],
                        vec![sym("hdr"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        vec![sym("i64->ptr"), sym("hdr")],
                        0,
                        vec![sym("trunc"), sym("i32"), sym("plen")]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("hdr")], 4, sym("raw_pid")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("st"),
                                sym("i64"),
                                vec![sym("call"), "rt_acr_node_write_frame", sym("peer"), sym("hdr"), sym("enc"), sym("plen")]
                            ]
                        ],
                        vec![sym("call-void"), "rt_w2p_msg_free", sym("enc")],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("st"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_send_err"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![sym("ret"), sym("msg")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_send_mon_req",
            vec![
                vec![sym("raw_pid"), sym("i64")],
                vec![sym("dst_node"), sym("i64")],
                vec![sym("peer"), sym("i64")],
                vec![sym("my_node"), sym("i64")],
                vec![sym("my_lid"), sym("i64")],
                vec![sym("ref"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("now0"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                vec![sym("if"), vec![sym("<"), sym("now0"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("dl"), sym("i64"), vec![sym("+"), sym("now0"), 999999999]],
                        vec![sym("lk"), sym("i64"), vec![sym("+"), sym("peer"), 16]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("call"), "rt_acr_node_lock_peer", sym("peer"), sym("dl")], 0],
                        vec![sym("ret"), 0]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("fd"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8]
                            ],
                            vec![
                                sym("cgen"),
                                sym("i64"),
                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 32]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("<"), sym("fd"), 0], vec![sym("<="), sym("cgen"), 0]],
                            vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("=="),
                                vec![
                                    sym("call"),
                                    "rt_acr_rmon_add",
                                    sym("ref"),
                                    sym("my_node"),
                                    sym("my_lid"),
                                    sym("raw_pid"),
                                    sym("dst_node"),
                                    sym("cgen")
                                ],
                                0
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret"), -1]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("cbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 48]]],
                                vec![sym("mh"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 56]]],
                                vec![sym("iov"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                                vec![sym("off"), sym("i64"), 0]
                            ],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("cbuf")],
                                0,
                                vec![sym("trunc"), sym("i32"), 2147483649]
                            ],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cbuf")], 4, sym("raw_pid")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cbuf")], 12, sym("my_node")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cbuf")], 20, sym("my_lid")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cbuf")], 28, sym("ref")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("cbuf")], 36, 0],
                            vec![sym("memset"), vec![sym("i64->ptr"), sym("mh")], vec![sym("trunc"), sym("i8"), 0], 56],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("mh")], 16, sym("iov")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("mh")], 24, 1],
                            vec![
                                sym("while"),
                                vec![sym("<"), sym("off"), 44],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), sym("iov")],
                                    0,
                                    vec![sym("+"), sym("cbuf"), sym("off")]
                                ],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("iov")], 8, vec![sym("-"), 44, sym("off")]],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("rc"), sym("i64"), vec![sym("call"), "rt_acr_sys_sendmsg", sym("fd"), sym("mh"), 16448]]],
                                    vec![
                                        sym("if"),
                                        vec![sym(">"), sym("rc"), 0],
                                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), sym("rc"), -4],
                                            vec![
                                                sym("progn"),
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("rc"), -11],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">"), vec![sym("call"), "rt_acr_node_wait_dl", sym("fd"), 4, sym("dl")], 0],
                                                        vec![sym("continue")]
                                                    ]
                                                ],
                                                vec![sym("call-void"), "rt_acr_node_drop_fd_locked", sym("peer"), sym("fd")],
                                                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                                vec![sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("dst_node"), sym("cgen")],
                                                vec![sym("ret"), 2]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                            vec![sym("ret"), 1]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_read_exact_dl",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("buf"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("timeout_ns"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("now0"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                vec![sym("if"), vec![sym("<"), sym("now0"), 0], vec![sym("ret"), 0]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("dl"), sym("i64"), vec![sym("+"), sym("now0"), sym("timeout_ns")]],
                        vec![sym("off"), sym("i64"), 0],
                        vec![sym("pfd_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                        vec![sym("ts_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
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
                                        sym("recvfrom"),
                                        sym("fd"),
                                        vec![sym("+"), sym("buf"), sym("off")],
                                        vec![sym("-"), sym("n"), sym("off")],
                                        64,
                                        0,
                                        0
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("rc"), 0],
                                vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("rc"), -4],
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("if"),
                                            vec![sym("or"), vec![sym("=="), sym("rc"), 0], vec![sym("!="), sym("rc"), -11]],
                                            vec![sym("ret"), 0]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("or"), vec![sym("<"), sym("now"), 0], vec![sym(">="), sym("now"), sym("dl")]],
                                                vec![sym("ret"), 0]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("rem"), sym("i64"), vec![sym("-"), sym("dl"), sym("now")]]],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("ts_i")],
                                                    0,
                                                    vec![sym("udiv"), sym("rem"), 1000000000]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("ts_i")],
                                                    8,
                                                    vec![sym("urem"), sym("rem"), 1000000000]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i32"),
                                                    vec![sym("i64->ptr"), sym("pfd_i")],
                                                    0,
                                                    vec![sym("trunc"), sym("i32"), sym("fd")]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i16"),
                                                    vec![sym("i64->ptr"), sym("pfd_i")],
                                                    4,
                                                    vec![sym("trunc"), sym("i16"), 1]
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
                                                    vec![vec![sym("prc"), sym("i64"), vec![sym("sys"), sym("ppoll"), sym("pfd_i"), 1, sym("ts_i"), 0, 8]]],
                                                    vec![sym("if"), vec![sym("=="), sym("prc"), -4], vec![sym("continue")]],
                                                    vec![sym("if"), vec![sym("<="), sym("prc"), 0], vec![sym("ret"), 0]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), 1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_ctrl_write_exact",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("buf"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("dl_ns"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("off"), sym("i64"), 0],
                    vec![sym("pfd_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("ts_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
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
                                    vec![sym("+"), sym("buf"), sym("off")],
                                    vec![sym("-"), sym("n"), sym("off")],
                                    16448,
                                    0,
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("rc"), 0],
                            vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("rc"), -4],
                                vec![
                                    sym("progn"),
                                    vec![sym("if"), vec![sym("!="), sym("rc"), -11], vec![sym("ret"), -1]],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("or"), vec![sym("<"), sym("now"), 0], vec![sym(">="), sym("now"), sym("dl_ns")]],
                                            vec![sym("ret"), vec![sym("if"), vec![sym(">"), sym("off"), 0], -1, 0]]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("rem"), sym("i64"), vec![sym("-"), sym("dl_ns"), sym("now")]]],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("ts_i")],
                                                0,
                                                vec![sym("udiv"), sym("rem"), 1000000000]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("ts_i")],
                                                8,
                                                vec![sym("urem"), sym("rem"), 1000000000]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i32"),
                                                vec![sym("i64->ptr"), sym("pfd_i")],
                                                0,
                                                vec![sym("trunc"), sym("i32"), sym("fd")]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i16"),
                                                vec![sym("i64->ptr"), sym("pfd_i")],
                                                4,
                                                vec![sym("trunc"), sym("i16"), 4]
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
                                                vec![vec![sym("prc"), sym("i64"), vec![sym("sys"), sym("ppoll"), sym("pfd_i"), 1, sym("ts_i"), 0, 8]]],
                                                vec![sym("if"), vec![sym("=="), sym("prc"), -4], vec![sym("continue")]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("prc"), 0],
                                                    vec![sym("ret"), vec![sym("if"), vec![sym(">"), sym("off"), 0], -1, 0]]
                                                ],
                                                vec![sym("if"), vec![sym("<"), sym("prc"), 0], vec![sym("ret"), -1]],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("rev"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("and"),
                                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("pfd_i")], 6]],
                                                                65535
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("rev"), 56], 0], vec![sym("ret"), -1]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_ctrl_alloc",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_ctrl_fl_lock"]],
                    vec![sym("fl"), sym("i64"), vec![sym("sym-addr"), "acr_ctrl_fl_head"]],
                    vec![sym("n"), sym("i64"), 0]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![sym("set!"), sym("n"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fl")], 0]],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("n"), 0],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("fl")],
                        0,
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("n")], 0]
                    ]
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("n"), 0],
                    vec![sym("set!"), sym("n"), vec![sym("call"), "rt_perm_alloc_try", 64]]
                ],
                vec![sym("ret"), sym("n")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_ctrl_free",
            vec![vec![sym("job"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("job"), 0], vec![sym("ret")]],
            vec![
                sym("let"),
                vec![
                    vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_ctrl_fl_lock"]],
                    vec![sym("fl"), sym("i64"), vec![sym("sym-addr"), "acr_ctrl_fl_head"]]
                ],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), sym("job")],
                    0,
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("fl")], 0]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fl")], 0, sym("job")],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_ctrl_worker_entry",
            vec![vec![sym("unused"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("qlk"), sym("i64"), vec![sym("sym-addr"), "acr_ctrl_q_lock"]],
                    vec![sym("qhd"), sym("i64"), vec![sym("sym-addr"), "acr_ctrl_q_head"]],
                    vec![sym("qtl"), sym("i64"), vec![sym("sym-addr"), "acr_ctrl_q_tail"]],
                    vec![sym("qft"), sym("i64"), vec![sym("sym-addr"), "acr_ctrl_q_futex"]],
                    vec![sym("qln"), sym("i64"), vec![sym("sym-addr"), "acr_ctrl_q_len"]],
                    vec![sym("fbuf"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 48]]]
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
                                ],
                                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("qln")], 0, -1]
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
                            sym("let*"),
                            vec![
                                vec![sym("jp"), sym("ptr"), vec![sym("i64->ptr"), sym("job")]],
                                vec![sym("kind"), sym("i64"), vec![sym("load"), sym("i64"), sym("jp"), 8]],
                                vec![sym("a0"), sym("i64"), vec![sym("load"), sym("i64"), sym("jp"), 16]],
                                vec![sym("a1"), sym("i64"), vec![sym("load"), sym("i64"), sym("jp"), 24]],
                                vec![sym("a2"), sym("i64"), vec![sym("load"), sym("i64"), sym("jp"), 32]],
                                vec![sym("a3"), sym("i64"), vec![sym("load"), sym("i64"), sym("jp"), 40]],
                                vec![sym("a4"), sym("i64"), vec![sym("load"), sym("i64"), sym("jp"), 48]],
                                vec![sym("a5"), sym("i64"), vec![sym("load"), sym("i64"), sym("jp"), 56]]
                            ],
                            vec![sym("call-void"), "rt_acr_ctrl_free", sym("job")],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("kind"), 1],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("!="), sym("a0"), 0], vec![sym(">="), sym("now"), 0]],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("dl"), sym("i64"), vec![sym("+"), sym("now"), 250000000]]],
                                            vec![
                                                sym("store"),
                                                sym("i32"),
                                                vec![sym("i64->ptr"), sym("fbuf")],
                                                0,
                                                vec![sym("trunc"), sym("i32"), 2147483650]
                                            ],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fbuf")], 4, sym("a1")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fbuf")], 12, sym("a2")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fbuf")], 20, sym("a3")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fbuf")], 28, sym("a4")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fbuf")], 36, 0],
                                            vec![sym("call-void"), "rt_spin_lock", sym("a0")],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("cfd"), sym("i64"), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("a0")], 8]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym(">="), sym("cfd"), 0],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("<="),
                                                            vec![sym("call"), "rt_acr_ctrl_write_exact", sym("cfd"), sym("fbuf"), 44, sym("dl")],
                                                            0
                                                        ],
                                                        vec![sym("sys-void"), sym("shutdown"), sym("cfd"), 2]
                                                    ]
                                                ]
                                            ],
                                            vec![sym("call-void"), "rt_spin_unlock", sym("a0")]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("a0"), 0],
                                        vec![sym("call-void"), "rt_acr_conn_release", sym("a0")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("kind"), 2],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("peer"), sym("i64"), vec![sym("call"), "rt_w2p_peer_lookup", sym("a0")]],
                                        vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("peer"), 0],
                                            vec![sym(">="), sym("now"), 0],
                                            vec![
                                                sym("=="),
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 32],
                                                sym("a5")
                                            ],
                                            vec![sym(">="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8], 0]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("dl"), sym("i64"), vec![sym("+"), sym("now"), 250000000]]],
                                            vec![
                                                sym("store"),
                                                sym("i32"),
                                                vec![sym("i64->ptr"), sym("fbuf")],
                                                0,
                                                vec![sym("trunc"), sym("i32"), 2147483651]
                                            ],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fbuf")], 4, sym("a1")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fbuf")], 12, sym("a4")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fbuf")], 20, sym("a2")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fbuf")], 28, sym("a3")],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("fbuf")], 36, 0],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("call"), "rt_acr_node_lock_peer", sym("peer"), sym("dl")], 0],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("pfd"),
                                                            sym("i64"),
                                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8]
                                                        ],
                                                        vec![
                                                            sym("pgen"),
                                                            sym("i64"),
                                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 32]
                                                        ],
                                                        vec![sym("dropped"), sym("i64"), 0]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("and"), vec![sym(">="), sym("pfd"), 0], vec![sym("=="), sym("pgen"), sym("a5")]],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("<"),
                                                                vec![sym("call"), "rt_acr_ctrl_write_exact", sym("pfd"), sym("fbuf"), 44, sym("dl")],
                                                                0
                                                            ],
                                                            vec![
                                                                sym("progn"),
                                                                vec![sym("call-void"), "rt_acr_node_drop_fd_locked", sym("peer"), sym("pfd")],
                                                                vec![sym("set!"), sym("dropped"), 1]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("call-void"), "rt_spin_unlock", vec![sym("+"), sym("peer"), 16]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("dropped"), 0],
                                                        vec![sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("a0"), sym("a5")]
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
        vec![
            sym("routine"),
            "rt_acr_ctrl_ensure",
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
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_ctrl_inited"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret")]
            ],
            vec![
                sym("let"),
                vec![vec![sym("lk"), sym("i64"), vec![sym("sym-addr"), "acr_ctrl_init_lock"]]],
                vec![sym("call-void"), "rt_spin_lock", sym("lk")],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_ctrl_inited"]],
                            0
                        ],
                        0
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret")]]
                ],
                vec![
                    sym("impl"),
                    vec![
                        sym("apple"),
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                vec![sym("tid_out"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("tc"), 0],
                                vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret")]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("<"),
                                    vec![
                                        sym("call"),
                                        "rt_pal_thread_spawn_tc",
                                        vec![sym("sym-addr"), "rt_acr_ctrl_worker_entry"],
                                        0,
                                        sym("tc"),
                                        sym("tid_out")
                                    ],
                                    0
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                    vec![sym("call-void"), "rt_spin_unlock", sym("lk")],
                                    vec![sym("ret")]
                                ]
                            ]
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
                                vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("lk")], vec![sym("ret")]]
                            ],
                            vec![sym("sys-void"), sym("mprotect"), sym("stk"), 4096, 0],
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
                                                vec![sym("sym-addr"), "rt_acr_ctrl_worker_entry"],
                                                0,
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
                                            vec![sym("ret")]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("store-rel"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_ctrl_inited"]],
                    0,
                    1
                ],
                vec![sym("call-void"), "rt_spin_unlock", sym("lk")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_ctrl_submit",
            vec![vec![sym("job"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("if"), vec![sym("=="), sym("job"), 0], vec![sym("ret"), 0]],
            vec![sym("call-void"), "rt_acr_ctrl_ensure"],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_ctrl_inited"]],
                        0
                    ],
                    0
                ],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("qlk"), sym("i64"), vec![sym("sym-addr"), "acr_ctrl_q_lock"]],
                    vec![sym("qhd"), sym("i64"), vec![sym("sym-addr"), "acr_ctrl_q_head"]],
                    vec![sym("qtl"), sym("i64"), vec![sym("sym-addr"), "acr_ctrl_q_tail"]],
                    vec![sym("qft"), sym("i64"), vec![sym("sym-addr"), "acr_ctrl_q_futex"]],
                    vec![sym("qln"), sym("i64"), vec![sym("sym-addr"), "acr_ctrl_q_len"]]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 0, 0],
                vec![sym("call-void"), "rt_spin_lock", sym("qlk")],
                vec![
                    sym("if"),
                    vec![sym(">="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("qln")], 0], 16384],
                    vec![sym("progn"), vec![sym("call-void"), "rt_spin_unlock", sym("qlk")], vec![sym("ret"), 0]]
                ],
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
                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("qln")], 0, 1],
                vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("qft")], 0, 1],
                vec![sym("call-void"), "rt_spin_unlock", sym("qlk")],
                vec![sym("sys-void"), sym("futex"), sym("qft"), 129, 1, 0, 0, 0],
                vec![sym("ret"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_send_down_async",
            vec![
                vec![sym("conn"), sym("i64")],
                vec![sym("remote_pid"), sym("i64")],
                vec![sym("watcher_lid"), sym("i64")],
                vec![sym("ref"), sym("i64")],
                vec![sym("reason_code"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("job"), sym("i64"), vec![sym("call"), "rt_acr_ctrl_alloc"]]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("job"), 0],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("conn"), 0],
                            vec![sym("call-void"), "rt_acr_conn_release", sym("conn")]
                        ],
                        vec![sym("ret")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("jp"), sym("ptr"), vec![sym("i64->ptr"), sym("job")]]],
                    vec![sym("store"), sym("i64"), sym("jp"), 8, 1],
                    vec![sym("store"), sym("i64"), sym("jp"), 16, sym("conn")],
                    vec![sym("store"), sym("i64"), sym("jp"), 24, sym("remote_pid")],
                    vec![sym("store"), sym("i64"), sym("jp"), 32, sym("watcher_lid")],
                    vec![sym("store"), sym("i64"), sym("jp"), 40, sym("ref")],
                    vec![sym("store"), sym("i64"), sym("jp"), 48, sym("reason_code")],
                    vec![sym("store"), sym("i64"), sym("jp"), 56, 0],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("call"), "rt_acr_ctrl_submit", sym("job")], 0],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_acr_ctrl_free", sym("job")],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("conn"), 0],
                                vec![sym("call-void"), "rt_acr_conn_release", sym("conn")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_send_demon_async",
            vec![
                vec![sym("raw_pid"), sym("i64")],
                vec![sym("dst_node"), sym("i64")],
                vec![sym("watcher_node"), sym("i64")],
                vec![sym("watcher_lid"), sym("i64")],
                vec![sym("ref"), sym("i64")],
                vec![sym("conn_gen"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("job"), sym("i64"), vec![sym("call"), "rt_acr_ctrl_alloc"]]],
                vec![sym("if"), vec![sym("=="), sym("job"), 0], vec![sym("ret")]],
                vec![
                    sym("let"),
                    vec![vec![sym("jp"), sym("ptr"), vec![sym("i64->ptr"), sym("job")]]],
                    vec![sym("store"), sym("i64"), sym("jp"), 8, 2],
                    vec![sym("store"), sym("i64"), sym("jp"), 16, sym("dst_node")],
                    vec![sym("store"), sym("i64"), sym("jp"), 24, sym("raw_pid")],
                    vec![sym("store"), sym("i64"), sym("jp"), 32, sym("watcher_lid")],
                    vec![sym("store"), sym("i64"), sym("jp"), 40, sym("ref")],
                    vec![sym("store"), sym("i64"), sym("jp"), 48, sym("watcher_node")],
                    vec![sym("store"), sym("i64"), sym("jp"), 56, sym("conn_gen")],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("call"), "rt_acr_ctrl_submit", sym("job")], 0],
                        vec![sym("call-void"), "rt_acr_ctrl_free", sym("job")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_peer_watch_read_hdr",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("buf"), sym("i64")],
                vec![sym("peer"), sym("i64")],
                vec![sym("my_gen"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("off"), sym("i64"), 0],
                    vec![sym("dl"), sym("i64"), 0],
                    vec![sym("pfd_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                    vec![sym("ts_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("off"), 12],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sys"),
                                    sym("recvfrom"),
                                    sym("fd"),
                                    vec![sym("+"), sym("buf"), sym("off")],
                                    vec![sym("-"), 12, sym("off")],
                                    64,
                                    0,
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("rc"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("off"), 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("now0"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                        vec![sym("if"), vec![sym("<"), sym("now0"), 0], vec![sym("ret"), 0]],
                                        vec![sym("set!"), sym("dl"), vec![sym("+"), sym("now0"), 5000000000]]
                                    ]
                                ],
                                vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("rc"), -4],
                                vec![
                                    sym("progn"),
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("=="), sym("rc"), 0], vec![sym("!="), sym("rc"), -11]],
                                        vec![sym("ret"), 0]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("off"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts_i")], 0, 5],
                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts_i")], 8, 0]
                                        ],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("or"), vec![sym("<"), sym("now"), 0], vec![sym(">="), sym("now"), sym("dl")]],
                                                vec![sym("ret"), 0]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("rem"), sym("i64"), vec![sym("-"), sym("dl"), sym("now")]]],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("ts_i")],
                                                    0,
                                                    vec![sym("udiv"), sym("rem"), 1000000000]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("ts_i")],
                                                    8,
                                                    vec![sym("urem"), sym("rem"), 1000000000]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i32"),
                                        vec![sym("i64->ptr"), sym("pfd_i")],
                                        0,
                                        vec![sym("trunc"), sym("i32"), sym("fd")]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i16"),
                                        vec![sym("i64->ptr"), sym("pfd_i")],
                                        4,
                                        vec![sym("trunc"), sym("i16"), 1]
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
                                        vec![vec![sym("prc"), sym("i64"), vec![sym("sys"), sym("ppoll"), sym("pfd_i"), 1, sym("ts_i"), 0, 8]]],
                                        vec![sym("if"), vec![sym("=="), sym("prc"), -4], vec![sym("continue")]],
                                        vec![sym("if"), vec![sym("<"), sym("prc"), 0], vec![sym("ret"), 0]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("prc"), 0],
                                            vec![
                                                sym("if"),
                                                vec![sym("!="), sym("off"), 0],
                                                vec![sym("ret"), 0],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("or"),
                                                        vec![sym("!="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8], sym("fd")],
                                                        vec![
                                                            sym("!="),
                                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 32],
                                                            sym("my_gen")
                                                        ]
                                                    ],
                                                    vec![sym("ret"), 0]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_peer_watch_loop",
            vec![vec![sym("ctx"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("my_fd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ctx")], 0]],
                    vec![sym("peer"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ctx")], 8]],
                    vec![
                        sym("peer_nid"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ctx")], 24]
                    ],
                    vec![
                        sym("my_gen"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ctx")], 32]
                    ],
                    vec![sym("hdr_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                    vec![sym("body_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]]
                ],
                vec![sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("if"),
                        vec![
                            sym("=="),
                            vec![
                                sym("call"),
                                "rt_acr_peer_watch_read_hdr",
                                sym("my_fd"),
                                sym("hdr_i"),
                                sym("peer"),
                                sym("my_gen")
                            ],
                            0
                        ],
                        vec![sym("break")]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("hp"), sym("ptr"), vec![sym("i64->ptr"), sym("hdr_i")]],
                            vec![
                                sym("tag"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("hp"), 0]]
                            ],
                            vec![sym("rpid"), sym("i64"), vec![sym("load"), sym("i64"), sym("hp"), 4]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("tag"), 2147483650],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("=="),
                                        vec![sym("call"), "rt_acr_node_read_exact_dl", sym("my_fd"), sym("body_i"), 32, 5000000000],
                                        0
                                    ],
                                    vec![sym("break")]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("body_i")]],
                                        vec![sym("ref"), sym("i64"), vec![sym("load"), sym("i64"), sym("bp"), 8]],
                                        vec![sym("reason"), sym("i64"), vec![sym("load"), sym("i64"), sym("bp"), 16]]
                                    ],
                                    vec![
                                        sym("call-void"),
                                        "rt_acr_rmon_handle_down",
                                        sym("peer_nid"),
                                        sym("my_gen"),
                                        sym("ref"),
                                        sym("rpid"),
                                        sym("reason")
                                    ]
                                ]
                            ],
                            vec![sym("break")]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![
                            sym("=="),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8],
                            sym("my_fd")
                        ],
                        vec![
                            sym("=="),
                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 32],
                            sym("my_gen")
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("locked"), sym("i64"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("=="), sym("locked"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("=="),
                                        vec![
                                            sym("call"),
                                            "rt_acr_node_lock_peer",
                                            sym("peer"),
                                            vec![sym("if"), vec![sym("<"), sym("now"), 0], 1, vec![sym("+"), sym("now"), 1000000000]]
                                        ],
                                        0
                                    ],
                                    vec![sym("set!"), sym("locked"), 1],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![
                                                sym("!="),
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8],
                                                sym("my_fd")
                                            ],
                                            vec![
                                                sym("!="),
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 32],
                                                sym("my_gen")
                                            ]
                                        ],
                                        vec![sym("break")]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("locked"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![
                                            sym("=="),
                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8],
                                            sym("my_fd")
                                        ],
                                        vec![
                                            sym("=="),
                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 32],
                                            sym("my_gen")
                                        ]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8, -1],
                                        vec![sym("call-void"), "rt_acr_reactor_del_fd", sym("my_fd")]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_spin_unlock", vec![sym("+"), sym("peer"), 16]]
                            ]
                        ]
                    ]
                ],
                vec![sym("sys-void"), sym("close"), sym("my_fd")],
                vec![sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("peer_nid"), sym("my_gen")],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                        vec![sym("sb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 584]],
                        vec![sym("ssz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 592]],
                        vec![sym("tid"), sym("i64"), vec![sym("sys"), sym("gettid")]]
                    ],
                    vec![
                        sym("impl"),
                        vec![
                            sym("apple"),
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("tid"), 0],
                                vec![sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
                            ]
                        ],
                        vec![
                            sym("portable"),
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("sb"), 0], vec![sym(">"), sym("tid"), 0]],
                                vec![sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_read_hdr",
            vec![vec![sym("fd"), sym("i64")], vec![sym("buf"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("off"), sym("i64"), 0], vec![sym("rc"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("off"), 12],
                    vec![
                        sym("set!"),
                        sym("rc"),
                        vec![
                            sym("sys"),
                            sym("read"),
                            sym("fd"),
                            vec![sym("+"), sym("buf"), sym("off")],
                            vec![sym("-"), 12, sym("off")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("rc"), 0],
                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("rc")]],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("rc"), -4],
                                vec![sym("or"), vec![sym("!="), sym("rc"), -11], vec![sym("!="), sym("off"), 0]]
                            ],
                            vec![sym("ret"), 0]
                        ]
                    ]
                ],
                vec![sym("ret"), 1]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_conn_loop",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("hs_ok"), sym("i64"), 0],
                    vec![sym("tok"), sym("i64"), 0],
                    vec![sym("claimed"), sym("i64"), 0],
                    vec![sym("conn"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("u<"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_tcp_conn_cnt"]],
                            0
                        ],
                        128
                    ],
                    vec![sym("set!"), sym("hs_ok"), vec![sym("call"), "rt_w2p_nsec_server_hs", sym("fd")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("hs_ok"), 1],
                    vec![sym("call"), "rt_w2p_hs_rel", sym("fd")],
                    vec![
                        sym("progn"),
                        vec![sym("set!"), sym("conn"), vec![sym("call"), "rt_acr_conn_alloc"]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("conn"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("conn")], 8, sym("fd")],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("conn")], 24, -1],
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("conn")], 32, 0],
                                vec![sym("set!"), sym("tok"), vec![sym("call"), "rt_w2p_cpend_claim"]],
                                vec![sym("set!"), sym("claimed"), 1],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("hdr_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                                        vec![sym("body_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]],
                                        vec![sym("bgt_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 24]]]
                                    ],
                                    vec![
                                        sym("while"),
                                        vec![sym("=="), 1, 1],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), vec![sym("call"), "rt_acr_node_read_hdr", sym("fd"), sym("hdr_i")], 0],
                                            vec![sym("break")]
                                        ],
                                        vec![
                                            sym("let*"),
                                            vec![
                                                vec![sym("hp"), sym("ptr"), vec![sym("i64->ptr"), sym("hdr_i")]],
                                                vec![
                                                    sym("plen"),
                                                    sym("i64"),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("hp"), 0]]
                                                ],
                                                vec![sym("dst_pid"), sym("i64"), vec![sym("load"), sym("i64"), sym("hp"), 4]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("plen"), 2147483649],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("=="),
                                                            vec![sym("call"), "rt_acr_node_read_exact_dl", sym("fd"), sym("body_i"), 32, 5000000000],
                                                            0
                                                        ],
                                                        vec![sym("break")]
                                                    ],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("body_i")]],
                                                            vec![sym("wn"), sym("i64"), vec![sym("load"), sym("i64"), sym("bp"), 0]],
                                                            vec![sym("wl"), sym("i64"), vec![sym("load"), sym("i64"), sym("bp"), 8]],
                                                            vec![sym("ref"), sym("i64"), vec![sym("load"), sym("i64"), sym("bp"), 16]],
                                                            vec![sym("dst_node"), sym("i64"), vec![sym("shr"), sym("dst_pid"), 32]],
                                                            vec![sym("dst_local"), sym("i64"), vec![sym("and"), sym("dst_pid"), 4294967295]],
                                                            vec![
                                                                sym("my_node"),
                                                                sym("i64"),
                                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                                                            ],
                                                            vec![sym("cpn"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("conn")], 24]]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("or"),
                                                                vec![sym("<"), sym("wn"), 0],
                                                                vec![sym("u>"), sym("wn"), 4294967295],
                                                                vec![sym("<="), sym("wl"), 0],
                                                                vec![sym("<="), sym("ref"), 0]
                                                            ],
                                                            vec![sym("break")]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("<"), sym("cpn"), 0],
                                                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("conn")], 24, sym("wn")],
                                                            vec![sym("if"), vec![sym("!="), sym("cpn"), sym("wn")], vec![sym("break")]]
                                                        ],
                                                        vec![
                                                            sym("let"),
                                                            vec![
                                                                vec![
                                                                    sym("st"),
                                                                    sym("i64"),
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("=="), sym("dst_node"), sym("my_node")],
                                                                        vec![
                                                                            sym("call"),
                                                                            "rt_acr_rwatch_attach",
                                                                            sym("dst_local"),
                                                                            sym("dst_pid"),
                                                                            sym("wn"),
                                                                            sym("wl"),
                                                                            sym("ref"),
                                                                            sym("conn")
                                                                        ],
                                                                        0
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("=="), sym("st"), 0],
                                                                vec![
                                                                    sym("progn"),
                                                                    vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("conn")], 16, 1],
                                                                    vec![
                                                                        sym("call-void"),
                                                                        "rt_acr_node_send_down_async",
                                                                        sym("conn"),
                                                                        sym("dst_pid"),
                                                                        sym("wl"),
                                                                        sym("ref"),
                                                                        2
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![sym("<"), sym("st"), 0],
                                                                    vec![
                                                                        sym("progn"),
                                                                        vec![sym("xadd"), sym("i64"), vec![sym("i64->ptr"), sym("conn")], 16, 1],
                                                                        vec![
                                                                            sym("call-void"),
                                                                            "rt_acr_node_send_down_async",
                                                                            sym("conn"),
                                                                            sym("dst_pid"),
                                                                            sym("wl"),
                                                                            sym("ref"),
                                                                            3
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("continue")]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("plen"), 2147483651],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("=="),
                                                            vec![sym("call"), "rt_acr_node_read_exact_dl", sym("fd"), sym("body_i"), 32, 5000000000],
                                                            0
                                                        ],
                                                        vec![sym("break")]
                                                    ],
                                                    vec![
                                                        sym("let*"),
                                                        vec![
                                                            vec![sym("bp"), sym("ptr"), vec![sym("i64->ptr"), sym("body_i")]],
                                                            vec![sym("wn"), sym("i64"), vec![sym("load"), sym("i64"), sym("bp"), 0]],
                                                            vec![sym("wl"), sym("i64"), vec![sym("load"), sym("i64"), sym("bp"), 8]],
                                                            vec![sym("ref"), sym("i64"), vec![sym("load"), sym("i64"), sym("bp"), 16]],
                                                            vec![sym("dst_local"), sym("i64"), vec![sym("and"), sym("dst_pid"), 4294967295]],
                                                            vec![sym("cpn"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("conn")], 24]]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![
                                                                sym("or"),
                                                                vec![sym("<"), sym("wn"), 0],
                                                                vec![sym("u>"), sym("wn"), 4294967295],
                                                                vec![sym("<="), sym("wl"), 0],
                                                                vec![sym("<="), sym("ref"), 0]
                                                            ],
                                                            vec![sym("break")]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym(">="), sym("cpn"), 0],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("!="), sym("cpn"), sym("wn")],
                                                                vec![sym("break")],
                                                                vec![
                                                                    sym("call-void"),
                                                                    "rt_acr_rwatch_remove",
                                                                    sym("conn"),
                                                                    sym("dst_local"),
                                                                    sym("wn"),
                                                                    sym("wl"),
                                                                    sym("ref")
                                                                ]
                                                            ]
                                                        ]
                                                    ],
                                                    vec![sym("continue")]
                                                ]
                                            ],
                                            vec![sym("if"), vec![sym("u>"), sym("plen"), 16777216], vec![sym("break")]],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), vec![sym("call"), "rt_w2p_tcl_reserve", sym("fd"), sym("tok"), sym("plen")], 0],
                                                vec![sym("break")]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![vec![sym("msg"), sym("i64"), vec![sym("call"), "rt_w2p_msg_alloc", sym("plen")]]],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("msg"), 0],
                                                    vec![
                                                        sym("let"),
                                                        vec![
                                                            vec![sym("ab"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("plen"), 4119], -4096]],
                                                            vec![sym("cidx"), sym("i64"), vec![sym("and"), sym("tok"), 255]],
                                                            vec![sym("cgen0"), sym("i64"), vec![sym("shr"), sym("tok"), 8]]
                                                        ],
                                                        vec![
                                                            sym("xadd"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_remote_pend"]],
                                                            0,
                                                            vec![sym("-"), 0, sym("ab")]
                                                        ],
                                                        vec![
                                                            sym("if"),
                                                            vec![sym("!="), sym("cidx"), 0],
                                                            vec![
                                                                sym("let"),
                                                                vec![
                                                                    vec![
                                                                        sym("csp"),
                                                                        sym("ptr"),
                                                                        vec![
                                                                            sym("i64->ptr"),
                                                                            vec![sym("+"), vec![sym("sym-addr"), "rt_conn_pend"], vec![sym("shl"), sym("cidx"), 3]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                vec![
                                                                    sym("while"),
                                                                    vec![sym("=="), 1, 1],
                                                                    vec![
                                                                        sym("let*"),
                                                                        vec![
                                                                            vec![sym("cur"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("csp"), 0]],
                                                                            vec![sym("cg"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("cur"), 48], 8191]],
                                                                            vec![sym("cnt"), sym("i64"), vec![sym("and"), sym("cur"), 1099511627775]]
                                                                        ],
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![sym("or"), vec![sym("!="), sym("cg"), sym("cgen0")], vec![sym("u<"), sym("cnt"), sym("ab")]],
                                                                            vec![sym("break")]
                                                                        ],
                                                                        vec![
                                                                            sym("let-mv"),
                                                                            vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                                                            vec![sym("cas"), sym("i64"), sym("csp"), 0, sym("cur"), vec![sym("-"), sym("cur"), sym("ab")]],
                                                                            vec![sym("if"), sym("ok"), vec![sym("break")]]
                                                                        ]
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        vec![sym("break")]
                                                    ]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), sym("msg")],
                                                    16,
                                                    vec![
                                                        sym("or"),
                                                        vec![sym("shl"), 1, 62],
                                                        vec![sym("shl"), 1, 61],
                                                        vec![sym("shl"), sym("tok"), 32],
                                                        sym("plen")
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![
                                                        sym("and"),
                                                        vec![sym(">"), sym("plen"), 0],
                                                        vec![
                                                            sym("=="),
                                                            vec![sym("call"), "rt_w2p_read_exact", sym("fd"), vec![sym("+"), sym("msg"), 24], sym("plen")],
                                                            0
                                                        ]
                                                    ],
                                                    vec![sym("progn"), vec![sym("call-void"), "rt_w2p_msg_free", sym("msg")], vec![sym("break")]]
                                                ],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("bgt_i")], 0, 1024],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("bgt_i")], 8, 262144],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("bgt_i")], 16, 65536],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![
                                                            sym("vend"),
                                                            sym("i64"),
                                                            vec![
                                                                sym("call"),
                                                                "rt_w2p_validate_wire",
                                                                vec![sym("+"), sym("msg"), 24],
                                                                vec![sym("+"), vec![sym("+"), sym("msg"), 24], sym("plen")],
                                                                0,
                                                                sym("bgt_i")
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("vend"), vec![sym("+"), vec![sym("+"), sym("msg"), 24], sym("plen")]],
                                                        vec![sym("progn"), vec![sym("call-void"), "rt_w2p_msg_free", sym("msg")], vec![sym("break")]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let"),
                                                    vec![
                                                        vec![sym("dst_node"), sym("i64"), vec![sym("shr"), sym("dst_pid"), 32]],
                                                        vec![sym("dst_local"), sym("i64"), vec![sym("and"), sym("dst_pid"), 4294967295]],
                                                        vec![
                                                            sym("my_node"),
                                                            sym("i64"),
                                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("=="), sym("dst_node"), sym("my_node")],
                                                        vec![
                                                            sym("let"),
                                                            vec![vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_tbl_lookup", sym("dst_local")]]],
                                                            vec![
                                                                sym("if"),
                                                                vec![sym("!="), sym("act"), 0],
                                                                vec![
                                                                    sym("let"),
                                                                    vec![
                                                                        vec![sym("dres"), sym("i64"), vec![sym("call"), "rt_acr_deliver_msg", sym("act"), sym("msg"), 0]],
                                                                        vec![sym("tries"), sym("i64"), 0],
                                                                        vec![sym("bts_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                                                                    ],
                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("bts_i")], 0, 0],
                                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("bts_i")], 8, 1000000],
                                                                    vec![
                                                                        sym("while"),
                                                                        vec![sym("and"), vec![sym("=="), sym("dres"), -1], vec![sym("<"), sym("tries"), 2000]],
                                                                        vec![sym("sys-void"), sym("nanosleep"), sym("bts_i"), 0],
                                                                        vec![sym("set!"), sym("dres"), vec![sym("call"), "rt_acr_deliver_msg", sym("act"), sym("msg"), 0]],
                                                                        vec![sym("set!"), sym("tries"), vec![sym("+"), sym("tries"), 1]]
                                                                    ],
                                                                    vec![sym("call-void"), "rt_acr_desc_release", sym("act")],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![sym("<="), sym("dres"), 0],
                                                                        vec![
                                                                            sym("progn"),
                                                                            vec![sym("call-void"), "rt_w2p_msg_free", sym("msg")],
                                                                            vec![sym("if"), vec![sym("=="), sym("dres"), -1], vec![sym("break")]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                vec![sym("call-void"), "rt_w2p_msg_free", sym("msg")]
                                                            ]
                                                        ],
                                                        vec![sym("call-void"), "rt_w2p_msg_free", sym("msg")]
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
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("claimed"), 0],
                        vec![sym("!="), vec![sym("and"), sym("tok"), 255], 0]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("idx"), sym("i64"), vec![sym("and"), sym("tok"), 255]],
                            vec![
                                sym("sp"),
                                sym("ptr"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("+"), vec![sym("sym-addr"), "rt_conn_pend"], vec![sym("shl"), sym("idx"), 3]]
                                ]
                            ]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![
                                sym("let"),
                                vec![vec![sym("cur"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("sp"), 0]]],
                                vec![
                                    sym("let-mv"),
                                    vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                    vec![
                                        sym("cas"),
                                        sym("i64"),
                                        sym("sp"),
                                        0,
                                        sym("cur"),
                                        vec![sym("and"), sym("cur"), vec![sym("xor"), -1, vec![sym("shl"), 1, 62]]]
                                    ],
                                    vec![sym("if"), sym("ok"), vec![sym("break")]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("hs_ok"), 1],
                    vec![
                        sym("xadd"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_tcp_conn_cnt"]],
                        0,
                        -1
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("conn"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_acr_rwatch_purge_conn", sym("conn")],
                        vec![sym("call-void"), "rt_acr_conn_close", sym("conn")],
                        vec![sym("call-void"), "rt_acr_conn_release", sym("conn")]
                    ],
                    vec![sym("sys-void"), sym("close"), sym("fd")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                        vec![sym("sb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 584]],
                        vec![sym("ssz"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 592]],
                        vec![sym("tid"), sym("i64"), vec![sym("sys"), sym("gettid")]]
                    ],
                    vec![
                        sym("impl"),
                        vec![
                            sym("apple"),
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("tid"), 0],
                                vec![sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
                            ]
                        ],
                        vec![
                            sym("portable"),
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("!="), sym("sb"), 0], vec![sym(">"), sym("tid"), 0]],
                                vec![sym("call-void"), "rt_w2p_dead_push", sym("sb"), sym("ssz"), sym("tc"), sym("tid")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_node_accept_loop",
            vec![vec![sym("lfd"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("one_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4]]],
                    vec![sym("ts_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]]
                ],
                vec![
                    sym("store"),
                    sym("i32"),
                    vec![sym("i64->ptr"), sym("one_i")],
                    0,
                    vec![sym("trunc"), sym("i32"), 1]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts_i")], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts_i")], 8, 50000000],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![sym("call-void"), "rt_w2p_reap_dead_threads"],
                    vec![
                        sym("let"),
                        vec![vec![sym("cfd"), sym("i64"), vec![sym("sys"), sym("accept4"), sym("lfd"), 0, 0, 524288]]],
                        vec![sym("if"), vec![sym("=="), sym("cfd"), -4], vec![sym("continue")]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("cfd"), 0],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("=="), sym("cfd"), -9],
                                        vec![sym("=="), sym("cfd"), -22],
                                        vec![sym("=="), sym("cfd"), -88]
                                    ],
                                    vec![sym("break")]
                                ],
                                vec![sym("sys-void"), sym("nanosleep"), sym("ts_i"), 0],
                                vec![sym("continue")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("call"), "rt_w2p_hs_reg", sym("cfd")], 0],
                            vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("cfd")], vec![sym("continue")]]
                        ],
                        vec![sym("sys-void"), sym("setsockopt"), sym("cfd"), 6, 1, sym("one_i"), 4],
                        vec![
                            sym("impl"),
                            vec![
                                sym("apple"),
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                        vec![sym("tid_out"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("tc"), 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                                            vec![sym("sys-void"), sym("close"), sym("cfd")],
                                            vec![sym("continue")]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 584, 0],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 592, 0],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("<"),
                                            vec![
                                                sym("call"),
                                                "rt_pal_thread_spawn_tc",
                                                vec![sym("sym-addr"), "rt_acr_node_conn_loop"],
                                                sym("cfd"),
                                                sym("tc"),
                                                sym("tid_out")
                                            ],
                                            0
                                        ],
                                        vec![
                                            sym("progn"),
                                            vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                            vec![sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                                            vec![sym("sys-void"), sym("close"), sym("cfd")]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("portable"),
                                vec![
                                    sym("let"),
                                    vec![vec![sym("stk"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 2097152, 3, 34, -1, 0]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("<="), sym("stk"), 0], vec![sym("u>"), sym("stk"), -4096]],
                                        vec![
                                            sym("progn"),
                                            vec![sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                                            vec![sym("sys-void"), sym("close"), sym("cfd")],
                                            vec![sym("continue")]
                                        ]
                                    ],
                                    vec![sym("sys-void"), sym("mprotect"), sym("stk"), 4096, 0],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("tc"),
                                                sym("i64"),
                                                vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, vec![sym("+"), sym("stk"), 131072], 0, 0, 0]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("tc"), 0],
                                            vec![
                                                sym("progn"),
                                                vec![sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                                vec![sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                                                vec![sym("sys-void"), sym("close"), sym("cfd")],
                                                vec![sym("continue")]
                                            ]
                                        ],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 584, sym("stk")],
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 592, 2097152],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("tid"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_clone_thread",
                                                        vec![sym("sym-addr"), "rt_acr_node_conn_loop"],
                                                        sym("cfd"),
                                                        vec![sym("+"), sym("stk"), 2097136],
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
                                                    vec![sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                                    vec![sym("call"), "rt_w2p_hs_rel", sym("cfd")],
                                                    vec![sym("sys-void"), sym("close"), sym("cfd")]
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
        vec![
            sym("routine"),
            "rt_acr_node_listen",
            vec![vec![sym("node_id"), sym("val")], vec![sym("port"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![
                sym("let"),
                vec![
                    vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("node_id")]],
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("port")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wn"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("ni"), sym("i64"), vec![sym("sar"), sym("wn"), 3]],
                        vec![sym("pi"), sym("i64"), vec![sym("sar"), sym("wp"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("ni"), 0], vec![sym("=="), sym("ni"), 4294967295]],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_id0"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("ni"), 0],
                            vec![sym("u>"), sym("ni"), 4294967295],
                            vec![sym("<"), sym("pi"), 0],
                            vec![sym(">"), sym("pi"), 65535]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("ck_p"), sym("i64")], vec![sym("ck_l"), sym("i64")]],
                        vec![sym("call"), "rt_w2p_cookie_get"],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("ck_p"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_cookie"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("baddr"), sym("i64"), vec![sym("call"), "rt_w2p_bind_addr"]],
                            vec![sym("claim_a"), sym("i64"), vec![sym("sym-addr"), "acr_node_listen_claimed"]],
                            vec![sym("wts_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                            vec![sym("spins"), sym("i64"), 0]
                        ],
                        vec![sym("call-void"), "rt_w2p_enter_multicore"],
                        vec![sym("call-void"), "rt_acr_ensure_sched"],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wts_i")], 0, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("wts_i")], 8, 100000],
                        vec![
                            sym("while"),
                            vec![sym("=="), 1, 1],
                            vec![
                                sym("let-mv"),
                                vec![vec![sym("old_c"), sym("i64")], vec![sym("claimed_ok"), sym("b1")]],
                                vec![sym("cas"), sym("i64"), vec![sym("i64->ptr"), sym("claim_a")], 0, 0, 1],
                                vec![sym("if"), sym("claimed_ok"), vec![sym("break")]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("old_c"), 2],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("cur_nid"),
                                                sym("i64"),
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                                            ],
                                            vec![
                                                sym("cur_port"),
                                                sym("i64"),
                                                vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_port"]], 0]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("=="), sym("ni"), sym("cur_nid")],
                                                vec![sym("or"), vec![sym("=="), sym("pi"), 0], vec![sym("=="), sym("pi"), sym("cur_port")]]
                                            ],
                                            vec![sym("ret"), vec![sym("true")]],
                                            vec![
                                                sym("progn"),
                                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_relisten"]],
                                                vec![sym("ret"), vec![None]]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("spins"), vec![sym("+"), sym("spins"), 1]],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("spins"), 100000],
                                    vec![
                                        sym("progn"),
                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_relisten"]],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![sym("sys-void"), sym("nanosleep"), sym("wts_i"), 0]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("cur_nid"),
                                    sym("i64"),
                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0]
                                ],
                                vec![
                                    sym("cur_lfd"),
                                    sym("i64"),
                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]], 0]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("and"), vec![sym("!="), sym("cur_nid"), 0], vec![sym("!="), sym("cur_nid"), sym("ni")]],
                                    vec![sym(">="), sym("cur_lfd"), 0]
                                ],
                                vec![
                                    sym("progn"),
                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("claim_a")], 0, 0],
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_relisten"]],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("fd"), sym("i64"), vec![sym("sys"), sym("socket"), 2, 524289, 0]]],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("fd"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("claim_a")], 0, 0],
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_net_err"]],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("one"), sym("ptr"), vec![sym("alloca"), 4]],
                                    vec![sym("sa"), sym("ptr"), vec![sym("alloca"), 16]],
                                    vec![sym("sa_out_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                                    vec![sym("alen_i"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]],
                                    vec![sym("bport"), sym("i64"), sym("pi")]
                                ],
                                vec![sym("store"), sym("i32"), sym("one"), 0, vec![sym("trunc"), sym("i32"), 1]],
                                vec![sym("sys-void"), sym("setsockopt"), sym("fd"), 1, 2, vec![sym("ptr->i64"), sym("one")], 4],
                                vec![sym("memset"), sym("sa"), vec![sym("trunc"), sym("i8"), 0], 16],
                                vec![sym("store"), sym("i16"), sym("sa"), 0, vec![sym("trunc"), sym("i16"), 2]],
                                vec![
                                    sym("store"),
                                    sym("i8"),
                                    sym("sa"),
                                    2,
                                    vec![sym("trunc"), sym("i8"), vec![sym("shr"), sym("pi"), 8]]
                                ],
                                vec![sym("store"), sym("i8"), sym("sa"), 3, vec![sym("trunc"), sym("i8"), sym("pi")]],
                                vec![sym("store"), sym("i32"), sym("sa"), 4, vec![sym("trunc"), sym("i32"), sym("baddr")]],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), vec![sym("sys"), sym("bind"), sym("fd"), vec![sym("ptr->i64"), sym("sa")], 16], 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("claim_a")], 0, 0],
                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_bind_err"]],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), vec![sym("sys"), sym("listen"), sym("fd"), 64], 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                        vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("claim_a")], 0, 0],
                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_bind_err"]],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![sym("memset"), vec![sym("i64->ptr"), sym("sa_out_i")], vec![sym("trunc"), sym("i8"), 0], 16],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("alen_i")],
                                    0,
                                    vec![sym("trunc"), sym("i32"), 16]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym(">="),
                                        vec![sym("call"), "rt_acr_sys_getsockname", sym("fd"), sym("sa_out_i"), sym("alen_i")],
                                        0
                                    ],
                                    vec![
                                        sym("set!"),
                                        sym("bport"),
                                        vec![
                                            sym("or"),
                                            vec![
                                                sym("shl"),
                                                vec![
                                                    sym("zext"),
                                                    sym("i64"),
                                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sa_out_i")], 2]
                                                ],
                                                8
                                            ],
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sa_out_i")], 3]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("impl"),
                                    vec![
                                        sym("apple"),
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                vec![sym("tid_out"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("tc"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                                    vec![
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_node_listen_claimed"]],
                                                        0,
                                                        0
                                                    ],
                                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_clone_err"]],
                                                    vec![sym("ret"), vec![None]]
                                                ]
                                            ],
                                            vec![
                                                sym("store-rel"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]],
                                                0,
                                                sym("ni")
                                            ],
                                            vec![
                                                sym("store-rel"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_port"]],
                                                0,
                                                sym("bport")
                                            ],
                                            vec![
                                                sym("store-rel"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]],
                                                0,
                                                sym("fd")
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("<"),
                                                    vec![
                                                        sym("call"),
                                                        "rt_pal_thread_spawn_tc",
                                                        vec![sym("sym-addr"), "rt_acr_node_accept_loop"],
                                                        sym("fd"),
                                                        sym("tc"),
                                                        sym("tid_out")
                                                    ],
                                                    0
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]],
                                                        0,
                                                        -1
                                                    ],
                                                    vec![
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_port"]],
                                                        0,
                                                        0
                                                    ],
                                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0, 0],
                                                    vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                                    vec![
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_node_listen_claimed"]],
                                                        0,
                                                        0
                                                    ],
                                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_clone_err"]],
                                                    vec![sym("ret"), vec![None]]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("store-rel"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_node_listen_claimed"]],
                                            0,
                                            2
                                        ],
                                        vec![sym("ret"), vec![sym("true")]]
                                    ],
                                    vec![
                                        sym("portable"),
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("stk"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 2097152, 3, 34, -1, 0]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("or"), vec![sym("<="), sym("stk"), 0], vec![sym("u>"), sym("stk"), -4096]],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                                    vec![
                                                        sym("store-rel"),
                                                        sym("i64"),
                                                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_node_listen_claimed"]],
                                                        0,
                                                        0
                                                    ],
                                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_clone_err"]],
                                                    vec![sym("ret"), vec![None]]
                                                ]
                                            ],
                                            vec![sym("sys-void"), sym("mprotect"), sym("stk"), 4096, 0],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![
                                                        sym("tc"),
                                                        sym("i64"),
                                                        vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, vec![sym("+"), sym("stk"), 131072], 0, 0, 0]
                                                    ]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("tc"), 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                                        vec![
                                                            sym("store-rel"),
                                                            sym("i64"),
                                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_node_listen_claimed"]],
                                                            0,
                                                            0
                                                        ],
                                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_clone_err"]],
                                                        vec![sym("ret"), vec![None]]
                                                    ]
                                                ],
                                                vec![
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]],
                                                    0,
                                                    sym("ni")
                                                ],
                                                vec![
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_port"]],
                                                    0,
                                                    sym("bport")
                                                ],
                                                vec![
                                                    sym("store-rel"),
                                                    sym("i64"),
                                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]],
                                                    0,
                                                    sym("fd")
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
                                                                vec![sym("sym-addr"), "rt_acr_node_accept_loop"],
                                                                sym("fd"),
                                                                vec![sym("+"), sym("stk"), 2097136],
                                                                sym("tc")
                                                            ]
                                                        ]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("<"), sym("tid"), 0],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("store-rel"),
                                                                sym("i64"),
                                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_fd"]],
                                                                0,
                                                                -1
                                                            ],
                                                            vec![
                                                                sym("store-rel"),
                                                                sym("i64"),
                                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_listen_port"]],
                                                                0,
                                                                0
                                                            ],
                                                            vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_node_id"]], 0, 0],
                                                            vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            vec![sym("sys-void"), sym("munmap"), sym("stk"), 2097152],
                                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                                            vec![
                                                                sym("store-rel"),
                                                                sym("i64"),
                                                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_node_listen_claimed"]],
                                                                0,
                                                                0
                                                            ],
                                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_clone_err"]],
                                                            vec![sym("ret"), vec![None]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("store-rel"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "acr_node_listen_claimed"]],
                                            0,
                                            2
                                        ],
                                        vec![sym("ret"), vec![sym("true")]]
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
            "rt_acr_node_connect",
            vec![vec![sym("node_id"), sym("val")], vec![sym("host"), sym("val")], vec![sym("port"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 8],
            vec![
                sym("let"),
                vec![
                    vec![sym("wn"), sym("i64"), vec![sym("val->i64"), sym("node_id")]],
                    vec![sym("wh"), sym("i64"), vec![sym("val->i64"), sym("host")]],
                    vec![sym("wp"), sym("i64"), vec![sym("val->i64"), sym("port")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("wn"), 7], 0],
                        vec![sym("!="), vec![sym("and"), sym("wp"), 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("wh"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("ni"), sym("i64"), vec![sym("sar"), sym("wn"), 3]],
                        vec![sym("pi"), sym("i64"), vec![sym("sar"), sym("wp"), 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("or"), vec![sym("=="), sym("ni"), 0], vec![sym("=="), sym("ni"), 4294967295]],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_id0"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("ni"), 0],
                            vec![sym("u>"), sym("ni"), 4294967295],
                            vec![sym("<"), sym("pi"), 1],
                            vec![sym(">"), sym("pi"), 65535]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("ck_p"), sym("i64")], vec![sym("ck_l"), sym("i64")]],
                        vec![sym("call"), "rt_w2p_cookie_get"],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("ck_p"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_cookie"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_w2p_enter_multicore"],
                    vec![sym("call-void"), "rt_acr_ensure_sched"],
                    vec![sym("call-void"), "rt_acr_reactor_ensure"],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("ho"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("host")], 2]],
                            vec![sym("hlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ho")], 8]],
                            vec![
                                sym("ip"),
                                sym("i64"),
                                vec![sym("call"), "rt_w2p_parse_ipv4", vec![sym("+"), sym("ho"), 16], sym("hlen")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("ip"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_host"]],
                                vec![sym("ret"), vec![None]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("fd"), sym("i64"), vec![sym("sys"), sym("socket"), 2, 526337, 0]]],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("fd"), 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_net_err"]],
                                    vec![sym("ret"), vec![None]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("hrc"), sym("i64"), vec![sym("call"), "rt_acr_node_dial", sym("fd"), sym("ip"), sym("pi")]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("hrc"), 1],
                                    vec![
                                        sym("progn"),
                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("emsg"), sym("val"), vec![sym("data"), "acr_d_node_msg_auth"]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("hrc"), 2],
                                                vec![sym("set!"), sym("emsg"), vec![sym("data"), "acr_d_node_msg_nc_cap"]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("hrc"), 3],
                                                vec![sym("set!"), sym("emsg"), vec![sym("data"), "acr_d_node_msg_nc_to"]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("hrc"), 4],
                                                vec![sym("set!"), sym("emsg"), vec![sym("data"), "acr_d_node_msg_nc_sh"]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("hrc"), 5],
                                                vec![sym("set!"), sym("emsg"), vec![sym("data"), "acr_d_node_msg_nc_rst"]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("hrc"), 6],
                                                vec![sym("set!"), sym("emsg"), vec![sym("data"), "acr_d_node_msg_nc_conn"]]
                                            ],
                                            vec![sym("call-void"), "rt_fatal_str", sym("emsg")]
                                        ],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![vec![sym("peer"), sym("i64"), vec![sym("call"), "rt_acr_node_peer_get", sym("ni")]]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("peer"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                        vec![sym("call-void"), "rt_gc_oom"],
                                        vec![sym("ret"), vec![None]]
                                    ]
                                ],
                                vec![sym("call-void"), "rt_w2p_reap_dead_threads"],
                                vec![
                                    sym("impl"),
                                    vec![
                                        sym("apple"),
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("ctx"), sym("i64"), vec![sym("call"), "rt_acr_conn_alloc"]]],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("ctx"), 0],
                                                vec![
                                                    sym("progn"),
                                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_clone_err"]],
                                                    vec![sym("ret"), vec![None]]
                                                ]
                                            ],
                                            vec![
                                                sym("let"),
                                                vec![
                                                    vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_w2p_alloc_thread_tc", 0, 3, 0, 0, 0, 0, 0]],
                                                    vec![sym("tid_out"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 8]]]
                                                ],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("tc"), 0],
                                                    vec![
                                                        sym("progn"),
                                                        vec![sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_clone_err"]],
                                                        vec![sym("ret"), vec![None]]
                                                    ]
                                                ],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 584, 0],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 592, 0],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("or"),
                                                            vec![sym("<"), sym("now"), 0],
                                                            vec![
                                                                sym("!="),
                                                                vec![sym("call"), "rt_acr_node_lock_peer", sym("peer"), vec![sym("+"), sym("now"), 10000000000]],
                                                                0
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                                            vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_net_err"]],
                                                            vec![sym("ret"), vec![None]]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![
                                                            sym("old_fd"),
                                                            sym("i64"),
                                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8]
                                                        ],
                                                        vec![
                                                            sym("old_gen"),
                                                            sym("i64"),
                                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 32]
                                                        ],
                                                        vec![sym("new_gen"), sym("i64"), vec![sym("+"), sym("old_gen"), 1]]
                                                    ],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx")], 0, sym("fd")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx")], 8, sym("peer")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx")], 24, sym("ni")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx")], 32, sym("new_gen")],
                                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 32, sym("new_gen")],
                                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8, sym("fd")],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">="), sym("old_fd"), 0],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("call-void"), "rt_acr_reactor_del_fd", sym("old_fd")],
                                                            vec![sym("sys-void"), sym("shutdown"), sym("old_fd"), 2]
                                                        ]
                                                    ],
                                                    vec![sym("call-void"), "rt_spin_unlock", vec![sym("+"), sym("peer"), 16]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">="), sym("old_fd"), 0],
                                                        vec![sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("ni"), sym("old_gen")]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("<"),
                                                            vec![
                                                                sym("call"),
                                                                "rt_pal_thread_spawn_tc",
                                                                vec![sym("sym-addr"), "rt_acr_peer_watch_loop"],
                                                                sym("ctx"),
                                                                sym("tc"),
                                                                sym("tid_out")
                                                            ],
                                                            0
                                                        ],
                                                        vec![
                                                            sym("progn"),
                                                            vec![
                                                                sym("let"),
                                                                vec![vec![sym("now2"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                                                vec![
                                                                    sym("if"),
                                                                    vec![
                                                                        sym("and"),
                                                                        vec![sym(">="), sym("now2"), 0],
                                                                        vec![
                                                                            sym("=="),
                                                                            vec![sym("call"), "rt_acr_node_lock_peer", sym("peer"), vec![sym("+"), sym("now2"), 2000000000]],
                                                                            0
                                                                        ]
                                                                    ],
                                                                    vec![
                                                                        sym("progn"),
                                                                        vec![
                                                                            sym("if"),
                                                                            vec![
                                                                                sym("and"),
                                                                                vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8], sym("fd")],
                                                                                vec![
                                                                                    sym("=="),
                                                                                    vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 32],
                                                                                    sym("new_gen")
                                                                                ]
                                                                            ],
                                                                            vec![
                                                                                sym("progn"),
                                                                                vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8, -1],
                                                                                vec![sym("call-void"), "rt_acr_reactor_del_fd", sym("fd")]
                                                                            ]
                                                                        ],
                                                                        vec![sym("call-void"), "rt_spin_unlock", vec![sym("+"), sym("peer"), 16]]
                                                                    ]
                                                                ]
                                                            ],
                                                            vec![sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                                            vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                                            vec![sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("ni"), sym("new_gen")],
                                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_clone_err"]],
                                                            vec![sym("ret"), vec![None]]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("ret"), vec![sym("true")]]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("portable"),
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![sym("ctx"), sym("i64"), vec![sym("call"), "rt_acr_conn_alloc"]],
                                                vec![sym("stk"), sym("i64"), vec![sym("sys"), sym("mmap"), 0, 524288, 3, 34, -1, 0]]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![
                                                    sym("or"),
                                                    vec![sym("=="), sym("ctx"), 0],
                                                    vec![sym("<="), sym("stk"), 0],
                                                    vec![sym("u>"), sym("stk"), -4096]
                                                ],
                                                vec![
                                                    sym("progn"),
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("!="), sym("ctx"), 0],
                                                        vec![sym("call-void"), "rt_acr_conn_release", sym("ctx")]
                                                    ],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym("and"), vec![sym(">"), sym("stk"), 0], vec![sym("u<="), sym("stk"), -4096]],
                                                        vec![sym("sys-void"), sym("munmap"), sym("stk"), 524288]
                                                    ],
                                                    vec![sym("sys-void"), sym("close"), sym("fd")],
                                                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_clone_err"]],
                                                    vec![sym("ret"), vec![None]]
                                                ]
                                            ],
                                            vec![sym("sys-void"), sym("mprotect"), sym("stk"), 4096, 0],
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
                                                        vec![sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                                        vec![sym("sys-void"), sym("munmap"), sym("stk"), 524288],
                                                        vec![sym("sys-void"), sym("close"), sym("fd")],
                                                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_clone_err"]],
                                                        vec![sym("ret"), vec![None]]
                                                    ]
                                                ],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 584, sym("stk")],
                                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("tc")], 592, 524288],
                                                vec![
                                                    sym("let"),
                                                    vec![vec![sym("now"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                                    vec![
                                                        sym("if"),
                                                        vec![
                                                            sym("or"),
                                                            vec![sym("<"), sym("now"), 0],
                                                            vec![
                                                                sym("!="),
                                                                vec![sym("call"), "rt_acr_node_lock_peer", sym("peer"), vec![sym("+"), sym("now"), 10000000000]],
                                                                0
                                                            ]
                                                        ],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                                            vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                            vec![sym("sys-void"), sym("munmap"), sym("stk"), 524288],
                                                            vec![sym("sys-void"), sym("close"), sym("fd")],
                                                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_net_err"]],
                                                            vec![sym("ret"), vec![None]]
                                                        ]
                                                    ]
                                                ],
                                                vec![
                                                    sym("let*"),
                                                    vec![
                                                        vec![
                                                            sym("old_fd"),
                                                            sym("i64"),
                                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8]
                                                        ],
                                                        vec![
                                                            sym("old_gen"),
                                                            sym("i64"),
                                                            vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 32]
                                                        ],
                                                        vec![sym("new_gen"), sym("i64"), vec![sym("+"), sym("old_gen"), 1]]
                                                    ],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx")], 0, sym("fd")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx")], 8, sym("peer")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx")], 24, sym("ni")],
                                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ctx")], 32, sym("new_gen")],
                                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 32, sym("new_gen")],
                                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8, sym("fd")],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">="), sym("old_fd"), 0],
                                                        vec![
                                                            sym("progn"),
                                                            vec![sym("call-void"), "rt_acr_reactor_del_fd", sym("old_fd")],
                                                            vec![sym("sys-void"), sym("shutdown"), sym("old_fd"), 2]
                                                        ]
                                                    ],
                                                    vec![sym("call-void"), "rt_spin_unlock", vec![sym("+"), sym("peer"), 16]],
                                                    vec![
                                                        sym("if"),
                                                        vec![sym(">="), sym("old_fd"), 0],
                                                        vec![sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("ni"), sym("old_gen")]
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
                                                                    vec![sym("sym-addr"), "rt_acr_peer_watch_loop"],
                                                                    sym("ctx"),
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
                                                                vec![
                                                                    sym("let"),
                                                                    vec![vec![sym("now2"), sym("i64"), vec![sym("call"), "rt_w1s_now_ns"]]],
                                                                    vec![
                                                                        sym("if"),
                                                                        vec![
                                                                            sym("and"),
                                                                            vec![sym(">="), sym("now2"), 0],
                                                                            vec![
                                                                                sym("=="),
                                                                                vec![sym("call"), "rt_acr_node_lock_peer", sym("peer"), vec![sym("+"), sym("now2"), 2000000000]],
                                                                                0
                                                                            ]
                                                                        ],
                                                                        vec![
                                                                            sym("progn"),
                                                                            vec![
                                                                                sym("if"),
                                                                                vec![
                                                                                    sym("and"),
                                                                                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8], sym("fd")],
                                                                                    vec![
                                                                                        sym("=="),
                                                                                        vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 32],
                                                                                        sym("new_gen")
                                                                                    ]
                                                                                ],
                                                                                vec![
                                                                                    sym("progn"),
                                                                                    vec![sym("store-rel"), sym("i64"), vec![sym("i64->ptr"), sym("peer")], 8, -1],
                                                                                    vec![sym("call-void"), "rt_acr_reactor_del_fd", sym("fd")]
                                                                                ]
                                                                            ],
                                                                            vec![sym("call-void"), "rt_spin_unlock", vec![sym("+"), sym("peer"), 16]]
                                                                        ]
                                                                    ]
                                                                ],
                                                                vec![sym("call-void"), "rt_acr_conn_release", sym("ctx")],
                                                                vec![sym("sys-void"), sym("munmap"), sym("tc"), 131072],
                                                                vec![sym("sys-void"), sym("munmap"), sym("stk"), 524288],
                                                                vec![sym("sys-void"), sym("close"), sym("fd")],
                                                                vec![sym("call-void"), "rt_acr_rmon_flush_node_gen", sym("ni"), sym("new_gen")],
                                                                vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_node_msg_clone_err"]],
                                                                vec![sym("ret"), vec![None]]
                                                            ]
                                                        ]
                                                    ]
                                                ],
                                                vec![sym("ret"), vec![sym("true")]]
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
}

/// Return Alien-S v2 routines that replace the Linux epoll/eventfd/socket ASM stubs on Apple targets.
// local
fn xa_acr_reactor_apple_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_kqueue_pack_ev",
            vec![
                vec![sym("kev_ptr"), sym("i64")],
                vec![sym("ident"), sym("i64")],
                vec![sym("filter"), sym("i64")],
                vec![sym("flags"), sym("i64")],
                vec![sym("fflags"), sym("i64")],
                vec![sym("udata"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("kp"), sym("ptr"), vec![sym("i64->ptr"), sym("kev_ptr")]]],
                vec![sym("store"), sym("i64"), sym("kp"), 0, sym("ident")],
                vec![sym("store"), sym("i16"), sym("kp"), 8, vec![sym("trunc"), sym("i16"), sym("filter")]],
                vec![sym("store"), sym("i16"), sym("kp"), 10, vec![sym("trunc"), sym("i16"), sym("flags")]],
                vec![sym("store"), sym("i32"), sym("kp"), 12, vec![sym("trunc"), sym("i32"), sym("fflags")]],
                vec![sym("store"), sym("i64"), sym("kp"), 16, 0],
                vec![sym("store"), sym("i64"), sym("kp"), 24, sym("udata")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_kqueue_apply",
            vec![vec![sym("kq"), sym("i64")], vec![sym("kevs"), sym("i64")], vec![sym("nch"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ts"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 16]]],
                    vec![sym("rc"), sym("i64"), 0],
                    vec![sym("i"), sym("i64"), 0]
                ],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 0, 0],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("ts")], 8, 0],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("set!"),
                        sym("rc"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("call-ext-raw"),
                                    "kevent",
                                    0,
                                    sym("kq"),
                                    sym("kevs"),
                                    sym("nch"),
                                    sym("kevs"),
                                    sym("nch"),
                                    sym("ts")
                                ]
                            ]
                        ]
                    ],
                    vec![sym("if"), vec![sym(">="), sym("rc"), 0], vec![sym("break")]],
                    vec![
                        sym("let"),
                        vec![vec![sym("e"), sym("i64"), vec![sym("call"), "rt_pal_neg_errno"]]],
                        vec![sym("if"), vec![sym("!="), sym("e"), -4], vec![sym("ret"), sym("e")]]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("rc")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("kp"), sym("i64"), vec![sym("+"), sym("kevs"), vec![sym("shl"), sym("i"), 5]]],
                            vec![
                                sym("kfl"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("kp")], 10]],
                                    65535
                                ]
                            ],
                            vec![sym("err"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("kp")], 16]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), vec![sym("and"), sym("kfl"), 16384], 0],
                                vec![sym("and"), vec![sym("!="), sym("err"), 0], vec![sym("!="), sym("err"), 2]]
                            ],
                            vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("err")]]]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_reactor_arm_fd",
            vec![
                vec![sym("kq"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("mask"), sym("i64")],
                vec![sym("udata"), sym("i64")],
                vec![sym("persist"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("kevs"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]],
                    vec![sym("rfl"), sym("i64"), 66],
                    vec![sym("wfl"), sym("i64"), 66]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("persist"), 0],
                    vec![sym("progn"), vec![sym("set!"), sym("rfl"), 97], vec![sym("set!"), sym("wfl"), 97]],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("mask"), 1], 0],
                            vec![sym("set!"), sym("rfl"), 81]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("mask"), 4], 0],
                            vec![sym("set!"), sym("wfl"), 81]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_kqueue_pack_ev", sym("kevs"), sym("fd"), -1, 66, 0, 0],
                vec![
                    sym("call-void"),
                    "rt_acr_kqueue_pack_ev",
                    vec![sym("+"), sym("kevs"), 32],
                    sym("fd"),
                    -2,
                    66,
                    0,
                    0
                ],
                vec![
                    sym("call-void"),
                    "rt_acr_kqueue_pack_ev",
                    vec![sym("+"), sym("kevs"), 64],
                    sym("fd"),
                    -1,
                    sym("rfl"),
                    0,
                    sym("udata")
                ],
                vec![
                    sym("call-void"),
                    "rt_acr_kqueue_pack_ev",
                    vec![sym("+"), sym("kevs"), 96],
                    sym("fd"),
                    -2,
                    sym("wfl"),
                    0,
                    sym("udata")
                ],
                vec![sym("tailcall"), "rt_acr_kqueue_apply", sym("kq"), sym("kevs"), 4]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_kqueue_del_fd",
            vec![vec![sym("kq"), sym("i64")], vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("kevs"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 64]]]],
                vec![sym("call-void"), "rt_acr_kqueue_pack_ev", sym("kevs"), sym("fd"), -1, 66, 0, 0],
                vec![
                    sym("call-void"),
                    "rt_acr_kqueue_pack_ev",
                    vec![sym("+"), sym("kevs"), 32],
                    sym("fd"),
                    -2,
                    66,
                    0,
                    0
                ],
                vec![sym("call-void"), "rt_acr_kqueue_apply", sym("kq"), sym("kevs"), 2],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_kqueue_wake",
            vec![vec![sym("kq"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("kev"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]]],
                vec![sym("call-void"), "rt_acr_kqueue_pack_ev", sym("kev"), 1, -10, 0, 16777216, 0],
                vec![
                    sym("while"),
                    vec![
                        sym("<"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![sym("call-ext-raw"), "kevent", 0, sym("kq"), sym("kev"), 1, 0, 0, 0]
                            ]
                        ],
                        0
                    ],
                    vec![sym("if"), vec![sym("!="), vec![sym("call"), "rt_pal_neg_errno"], -4], vec![sym("break")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_sys_epoll_create1",
            vec![vec![sym("flags"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("kq"), sym("i64"), -1],
                    vec![sym("kev"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), 1, 1],
                    vec![
                        sym("set!"),
                        sym("kq"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "kqueue", 0]]
                        ]
                    ],
                    vec![sym("if"), vec![sym(">="), sym("kq"), 0], vec![sym("break")]],
                    vec![
                        sym("let"),
                        vec![vec![sym("e"), sym("i64"), vec![sym("call"), "rt_pal_neg_errno"]]],
                        vec![sym("if"), vec![sym("!="), sym("e"), -4], vec![sym("ret"), sym("e")]]
                    ]
                ],
                vec![sym("call-void"), "rt_pal_fcntl_cloexec", sym("kq")],
                vec![sym("call-void"), "rt_acr_kqueue_pack_ev", sym("kev"), 1, -10, 33, 0, 0],
                vec![
                    sym("while"),
                    vec![
                        sym("<"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![sym("call-ext-raw"), "kevent", 0, sym("kq"), sym("kev"), 1, 0, 0, 0]
                            ]
                        ],
                        0
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("e"), sym("i64"), vec![sym("call"), "rt_pal_neg_errno"]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("e"), -4],
                            vec![sym("progn"), vec![sym("sys-void"), sym("close"), sym("kq")], vec![sym("ret"), sym("e")]]
                        ]
                    ]
                ],
                vec![sym("ret"), sym("kq")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_sys_epoll_ctl",
            vec![
                vec![sym("kq"), sym("i64")],
                vec![sym("op"), sym("i64")],
                vec![sym("fd"), sym("i64")],
                vec![sym("ev"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("=="), sym("op"), 2],
                vec![sym("tailcall"), "rt_acr_kqueue_del_fd", sym("kq"), sym("fd")]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("em"),
                        sym("i64"),
                        vec![
                            sym("and"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("ev")], 0]],
                            4294967295
                        ]
                    ],
                    vec![
                        sym("dat"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), sym("ev"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], 4, 8]]
                            ],
                            0
                        ]
                    ]
                ],
                vec![
                    sym("tailcall"),
                    "rt_acr_reactor_arm_fd",
                    sym("kq"),
                    sym("fd"),
                    sym("em"),
                    sym("dat"),
                    vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("em"), 2147483648], 0], 1, 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_sys_epoll_pwait",
            vec![
                vec![sym("kq"), sym("i64")],
                vec![sym("buf"), sym("i64")],
                vec![sym("maxev"), sym("i64")],
                vec![sym("tmo"), sym("i64")],
                vec![sym("sm"), sym("i64")],
                vec![sym("ssz"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("ts"), sym("ptr"), vec![sym("alloca"), 16]],
                    vec![sym("one"), sym("ptr"), vec![sym("alloca"), 32]],
                    vec![sym("ts_i"), sym("i64"), 0],
                    vec![sym("nk"), sym("i64"), vec![sym("shr"), sym("maxev"), 1]],
                    vec![sym("kbuf"), sym("i64"), sym("buf")],
                    vec![sym("stride"), sym("i64"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], 12, 16]],
                    vec![sym("n"), sym("i64"), 0],
                    vec![sym("i"), sym("i64"), 0],
                    vec![sym("o"), sym("i64"), 0]
                ],
                vec![sym("if"), vec![sym("<"), sym("maxev"), 1], vec![sym("ret"), -22]],
                vec![
                    sym("if"),
                    vec![sym(">="), sym("tmo"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), sym("ts"), 0, vec![sym("sdiv"), sym("tmo"), 1000]],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("ts"),
                            8,
                            vec![sym("*"), vec![sym("srem"), sym("tmo"), 1000], 1000000]
                        ],
                        vec![sym("set!"), sym("ts_i"), vec![sym("ptr->i64"), sym("ts")]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("nk"), 1],
                    vec![
                        sym("progn"),
                        vec![sym("set!"), sym("nk"), 1],
                        vec![sym("set!"), sym("kbuf"), vec![sym("ptr->i64"), sym("one")]]
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("n"),
                    vec![
                        sym("sext"),
                        sym("i64"),
                        vec![
                            sym("trunc"),
                            sym("i32"),
                            vec![sym("call-ext-raw"), "kevent", 0, sym("kq"), 0, 0, sym("kbuf"), sym("nk"), sym("ts_i")]
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("<"), sym("n"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("n")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("kp"), sym("i64"), vec![sym("+"), sym("kbuf"), vec![sym("shl"), sym("i"), 5]]],
                            vec![
                                sym("filt"),
                                sym("i64"),
                                vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("kp")], 8]]
                            ],
                            vec![
                                sym("kfl"),
                                sym("i64"),
                                vec![
                                    sym("and"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("kp")], 10]],
                                    65535
                                ]
                            ],
                            vec![
                                sym("kff"),
                                sym("i64"),
                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("kp")], 12]]
                            ],
                            vec![sym("ud"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("kp")], 24]],
                            vec![sym("rev"), sym("i64"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("filt"), -10],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("filt"), -1],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("rev"), 1],
                                        vec![
                                            sym("if"),
                                            vec![sym("!="), vec![sym("and"), sym("kfl"), 32768], 0],
                                            vec![sym("set!"), sym("rev"), vec![sym("or"), sym("rev"), 16]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("filt"), -2],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("rev"), 4],
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), vec![sym("and"), sym("kfl"), 32768], 0],
                                                vec![sym("!="), sym("kff"), 0]
                                            ],
                                            vec![sym("set!"), sym("rev"), vec![sym("or"), sym("rev"), 8]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("kfl"), 16384], 0],
                                    vec![sym("set!"), sym("rev"), vec![sym("or"), sym("rev"), 8]]
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_acr_reactor_pack_ev",
                                    vec![sym("+"), sym("buf"), vec![sym("*"), sym("o"), sym("stride")]],
                                    sym("rev"),
                                    sym("ud")
                                ],
                                vec![sym("set!"), sym("o"), vec![sym("+"), sym("o"), 1]]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), sym("o")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_sys_epoll_pwait2",
            vec![
                vec![sym("kq"), sym("i64")],
                vec![sym("buf"), sym("i64")],
                vec![sym("maxev"), sym("i64")],
                vec![sym("ts"), sym("i64")],
                vec![sym("sm"), sym("i64")],
                vec![sym("ssz"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_acr_sys_getsockname",
            vec![vec![sym("fd"), sym("i64")], vec![sym("sa"), sym("i64")], vec![sym("alen"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_pal_getsockname", sym("fd"), sym("sa"), sym("alen")]
        ],
        vec![
            sym("routine"),
            "rt_acr_sys_sendmsg",
            vec![vec![sym("fd"), sym("i64")], vec![sym("mh"), sym("i64")], vec![sym("flags"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_pal_sendmsg", sym("fd"), sym("mh"), sym("flags")]
        ],
        vec![
            sym("routine"),
            "rt_acr_sys_sendfile",
            vec![
                vec![sym("fd"), sym("i64")],
                vec![sym("ffd"), sym("i64")],
                vec![sym("offp"), sym("i64")],
                vec![sym("count"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("lenp"), sym("ptr"), vec![sym("alloca"), 8]],
                    vec![sym("off"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("offp")], 0]]
                ],
                vec![sym("store"), sym("i64"), sym("lenp"), 0, sym("count")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("rc"),
                            sym("i64"),
                            vec![
                                sym("sext"),
                                sym("i64"),
                                vec![
                                    sym("trunc"),
                                    sym("i32"),
                                    vec![
                                        sym("call-ext-raw"),
                                        "sendfile",
                                        0,
                                        sym("ffd"),
                                        sym("fd"),
                                        sym("off"),
                                        vec![sym("ptr->i64"), sym("lenp")],
                                        0,
                                        0
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("sent"), sym("i64"), vec![sym("load"), sym("i64"), sym("lenp"), 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("sent"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("offp")],
                                0,
                                vec![sym("+"), sym("off"), sym("sent")]
                            ],
                            vec![sym("ret"), sym("sent")]
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("tailcall"), "rt_pal_neg_errno"]],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_sys_splice",
            vec![
                vec![sym("fi"), sym("i64")],
                vec![sym("oi"), sym("i64")],
                vec![sym("fo"), sym("i64")],
                vec![sym("oo"), sym("i64")],
                vec![sym("n"), sym("i64")],
                vec![sym("fl"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_acr_sys_io_uring_setup",
            vec![vec![sym("entries"), sym("i64")], vec![sym("params"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_acr_sys_io_uring_enter",
            vec![
                vec![sym("rfd"), sym("i64")],
                vec![sym("sub"), sym("i64")],
                vec![sym("minc"), sym("i64")],
                vec![sym("fl"), sym("i64")],
                vec![sym("sig"), sym("i64")],
                vec![sym("ssz"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_acr_sys_io_uring_register",
            vec![
                vec![sym("rfd"), sym("i64")],
                vec![sym("op"), sym("i64")],
                vec![sym("arg"), sym("i64")],
                vec![sym("nargs"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret"), -38]
        ]
    ]
}

/// Return the signature allowlist for xa-acr-reactor-apple-routines (Apple manifests only).
pub fn xa_acr_reactor_apple_expected_sigs() -> Val {
    vec![
        vec!["rt_acr_kqueue_pack_ev", vec!["i64", "i64", "i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_kqueue_apply", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_arm_fd", vec!["i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_kqueue_del_fd", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_kqueue_wake", vec!["i64"], None],
        vec!["rt_acr_sys_epoll_create1", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_sys_epoll_ctl", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_epoll_pwait", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_epoll_pwait2", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_getsockname", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_sendmsg", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_sendfile", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_splice", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_io_uring_setup", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_io_uring_enter", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_sys_io_uring_register", vec!["i64", "i64", "i64", "i64"], vec!["i64"]]
    ]
}

/// Return the Apple-only reactor forms (kqueue shims) for target descriptor td, or nil for non-Apple targets.
pub fn xa_acr_reactor_apple_forms_for(td: Val) -> Val {
    if (pairp(td) && al_truthy(xa_tgt_apple_p(td))) {
        xa_acr_reactor_apple_routines()
    } else {
        None
    }
}

/// Return the Apple-only reactor signatures for target descriptor td, or nil for non-Apple targets.
pub fn xa_acr_reactor_apple_sigs_for(td: Val) -> Val {
    if (pairp(td) && al_truthy(xa_tgt_apple_p(td))) {
        xa_acr_reactor_apple_expected_sigs()
    } else {
        None
    }
}

/// Return the complete list of trusted Alien-S v2 forms for the ACR epoll reactor module.
pub fn xa_acr_reactor_forms() -> Val {
    xa_acr_reactor_concat(vec![
        xa_acr_reactor_data_forms(),
        xa_acr_reactor_uring_routines(),
        xa_acr_reactor_core_routines(),
        xa_acr_reactor_unix_routines(),
        xa_acr_reactor_tcp_routines(),
        xa_acr_reactor_v6_udp_routines(),
        xa_acr_reactor_node_data_forms(),
        xa_acr_reactor_node_routines()
    ])
}

/// Return the exact signature allowlist matching every (routine ...) in xa-acr-reactor-forms.
pub fn xa_acr_reactor_expected_sigs() -> Val {
    vec![
        vec!["rt_acr_uring_dispose", vec!["i64"], None],
        vec!["rt_acr_uring_open", None, vec!["i64"]],
        vec!["rt_acr_uring_init_shards", vec!["i64", "i64"], None],
        vec!["rt_acr_uring_queue_locked", vec!["i64", "i64"], None],
        vec!["rt_acr_uring_cancel_locked", vec!["i64", "i64", "i64"], None],
        vec!["rt_acr_uring_cancel_slot", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_uring_cancel_done", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_uring_sqe", vec!["i64", "i64", "i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_uring_find_locked", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_uring_token_locked", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_expire_locked", vec!["i64", "i64", "i64"], vec!["i64", "i64"]],
        vec!["rt_acr_reactor_dispatch_locked", vec!["i64", "i64", "i64", "i64"], vec!["i64", "i64"]],
        vec![
            "rt_acr_uring_stage_locked",
            vec!["i64", "i64", "i64", "i64", "i64"],
            vec!["i64", "i64", "i64"]
        ],
        vec!["rt_acr_uring_fail", vec!["i64", "i64"], None],
        vec!["rt_acr_uring_entry", vec!["i64"], None],
        vec!["rt_acr_uring_shards", None, vec!["i64"]],
        vec!["rt_acr_reactor_shard_ptr", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_reactor_default_shard", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_reactor_timeout_ns", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_epoll_wait", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_publish_wait", vec!["i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_reactor_fdsh_ptr", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_reactor_lock_home", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_reactor_rehome", vec!["i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_lock_route", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_pack_ev", vec!["i64", "i64", "i64"], None],
        vec!["rt_acr_reactor_fdwt_ptr", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_reactor_heap_place", vec!["i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_reactor_heap_up", vec!["i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_reactor_heap_down", vec!["i64", "i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_reactor_heap_push", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_heap_remove", vec!["i64", "i64"], None],
        vec!["rt_acr_reactor_poll_shard_ex", vec!["i64", "i64", "i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_reactor_poll_shard", vec!["i64", "i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_reactor_steal_poll_peers", vec!["i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_reactor_peer_stalled", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_link_locked", vec!["i64", "i64"], None],
        vec!["rt_acr_reactor_unlink_locked", vec!["i64", "i64"], None],
        vec!["rt_acr_reactor_fd_iter", vec!["i64", "i64"], vec!["i64", "i64"]],
        vec!["rt_acr_reactor_rearm_or_del_locked", vec!["i64", "i64", "i64"], None],
        vec!["rt_acr_reactor_fdst_ptr", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_reactor_fd_et_locked", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_reactor_wake_list", vec!["i64"], None],
        vec!["rt_acr_reactor_del_fd", vec!["i64"], None],
        vec!["rt_acr_reactor_cancel_where", vec!["i64", "i64", "i64"], None],
        vec!["rt_acr_reactor_cancel_key", vec!["i64"], None],
        vec!["rt_acr_reactor_cancel_key_fd", vec!["i64", "i64"], None],
        vec!["rt_acr_reactor_cancel_actor", vec!["i64"], None],
        vec!["rt_acr_reactor_expire", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_dispatch", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_entry", vec!["i64"], None],
        vec!["rt_acr_reactor_ensure", None, None],
        vec!["rt_acr_reactor_wait_fd_key", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_wait_fd_dl", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_wait_op", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64", "i64"]],
        vec!["rt_acr_reactor_epoll_link_locked", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_wait_impl", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_wait_fd_tok", vec!["i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_wait_fd_rel", vec!["i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_fdep_ptr", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_tcp_fd_publish_stream", vec!["i64"], vec!["val"]],
        vec!["rt_acr_tcp_fd_publish_kind", vec!["i64", "i64"], vec!["val"]],
        vec!["rt_acr_reactor_wait_park", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_reactor_wait_fd", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_epoll_wait_fd", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_ux_lstat", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_unix_listen", vec!["val"], vec!["val"]],
        vec!["rt_acr_unix_connect", vec!["val"], vec!["val"]],
        vec!["rt_acr_unix_accept", vec!["val"], vec!["val"]],
        vec!["rt_acr_ux_read_line_impl", vec!["val", "i64", "i64"], vec!["val"]],
        vec!["rt_acr_unix_read_line", vec!["val"], vec!["val"]],
        vec!["rt_acr_unix_read_line_bounded", vec!["val", "val", "val"], vec!["val"]],
        vec!["rt_acr_ux_write_impl", vec!["val", "val", "i64"], vec!["val"]],
        vec!["rt_acr_unix_write", vec!["val", "val"], vec!["val"]],
        vec!["rt_acr_unix_write_bounded", vec!["val", "val", "val"], vec!["val"]],
        vec!["rt_acr_unix_close", vec!["val"], vec!["val"]],
        vec!["rt_acr_tcp_fd_lock_ptr", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_tcp_fd_publish", vec!["i64"], vec!["val"]],
        vec!["rt_acr_tcp_fd_slot_locked", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_tcp_fd_live_p", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_tcp_fd_get", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_tcp_fd_take", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_tcp_fd_put", vec!["i64"], None],
        vec!["rt_acr_net_wait_dl", vec!["i64", "i64"], vec!["i64", "i64"]],
        vec!["rt_acr_connect_wait", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_monotonic_ns", vec!["val"], vec!["val"]],
        vec!["rt_acr_tcp_listen", vec!["val"], vec!["val"]],
        vec!["rt_acr_tcp_listen_reuseport", vec!["val"], vec!["val"]],
        vec!["rt_acr_tcp_accept", vec!["val", "val"], vec!["val"]],
        vec!["rt_acr_tcp_connect", vec!["val", "val", "val"], vec!["val"]],
        vec!["rt_acr_tcp_read", vec!["val", "val", "val"], vec!["val"]],
        vec!["rt_acr_tcp_write", vec!["val", "val", "val"], vec!["val"]],
        vec!["rt_acr_tcp_sendfile", vec!["val", "val", "val"], vec!["val"]],
        vec!["rt_acr_xfer_live", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_xfer_deadline", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_tcp_xfer", vec!["val", "val", "val", "i64"], vec!["val"]],
        vec!["rt_acr_tcp_file_open", vec!["i64", "i64", "i64"], vec!["i64", "i64"]],
        vec!["rt_acr_tcp_sendfile_impl", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_tcp_splice_impl", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_uring_probe", None, vec!["i64"]],
        vec!["rt_acr_tcp_close", vec!["val"], vec!["val"]],
        vec!["rt_acr_parse_ipv6", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_fmt_ipv4", vec!["i64"], vec!["val"]],
        vec!["rt_acr_fmt_ipv6", vec!["i64"], vec!["val"]],
        vec!["rt_acr_tcp6_listen", vec!["val"], vec!["val"]],
        vec!["rt_acr_tcp6_listen_reuseport", vec!["val"], vec!["val"]],
        vec!["rt_acr_tcp6_connect", vec!["val", "val", "val"], vec!["val"]],
        vec!["rt_acr_udp_bind", vec!["val", "val"], vec!["val"]],
        vec!["rt_acr_udp_send_to", vec!["val", "val", "val", "val", "val"], vec!["val"]],
        vec!["rt_acr_udp_recv_from", vec!["val", "val", "val"], vec!["val"]],
        vec!["rt_acr_udp_close", vec!["val"], vec!["val"]],
        vec!["rt_acr_node_backoff", vec!["i64"], None],
        vec!["rt_acr_node_lock_peer", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_node_wait_dl", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_node_xfer", vec!["i64", "i64", "i64", "i64", "i64"], vec!["i64", "i64"]],
        vec!["rt_acr_node_client_hs", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_node_dial", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_node_peer_get", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_node_drop_fd_locked", vec!["i64", "i64"], None],
        vec!["rt_acr_node_write_frame", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_node_send_remote", vec!["i64", "i64", "val"], vec!["val"]],
        vec!["rt_acr_node_send_mon_req", vec!["i64", "i64", "i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_node_read_exact_dl", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_ctrl_write_exact", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_ctrl_alloc", None, vec!["i64"]],
        vec!["rt_acr_ctrl_free", vec!["i64"], None],
        vec!["rt_acr_ctrl_worker_entry", vec!["i64"], None],
        vec!["rt_acr_ctrl_ensure", None, None],
        vec!["rt_acr_ctrl_submit", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_node_send_down_async", vec!["i64", "i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_node_send_demon_async", vec!["i64", "i64", "i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_peer_watch_read_hdr", vec!["i64", "i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_peer_watch_loop", vec!["i64"], None],
        vec!["rt_acr_node_read_hdr", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_node_conn_loop", vec!["i64"], None],
        vec!["rt_acr_node_accept_loop", vec!["i64"], None],
        vec!["rt_acr_node_listen", vec!["val", "val"], vec!["val"]],
        vec!["rt_acr_node_connect", vec!["val", "val", "val"], vec!["val"]]
    ]
}

/// Extend fn-lbl-map with first-class ACR non-blocking unix-*, and node-* builtin closure mappings.
pub fn xa_acr_reactor_bclo_fn_lbls(fn_lbl_map: Val) -> Val {
    let __th_1 = fn_lbl_map;
    let __th_2 = xa_sb_put("__acr_b_unix_listen", vec!["rt_acr_unix_listen", "rt_acr_clo_unix_listen", 1], __th_1);
    let __th_3 = xa_sb_put("__acr_b_unix_connect", vec!["rt_acr_unix_connect", "rt_acr_clo_unix_connect", 1], __th_2);
    let __th_4 = xa_sb_put("__acr_b_unix_accept", vec!["rt_acr_unix_accept", "rt_acr_clo_unix_accept", 1], __th_3);
    let __th_5 = xa_sb_put(
        "__acr_b_unix_read_line",
        vec!["rt_acr_unix_read_line", "rt_acr_clo_unix_read_line", 1],
        __th_4
    );
    let __th_6 = xa_sb_put(
        "__acr_b_unix_read_line_bounded",
        vec!["rt_acr_unix_read_line_bounded", "rt_acr_clo_unix_read_line_bounded", 3],
        __th_5
    );
    let __th_7 = xa_sb_put("__acr_b_unix_write", vec!["rt_acr_unix_write", "rt_acr_clo_unix_write", 2], __th_6);
    let __th_8 = xa_sb_put(
        "__acr_b_unix_write_bounded",
        vec!["rt_acr_unix_write_bounded", "rt_acr_clo_unix_write_bounded", 3],
        __th_7
    );
    let __th_9 = xa_sb_put("__acr_b_unix_close", vec!["rt_acr_unix_close", "rt_acr_clo_unix_close", 1], __th_8);
    let __th_10 = xa_sb_put("__acr_b_node_listen", vec!["rt_acr_node_listen", "rt_acr_clo_node_listen", 2], __th_9);
    xa_sb_put(
        "__acr_b_node_connect",
        vec!["rt_acr_node_connect", "rt_acr_clo_node_connect", 3],
        __th_10
    )
}

/// Construct the standalone reactor manifest for a target descriptor or name ("x86-64", "aarch64", a triple).
/// Raw Linux syscall stubs are emitted only for Linux-kernel targets; Apple gets the kqueue shims (zero svc).
pub fn xa_acr_reactor_manifest_for(target: Val) -> Val {
    let td = (if stringp(target) { xa_tgt_lookup(target) } else { target });
    let _chk = if td.is_none() {
        panic!("{}", concat("acr-reactor: unsupported target: ", target.to_string()))
    } else {
        true
    };
    let linux_k = xa_tgt_linux_kernel_p(td);
    let isa = xa_tgt_isa(td);
    let asm_ir = (if (!al_truthy(linux_k)) { None } else { (if (isa == "x86-64") { xa_acr_reactor_x64_asm_ir() } else { (if (isa == "aarch64") { xa_acr_reactor_a64_asm_ir() } else { panic!("{}", concat("acr-reactor: unsupported arch: ", target.to_string())) }) }) });
    xa_acr_mk_manifest(
        "xa_acr_reactor",
        xa_append_fast(xa_acr_reactor_forms(), xa_acr_reactor_apple_forms_for(td)),
        xa_append_fast(xa_acr_reactor_expected_sigs(), xa_acr_reactor_apple_sigs_for(td)),
        None,
        asm_ir,
        (if al_truthy(linux_k) { xa_acr_reactor_asm_roots() } else { None }),
        xa_acr_reactor_data_ir(),
        xa_acr_reactor_data_labels(),
        xa_acr_reactor_reloc_targets()
    )
}

/// Construct the default x86-64 standalone reactor manifest.
pub fn xa_acr_reactor_manifest() -> Val {
    xa_acr_reactor_manifest_for("x86-64")
}

/// Collect label names defined by (lbl "name") forms in an AArch64 ASM IR list.
// local
fn xa_acr_reactor_a64_lbls(insts: Val, acc: Val) -> Val {
    if insts.is_none() {
        acc
    } else {
        let ins = head(insts);
        if (pairp(ins) && al_eq(head(ins), sym("lbl")) && pairp(tail(ins)) && stringp(nth(1, ins))) {
            xa_acr_reactor_a64_lbls(tail(insts), xa_sb_put(nth(1, ins), true, acc))
        } else {
            xa_acr_reactor_a64_lbls(tail(insts), acc)
        }
    }
}

/// Verify every ASM root label is present in lbls-map.
// local
fn xa_acr_reactor_check_lbls(roots: Val, lbls_map: Val) -> Val {
    if roots.is_none() {
        true
    } else if (xa_sb_get(head(head(roots)), lbls_map)).is_none() {
        panic!("{}", concat("acr-reactor-selftest: missing aarch64 ASM root: ", head(head(roots))));
    } else {
        xa_acr_reactor_check_lbls(tail(roots), lbls_map)
    }
}

/// Add ACR core runtime routine return signatures needed when lowering acr-reactor standalone.
// local
fn xa_acr_reactor_rt_dep_sigs(sigs: Val) -> Val {
    let __th_1 = sigs;
    let __th_2 = xa_sb_put("rt_acr_current_actor", vec!["i64"], __th_1);
    let __th_3 = xa_sb_put("rt_acr_park_wait_io", None, __th_2);
    let __th_4 = xa_sb_put("rt_acr_wake_from_io", None, __th_3);
    let __th_5 = xa_sb_put("rt_acr_desc_release", None, __th_4);
    let __th_6 = xa_sb_put("rt_acr_ctx_switch", None, __th_5);
    let __th_7 = xa_sb_put("rt_acr_finish_handoff", None, __th_6);
    let __th_8 = xa_sb_put("rt_acr_tbl_lookup", vec!["i64"], __th_7);
    let __th_9 = xa_sb_put("rt_acr_deliver_msg", vec!["i64"], __th_8);
    let __th_10 = xa_sb_put("rt_acr_ensure_sched", None, __th_9);
    let __th_11 = xa_sb_put("rt_acr_conn_alloc", vec!["i64"], __th_10);
    let __th_12 = xa_sb_put("rt_acr_conn_close", None, __th_11);
    let __th_13 = xa_sb_put("rt_acr_conn_release", None, __th_12);
    let __th_14 = xa_sb_put("rt_acr_rmon_add", vec!["i64"], __th_13);
    let __th_15 = xa_sb_put("rt_acr_rmon_handle_down", None, __th_14);
    let __th_16 = xa_sb_put("rt_acr_rmon_flush_node_gen", None, __th_15);
    let __th_17 = xa_sb_put("rt_acr_rwatch_attach", vec!["i64"], __th_16);
    let __th_18 = xa_sb_put("rt_acr_rwatch_remove", None, __th_17);
    let __th_19 = xa_sb_put("rt_acr_rwatch_purge_conn", None, __th_18);
    let __th_20 = xa_sb_put("rt_w2p_tcl_reserve", vec!["i64"], __th_19);
    let __th_21 = xa_sb_put("rt_w2p_cpend_claim", vec!["i64"], __th_20);
    let __th_22 = xa_sb_put("rt_acr_parse_env_u64", vec!["i64"], __th_21);
    let __th_23 = xa_sb_put("rt_acr_parse_sim_seed", vec!["i64"], __th_22);
    let __th_24 = xa_sb_put("rt_acr_claim_worker_wake_ex", vec!["i64"], __th_23);
    let __th_25 = xa_sb_put("rt_acr_signal_worker", None, __th_24);
    let __th_26 = xa_sb_put("rt_acr_signal_sleeping_peer", None, __th_25);
    let __th_27 = xa_sb_put("rt_acr_wake_batch_on_worker", vec!["i64"], __th_26);
    let __th_28 = xa_sb_put("rt_acr_dio_stat_fd", vec!["i64"], __th_27);
    xa_sb_put("rt_acr_dio_detach_cstr", vec!["i64", "i64"], __th_28)
}

/// Verify reactor manifest validation, dual-arch (x86-64 & aarch64) Alien-S v2 lowering,
/// ASM root signatures, AArch64 ASM labels, bclo mappings, and privileged AIR verification.
pub fn xa_acr_selftest_reactor() -> Val {
    let man_x64 = xa_acr_reactor_manifest_for("x86-64");
    let man_a64 = xa_acr_reactor_manifest_for("aarch64");
    let vr = xa_acr_validate_manifest(man_x64);
    if (!al_truthy(xa_acr_ok_p(vr))) {
        panic!("{}", concat("acr-reactor-selftest: x64 manifest validation failed: ", tail(vr)));
    } else {
        let vv = tail(vr);
        let opt_data = nth(0, vv);
        let opt_rforms = nth(1, vv);
        let opt_sigs = nth(2, vv);
        let bmap = xa_acr_reactor_bclo_fn_lbls(HashMap::new());
        let b_ul = xa_sb_get("__acr_b_unix_listen", bmap);
        let b_uc = xa_sb_get("__acr_b_unix_close", bmap);
        let a64_lbls = xa_acr_reactor_a64_lbls(xa_acr_man_extra_asm_ir(man_a64), HashMap::new());
        let _a64_ok = xa_acr_reactor_check_lbls(xa_acr_man_asm_roots(man_a64), a64_lbls);
        if (!((tail(b_ul) == vec!["rt_acr_unix_listen", "rt_acr_clo_unix_listen", 1]) &&
            (tail(b_uc) == vec!["rt_acr_unix_close", "rt_acr_clo_unix_close", 1]))) {
            panic!("{}", "acr-reactor-selftest: bclo-fn-lbls mismatch");
        } else {
            let stock_raw = xa_air_rt_full_raw_and_lbl_map();
            let merged_sigs = xa_acr_reactor_rt_dep_sigs(xa_acr_merge_map(opt_sigs, nth(2, stock_raw)));
            let fns_x640 = xa_air_rt_lower_routines(opt_rforms, "x86-64", merged_sigs);
            let fns_x64 = xa_air_l_fix_effects_opts(fns_x640, true);
            let _asm_x64 = xa_acr_check_asm_calls(fns_x64, xa_acr_man_asm_roots(man_x64));
            let mod_x64 = xa_air_mk_mod("xa_acr_reactor_x64", opt_data, fns_x64, vec!["privileged"]);
            let ver_x64 = xa_air_verify_mod_opts(mod_x64, true);
            let fns_a640 = xa_air_rt_lower_routines(opt_rforms, "aarch64", merged_sigs);
            let fns_a64 = xa_air_l_fix_effects_opts(fns_a640, true);
            let _asm_a64 = xa_acr_check_asm_calls(fns_a64, xa_acr_man_asm_roots(man_a64));
            let mod_a64 = xa_air_mk_mod("xa_acr_reactor_a64", opt_data, fns_a64, vec!["privileged"]);
            let ver_a64 = xa_air_verify_mod_opts(mod_a64, true);
            if (nth(0, ver_x64)).is_none() {
                panic!("{}", concat("acr-reactor-selftest: x86-64 AIR verify failed: ", xa_be_x64_join_errs(nth(1, ver_x64))));
            } else if (nth(0, ver_a64)).is_none() {
                panic!("{}", concat("acr-reactor-selftest: aarch64 AIR verify failed: ", xa_be_x64_join_errs(nth(1, ver_a64))));
            } else {
                concat("acr-reactor-selftest ok (", xa_list_len(fns_x64).to_string(), " routines, ", xa_list_len(xa_acr_man_asm_roots(man_x64)).to_string(), " dual-arch asm roots, ", xa_list_len(xa_acr_man_data_labels(man_x64)).to_string(), " data labels, x86-64+aarch64 AIR verified)")
            }
        }
    }
}

