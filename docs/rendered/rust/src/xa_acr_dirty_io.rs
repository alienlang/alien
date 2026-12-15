// [Alien pure view (rust) | 33 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Flatten a list of Alien-S v2 form groups preserving declaration order.
// local
fn xa_acr_dio_concat(groups: Val) -> Val {
    reverse(xa_air_rt_w2p_concat_rev(groups, None))
}

/// Single source of truth for the 22 dirty-I/O first-class builtin closures `(stem . arity)`.
// local
fn xa_acr_dio_bclo_specs() -> Val {
    vec![
        cons("read_file", 1),
        cons("write_file", 2),
        cons("append_file", 2),
        cons("bytes_write_file", 3),
        cons("sys_stat", 1),
        cons("sys_mkdir", 1),
        cons("sys_rename", 2),
        cons("sys_unlink", 1),
        cons("read_line", 0),
        cons("sys_exec", 2),
        cons("proc_spawn", 1),
        cons("proc_write", 2),
        cons("proc_read_line", 1),
        cons("proc_wait", 1),
        cons("sys_lstat", 1),
        cons("sys_readlink", 1),
        cons("sys_getcwd", 0),
        cons("sys_readdir", 1),
        cons("shm_ring_call", 3),
        cons("fd_flock", 2),
        cons("fd_fdatasync", 1),
        cons("fd_fsync_dir", 1)
    ]
}

/// Slow-lane scalar `.data` globals emitted before the 64-quad `acr_dio_proc_refs` array:
/// - `acr_dio_d_*` / `acr_dio_deferred` / `acr_dio_retry_owner`: deferred flock FIFOs (5 ms and 25 ms) under
///   `acr_dio_q_lock` (`retry_owner`: 0 = unowned, wid+1 drains due retries, -(wid+1) owns the timer).
/// - `acr_dio_base/queued/running/slow`: elastic pool accounting and workers blocked in `rt_acr_dio_wait_fd`.
/// - `acr_dio_readers`: running external-readiness jobs capped at 56 so 8 of 64 workers always stay free for
///   unblocking ops (`proc-write` and OP 22 stream writes).
/// - `acr_dio_stdin_mode`: cached stdin read strategy (0 = unprobed, see `rt_acr_dio_stdin_mode`).
// local
fn xa_acr_dio_scalar_globals_a() -> Val {
    vec![
        "acr_dio_inited",
        "acr_dio_init_lock",
        "acr_dio_nworkers",
        "acr_dio_q_lock",
        "acr_dio_q_head",
        "acr_dio_q_tail",
        "acr_dio_q_futex",
        "acr_dio_d_head",
        "acr_dio_d_tail",
        "acr_dio_d_backoff_head",
        "acr_dio_d_backoff_tail",
        "acr_dio_deferred",
        "acr_dio_retry_owner",
        "acr_dio_base",
        "acr_dio_queued",
        "acr_dio_running",
        "acr_dio_slow",
        "acr_dio_readers",
        "acr_dio_stdin_mode"
    ]
}

/// Fast-lane scalar `.data` globals emitted after `acr_dio_proc_refs` (isolated FS + SHM OP 20 queue/pool).
// local
fn xa_acr_dio_scalar_globals_b() -> Val {
    vec![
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
        "acr_dio_fast_readers"
    ]
}

/// Emit `(label L) (quad-data 0)` for each label in `lbls` onto `acc`.
// local
fn xa_acr_dio_quad_zero_labels(lbls: Val, acc: Val) -> Val {
    if lbls.is_none() {
        acc
    } else {
        xa_acr_dio_quad_zero_labels(tail(lbls), xa_asm(acc, label(head(lbls)), quad_data(0)))
    }
}

/// Emit `n` consecutive `(quad-data 0)` words onto `acc`.
// local
fn xa_acr_dio_quad_zeros(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_acr_dio_quad_zeros(al_wrap((n - 1)), xa_asm(acc, quad_data(0)))
    }
}

/// Emit `xa-rt-data-bclo` for each `(stem . arity)` in `specs` onto `acc`.
// local
fn xa_acr_dio_emit_bclos(specs: Val, acc: Val) -> Val {
    if specs.is_none() {
        acc
    } else {
        let sp = head(specs);
        xa_acr_dio_emit_bclos(tail(specs), xa_rt_data_bclo(concat("rt_acr_clo_io_", head(sp)), concat("rt_acr_io_", head(sp)), tail(sp), acc))
    }
}

/// Map `(stem . arity)` specs to strings with prefix `pfx`.
// local
fn xa_acr_dio_map_pfx(specs: Val, pfx: Val, acc: Val) -> Val {
    if specs.is_none() {
        reverse(acc)
    } else {
        xa_acr_dio_map_pfx(tail(specs), pfx, cons(concat(pfx, head(head(specs))), acc))
    }
}

/// Emit forward normalized .data IR for dirty I/O pool state and first-class builtin closures.
/// `acr_dio_proc_refs` holds 64 per-slot active dirty-I/O reference counts mirroring `rt_proc_tab[0..63]`:
/// reaping (`wait4`) waits until slot refcount == 0 after `waitid(WNOWAIT)` so no concurrent
/// proc-read-line/proc-write job can still advertise a reaped or reusable PID in `job+120`.
pub fn xa_acr_dio_data_ir() -> Val {
    reverse(
        xa_asm(
            None,
            align8(),
            xa_acr_dio_quad_zero_labels(xa_acr_dio_scalar_globals_a()),
            label("acr_dio_proc_refs"),
            xa_acr_dio_quad_zeros(64),
            xa_acr_dio_quad_zero_labels(xa_acr_dio_scalar_globals_b()),
            xa_acr_dio_emit_bclos(xa_acr_dio_bclo_specs())
        )
    )
}

/// Return the exact list of static .data labels defined by xa-acr-dio-data-ir.
pub fn xa_acr_dio_data_labels() -> Val {
    append(
        xa_acr_dio_scalar_globals_a(),
        cons(
            "acr_dio_proc_refs",
            append(
                xa_acr_dio_scalar_globals_b(),
                xa_acr_dio_map_pfx(xa_acr_dio_bclo_specs(), "rt_acr_clo_io_", None)
            )
        )
    )
}

/// Return the exact quad-label relocation targets referenced by xa-acr-dio-data-ir.
pub fn xa_acr_dio_reloc_targets() -> Val {
    xa_acr_dio_map_pfx(xa_acr_dio_bclo_specs(), "rt_acr_io_", None)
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
        vec![sym("data"), "acr_d_dio_proc_full", "string", "proc-spawn: process table full\n"],
        vec![
            sym("data"),
            "acr_d_dio_argv_big",
            "string",
            "sys-exec/proc-spawn: argv exceeds 1048576 entries\n"
        ],
        vec![
            sym("data"),
            "acr_d_dio_argv_bytes",
            "string",
            "sys-exec/proc-spawn: argv exceeds 16777216 bytes\n"
        ]
    ]
}

/// Emit the actor-side read-file wrapper that parks the caller during blocking reads.
// local
fn xa_acr_dio_abi_read() -> Val {
    vec![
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
        ]
    ]
}

/// Emit `(store i64 (i64->ptr job) off val)` statements for a list of `(off val)` pairs.
// local
fn xa_acr_dio_job_init(pairs: Val, acc: Val) -> Val {
    if pairs.is_none() {
        reverse(acc)
    } else {
        let p = head(pairs);
        xa_acr_dio_job_init(tail(pairs), cons(vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], head(p), head(tail(p))], acc))
    }
}

/// Build `rt_acr_io_write_file` (op=2) or `rt_acr_io_append_file` (op=3).
// local
fn xa_acr_dio_mk_write_routine(rname: Val, op: Val) -> Val {
    vec![sym("routine"), rname, vec![vec![sym("path"), sym("val")], vec![sym("content"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("call-void"), "rt_w1s_chk_cap", 4], vec![sym("if"), vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("path")], 7], 2], vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]], vec![sym("if"), vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("content")], 7], 2], vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]], vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")], vec![sym("let*"), vec![vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]], vec![sym("po"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2]], vec![sym("plen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("po")], 8]], vec![sym("co"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("content")], 2]], vec![sym("clen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("co")], 8]], vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]], vec![sym("pstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]], vec![sym("dstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]], vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]], vec![sym("let-mv"), vec![vec![sym("pbuf"), sym("i64")], vec![sym("pcap"), sym("i64")]], vec![sym("call"), "rt_acr_dio_detach_cstr", vec![sym("+"), sym("po"), 16], sym("plen"), sym("pstack")], vec![sym("if"), vec![sym("=="), sym("pbuf"), 0], vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]], vec![sym("let-mv"), vec![vec![sym("dbuf"), sym("i64")], vec![sym("dcap"), sym("i64")]], vec![sym("call"), "rt_acr_dio_detach_bytes", vec![sym("+"), sym("co"), 16], sym("clen"), sym("dstack")], vec![sym("if"), vec![sym("=="), sym("dbuf"), 0], vec![sym("progn"), vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")], vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]], unquote_splicing(xa_acr_dio_job_init(vec![vec![16, op], vec![24, sym("pbuf")], vec![32, sym("dbuf")], vec![40, sym("clen")], vec![48, sym("sb")], vec![56, 0], vec![64, 0], vec![88, 0]], None)), vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")], vec![sym("if"), vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88], 7], vec![sym("call-void"), "rt_acr_dio_finish_write_handoff", sym("act"), sym("job"), sym("pbuf"), sym("dbuf"), sym("clen"), 420]], vec![sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")], vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")], vec![sym("if"), vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88], 0], vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]], vec![sym("ret"), vec![sym("true")]]]]]]
}

/// Emit the shared slow-lane handoff and the write/append wrappers.
// local
fn xa_acr_dio_abi_write() -> Val {
    vec![
        vec![sym("routine"), "rt_acr_dio_finish_write_handoff", vec![vec![sym("act"), sym("i64")], vec![sym("job"), sym("i64")], vec![sym("pbuf"), sym("i64")], vec![sym("dbuf"), sym("i64")], vec![sym("dlen"), sym("i64")], vec![sym("mflags"), sym("i64")]], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![sym("let"), vec![vec![sym("sfd"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]], vec![sym("soff"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64]], vec![sym("oflags"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 104]]], vec![sym("while"), vec![sym("=="), 1, 1], vec![sym("if"), vec![sym("!="), vec![sym("call"), "rt_acr_dio_cancelled", sym("job")], 0], vec![sym("progn"), vec![sym("if"), vec![sym(">="), sym("sfd"), 0], vec![sym("sys-void"), sym("close"), sym("sfd")]], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88, 1], vec![sym("ret")]]], unquote_splicing(xa_acr_dio_job_init(vec![
            vec![16, 22],
            vec![24, sym("sfd")],
            vec![32, vec![sym("+"), sym("dbuf"), sym("soff")]],
            vec![40, vec![sym("-"), sym("dlen"), sym("soff")]],
            vec![48, sym("mflags")],
            vec![56, -1],
            vec![64, 0],
            vec![88, 0],
            vec![96, sym("pbuf")],
            vec![104, sym("oflags")]
        ], None)), vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")], vec![sym("let"), vec![vec![sym("err"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 88]]], vec![sym("if"), vec![sym("!="), sym("err"), 8], vec![sym("ret")]], vec![sym("set!"), sym("sfd"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]], vec![sym("set!"), sym("soff"), vec![sym("+"), sym("soff"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64]]]]]]],
        xa_acr_dio_mk_write_routine("rt_acr_io_write_file", 2),
        xa_acr_dio_mk_write_routine("rt_acr_io_append_file", 3)
    ]
}

/// Emit the bytes-write-file wrapper, which preserves the requested file mode.
// local
fn xa_acr_dio_abi_bytes_write() -> Val {
    vec![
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
        ]
    ]
}

/// Build `rt_acr_io_sys_stat` (op=5) or `rt_acr_io_sys_lstat` (op=10).
// local
fn xa_acr_dio_mk_stat_routine(rname: Val, op: Val) -> Val {
    vec![sym("routine"), rname, vec![vec![sym("path"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("call-void"), "rt_w1s_chk_cap", 2], vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")], vec![sym("let*"), vec![vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]], vec![sym("po"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2]], vec![sym("plen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("po")], 8]], vec![sym("pstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]], vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]], vec![sym("let-mv"), vec![vec![sym("pbuf"), sym("i64")], vec![sym("pcap"), sym("i64")]], vec![sym("call"), "rt_acr_dio_detach_cstr", vec![sym("+"), sym("po"), 16], sym("plen"), sym("pstack")], vec![sym("if"), vec![sym("=="), sym("pbuf"), 0], vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]], unquote_splicing(xa_acr_dio_job_init(vec![vec![16, op], vec![24, sym("pbuf")], vec![32, 0], vec![40, 0], vec![48, 0]], None)), vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")], vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")], vec![sym("let"), vec![vec![sym("rc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]]], vec![sym("if"), vec![sym("<"), sym("rc"), 0], vec![sym("if"), vec![sym("or"), vec![sym("=="), sym("rc"), -2], vec![sym("=="), sym("rc"), -20], vec![sym("=="), sym("rc"), -36]], vec![sym("ret"), vec![None]], vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]]], vec![sym("let*"), vec![vec![sym("mode"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 64]], vec![sym("fsize"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 72]], vec![sym("mtime"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 80]], vec![sym("dir_v"), sym("val"), vec![sym("if"), vec![sym("=="), vec![sym("and"), sym("mode"), 61440], 16384], vec![sym("true")], vec![None]]], vec![sym("l1"), sym("val"), vec![sym("call"), "rt_b_cons", sym("dir_v"), vec![None]]], vec![sym("l2"), sym("val"), vec![sym("call"), "rt_b_cons", vec![sym("fix-word"), vec![sym("shl"), sym("mode"), 3]], sym("l1")]], vec![sym("mt_v"), sym("val"), vec![sym("call"), "rt_i64_to_val", sym("mtime")]], vec![sym("l3"), sym("val"), vec![sym("call"), "rt_b_cons", sym("mt_v"), sym("l2")]], vec![sym("sz_v"), sym("val"), vec![sym("call"), "rt_i64_to_val", sym("fsize")]]], vec![sym("tailcall"), "rt_b_cons", sym("sz_v"), sym("l3")]]]]]]
}

/// Build a 1-path bool-returning dirty-pool wrapper (`rt_acr_io_sys_mkdir`, `rt_acr_io_sys_unlink`).
// local
fn xa_acr_dio_mk_path_bool_routine(rname: Val, op: Val, res_form: Val) -> Val {
    vec![sym("routine"), rname, vec![vec![sym("path"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("call-void"), "rt_w1s_chk_cap", 4], vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")], vec![sym("let*"), vec![vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]], vec![sym("po"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2]], vec![sym("plen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("po")], 8]], vec![sym("pstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]], vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]], vec![sym("let-mv"), vec![vec![sym("pbuf"), sym("i64")], vec![sym("pcap"), sym("i64")]], vec![sym("call"), "rt_acr_dio_detach_cstr", vec![sym("+"), sym("po"), 16], sym("plen"), sym("pstack")], vec![sym("if"), vec![sym("=="), sym("pbuf"), 0], vec![sym("ret"), vec![None]]], unquote_splicing(xa_acr_dio_job_init(vec![vec![16, op], vec![24, sym("pbuf")], vec![32, 0], vec![40, 0], vec![48, 0]], None)), vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")], vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")], res_form]]]
}

/// Emit the stat, mkdir, rename, and unlink wrappers.
// local
fn xa_acr_dio_abi_metadata() -> Val {
    vec![
        xa_acr_dio_mk_stat_routine("rt_acr_io_sys_stat", 5),
        xa_acr_dio_mk_path_bool_routine("rt_acr_io_sys_mkdir", 6, vec![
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
        ]),
        vec![sym("routine"), "rt_acr_io_sys_rename", vec![vec![sym("src"), sym("val")], vec![sym("dst"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("call-void"), "rt_w1s_chk_cap", 4], vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("src")], vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("dst")], vec![sym("let*"), vec![vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]], vec![sym("so"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("src")], 2]], vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 8]], vec![sym("do_"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("dst")], 2]], vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("do_")], 8]], vec![sym("sstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]], vec![sym("dstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]], vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]], vec![sym("let-mv"), vec![vec![sym("sbuf"), sym("i64")], vec![sym("scap"), sym("i64")]], vec![sym("call"), "rt_acr_dio_detach_cstr", vec![sym("+"), sym("so"), 16], sym("slen"), sym("sstack")], vec![sym("if"), vec![sym("=="), sym("sbuf"), 0], vec![sym("ret"), vec![None]]], vec![sym("let-mv"), vec![vec![sym("dbuf"), sym("i64")], vec![sym("dcap"), sym("i64")]], vec![sym("call"), "rt_acr_dio_detach_cstr", vec![sym("+"), sym("do_"), 16], sym("dlen"), sym("dstack")], vec![sym("if"), vec![sym("=="), sym("dbuf"), 0], vec![sym("progn"), vec![sym("call-void"), "rt_acr_dio_free_buf", sym("sbuf"), sym("scap")], vec![sym("ret"), vec![None]]]], unquote_splicing(xa_acr_dio_job_init(vec![vec![16, 7], vec![24, sym("sbuf")], vec![32, sym("dbuf")], vec![40, 0], vec![48, 0]], None)), vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")], vec![sym("call-void"), "rt_acr_dio_free_buf", sym("dbuf"), sym("dcap")], vec![sym("call-void"), "rt_acr_dio_free_buf", sym("sbuf"), sym("scap")], vec![sym("ret"), vec![sym("if"), vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56], 0], vec![sym("true")], vec![None]]]]]]],
        xa_acr_dio_mk_path_bool_routine("rt_acr_io_sys_unlink", 8, vec![
            sym("ret"),
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56], 0],
                vec![sym("true")],
                vec![None]
            ]
        ])
    ]
}

/// Emit the lstat, readlink, and getcwd wrappers.
// local
fn xa_acr_dio_abi_paths() -> Val {
    vec![
        xa_acr_dio_mk_stat_routine("rt_acr_io_sys_lstat", 10),
        vec![sym("routine"), "rt_acr_io_sys_readlink", vec![vec![sym("path"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("call-void"), "rt_w1s_chk_cap", 2], vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")], vec![sym("let*"), vec![vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]], vec![sym("po"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2]], vec![sym("plen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("po")], 8]], vec![sym("pstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]], vec![sym("ostack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]], vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]], vec![sym("let-mv"), vec![vec![sym("pbuf"), sym("i64")], vec![sym("pcap"), sym("i64")]], vec![sym("call"), "rt_acr_dio_detach_cstr", vec![sym("+"), sym("po"), 16], sym("plen"), sym("pstack")], vec![sym("if"), vec![sym("=="), sym("pbuf"), 0], vec![sym("ret"), vec![None]]], unquote_splicing(xa_acr_dio_job_init(vec![vec![16, 11], vec![24, sym("pbuf")], vec![32, sym("ostack")], vec![40, 0], vec![48, 0]], None)), vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")], vec![sym("call-void"), "rt_acr_dio_free_buf", sym("pbuf"), sym("pcap")], vec![sym("let"), vec![vec![sym("rc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]]], vec![sym("if"), vec![sym("or"), vec![sym("<"), sym("rc"), 0], vec![sym(">="), sym("rc"), 4096]], vec![sym("ret"), vec![None]]], vec![sym("ret"), vec![sym("call"), "rt_w1s_str_from_buf", sym("ostack"), sym("rc")]]]]]],
        vec![sym("routine"), "rt_acr_io_sys_getcwd", None, sym("->"), vec![sym("val")], vec![sym("call-void"), "rt_w1s_chk_cap", 2], vec![sym("let*"), vec![vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]], vec![sym("ostack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]], vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]], unquote_splicing(xa_acr_dio_job_init(vec![vec![16, 12], vec![24, sym("ostack")], vec![32, 0], vec![40, 0], vec![48, 0]], None)), vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")], vec![sym("let"), vec![vec![sym("rc"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56]]], vec![sym("if"), vec![sym("or"), vec![sym("<"), sym("rc"), 2], vec![sym("!="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ostack")], 0]], 47]], vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]], vec![sym("ret"), vec![sym("call"), "rt_w1s_str_from_buf", sym("ostack"), vec![sym("-"), sym("rc"), 1]]]]]]
    ]
}

/// Emit the readdir wrapper that unpacks names on the actor heap.
// local
fn xa_acr_dio_abi_directory() -> Val {
    vec![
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
        ]
    ]
}

/// Emit stdin read-line and the shared result conversion for subprocess pipes.
// local
fn xa_acr_dio_abi_read_line() -> Val {
    vec![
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
        ]
    ]
}

/// Emit the sys-exec wrapper that marshals input and reconstructs the result.
// local
fn xa_acr_dio_abi_exec() -> Val {
    vec![vec![sym("routine"), "rt_acr_io_sys_exec", vec![vec![sym("argv"), sym("val")], vec![sym("stdin_str"), sym("val")]], sym("->"), vec![sym("val")], vec![sym("call-void"), "rt_w1s_chk_cap", 16], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("stdin_str")], 7], 2],
        vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
    ], vec![sym("let*"), vec![
        vec![sym("act"), sym("i64"), vec![sym("call"), "rt_acr_current_actor"]],
        vec![sym("so"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("stdin_str")], 2]],
        vec![sym("sin_len"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("so")], 8]],
        vec![sym("sb_rem"), sym("i64"), vec![sym("call"), "rt_acr_dio_sb_rem"]],
        vec![sym("avstack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
        vec![sym("instack"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]],
        vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]
    ], vec![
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
    ]]]]
}

/// Emit the proc-spawn and proc-write wrappers.
// local
fn xa_acr_dio_abi_proc_input() -> Val {
    vec![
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
        ]
    ]
}

/// Emit the proc-read-line and proc-wait wrappers.
// local
fn xa_acr_dio_abi_proc_output() -> Val {
    vec![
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
        ]
    ]
}

/// Emit the SHM call wrapper that parks the actor only for a pending response.
// local
fn xa_acr_dio_abi_shm() -> Val {
    vec![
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

/// Emit the fd job submission helper and actor-side fast paths.
// local
fn xa_acr_dio_abi_fd() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_acr_dio_fd_job",
            vec![
                vec![sym("act"), sym("i64")],
                vec![sym("op"), sym("i64")],
                vec![sym("arg0"), sym("i64")],
                vec![sym("arg1"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("job"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 128]]]],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 16, sym("op")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 24, sym("arg0")],
                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 32, sym("arg1")],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("op"), 23],
                    vec![
                        sym("progn"),
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("call"), "rt_acr_dio_flock_identity", sym("job"), sym("arg0"), 1], 0],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -9, 3]]]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 104, 0]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 40, 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 48, 0]
                    ]
                ],
                vec![sym("call-void"), "rt_acr_dio_submit_and_wait", sym("act"), sym("job")],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("op"), 23],
                        vec![sym("=="), vec![sym("load-acq"), sym("i64"), vec![sym("i64->ptr"), sym("act")], 192], 2]
                    ],
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "acr_d_msg_killed"]]
                ],
                vec![
                    sym("ret"),
                    vec![
                        sym("fix-word"),
                        vec![sym("shl"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("job")], 56], 3]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_fd_flock",
            vec![vec![sym("fd_v"), sym("val")], vec![sym("op_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("act"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122888]],
                            0
                        ]
                    ],
                    vec![sym("opw"), sym("i64"), vec![sym("val->i64"), sym("op_v")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("act"), 0],
                        vec![sym("and"), vec![sym("!="), sym("opw"), 8], vec![sym("!="), sym("opw"), 16]]
                    ],
                    vec![sym("tailcall"), "rt_b_fd_flock", sym("fd_v"), sym("op_v")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("nb"), sym("i64"), vec![sym("or"), sym("opw"), 32]],
                        vec![
                            sym("probe"),
                            sym("val"),
                            vec![sym("call"), "rt_b_fd_flock", sym("fd_v"), vec![sym("fix-word"), sym("nb")]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("val->i64"), sym("probe")], vec![sym("shl"), -11, 3]],
                        vec![sym("ret"), sym("probe")]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_acr_dio_fd_job",
                        sym("act"),
                        23,
                        vec![sym("sar"), vec![sym("val->i64"), sym("fd_v")], 3],
                        vec![sym("sar"), sym("nb"), 3]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_fd_fdatasync",
            vec![vec![sym("fd_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("impl"),
                vec![sym("apple"), vec![sym("tailcall"), "rt_b_fd_fdatasync", sym("fd_v")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("act"),
                                sym("i64"),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122888]],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("act"), 0],
                            vec![sym("tailcall"), "rt_b_fd_fdatasync", sym("fd_v")]
                        ],
                        vec![sym("call-void"), "rt_w1s_chk_cap", 4],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fd_v")], 7], 0],
                            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("fd"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("fd_v")], 3]]],
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("fd"), 2147483647],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -9, 3]]]
                            ],
                            vec![sym("tailcall"), "rt_acr_dio_fd_job", sym("act"), 24, sym("fd"), 0]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_acr_io_fd_fsync_dir",
            vec![vec![sym("path"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("impl"),
                vec![sym("apple"), vec![sym("tailcall"), "rt_b_fd_fsync_dir", sym("path")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("act"),
                                sym("i64"),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("tc-load"), sym("base")], 122888]],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("act"), 0],
                            vec![sym("tailcall"), "rt_b_fd_fsync_dir", sym("path")]
                        ],
                        vec![sym("call-void"), "rt_w1s_chk_cap", 4],
                        vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("obj"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2]],
                                vec![sym("scratch"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 4096]]]
                            ],
                            vec![
                                sym("let-mv"),
                                vec![vec![sym("buf"), sym("i64")], vec![sym("cap"), sym("i64")]],
                                vec![
                                    sym("call"),
                                    "rt_acr_dio_detach_cstr",
                                    vec![sym("+"), sym("obj"), 16],
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj")], 8],
                                    sym("scratch")
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("buf"), 0],
                                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -12, 3]]]
                                ],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("res"), sym("val"), vec![sym("call"), "rt_acr_dio_fd_job", sym("act"), 25, sym("buf"), 0]]],
                                    vec![sym("call-void"), "rt_acr_dio_free_buf", sym("buf"), sym("cap")],
                                    vec![sym("ret"), sym("res")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Collect actor-side wrappers in declaration order for both runtime manifests.
// local
fn xa_acr_dio_abi_routines() -> Val {
    xa_acr_dio_concat(vec![
        xa_acr_dio_abi_read(),
        xa_acr_dio_abi_write(),
        xa_acr_dio_abi_bytes_write(),
        xa_acr_dio_abi_metadata(),
        xa_acr_dio_abi_paths(),
        xa_acr_dio_abi_directory(),
        xa_acr_dio_abi_read_line(),
        xa_acr_dio_abi_exec(),
        xa_acr_dio_abi_proc_input(),
        xa_acr_dio_abi_proc_output(),
        xa_acr_dio_abi_shm(),
        xa_acr_dio_abi_fd()
    ])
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
        vec!["rt_acr_dio_flock_identity", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_flock_wait", vec!["i64", "i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_sync_dir", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_dio_exec_fd", vec!["i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_dio_exec_job", vec!["i64"], None],
        vec!["rt_acr_dio_op_is_fast", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_dio_spawn_worker", vec!["i64", "i64"], vec!["i64"]],
        vec!["rt_acr_dio_maybe_grow", None, None],
        vec!["rt_acr_dio_blocked_maybe_grow", None, None],
        vec!["rt_acr_dio_fast_maybe_grow", None, None],
        vec!["rt_acr_dio_job_blocking", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_dio_cancel_job", vec!["i64"], None],
        vec!["rt_acr_dio_append_locked", vec!["i64", "i64", "i64"], None],
        vec!["rt_acr_dio_unlink_locked", vec!["i64", "i64", "i64", "i64"], None],
        vec!["rt_acr_dio_retry_head_locked", None, vec!["i64", "i64", "i64"]],
        vec!["rt_acr_dio_defer_flock", vec!["i64"], vec!["i64"]],
        vec!["rt_acr_dio_worker_loop", vec!["i64", "i64"], None],
        vec!["rt_acr_dio_worker_entry", vec!["i64"], None],
        vec!["rt_acr_dio_fast_worker_entry", vec!["i64"], None],
        vec!["rt_acr_dio_ensure", None, None],
        vec!["rt_acr_dio_fast_ensure", None, None],
        vec!["rt_acr_dio_enqueue", vec!["i64", "i64"], None],
        vec!["rt_acr_dio_submit_and_wait", vec!["i64", "i64"], None],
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
        vec!["rt_acr_io_shm_ring_call", vec!["val", "val", "val"], vec!["val"]],
        vec!["rt_acr_dio_fd_job", vec!["i64", "i64", "i64", "i64"], vec!["val"]],
        vec!["rt_acr_io_fd_flock", vec!["val", "val"], vec!["val"]],
        vec!["rt_acr_io_fd_fdatasync", vec!["val"], vec!["val"]],
        vec!["rt_acr_io_fd_fsync_dir", vec!["val"], vec!["val"]]
    ]
}

/// Insert each `(stem . arity)` dirty I/O builtin closure mapping into `m`.
// local
fn xa_acr_dio_put_bclos(specs: Val, m: Val) -> Val {
    if specs.is_none() {
        m
    } else {
        let sp = head(specs);
        let s = head(sp);
        xa_acr_dio_put_bclos(tail(specs), xa_sb_put(
            concat("__acr_b_", s),
            vec![concat("rt_acr_io_", s), concat("rt_acr_clo_io_", s), tail(sp)],
            m
        ))
    }
}

/// Extend fn-lbl-map with first-class ACR dirty I/O builtin closure mappings.
pub fn xa_acr_dio_bclo_fn_lbls(fn_lbl_map: Val) -> Val {
    xa_acr_dio_put_bclos(xa_acr_dio_bclo_specs(), fn_lbl_map)
}

