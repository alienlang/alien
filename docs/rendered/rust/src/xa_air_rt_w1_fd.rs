// [Alien pure view (rust) | 15 fns, 0 structs | 0 effectful]

/// Returns static data forms for fd I/O error messages.
pub fn xa_air_rt_w1f_data() -> Val {
    vec![vec![sym("data"), "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"]]
}

/// Translate portable Alien open-flags bitmask to Linux kernel flags, always OR-ing O_CLOEXEC.
/// Portable: 0=RDONLY 1=WRONLY 2=RDWR 4=CREAT 8=EXCL 16=TRUNC 32=APPEND 64=NOFOLLOW.
pub fn xa_air_rt_w1f_open_flags_routine() -> Val {
    vec![
        sym("routine"),
        "rt_w1f_flags",
        vec![vec![sym("af"), sym("i64")]],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let*"),
            vec![
                vec![sym("mode"), sym("i64"), vec![sym("and"), sym("af"), 3]],
                vec![sym("kf"), sym("i64"), sym("mode")]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("af"), 4], 0],
                vec![sym("set!"), sym("kf"), vec![sym("or"), sym("kf"), 64]]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("af"), 8], 0],
                vec![sym("set!"), sym("kf"), vec![sym("or"), sym("kf"), 128]]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("af"), 16], 0],
                vec![sym("set!"), sym("kf"), vec![sym("or"), sym("kf"), 512]]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("af"), 32], 0],
                vec![sym("set!"), sym("kf"), vec![sym("or"), sym("kf"), 1024]]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("af"), 64], 0],
                vec![
                    sym("set!"),
                    sym("kf"),
                    vec![sym("or"), sym("kf"), vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], 131072, 32768]]
                ]
            ],
            vec![
                sym("ret"),
                vec![
                    sym("or"),
                    sym("kf"),
                    vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], 524288, 524288]
                ]
            ]
        ]
    ]
}

/// Returns the fd-open builtin routine: opens a file by path with portable flags, returns fd or -errno.
pub fn xa_air_rt_w1f_fd_open_routine() -> Val {
    vec![
        sym("routine"),
        "rt_b_fd_open",
        vec![vec![sym("path"), sym("val")], vec![sym("flags"), sym("val")], vec![sym("mode"), sym("val")]],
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
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("flags")], 7], 0],
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("mode")], 7], 0]
            ],
            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
        ],
        vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
        vec![
            sym("let*"),
            vec![
                vec![sym("af"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("flags")], 3]],
                vec![sym("am"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("mode")], 3]],
                vec![sym("kf"), sym("i64"), vec![sym("call"), "rt_w1f_flags", sym("af")]],
                vec![
                    sym("cpath"),
                    sym("i64"),
                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16]
                ],
                vec![sym("rc"), sym("i64"), -4]
            ],
            vec![
                sym("while"),
                vec![sym("=="), sym("rc"), -4],
                vec![
                    sym("set!"),
                    sym("rc"),
                    vec![sym("sys"), sym("openat"), -100, sym("cpath"), sym("kf"), sym("am")]
                ]
            ],
            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("rc"), 3]]]
        ]
    ]
}

/// Returns fd-close routine: closes an open fd, returns 0 or -errno.
pub fn xa_air_rt_w1f_fd_close_routine() -> Val {
    vec![
        sym("routine"),
        "rt_b_fd_close",
        vec![vec![sym("fd_v"), sym("val")]],
        sym("->"),
        vec![sym("val")],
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
            vec![
                sym("let"),
                vec![vec![sym("rc"), sym("i64"), vec![sym("sys"), sym("close"), sym("fd")]]],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("rc"), 3]]]
            ]
        ]
    ]
}

/// Returns fd-size routine: fstat on open fd to get st_size, returns size or -errno.
pub fn xa_air_rt_w1f_fd_size_routine() -> Val {
    vec![
        sym("routine"),
        "rt_b_fd_size",
        vec![vec![sym("fd_v"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("call-void"), "rt_w1s_chk_cap", 2],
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
            vec![
                sym("let*"),
                vec![
                    vec![sym("st"), sym("ptr"), vec![sym("alloca"), 48]],
                    vec![sym("rc"), sym("i64"), vec![sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("rc"), 0],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("rc"), 3]]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("fsize"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 8]]],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("fsize"), 3]]]
                ]
            ]
        ]
    ]
}

/// Returns fd-pread routine: positional read of up to len bytes, returns string.
pub fn xa_air_rt_w1f_fd_pread_routine() -> Val {
    vec![
        sym("routine"),
        "rt_b_fd_pread",
        vec![vec![sym("fd_v"), sym("val")], vec![sym("len_v"), sym("val")], vec![sym("off_v"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("call-void"), "rt_w1s_chk_cap", 2],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fd_v")], 7], 0],
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("len_v")], 7], 0],
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("off_v")], 7], 0]
            ],
            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("fd"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("fd_v")], 3]],
                vec![sym("rlen"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("len_v")], 3]],
                vec![sym("off"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("off_v")], 3]]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("off"), 0], vec![sym("u>"), sym("fd"), 2147483647]],
                vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("if"),
                vec![sym("<"), sym("rlen"), 0],
                vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
            ],
            vec![sym("if"), vec![sym("=="), sym("rlen"), 0], vec![sym("ret"), vec![sym("data"), "rt_d_empty"]]],
            vec![
                sym("if"),
                vec![sym("u>"), sym("rlen"), 67108864],
                vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("out"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("rlen")]],
                    vec![
                        sym("buf"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16]
                    ],
                    vec![sym("done"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("done"), sym("rlen")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sys"),
                                    sym("pread64"),
                                    sym("fd"),
                                    vec![sym("+"), sym("buf"), sym("done")],
                                    vec![sym("-"), sym("rlen"), sym("done")],
                                    vec![sym("+"), sym("off"), sym("done")]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("rc"), 0],
                            vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                        vec![sym("set!"), sym("done"), vec![sym("+"), sym("done"), sym("rc")]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("oo"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2]]],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("oo")], 8, sym("done")],
                    vec![
                        sym("store"),
                        sym("i8"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("oo"), 16]],
                        sym("done"),
                        vec![sym("trunc"), sym("i8"), 0]
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ]
    ]
}

/// Returns fd-pwrite routine: positional write of string data, returns bytes written or -errno.
pub fn xa_air_rt_w1f_fd_pwrite_routine() -> Val {
    vec![
        sym("routine"),
        "rt_b_fd_pwrite",
        vec![vec![sym("fd_v"), sym("val")], vec![sym("data_v"), sym("val")], vec![sym("off_v"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("call-void"), "rt_w1s_chk_cap", 4],
        vec![
            sym("if"),
            vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("data_v")], 7], 2],
            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fd_v")], 7], 0],
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("off_v")], 7], 0]
            ],
            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("fd"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("fd_v")], 3]],
                vec![sym("off"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("off_v")], 3]],
                vec![sym("co"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("data_v")], 2]],
                vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("co")], 8]],
                vec![sym("buf"), sym("i64"), vec![sym("+"), sym("co"), 16]],
                vec![sym("done"), sym("i64"), 0]
            ],
            vec![
                sym("if"),
                vec![sym("u>"), sym("fd"), 2147483647],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -9, 3]]]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("done"), sym("slen")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("rc"),
                            sym("i64"),
                            vec![
                                sym("sys"),
                                sym("pwrite64"),
                                sym("fd"),
                                vec![sym("+"), sym("buf"), sym("done")],
                                vec![sym("-"), sym("slen"), sym("done")],
                                vec![sym("+"), sym("off"), sym("done")]
                            ]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("rc"), 0],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("rc"), 3]]]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                    vec![sym("set!"), sym("done"), vec![sym("+"), sym("done"), sym("rc")]]
                ]
            ],
            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("done"), 3]]]
        ]
    ]
}

/// Returns fd-write-append routine: appends data via write(2) on O_APPEND fd, returns bytes or -errno.
pub fn xa_air_rt_w1f_fd_write_append_routine() -> Val {
    vec![
        sym("routine"),
        "rt_b_fd_write_append",
        vec![vec![sym("fd_v"), sym("val")], vec![sym("data_v"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("call-void"), "rt_w1s_chk_cap", 4],
        vec![
            sym("if"),
            vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("data_v")], 7], 2],
            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
        ],
        vec![
            sym("if"),
            vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fd_v")], 7], 0],
            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("fd"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("fd_v")], 3]],
                vec![sym("co"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("data_v")], 2]],
                vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("co")], 8]],
                vec![sym("buf"), sym("i64"), vec![sym("+"), sym("co"), 16]],
                vec![sym("done"), sym("i64"), 0]
            ],
            vec![
                sym("if"),
                vec![sym("u>"), sym("fd"), 2147483647],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -9, 3]]]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("done"), sym("slen")],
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
                                vec![sym("+"), sym("buf"), sym("done")],
                                vec![sym("-"), sym("slen"), sym("done")]
                            ]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("rc"), 0],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("rc"), 3]]]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                    vec![sym("set!"), sym("done"), vec![sym("+"), sym("done"), sym("rc")]]
                ]
            ],
            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("done"), 3]]]
        ]
    ]
}

/// Returns fd-pread-u8 routine: positional read into a fresh u8-vec.
pub fn xa_air_rt_w1f_fd_pread_u8_routine() -> Val {
    vec![
        sym("routine"),
        "rt_b_fd_pread_u8",
        vec![vec![sym("fd_v"), sym("val")], vec![sym("len_v"), sym("val")], vec![sym("off_v"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("call-void"), "rt_w1s_chk_cap", 2],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fd_v")], 7], 0],
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("len_v")], 7], 0],
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("off_v")], 7], 0]
            ],
            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("fd"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("fd_v")], 3]],
                vec![sym("rlen"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("len_v")], 3]],
                vec![sym("off"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("off_v")], 3]]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("<"), sym("off"), 0],
                    vec![sym("<"), sym("rlen"), 0],
                    vec![sym("u>"), sym("fd"), 2147483647]
                ],
                vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("rlen"), 0],
                vec![
                    sym("ret"),
                    vec![sym("call"), "rt_b_u8_vec_make", vec![sym("fix-word"), 0], vec![sym("fix-word"), 0]]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("u>"), sym("rlen"), 67108864],
                vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("u8v"),
                        sym("val"),
                        vec![
                            sym("call"),
                            "rt_b_u8_vec_make",
                            vec![sym("fix-word"), vec![sym("shl"), sym("rlen"), 3]],
                            vec![sym("fix-word"), 0]
                        ]
                    ],
                    vec![
                        sym("base"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("u8v")], 5], 16]
                    ],
                    vec![sym("done"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("done"), sym("rlen")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sys"),
                                    sym("pread64"),
                                    sym("fd"),
                                    vec![sym("+"), sym("base"), sym("done")],
                                    vec![sym("-"), sym("rlen"), sym("done")],
                                    vec![sym("+"), sym("off"), sym("done")]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("rc"), 0],
                            vec![sym("progn"), vec![sym("call-void"), "rt_w1s_io_err"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                        vec![sym("set!"), sym("done"), vec![sym("+"), sym("done"), sym("rc")]]
                    ]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("-"), vec![sym("val->i64"), sym("u8v")], 5]],
                    8,
                    sym("done")
                ],
                vec![sym("ret"), sym("u8v")]
            ]
        ]
    ]
}

/// Returns fd-pwrite-u8 routine: writes len bytes from u8-vec at buf-off to file at file-off.
pub fn xa_air_rt_w1f_fd_pwrite_u8_routine() -> Val {
    vec![
        sym("routine"),
        "rt_b_fd_pwrite_u8",
        vec![
            vec![sym("fd_v"), sym("val")],
            vec![sym("buf_v"), sym("val")],
            vec![sym("boff_v"), sym("val")],
            vec![sym("blen_v"), sym("val")],
            vec![sym("foff_v"), sym("val")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![sym("call-void"), "rt_w1s_chk_cap", 4],
        vec![
            sym("let"),
            vec![vec![sym("bw"), sym("i64"), vec![sym("val->i64"), sym("buf_v")]]],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("bw"), 7], 5],
                vec![
                    sym("progn"),
                    vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1f_bad_u8v"]],
                    vec![sym("ret"), vec![None]]
                ]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fd_v")], 7], 0],
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("boff_v")], 7], 0],
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("blen_v")], 7], 0],
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("foff_v")], 7], 0]
                ],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("vp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("bw"), 5]]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("load"), sym("i64"), sym("vp"), 0], 248], 248],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1f_bad_u8v"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("vlen"), sym("i64"), vec![sym("load"), sym("i64"), sym("vp"), 8]],
                        vec![sym("fd"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("fd_v")], 3]],
                        vec![sym("boff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("boff_v")], 3]],
                        vec![sym("blen"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("blen_v")], 3]],
                        vec![sym("foff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("foff_v")], 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("boff"), 0],
                            vec![sym("<"), sym("blen"), 0],
                            vec![sym("u>"), vec![sym("+"), sym("boff"), sym("blen")], sym("vlen")]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("fd"), 2147483647],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -9, 3]]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("base"), sym("i64"), vec![sym("+"), vec![sym("-"), sym("bw"), 5], 16, sym("boff")]],
                            vec![sym("done"), sym("i64"), 0]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("done"), sym("blen")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("rc"),
                                        sym("i64"),
                                        vec![
                                            sym("sys"),
                                            sym("pwrite64"),
                                            sym("fd"),
                                            vec![sym("+"), sym("base"), sym("done")],
                                            vec![sym("-"), sym("blen"), sym("done")],
                                            vec![sym("+"), sym("foff"), sym("done")]
                                        ]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("rc"), -4], vec![sym("continue")]],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("rc"), 0],
                                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("rc"), 3]]]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("break")]],
                                vec![sym("set!"), sym("done"), vec![sym("+"), sym("done"), sym("rc")]]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("done"), 3]]]
                    ]
                ]
            ]
        ]
    ]
}

/// Returns fd-fdatasync routine: fdatasync syscall with EINTR retry, returns 0 or -errno.
pub fn xa_air_rt_w1f_fd_fdatasync_routine() -> Val {
    vec![
        sym("routine"),
        "rt_b_fd_fdatasync",
        vec![vec![sym("fd_v"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("call-void"), "rt_w1s_chk_cap", 4],
        vec![
            sym("if"),
            vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fd_v")], 7], 0],
            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("fd"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("fd_v")], 3]],
                vec![sym("rc"), sym("i64"), -4]
            ],
            vec![
                sym("if"),
                vec![sym("u>"), sym("fd"), 2147483647],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -9, 3]]]
            ],
            vec![
                sym("while"),
                vec![sym("=="), sym("rc"), -4],
                vec![sym("set!"), sym("rc"), vec![sym("sys"), sym("fdatasync"), sym("fd")]]
            ],
            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("rc"), 3]]]
        ]
    ]
}

/// Returns fd-ftruncate routine: ftruncate syscall, returns 0 or -errno.
pub fn xa_air_rt_w1f_fd_ftruncate_routine() -> Val {
    vec![
        sym("routine"),
        "rt_b_fd_ftruncate",
        vec![vec![sym("fd_v"), sym("val")], vec![sym("sz_v"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("call-void"), "rt_w1s_chk_cap", 4],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fd_v")], 7], 0],
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("sz_v")], 7], 0]
            ],
            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("fd"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("fd_v")], 3]],
                vec![sym("sz"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("sz_v")], 3]],
                vec![sym("rc"), sym("i64"), -4]
            ],
            vec![
                sym("if"),
                vec![sym("u>"), sym("fd"), 2147483647],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -9, 3]]]
            ],
            vec![
                sym("while"),
                vec![sym("=="), sym("rc"), -4],
                vec![sym("set!"), sym("rc"), vec![sym("sys"), sym("ftruncate"), sym("fd"), sym("sz")]]
            ],
            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("rc"), 3]]]
        ]
    ]
}

/// Returns fd-fsync-dir routine: opens dir O_RDONLY|O_DIRECTORY|O_CLOEXEC, fsync, close.
pub fn xa_air_rt_w1f_fd_fsync_dir_routine() -> Val {
    vec![
        sym("routine"),
        "rt_b_fd_fsync_dir",
        vec![vec![sym("path"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("call-void"), "rt_w1s_chk_cap", 4],
        vec![
            sym("if"),
            vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("path")], 7], 2],
            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
        ],
        vec![sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("cpath"),
                    sym("i64"),
                    vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("path")], 2], 16]
                ],
                vec![
                    sym("oflags"),
                    sym("i64"),
                    vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 0], 589824, 540672]
                ],
                vec![sym("fd"), sym("i64"), -4]
            ],
            vec![
                sym("while"),
                vec![sym("=="), sym("fd"), -4],
                vec![sym("set!"), sym("fd"), vec![sym("sys"), sym("openat"), -100, sym("cpath"), sym("oflags"), 0]]
            ],
            vec![
                sym("if"),
                vec![sym("<"), sym("fd"), 0],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("fd"), 3]]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("rc"), sym("i64"), -4]],
                vec![
                    sym("while"),
                    vec![sym("=="), sym("rc"), -4],
                    vec![sym("set!"), sym("rc"), vec![sym("sys"), sym("fsync"), sym("fd")]]
                ],
                vec![sym("sys-void"), sym("close"), sym("fd")],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("rc"), 3]]]
            ]
        ]
    ]
}

/// Returns fd-flock routine: flock syscall with portable op mapping, EINTR retry, returns 0 or -errno.
/// Portable ops: 1=LOCK_SH 2=LOCK_EX 4=LOCK_NB 8=LOCK_UN.
pub fn xa_air_rt_w1f_fd_flock_routine() -> Val {
    vec![
        sym("routine"),
        "rt_b_fd_flock",
        vec![vec![sym("fd_v"), sym("val")], vec![sym("op_v"), sym("val")]],
        sym("->"),
        vec![sym("val")],
        vec![sym("call-void"), "rt_w1s_chk_cap", 4],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fd_v")], 7], 0],
                vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("op_v")], 7], 0]
            ],
            vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("fd"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("fd_v")], 3]],
                vec![sym("op"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("op_v")], 3]]
            ],
            vec![
                sym("if"),
                vec![sym("u>"), sym("fd"), 2147483647],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -9, 3]]]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("op"), 0], vec![sym("!="), vec![sym("and"), sym("op"), -16], 0]],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -22, 3]]]
            ],
            vec![
                sym("let*"),
                vec![vec![sym("kop"), sym("i64"), 0]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("op"), 1], 0],
                    vec![sym("set!"), sym("kop"), vec![sym("or"), sym("kop"), 1]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("op"), 2], 0],
                    vec![sym("set!"), sym("kop"), vec![sym("or"), sym("kop"), 2]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("op"), 4], 0],
                    vec![sym("set!"), sym("kop"), vec![sym("or"), sym("kop"), 4]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("op"), 8], 0],
                    vec![sym("set!"), sym("kop"), vec![sym("or"), sym("kop"), 8]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("rc"), sym("i64"), -4]],
                    vec![
                        sym("while"),
                        vec![sym("=="), sym("rc"), -4],
                        vec![sym("set!"), sym("rc"), vec![sym("sys"), sym("flock"), sym("fd"), sym("kop")]]
                    ],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("rc"), 3]]]
                ]
            ]
        ]
    ]
}

/// Assembles all fd I/O routines into one flat list for the runtime linker.
pub fn xa_air_rt_w1f_routines() -> Val {
    vec![
        xa_air_rt_w1f_open_flags_routine(),
        xa_air_rt_w1f_fd_open_routine(),
        xa_air_rt_w1f_fd_close_routine(),
        xa_air_rt_w1f_fd_size_routine(),
        xa_air_rt_w1f_fd_pread_routine(),
        xa_air_rt_w1f_fd_pwrite_routine(),
        xa_air_rt_w1f_fd_write_append_routine(),
        xa_air_rt_w1f_fd_pread_u8_routine(),
        xa_air_rt_w1f_fd_pwrite_u8_routine(),
        xa_air_rt_w1f_fd_fdatasync_routine(),
        xa_air_rt_w1f_fd_ftruncate_routine(),
        xa_air_rt_w1f_fd_fsync_dir_routine(),
        xa_air_rt_w1f_fd_flock_routine()
    ]
}

