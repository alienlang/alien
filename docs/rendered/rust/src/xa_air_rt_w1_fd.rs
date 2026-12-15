// [Alien pure view (rust) | 42 fns, 0 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Returns static data forms: fd/adler error messages, 4 KiB CRC32C table, 1 KiB wasm32 IEEE CRC-32 table,
/// and 8 KiB native slicing-by-8 IEEE CRC-32 table.
pub fn xa_air_rt_w1f_data() -> Val {
    vec![
        vec![sym("data"), "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"],
        vec![
            sym("data"),
            "rt_d_w1f_bad_adler_state",
            "string",
            "adler32-*: non-canonical state (expected a, b in 0..65520)"
        ],
        vec![sym("data"), "rt_d_w1f_bad_adler_len", "string", "adler32-combine: len2 must be non-negative"],
        vec![sym("data"), "rt_d_w1f_no_hw_media", "string", "ALIEN_NO_HW_MEDIA"],
        vec![sym("data"), "rt_d_w1f_a64_crc32", "string", "ALIEN_A64_CRC32"],
        vec![sym("data"), "rt_d_w1f_crc32c_tab", "raw", xa_air_rt_w1f_crc_table_bytes()],
        vec![sym("data"), "rt_d_w1f_crc32_ieee_t0", "raw", xa_air_rt_w1f_crc_ieee_t0_bytes()],
        vec![sym("data"), "rt_d_w1f_crc32_ieee_s8", "raw", xa_air_rt_w1f_crc_ieee_s8_bytes()],
        vec![sym("data"), "rt_d_w1r5_qrecip", "raw", xa_air_rt_w1r5_qrecip_bytes()]
    ]
}

/// File-descriptor open/close/size/pread/pwrite routines.
// local
fn xa_air_rt_w1f_fd_part_1() -> Val {
    vec![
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
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("af"), 128], 0],
                    vec![sym("set!"), sym("kf"), vec![sym("or"), sym("kf"), 2048]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("af"), 384], 0],
                    vec![sym("set!"), sym("kf"), vec![sym("or"), sym("kf"), 256]]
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
        ],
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
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym(">="), sym("rc"), 0],
                        vec![sym("!="), vec![sym("and"), sym("af"), 256], 0]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("st"), sym("ptr"), vec![sym("alloca"), 48]],
                            vec![sym("src"), sym("i64"), vec![sym("call"), "rt_w1s_stat_fd", sym("rc"), sym("st")]],
                            vec![
                                sym("fmode"),
                                sym("i64"),
                                vec![sym("if"), vec![sym("<"), sym("src"), 0], 0, vec![sym("load"), sym("i64"), sym("st"), 0]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("<"), sym("src"), 0],
                                vec![sym("!="), vec![sym("and"), sym("fmode"), 61440], 32768]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("sys-void"), sym("close"), sym("rc")],
                                vec![sym("set!"), sym("rc"), -22]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("rc"), 3]]]
            ]
        ],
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
        ],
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
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("fsize"), -1152921504606846976],
                                vec![sym("<="), sym("fsize"), 1152921504606846975]
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("fsize"), 3]]],
                            vec![sym("tailcall"), "rt_i64_to_val", sym("fsize")]
                        ]
                    ]
                ]
            ]
        ],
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
                        sym("if"),
                        vec![sym("<"), sym("done"), sym("rlen")],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("done"), 0],
                            vec![sym("ret"), vec![sym("data"), "rt_d_empty"]],
                            vec![
                                sym("let"),
                                vec![vec![sym("shrunk"), sym("val"), vec![sym("call"), "rt_str_alloc", sym("done")]]],
                                vec![
                                    sym("memcpy"),
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("shrunk")], 2], 16]],
                                    vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("out")], 2], 16]],
                                    sym("done")
                                ],
                                vec![sym("ret"), sym("shrunk")]
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ]
        ],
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
                    sym("if"),
                    vec![sym("<"), sym("off"), 0],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -22, 3]]]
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
    ]
}

/// File-descriptor append, u8 pread/pwrite, fdatasync, and ftruncate routines.
// local
fn xa_air_rt_w1f_fd_part_2() -> Val {
    vec![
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
        ],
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
                        sym("let*"),
                        vec![
                            vec![sym("obj0"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("u8v")], 5]],
                            vec![
                                sym("totb"),
                                sym("i64"),
                                vec![sym("and"), vec![sym("+"), vec![sym("+"), 16, sym("done")], 7], -8]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                sym("totb"),
                                vec![sym("shr"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("obj0")], 0], 8]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("p"), sym("i64"), vec![sym("call"), "rt_alloc", sym("totb")]],
                                    vec![sym("pp"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]
                                ],
                                vec![sym("store"), sym("i64"), sym("pp"), 0, vec![sym("or"), vec![sym("shl"), sym("totb"), 8], 248]],
                                vec![sym("store"), sym("i64"), sym("pp"), 8, sym("done")],
                                vec![
                                    sym("if"),
                                    vec![sym(">"), sym("done"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), sym("pp"), vec![sym("-"), sym("totb"), 8], 0],
                                        vec![
                                            sym("memcpy"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("p"), 16]],
                                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("-"), vec![sym("val->i64"), sym("u8v")], 5], 16]],
                                            sym("done")
                                        ]
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("p"), 5]]]
                            ]
                        ],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("obj0")], 8, sym("done")],
                        vec![sym("ret"), sym("u8v")]
                    ]
                ]
            ]
        ],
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
                            sym("if"),
                            vec![sym("<"), sym("foff"), 0],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -22, 3]]]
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
        ],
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
        ],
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
    ]
}

/// File-descriptor fsync-dir, flock, and fallocate routines in exact registry order.
// local
fn xa_air_rt_w1f_fd_part_3() -> Val {
    vec![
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
        ],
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
        ],
        vec![
            sym("routine"),
            "rt_w1f_fallocate",
            vec![
                vec![sym("fd_v"), sym("val")],
                vec![sym("off_v"), sym("val")],
                vec![sym("len_v"), sym("val")],
                vec![sym("mode"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1s_chk_cap", 4],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("fd_v")], 7], 0],
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("off_v")], 7], 0],
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("len_v")], 7], 0]
                ],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("fd"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("fd_v")], 3]],
                    vec![sym("off"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("off_v")], 3]],
                    vec![sym("n"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("len_v")], 3]],
                    vec![sym("rc"), sym("i64"), -4]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("fd"), 2147483647],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -9, 3]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("off"), 0], vec![sym("<="), sym("n"), 0]],
                    vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), -22, 3]]]
                ],
                vec![
                    sym("while"),
                    vec![sym("=="), sym("rc"), -4],
                    vec![
                        sym("set!"),
                        sym("rc"),
                        vec![sym("sys"), sym("fallocate"), sym("fd"), sym("mode"), sym("off"), sym("n")]
                    ]
                ],
                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("rc"), 3]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_fd_fallocate",
            vec![vec![sym("fd_v"), sym("val")], vec![sym("off_v"), sym("val")], vec![sym("len_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_w1f_fallocate", sym("fd_v"), sym("off_v"), sym("len_v"), 0]
        ],
        vec![
            sym("routine"),
            "rt_b_fd_fallocate_keep_size",
            vec![vec![sym("fd_v"), sym("val")], vec![sym("off_v"), sym("val")], vec![sym("len_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("tailcall"), "rt_w1f_fallocate", sym("fd_v"), sym("off_v"), sym("len_v"), 1]
        ]
    ]
}

/// Fold 8 reflected CRC32C (polynomial 0x82F63B78) shift steps into c, for the build-time slicing table.
pub fn xa_air_rt_w1f_crc_steps(c: Val, k: Val) -> Val {
    if (k >= 8) {
        c
    } else {
        xa_air_rt_w1f_crc_steps((if ((c & 1) == 1) { ((c >> 1) ^ 2197175160) } else { (c >> 1) }), al_wrap((k + 1)))
    }
}

/// Build the 256-entry base CRC32C table T0 (byte -> CRC) as a list, accumulating in reverse.
pub fn xa_air_rt_w1f_crc_t0(i: Val, acc: Val) -> Val {
    if (i >= 256) {
        reverse(acc)
    } else {
        xa_air_rt_w1f_crc_t0(al_wrap((i + 1)), cons(xa_air_rt_w1f_crc_steps(i, 0), acc))
    }
}

/// Derive the next slicing table Tk[i] = (Tk-1[i] >> 8) ^ T0[Tk-1[i] & 255] from the previous table list.
pub fn xa_air_rt_w1f_crc_next(prev: Val, t0v: Val, acc: Val) -> Val {
    if prev.is_none() {
        reverse(acc)
    } else {
        let x = head(prev);
        xa_air_rt_w1f_crc_next(tail(prev), t0v, cons(((x >> 8) ^ al_at(t0v, (x & 255))), acc))
    }
}

/// Append the little-endian bytes of each u32 in ws onto acc (reversed), for the raw slicing-table data.
pub fn xa_air_rt_w1f_crc_le_bytes(ws: Val, acc: Val) -> Val {
    if ws.is_none() {
        acc
    } else {
        let w = head(ws);
        xa_air_rt_w1f_crc_le_bytes(tail(ws), cons(((w >> 24) & 255), cons(((w >> 16) & 255), cons(((w >> 8) & 255), cons((w & 255), acc)))))
    }
}

/// Return the 4 KiB slicing-by-4 CRC32C table (T0..T3, 256 LE u32 each) as a raw byte list for the portable loop.
pub fn xa_air_rt_w1f_crc_table_bytes() -> Val {
    let t0 = xa_air_rt_w1f_crc_t0(0, None);
    let t0v = apply(vec, t0);
    let t1 = xa_air_rt_w1f_crc_next(t0, t0v, None);
    let t2 = xa_air_rt_w1f_crc_next(t1, t0v, None);
    let t3 = xa_air_rt_w1f_crc_next(t2, t0v, None);
    reverse(xa_air_rt_w1f_crc_le_bytes(t3, xa_air_rt_w1f_crc_le_bytes(t2, xa_air_rt_w1f_crc_le_bytes(t1, xa_air_rt_w1f_crc_le_bytes(t0, None)))))
}

/// CRC32C software, hardware-dispatch, u8-vec, and string routines.
// local
fn xa_air_rt_w1f_crc32c_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_crc32c_sw",
            vec![vec![sym("seed"), sym("i64")], vec![sym("base"), sym("i64")], vec![sym("len"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("crc"),
                        sym("i64"),
                        vec![sym("xor"), vec![sym("and"), sym("seed"), 4294967295], 4294967295]
                    ],
                    vec![sym("tab"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1f_crc32c_tab"]]],
                    vec![sym("pos"), sym("i64"), 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("<="), vec![sym("+"), sym("pos"), 4], sym("len")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("x"),
                                sym("i64"),
                                vec![
                                    sym("xor"),
                                    sym("crc"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), vec![sym("+"), sym("base"), sym("pos")]], 0]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("crc"),
                            vec![
                                sym("xor"),
                                vec![
                                    sym("xor"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![
                                            sym("load"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), 3072]],
                                            vec![sym("shl"), vec![sym("and"), sym("x"), 255], 2]
                                        ]
                                    ],
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![
                                            sym("load"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), 2048]],
                                            vec![sym("shl"), vec![sym("and"), vec![sym("shr"), sym("x"), 8], 255], 2]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("xor"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![
                                            sym("load"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("tab"), 1024]],
                                            vec![sym("shl"), vec![sym("and"), vec![sym("shr"), sym("x"), 16], 255], 2]
                                        ]
                                    ],
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![
                                            sym("load"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), sym("tab")],
                                            vec![sym("shl"), vec![sym("and"), vec![sym("shr"), sym("x"), 24], 255], 2]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 4]]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("pos"), sym("len")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("b"),
                                sym("i64"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("base"), sym("pos")]], 0]
                                ]
                            ]
                        ],
                        vec![
                            sym("set!"),
                            sym("crc"),
                            vec![
                                sym("xor"),
                                vec![sym("shr"), sym("crc"), 8],
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![
                                        sym("load"),
                                        sym("i32"),
                                        vec![sym("i64->ptr"), sym("tab")],
                                        vec![sym("shl"), vec![sym("and"), vec![sym("xor"), sym("crc"), sym("b")], 255], 2]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                    ]
                ],
                vec![sym("ret"), vec![sym("xor"), vec![sym("and"), sym("crc"), 4294967295], 4294967295]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_crc32c_raw",
            vec![vec![sym("seed"), sym("i64")], vec![sym("base"), sym("i64")], vec![sym("len"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("static"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("f"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sse42"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("f"), 3], 0],
                            vec![sym("set!"), sym("f"), vec![sym("call"), "rt_crc32c_hw", 0, 0, -1]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("f"), 1], 0],
                            vec![
                                sym("tailcall"),
                                "rt_crc32c_hw",
                                vec![sym("and"), sym("seed"), 4294967295],
                                sym("base"),
                                sym("len")
                            ]
                        ],
                        vec![sym("tailcall"), "rt_crc32c_sw", sym("seed"), sym("base"), sym("len")]
                    ]
                ],
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("f"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sse42"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("f"), 3], 0],
                            vec![sym("set!"), sym("f"), vec![sym("call"), "rt_crc32c_hw", 0, 0, -1]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("f"), 1], 0],
                            vec![
                                sym("tailcall"),
                                "rt_crc32c_hw",
                                vec![sym("and"), sym("seed"), 4294967295],
                                sym("base"),
                                sym("len")
                            ]
                        ],
                        vec![sym("tailcall"), "rt_crc32c_sw", sym("seed"), sym("base"), sym("len")]
                    ]
                ],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sse42"]]],
                            vec![sym("f"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("p"), 0]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("f"), 3], 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("p_ov"),
                                        sym("i64"),
                                        vec![
                                            sym("call-ext-raw"),
                                            "getenv",
                                            0,
                                            vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1f_a64_crc32"]], 14]
                                        ]
                                    ],
                                    vec![
                                        sym("dis"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![
                                                sym("and"),
                                                vec![sym("!="), sym("p_ov"), 0],
                                                vec![
                                                    sym("=="),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p_ov")], 0]],
                                                    48
                                                ],
                                                vec![
                                                    sym("=="),
                                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p_ov")], 1]],
                                                    0
                                                ]
                                            ],
                                            1,
                                            0
                                        ]
                                    ],
                                    vec![
                                        sym("hw"),
                                        sym("i64"),
                                        vec![sym("if"), vec![sym("=="), sym("dis"), 0], vec![sym("call-ext-raw"), "getauxval", 0, 16], 0]
                                    ]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("f"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("=="), sym("dis"), 0],
                                            vec![sym("!="), vec![sym("and"), sym("hw"), 128], 0]
                                        ],
                                        1,
                                        2
                                    ]
                                ],
                                vec![sym("store-rel"), sym("i64"), sym("p"), 0, sym("f")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("f"), 1], 0],
                            vec![
                                sym("tailcall"),
                                "rt_crc32c_hw",
                                vec![sym("and"), sym("seed"), 4294967295],
                                sym("base"),
                                sym("len")
                            ]
                        ],
                        vec![sym("tailcall"), "rt_crc32c_sw", sym("seed"), sym("base"), sym("len")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("f"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sse42"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("f"), 3], 0],
                            vec![sym("set!"), sym("f"), vec![sym("call"), "rt_crc32c_hw", 0, 0, -1]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("f"), 1], 0],
                            vec![
                                sym("tailcall"),
                                "rt_crc32c_hw",
                                vec![sym("and"), sym("seed"), 4294967295],
                                sym("base"),
                                sym("len")
                            ]
                        ],
                        vec![sym("tailcall"), "rt_crc32c_sw", sym("seed"), sym("base"), sym("len")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_crc32c_u8_vec",
            vec![
                vec![sym("seed_v"), sym("val")],
                vec![sym("buf_v"), sym("val")],
                vec![sym("off_v"), sym("val")],
                vec![sym("len_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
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
                        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("seed_v")], 7], 0],
                        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("off_v")], 7], 0],
                        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("len_v")], 7], 0]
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
                            vec![sym("seed"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("seed_v")], 3]],
                            vec![sym("off"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("off_v")], 3]],
                            vec![sym("blen"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("len_v")], 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("<"), sym("off"), 0],
                                vec![sym("<"), sym("blen"), 0],
                                vec![sym("u>"), vec![sym("+"), sym("off"), sym("blen")], sym("vlen")]
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("base"), sym("i64"), vec![sym("+"), vec![sym("-"), sym("bw"), 5], 16, sym("off")]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("blen"), 0],
                                vec![
                                    sym("ret"),
                                    vec![sym("fix-word"), vec![sym("shl"), vec![sym("and"), sym("seed"), 4294967295], 3]]
                                ]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("crc"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_crc32c_raw", sym("seed"), sym("base"), sym("blen")]
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("crc"), 3]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_crc32c_str",
            vec![
                vec![sym("seed_v"), sym("val")],
                vec![sym("s_v"), sym("val")],
                vec![sym("off_v"), sym("val")],
                vec![sym("len_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("sw"), sym("i64"), vec![sym("val->i64"), sym("s_v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("sw"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("seed_v")], 7], 0],
                        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("off_v")], 7], 0],
                        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("len_v")], 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("sw"), 2]]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 8]],
                        vec![sym("seed"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("seed_v")], 3]],
                        vec![sym("off"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("off_v")], 3]],
                        vec![sym("blen"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("len_v")], 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("off"), 0],
                            vec![sym("<"), sym("blen"), 0],
                            vec![sym("u>"), vec![sym("+"), sym("off"), sym("blen")], sym("slen")]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("base"), sym("i64"), vec![sym("+"), vec![sym("-"), sym("sw"), 2], 16, sym("off")]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("blen"), 0],
                            vec![
                                sym("ret"),
                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("and"), sym("seed"), 4294967295], 3]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("crc"),
                                    sym("i64"),
                                    vec![sym("call"), "rt_crc32c_raw", sym("seed"), sym("base"), sym("blen")]
                                ]
                            ],
                            vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("crc"), 3]]]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Fold 8 reflected IEEE 802.3 CRC-32 (polynomial 0xEDB88320) shift steps into c, for build-time tables.
pub fn xa_air_rt_w1f_crc_ieee_steps(c: Val, k: Val) -> Val {
    if (k >= 8) {
        c
    } else {
        xa_air_rt_w1f_crc_ieee_steps((if ((c & 1) == 1) { ((c >> 1) ^ 3988292384) } else { (c >> 1) }), al_wrap((k + 1)))
    }
}

/// Build the 256-entry base IEEE CRC-32 table T0 (byte -> CRC) as a list, accumulating in reverse.
pub fn xa_air_rt_w1f_crc_ieee_t0(i: Val, acc: Val) -> Val {
    if (i >= 256) {
        reverse(acc)
    } else {
        xa_air_rt_w1f_crc_ieee_t0(al_wrap((i + 1)), cons(xa_air_rt_w1f_crc_ieee_steps(i, 0), acc))
    }
}

/// Return the compact 1 KiB IEEE CRC-32 table T0 (256 LE u32s) for wasm32 so web/WASI bundles stay lean.
pub fn xa_air_rt_w1f_crc_ieee_t0_bytes() -> Val {
    reverse(xa_air_rt_w1f_crc_le_bytes(xa_air_rt_w1f_crc_ieee_t0(0, None), None))
}

/// Return the 8 KiB slicing-by-8 IEEE CRC-32 table (T0..T7, 256 LE u32 each) for the native portable fallback.
pub fn xa_air_rt_w1f_crc_ieee_s8_bytes() -> Val {
    let t0 = xa_air_rt_w1f_crc_ieee_t0(0, None);
    let t0v = apply(vec, t0);
    let t1 = xa_air_rt_w1f_crc_next(t0, t0v, None);
    let t2 = xa_air_rt_w1f_crc_next(t1, t0v, None);
    let t3 = xa_air_rt_w1f_crc_next(t2, t0v, None);
    let t4 = xa_air_rt_w1f_crc_next(t3, t0v, None);
    let t5 = xa_air_rt_w1f_crc_next(t4, t0v, None);
    let t6 = xa_air_rt_w1f_crc_next(t5, t0v, None);
    let t7 = xa_air_rt_w1f_crc_next(t6, t0v, None);
    let __th_1 = None;
    let __th_2 = xa_air_rt_w1f_crc_le_bytes(t0, __th_1);
    let __th_3 = xa_air_rt_w1f_crc_le_bytes(t1, __th_2);
    let __th_4 = xa_air_rt_w1f_crc_le_bytes(t2, __th_3);
    let __th_5 = xa_air_rt_w1f_crc_le_bytes(t3, __th_4);
    let __th_6 = xa_air_rt_w1f_crc_le_bytes(t4, __th_5);
    let __th_7 = xa_air_rt_w1f_crc_le_bytes(t5, __th_6);
    let __th_8 = xa_air_rt_w1f_crc_le_bytes(t6, __th_7);
    let __th_9 = xa_air_rt_w1f_crc_le_bytes(t7, __th_8);
    reverse(__th_9)
}

/// Media hardware probe/flags stubs and IEEE CRC-32 software kernel.
// local
fn xa_air_rt_w1f_media_hw_routines() -> Val {
    vec![vec![
        sym("routine"),
        "rt_media_hw_probe",
        vec![vec![sym("envp"), sym("i64")]],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
        vec![sym("ret"), 1]
    ], vec![
        sym("routine"),
        "rt_crc32_ieee_hw",
        vec![
            vec![sym("seed"), sym("i64")],
            vec![sym("base"), sym("i64")],
            vec![sym("len"), sym("i64")],
            vec![sym("mode"), sym("i64")]
        ],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
        vec![sym("ret"), 0]
    ], vec![
        sym("routine"),
        "rt_adler32_hw",
        vec![
            vec![sym("state"), sym("i64")],
            vec![sym("base"), sym("i64")],
            vec![sym("len"), sym("i64")],
            vec![sym("mode"), sym("i64")]
        ],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
        vec![sym("ret"), 0]
    ], vec![sym("routine"), "rt_w1f_media_hw_flags", None, sym("->"), vec![sym("i64")], vec![sym("attrs"), sym("noguard")], vec![
        sym("impl"),
        vec![sym("wasm32"), vec![sym("ret"), vec![sym("call"), "rt_media_hw_probe", 0]]],
        vec![sym("windows"), vec![sym("ret"), 1]],
        vec![sym("freestanding"), vec![sym("ret"), 1]],
        vec![
            sym("apple"),
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_media_hw_flags"]]],
                    vec![sym("f"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("p"), 0]]
                ],
                vec![sym("if"), vec![sym("!="), sym("f"), 0], vec![sym("ret"), sym("f")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("p_no"),
                            sym("i64"),
                            vec![
                                sym("call-ext-raw"),
                                "getenv",
                                0,
                                vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1f_no_hw_media"]], 14]
                            ]
                        ],
                        vec![
                            sym("dis"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("p_no"), 0],
                                    vec![
                                        sym("=="),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p_no")], 0]],
                                        49
                                    ],
                                    vec![
                                        sym("=="),
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p_no")], 1]],
                                        0
                                    ]
                                ],
                                1,
                                0
                            ]
                        ],
                        vec![
                            sym("v"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("dis"), 1],
                                1,
                                vec![sym("if"), vec![sym("=="), vec![sym("arch-id")], 1], 7, 1]
                            ]
                        ]
                    ],
                    vec![sym("store-rel"), sym("i64"), sym("p"), 0, sym("v")],
                    vec![sym("ret"), sym("v")]
                ]
            ]
        ],
        vec![
            sym("static"),
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_media_hw_flags"]]],
                    vec![sym("f"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("p"), 0]]
                ],
                vec![sym("if"), vec![sym("!="), sym("f"), 0], vec![sym("ret"), sym("f")]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("v"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_media_hw_probe",
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_envp"]], 0]
                            ]
                        ]
                    ],
                    vec![sym("store-rel"), sym("i64"), sym("p"), 0, sym("v")],
                    vec![sym("ret"), sym("v")]
                ]
            ]
        ],
        vec![
            sym("aarch64"),
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_media_hw_flags"]]],
                    vec![sym("f"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("p"), 0]]
                ],
                vec![sym("if"), vec![sym("!="), sym("f"), 0], vec![sym("ret"), sym("f")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("envp"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_envp"]], 0]
                        ],
                        vec![sym("v"), sym("i64"), 1]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("envp"), 0],
                        vec![sym("set!"), sym("v"), vec![sym("call"), "rt_media_hw_probe", sym("envp")]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("p_no"),
                                    sym("i64"),
                                    vec![
                                        sym("call-ext-raw"),
                                        "getenv",
                                        0,
                                        vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1f_no_hw_media"]], 14]
                                    ]
                                ],
                                vec![
                                    sym("dis"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("and"),
                                            vec![sym("!="), sym("p_no"), 0],
                                            vec![
                                                sym("=="),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p_no")], 0]],
                                                49
                                            ],
                                            vec![
                                                sym("=="),
                                                vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p_no")], 1]],
                                                0
                                            ]
                                        ],
                                        1,
                                        0
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("dis"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("hw"), sym("i64"), vec![sym("call-ext-raw"), "getauxval", 0, 16]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("=="), sym("hw"), 0], vec![sym("!="), vec![sym("and"), sym("hw"), 2], 0]],
                                        vec![
                                            sym("set!"),
                                            sym("v"),
                                            vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("hw"), 16], 0], 7, 5]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("store-rel"), sym("i64"), sym("p"), 0, sym("v")],
                    vec![sym("ret"), sym("v")]
                ]
            ]
        ],
        vec![
            sym("portable"),
            vec![
                sym("let*"),
                vec![
                    vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_media_hw_flags"]]],
                    vec![sym("f"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("p"), 0]]
                ],
                vec![sym("if"), vec![sym("!="), sym("f"), 0], vec![sym("ret"), sym("f")]],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("envp"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_cli_envp"]], 0]
                        ],
                        vec![sym("v"), sym("i64"), 1]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("envp"), 0],
                        vec![sym("set!"), sym("v"), vec![sym("call"), "rt_media_hw_probe", sym("envp")]],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("p_no"),
                                    sym("i64"),
                                    vec![
                                        sym("call-ext-raw"),
                                        "getenv",
                                        0,
                                        vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1f_no_hw_media"]], 14]
                                    ]
                                ],
                                vec![
                                    sym("c0"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("p_no"), 0],
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p_no")], 0]],
                                        0
                                    ]
                                ],
                                vec![
                                    sym("c1"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym(">="), sym("c0"), 49], vec![sym("<="), sym("c0"), 51]],
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p_no")], 1]],
                                        1
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("=="), sym("c0"), 49], vec![sym("=="), sym("c1"), 0]],
                                vec![sym("set!"), sym("v"), 1],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("hw"), sym("i64"), vec![sym("call"), "rt_media_hw_probe", 0]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym("=="), sym("c0"), 50], vec![sym("=="), sym("c1"), 0]],
                                        vec![sym("set!"), sym("v"), vec![sym("and"), sym("hw"), -21]],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym("=="), sym("c0"), 51], vec![sym("=="), sym("c1"), 0]],
                                            vec![sym("set!"), sym("v"), vec![sym("and"), sym("hw"), -17]],
                                            vec![sym("set!"), sym("v"), sym("hw")]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("store-rel"), sym("i64"), sym("p"), 0, sym("v")],
                    vec![sym("ret"), sym("v")]
                ]
            ]
        ]
    ]], vec![sym("routine"), "rt_crc32_ieee_sw", vec![vec![sym("seed"), sym("i64")], vec![sym("base"), sym("i64")], vec![sym("len"), sym("i64")]], sym("->"), vec![sym("i64")], vec![sym("attrs"), sym("noguard")], vec![sym("impl"), vec![
        sym("wasm32"),
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("crc"),
                    sym("i64"),
                    vec![sym("xor"), vec![sym("and"), sym("seed"), 4294967295], 4294967295]
                ],
                vec![sym("tab"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1f_crc32_ieee_t0"]]],
                vec![sym("p"), sym("i64"), sym("base")],
                vec![sym("end"), sym("i64"), vec![sym("+"), sym("base"), sym("len")]],
                vec![sym("lim4"), sym("i64"), vec![sym("-"), sym("end"), 3]]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("p"), sym("lim4")],
                vec![
                    sym("set!"),
                    sym("crc"),
                    vec![
                        sym("xor"),
                        sym("crc"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("p")], 0]]
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("crc"),
                    vec![
                        sym("xor"),
                        vec![sym("shr"), sym("crc"), 8],
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("tab")],
                                vec![sym("shl"), vec![sym("and"), sym("crc"), 255], 2]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("crc"),
                    vec![
                        sym("xor"),
                        vec![sym("shr"), sym("crc"), 8],
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("tab")],
                                vec![sym("shl"), vec![sym("and"), sym("crc"), 255], 2]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("crc"),
                    vec![
                        sym("xor"),
                        vec![sym("shr"), sym("crc"), 8],
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("tab")],
                                vec![sym("shl"), vec![sym("and"), sym("crc"), 255], 2]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("crc"),
                    vec![
                        sym("xor"),
                        vec![sym("shr"), sym("crc"), 8],
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("tab")],
                                vec![sym("shl"), vec![sym("and"), sym("crc"), 255], 2]
                            ]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 4]]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("p"), sym("end")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("b"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p")], 0]]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("crc"),
                        vec![
                            sym("xor"),
                            vec![sym("shr"), sym("crc"), 8],
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![
                                    sym("load"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("tab")],
                                    vec![sym("shl"), vec![sym("and"), vec![sym("xor"), sym("crc"), sym("b")], 255], 2]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 1]]
                ]
            ],
            vec![sym("ret"), vec![sym("xor"), vec![sym("and"), sym("crc"), 4294967295], 4294967295]]
        ]
    ], vec![sym("portable"), vec![
        sym("let*"),
        vec![
            vec![
                sym("crc"),
                sym("i64"),
                vec![sym("xor"), vec![sym("and"), sym("seed"), 4294967295], 4294967295]
            ],
            vec![sym("tbase"), sym("i64"), vec![sym("val->i64"), vec![sym("data"), "rt_d_w1f_crc32_ieee_s8"]]],
            vec![sym("p"), sym("i64"), sym("base")],
            vec![sym("end"), sym("i64"), vec![sym("+"), sym("base"), sym("len")]],
            vec![sym("lim8"), sym("i64"), vec![sym("-"), sym("end"), 7]]
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("p"), sym("lim8")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("p")], 0]],
                    vec![sym("lo"), sym("i64"), vec![sym("xor"), sym("crc"), vec![sym("and"), sym("w"), 4294967295]]],
                    vec![sym("hi"), sym("i64"), vec![sym("shr"), sym("w"), 32]],
                    vec![
                        sym("c7"),
                        sym("i64"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i32"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("+"), sym("tbase"), vec![sym("shl"), vec![sym("and"), sym("lo"), 255], 2]]
                                ],
                                7168
                            ]
                        ]
                    ],
                    vec![
                        sym("c6"),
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
                                        sym("tbase"),
                                        vec![sym("shl"), vec![sym("and"), vec![sym("shr"), sym("lo"), 8], 255], 2]
                                    ]
                                ],
                                6144
                            ]
                        ]
                    ],
                    vec![
                        sym("c5"),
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
                                        sym("tbase"),
                                        vec![sym("shl"), vec![sym("and"), vec![sym("shr"), sym("lo"), 16], 255], 2]
                                    ]
                                ],
                                5120
                            ]
                        ]
                    ],
                    vec![
                        sym("c4"),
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
                                        sym("tbase"),
                                        vec![sym("shl"), vec![sym("and"), vec![sym("shr"), sym("lo"), 24], 255], 2]
                                    ]
                                ],
                                4096
                            ]
                        ]
                    ],
                    vec![
                        sym("c3"),
                        sym("i64"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i32"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("+"), sym("tbase"), vec![sym("shl"), vec![sym("and"), sym("hi"), 255], 2]]
                                ],
                                3072
                            ]
                        ]
                    ],
                    vec![
                        sym("c2"),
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
                                        sym("tbase"),
                                        vec![sym("shl"), vec![sym("and"), vec![sym("shr"), sym("hi"), 8], 255], 2]
                                    ]
                                ],
                                2048
                            ]
                        ]
                    ],
                    vec![
                        sym("c1"),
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
                                        sym("tbase"),
                                        vec![sym("shl"), vec![sym("and"), vec![sym("shr"), sym("hi"), 16], 255], 2]
                                    ]
                                ],
                                1024
                            ]
                        ]
                    ],
                    vec![
                        sym("c0"),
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
                                        sym("tbase"),
                                        vec![sym("shl"), vec![sym("and"), vec![sym("shr"), sym("hi"), 24], 255], 2]
                                    ]
                                ],
                                0
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("crc"),
                    vec![
                        sym("xor"),
                        vec![sym("xor"), vec![sym("xor"), sym("c7"), sym("c6")], vec![sym("xor"), sym("c5"), sym("c4")]],
                        vec![sym("xor"), vec![sym("xor"), sym("c3"), sym("c2")], vec![sym("xor"), sym("c1"), sym("c0")]]
                    ]
                ],
                vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 8]]
            ]
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("p"), sym("end")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("b"),
                        sym("i64"),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p")], 0]]
                    ]
                ],
                vec![
                    sym("set!"),
                    sym("crc"),
                    vec![
                        sym("xor"),
                        vec![sym("shr"), sym("crc"), 8],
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
                                        sym("tbase"),
                                        vec![sym("shl"), vec![sym("and"), vec![sym("xor"), sym("crc"), sym("b")], 255], 2]
                                    ]
                                ],
                                0
                            ]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 1]]
            ]
        ],
        vec![sym("ret"), vec![sym("xor"), vec![sym("and"), sym("crc"), 4294967295], 4294967295]]
    ]]]]]
}

/// IEEE CRC-32 dispatch/entry routines and Adler-32 software kernel.
// local
fn xa_air_rt_w1f_crc32_ieee_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_crc32_ieee_raw_slow",
            vec![
                vec![sym("seed"), sym("i64")],
                vec![sym("base"), sym("i64")],
                vec![sym("len"), sym("i64")],
                vec![sym("f"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noinline")],
            vec![
                sym("if"),
                vec![sym("=="), sym("f"), 0],
                vec![sym("set!"), sym("f"), vec![sym("call"), "rt_w1f_media_hw_flags"]]
            ],
            vec![
                sym("if"),
                vec![sym("=="), vec![sym("and"), sym("f"), 10], 10],
                vec![
                    sym("tailcall"),
                    "rt_crc32_ieee_hw",
                    vec![sym("and"), sym("seed"), 4294967295],
                    sym("base"),
                    sym("len"),
                    sym("f")
                ]
            ],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("f"), 2], 0],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("n16"), sym("i64"), vec![sym("and"), sym("len"), -16]],
                        vec![
                            sym("crc"),
                            sym("i64"),
                            vec![
                                sym("call"),
                                "rt_crc32_ieee_hw",
                                vec![sym("and"), sym("seed"), 4294967295],
                                sym("base"),
                                sym("n16"),
                                sym("f")
                            ]
                        ],
                        vec![sym("rem"), sym("i64"), vec![sym("-"), sym("len"), sym("n16")]]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("rem"), 0], vec![sym("ret"), sym("crc")]],
                    vec![
                        sym("tailcall"),
                        "rt_crc32_ieee_sw",
                        sym("crc"),
                        vec![sym("+"), sym("base"), sym("n16")],
                        sym("rem")
                    ]
                ]
            ],
            vec![sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]
        ],
        vec![
            sym("routine"),
            "rt_crc32_ieee_raw",
            vec![vec![sym("seed"), sym("i64")], vec![sym("base"), sym("i64")], vec![sym("len"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![sym("wasm32"), vec![sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]],
                vec![
                    sym("windows"),
                    vec![sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("len"), 16],
                        vec![sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("f"),
                                sym("i64"),
                                vec![
                                    sym("load-acq"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_media_hw_flags"]],
                                    0
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("f"), 10], 10],
                            vec![
                                sym("tailcall"),
                                "rt_crc32_ieee_hw",
                                vec![sym("and"), sym("seed"), 4294967295],
                                sym("base"),
                                sym("len"),
                                sym("f")
                            ]
                        ],
                        vec![sym("tailcall"), "rt_crc32_ieee_raw_slow", sym("seed"), sym("base"), sym("len"), sym("f")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1f_crc32_ieee_sb",
            vec![vec![sym("seed"), sym("i64")], vec![sym("base"), sym("i64")], vec![sym("blen"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noinline")],
            vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("blen"), 6]]],
            vec![
                sym("ret"),
                vec![
                    sym("fix-word"),
                    vec![sym("shl"), vec![sym("call"), "rt_crc32_ieee_raw", sym("seed"), sym("base"), sym("blen")], 3]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_crc32_ieee_u8_vec",
            vec![
                vec![sym("seed_v"), sym("val")],
                vec![sym("buf_v"), sym("val")],
                vec![sym("off_v"), sym("val")],
                vec![sym("len_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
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
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![
                                sym("and"),
                                vec![
                                    sym("or"),
                                    vec![sym("or"), vec![sym("val->i64"), sym("seed_v")], vec![sym("val->i64"), sym("off_v")]],
                                    vec![sym("val->i64"), sym("len_v")]
                                ],
                                7
                            ],
                            0
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("vlen"), sym("i64"), vec![sym("load"), sym("i64"), sym("vp"), 8]],
                            vec![sym("seed"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("seed_v")], 3]],
                            vec![sym("off"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("off_v")], 3]],
                            vec![sym("blen"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("len_v")], 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("<"), vec![sym("or"), sym("off"), sym("blen")], 0],
                                vec![sym("u>"), vec![sym("+"), sym("off"), sym("blen")], sym("vlen")]
                            ],
                            vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("blen"), 0],
                            vec![
                                sym("ret"),
                                vec![sym("fix-word"), vec![sym("shl"), vec![sym("and"), sym("seed"), 4294967295], 3]]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("base"), sym("i64"), vec![sym("+"), vec![sym("-"), sym("bw"), 5], 16, sym("off")]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("tailcall"), "rt_w1f_crc32_ieee_sb", sym("seed"), sym("base"), sym("blen")]
                            ],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("fix-word"),
                                    vec![sym("shl"), vec![sym("call"), "rt_crc32_ieee_raw", sym("seed"), sym("base"), sym("blen")], 3]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_crc32_ieee_str",
            vec![
                vec![sym("seed_v"), sym("val")],
                vec![sym("s_v"), sym("val")],
                vec![sym("off_v"), sym("val")],
                vec![sym("len_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("sw"), sym("i64"), vec![sym("val->i64"), sym("s_v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("sw"), 7], 2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_str"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![
                            sym("and"),
                            vec![
                                sym("or"),
                                vec![sym("or"), vec![sym("val->i64"), sym("seed_v")], vec![sym("val->i64"), sym("off_v")]],
                                vec![sym("val->i64"), sym("len_v")]
                            ],
                            7
                        ],
                        0
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("-"), sym("sw"), 2]]],
                        vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 8]],
                        vec![sym("seed"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("seed_v")], 3]],
                        vec![sym("off"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("off_v")], 3]],
                        vec![sym("blen"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("len_v")], 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), vec![sym("or"), sym("off"), sym("blen")], 0],
                            vec![sym("u>"), vec![sym("+"), sym("off"), sym("blen")], sym("slen")]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("blen"), 0],
                        vec![
                            sym("ret"),
                            vec![sym("fix-word"), vec![sym("shl"), vec![sym("and"), sym("seed"), 4294967295], 3]]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("base"), sym("i64"), vec![sym("+"), vec![sym("-"), sym("sw"), 2], 16, sym("off")]]],
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                            vec![sym("tailcall"), "rt_w1f_crc32_ieee_sb", sym("seed"), sym("base"), sym("blen")]
                        ],
                        vec![
                            sym("ret"),
                            vec![
                                sym("fix-word"),
                                vec![sym("shl"), vec![sym("call"), "rt_crc32_ieee_raw", sym("seed"), sym("base"), sym("blen")], 3]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_adler32_sw",
            vec![vec![sym("state"), sym("i64")], vec![sym("base"), sym("i64")], vec![sym("len"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("a"), sym("i64"), vec![sym("and"), sym("state"), 65535]],
                    vec![sym("b"), sym("i64"), vec![sym("shr"), sym("state"), 16]],
                    vec![sym("p"), sym("i64"), sym("base")],
                    vec![sym("rem"), sym("i64"), sym("len")]
                ],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("rem"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("k"), sym("i64"), vec![sym("if"), vec![sym("<"), sym("rem"), 5552], sym("rem"), 5552]]],
                        vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), sym("k")]],
                        vec![
                            sym("while"),
                            vec![sym(">="), sym("k"), 16],
                            vec![
                                sym("let"),
                                vec![vec![sym("q"), sym("ptr"), vec![sym("i64->ptr"), sym("p")]]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 0]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 1]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 2]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 3]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 4]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 5]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 6]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 7]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 8]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 9]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 10]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 11]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 12]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 13]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 14]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                                vec![
                                    sym("set!"),
                                    sym("a"),
                                    vec![sym("+"), sym("a"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("q"), 15]]]
                                ],
                                vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]]
                            ],
                            vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 16]],
                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 16]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym(">"), sym("k"), 0],
                            vec![
                                sym("set!"),
                                sym("a"),
                                vec![
                                    sym("+"),
                                    sym("a"),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("p")], 0]]
                                ]
                            ],
                            vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), sym("a")]],
                            vec![sym("set!"), sym("p"), vec![sym("+"), sym("p"), 1]],
                            vec![sym("set!"), sym("k"), vec![sym("-"), sym("k"), 1]]
                        ],
                        vec![sym("set!"), sym("a"), vec![sym("urem"), sym("a"), 65521]],
                        vec![sym("set!"), sym("b"), vec![sym("urem"), sym("b"), 65521]]
                    ]
                ],
                vec![sym("ret"), vec![sym("or"), vec![sym("shl"), sym("b"), 16], sym("a")]]
            ]
        ]
    ]
}

/// Adler-32 raw, update, and combine routines.
// local
fn xa_air_rt_w1f_adler32_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_adler32_raw",
            vec![vec![sym("state"), sym("i64")], vec![sym("base"), sym("i64")], vec![sym("len"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![sym("wasm32"), vec![sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]],
                vec![sym("windows"), vec![sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("len"), 16],
                        vec![sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("f"), sym("i64"), vec![sym("call"), "rt_w1f_media_hw_flags"]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("f"), 4], 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("n16"), sym("i64"), vec![sym("and"), sym("len"), -16]],
                                    vec![
                                        sym("st"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_adler32_hw", sym("state"), sym("base"), sym("n16"), 1]
                                    ],
                                    vec![sym("rem"), sym("i64"), vec![sym("-"), sym("len"), sym("n16")]]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("rem"), 0], vec![sym("ret"), sym("st")]],
                                vec![
                                    sym("tailcall"),
                                    "rt_adler32_sw",
                                    sym("st"),
                                    vec![sym("+"), sym("base"), sym("n16")],
                                    sym("rem")
                                ]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("len"), 16],
                        vec![sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("f"), sym("i64"), vec![sym("call"), "rt_w1f_media_hw_flags"]]],
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), vec![sym("and"), sym("f"), 4], 0], vec![sym(">="), sym("len"), 32]],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("n32"), sym("i64"), vec![sym("and"), sym("len"), -32]],
                                    vec![
                                        sym("st"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_adler32_hw", sym("state"), sym("base"), sym("n32"), 2]
                                    ],
                                    vec![sym("rem"), sym("i64"), vec![sym("-"), sym("len"), sym("n32")]]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("rem"), 0], vec![sym("ret"), sym("st")]],
                                vec![
                                    sym("tailcall"),
                                    "rt_adler32_sw",
                                    sym("st"),
                                    vec![sym("+"), sym("base"), sym("n32")],
                                    sym("rem")
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("f"), 8], 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("n16"), sym("i64"), vec![sym("and"), sym("len"), -16]],
                                    vec![
                                        sym("st"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_adler32_hw", sym("state"), sym("base"), sym("n16"), 1]
                                    ],
                                    vec![sym("rem"), sym("i64"), vec![sym("-"), sym("len"), sym("n16")]]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("rem"), 0], vec![sym("ret"), sym("st")]],
                                vec![
                                    sym("tailcall"),
                                    "rt_adler32_sw",
                                    sym("st"),
                                    vec![sym("+"), sym("base"), sym("n16")],
                                    sym("rem")
                                ]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_adler32_update",
            vec![
                vec![sym("adler_v"), sym("val")],
                vec![sym("s_v"), sym("val")],
                vec![sym("off_v"), sym("val")],
                vec![sym("len_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("sw"), sym("i64"), vec![sym("val->i64"), sym("s_v")]],
                    vec![sym("tg"), sym("i64"), vec![sym("and"), sym("sw"), 7]],
                    vec![sym("slen"), sym("i64"), 0],
                    vec![sym("poff"), sym("i64"), 14]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tg"), 2],
                    vec![
                        sym("set!"),
                        sym("slen"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("sw"), 2]], 8]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("tg"), 5],
                            vec![
                                sym("=="),
                                vec![
                                    sym("and"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("sw"), 5]], 0],
                                    248
                                ],
                                248
                            ]
                        ],
                        vec![
                            sym("progn"),
                            vec![
                                sym("set!"),
                                sym("slen"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("-"), sym("sw"), 5]], 8]
                            ],
                            vec![sym("set!"), sym("poff"), 11]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_err_type"], vec![sym("ret"), vec![None]]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("adler_v")], 7], 0],
                        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("off_v")], 7], 0],
                        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("len_v")], 7], 0]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("state"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("adler_v")], 3]],
                        vec![sym("off"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("off_v")], 3]],
                        vec![sym("blen"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("len_v")], 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>"), sym("state"), 4294967295],
                            vec![sym(">="), vec![sym("and"), sym("state"), 65535], 65521],
                            vec![sym(">="), vec![sym("shr"), sym("state"), 16], 65521]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1f_bad_adler_state"]],
                            vec![sym("ret"), vec![None]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("off"), 0],
                            vec![sym("<"), sym("blen"), 0],
                            vec![sym("u>"), vec![sym("+"), sym("off"), sym("blen")], sym("slen")]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_prim_oob"], vec![sym("ret"), vec![None]]]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("blen"), 0], vec![sym("ret"), sym("adler_v")]],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("blen"), 6]]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("base"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("s_v")], sym("poff")], sym("off")]
                            ],
                            vec![
                                sym("res"),
                                sym("i64"),
                                vec![sym("call"), "rt_adler32_raw", sym("state"), sym("base"), sym("blen")]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("fix-word"), vec![sym("shl"), sym("res"), 3]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_adler32_combine",
            vec![vec![sym("a1_v"), sym("val")], vec![sym("a2_v"), sym("val")], vec![sym("len2_v"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("a1_v")], 7], 0],
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("a2_v")], 7], 0],
                    vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("len2_v")], 7], 0]
                ],
                vec![sym("progn"), vec![sym("call-void"), "rt_err_not_num"], vec![sym("ret"), vec![None]]]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("s1"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("a1_v")], 3]],
                    vec![sym("s2"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("a2_v")], 3]],
                    vec![sym("len2"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("len2_v")], 3]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("u>"), sym("s1"), 4294967295],
                        vec![sym(">="), vec![sym("and"), sym("s1"), 65535], 65521],
                        vec![sym(">="), vec![sym("shr"), sym("s1"), 16], 65521],
                        vec![sym("u>"), sym("s2"), 4294967295],
                        vec![sym(">="), vec![sym("and"), sym("s2"), 65535], 65521],
                        vec![sym(">="), vec![sym("shr"), sym("s2"), 16], 65521]
                    ],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1f_bad_adler_state"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("len2"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_fatal_str", vec![sym("data"), "rt_d_w1f_bad_adler_len"]],
                        vec![sym("ret"), vec![None]]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("rem"), sym("i64"), vec![sym("urem"), sym("len2"), 65521]],
                        vec![sym("a1"), sym("i64"), vec![sym("and"), sym("s1"), 65535]],
                        vec![sym("sum2"), sym("i64"), vec![sym("urem"), vec![sym("*"), sym("rem"), sym("a1")], 65521]],
                        vec![
                            sym("sum1"),
                            sym("i64"),
                            vec![sym("+"), vec![sym("+"), sym("a1"), vec![sym("and"), sym("s2"), 65535]], 65520]
                        ]
                    ],
                    vec![
                        sym("set!"),
                        sym("sum2"),
                        vec![
                            sym("-"),
                            vec![
                                sym("+"),
                                vec![
                                    sym("+"),
                                    vec![sym("+"), sym("sum2"), vec![sym("shr"), sym("s1"), 16]],
                                    vec![sym("shr"), sym("s2"), 16]
                                ],
                                65521
                            ],
                            sym("rem")
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("sum1"), 131042],
                        vec![sym("set!"), sym("sum1"), vec![sym("-"), sym("sum1"), 131042]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("sum1"), 65521],
                        vec![sym("set!"), sym("sum1"), vec![sym("-"), sym("sum1"), 65521]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("sum2"), 131042],
                        vec![sym("set!"), sym("sum2"), vec![sym("-"), sym("sum2"), 131042]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("sum2"), 65521],
                        vec![sym("set!"), sym("sum2"), vec![sym("-"), sym("sum2"), 65521]]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("fix-word"),
                            vec![sym("shl"), vec![sym("or"), vec![sym("shl"), sym("sum2"), 16], sym("sum1")], 3]
                        ]
                    ]
                ]
            ]
        ]
    ]
}

/// Little-endian u16/u32/u56 load and store routines for u8-vec.
// local
fn xa_air_rt_w1f_u8_word_routines() -> Val {
    xa_append_fast(xa_air_rt_sub_rows(
        vec![
            sym("routine"),
            sym("__nm__"),
            vec![vec![sym("v"), sym("val")], vec![sym("off"), sym("val")]],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], -5], 248],
                        248
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("off")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("wo"), 7], 0],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("o"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                            vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("u>"), sym("o"), sym("n")],
                                vec![sym("u>"), sym("__w__"), vec![sym("-"), sym("n"), sym("o")]]
                            ],
                            vec![sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        sym("__body__")
                    ]
                ]
            ]
        ],
        vec![sym("__nm__"), sym("__w__"), sym("__body__")],
        vec![
            vec![
                sym("routine"),
                "rt_b_u8_vec_u16_at",
                2,
                vec![
                    sym("ret"),
                    vec![
                        sym("fix-word"),
                        vec![
                            sym("shl"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), sym("o")]], 11]
                            ],
                            3
                        ]
                    ]
                ]
            ],
            vec![
                sym("routine"),
                "rt_b_u8_vec_u32_at",
                4,
                vec![
                    sym("ret"),
                    vec![
                        sym("fix-word"),
                        vec![
                            sym("shl"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), sym("o")]], 11]
                            ],
                            3
                        ]
                    ]
                ]
            ],
            vec![
                sym("routine"),
                "rt_b_u8_vec_u56_at",
                7,
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("p"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("w"), sym("o")]]],
                        vec![
                            sym("lo"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i32"), sym("p"), 11]]
                        ],
                        vec![
                            sym("mid"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("p"), 15]]
                        ],
                        vec![
                            sym("hi"),
                            sym("i64"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("p"), 17]]
                        ]
                    ],
                    vec![
                        sym("ret"),
                        vec![
                            sym("fix-word"),
                            vec![
                                sym("shl"),
                                vec![
                                    sym("or"),
                                    vec![sym("or"), sym("lo"), vec![sym("shl"), sym("mid"), 32]],
                                    vec![sym("shl"), sym("hi"), 48]
                                ],
                                3
                            ]
                        ]
                    ]
                ]
            ]
        ],
        None
    ), cons(
        vec![
            sym("routine"),
            "rt_w1f_u8_set_word",
            vec![
                vec![sym("v"), sym("val")],
                vec![sym("off"), sym("val")],
                vec![sym("val_v"), sym("val")],
                vec![sym("width"), sym("i64")],
                vec![sym("affine"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("w"), sym("i64"), vec![sym("val->i64"), sym("v")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("w"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], -5], 248],
                        248
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("off")]]],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), sym("wo"), 7], 0],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("o"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                            vec![sym("n"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w")], 3]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("u>"), sym("o"), sym("n")],
                                vec![sym("u>"), sym("width"), vec![sym("-"), sym("n"), sym("o")]]
                            ],
                            vec![sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("wv"), sym("i64"), vec![sym("val->i64"), sym("val_v")]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("and"), sym("wv"), 7], 0],
                                vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                            ],
                            vec![
                                sym("let"),
                                vec![
                                    vec![sym("raw"), sym("i64"), vec![sym("sar"), sym("wv"), 3]],
                                    vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]],
                                    vec![sym("obj"), sym("i64"), 0]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("affine"), 0],
                                        vec![sym("!="), sym("sb"), 2],
                                        vec![
                                            sym("=="),
                                            vec![sym("call"), "rt_w1d_vec_writable", vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                                            1
                                        ]
                                    ],
                                    vec![sym("set!"), sym("obj"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("total"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("n"), 23], -8]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("sb"), 2],
                                            vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("total"), 6]]]
                                        ],
                                        vec![sym("set!"), sym("obj"), vec![sym("call"), "rt_alloc", sym("total")]],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("src"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("v")], 5]]],
                                            vec![
                                                sym("memcpy"),
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 8]],
                                                vec![sym("i64->ptr"), vec![sym("+"), sym("src"), 8]],
                                                vec![sym("-"), sym("total"), 8]
                                            ],
                                            vec![
                                                sym("store"),
                                                sym("i64"),
                                                vec![sym("i64->ptr"), sym("obj")],
                                                0,
                                                vec![sym("or"), vec![sym("shl"), sym("total"), 8], 248]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("dp"),
                                            sym("ptr"),
                                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("obj"), 16], sym("o")]]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("width"), 2],
                                        vec![sym("store"), sym("i16"), sym("dp"), 0, vec![sym("trunc"), sym("i16"), sym("raw")]],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("width"), 4],
                                            vec![sym("store"), sym("i32"), sym("dp"), 0, vec![sym("trunc"), sym("i32"), sym("raw")]],
                                            vec![
                                                sym("progn"),
                                                vec![sym("store"), sym("i32"), sym("dp"), 0, vec![sym("trunc"), sym("i32"), sym("raw")]],
                                                vec![
                                                    sym("store"),
                                                    sym("i16"),
                                                    sym("dp"),
                                                    4,
                                                    vec![sym("trunc"), sym("i16"), vec![sym("shr"), sym("raw"), 32]]
                                                ],
                                                vec![
                                                    sym("store"),
                                                    sym("i8"),
                                                    sym("dp"),
                                                    6,
                                                    vec![sym("trunc"), sym("i8"), vec![sym("shr"), sym("raw"), 48]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("obj"), 5]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        xa_air_rt_sub_rows(
            vec![
                sym("routine"),
                sym("__nm__"),
                vec![vec![sym("v"), sym("val")], vec![sym("off"), sym("val")], vec![sym("x"), sym("val")]],
                sym("->"),
                vec![sym("val")],
                vec![sym("attrs"), sym("noguard")],
                vec![
                    sym("tailcall"),
                    "rt_w1f_u8_set_word",
                    sym("v"),
                    sym("off"),
                    sym("x"),
                    sym("__w__"),
                    sym("__aff__")
                ]
            ],
            vec![sym("__nm__"), sym("__w__"), sym("__aff__")],
            vec![
                vec![sym("routine"), "rt_b_u8_vec_set_u16", 2, 0],
                vec![sym("routine"), "rt_fbip_u8_vec_set_u16", 2, 1],
                vec![sym("routine"), "rt_b_u8_vec_set_u32", 4, 0],
                vec![sym("routine"), "rt_fbip_u8_vec_set_u32", 4, 1],
                vec![sym("routine"), "rt_b_u8_vec_set_u56", 7, 0],
                vec![sym("routine"), "rt_fbip_u8_vec_set_u56", 7, 1]
            ],
            None
        )
    ))
}

/// SIMD u8-vec copy and short-copy routines.
// local
fn xa_air_rt_w1f_u8_copy_avx_routines() -> Val {
    vec![vec![sym("routine"), "rt_w1f_u8_copy_avx", vec![vec![sym("d"), sym("i64")], vec![sym("s"), sym("i64")], vec![sym("n"), sym("i64")]], sym("->"), None, vec![sym("attrs"), sym("noguard"), sym("noinline")], vec![sym("impl"), vec![sym("x86-64"), vec![sym("if"), vec![
        sym("=="),
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
        0
    ], vec![sym("memcpy"), vec![sym("i64->ptr"), sym("d")], vec![sym("i64->ptr"), sym("s")], sym("n")], vec![
        sym("progn"),
        vec![
            sym("let"),
            vec![
                vec![
                    sym("dp_end"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("d"), vec![sym("-"), sym("n"), 32]]]
                ],
                vec![
                    sym("sp_end"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("s"), vec![sym("-"), sym("n"), 32]]]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("u<"), sym("n"), 128],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), sym("d")]],
                        vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("s")]],
                        vec![sym("rem"), sym("i64"), sym("n")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>="), sym("rem"), 64],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("v0"),
                                    vec![sym("vec"), sym("i32"), 8],
                                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp"), 0]
                                ],
                                vec![
                                    sym("v1"),
                                    vec![sym("vec"), sym("i32"), 8],
                                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp"), 32]
                                ]
                            ],
                            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp"), 0, sym("v0")],
                            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp"), 32, sym("v1")],
                            vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 64]],
                            vec![sym("set!"), sym("sp"), vec![sym("ptr+"), sym("sp"), 64]],
                            vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 64]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>="), sym("rem"), 32],
                        vec![
                            sym("progn"),
                            vec![
                                sym("vstore"),
                                vec![sym("vec"), sym("i32"), 8],
                                sym("dp"),
                                0,
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp"), 0]
                            ],
                            vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 32]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("rem"), 0],
                        vec![
                            sym("vstore"),
                            vec![sym("vec"), sym("i32"), 8],
                            sym("dp_end"),
                            0,
                            vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp_end"), 0]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("adv"), sym("i64"), vec![sym("-"), 32, vec![sym("and"), sym("d"), 31]]],
                        vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("d"), sym("adv")]]],
                        vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("s"), sym("adv")]]],
                        vec![sym("rem"), sym("i64"), vec![sym("-"), sym("n"), sym("adv")]]
                    ],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i32"), 8],
                        vec![sym("i64->ptr"), sym("d")],
                        0,
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], vec![sym("i64->ptr"), sym("s")], 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("u>="), sym("rem"), 256],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("v0"),
                                    vec![sym("vec"), sym("i32"), 8],
                                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp"), 0]
                                ],
                                vec![
                                    sym("v1"),
                                    vec![sym("vec"), sym("i32"), 8],
                                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp"), 32]
                                ],
                                vec![
                                    sym("v2"),
                                    vec![sym("vec"), sym("i32"), 8],
                                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp"), 64]
                                ],
                                vec![
                                    sym("v3"),
                                    vec![sym("vec"), sym("i32"), 8],
                                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp"), 96]
                                ]
                            ],
                            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp"), 0, sym("v0")],
                            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp"), 32, sym("v1")],
                            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp"), 64, sym("v2")],
                            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp"), 96, sym("v3")]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("v4"),
                                    vec![sym("vec"), sym("i32"), 8],
                                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp"), 128]
                                ],
                                vec![
                                    sym("v5"),
                                    vec![sym("vec"), sym("i32"), 8],
                                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp"), 160]
                                ],
                                vec![
                                    sym("v6"),
                                    vec![sym("vec"), sym("i32"), 8],
                                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp"), 192]
                                ],
                                vec![
                                    sym("v7"),
                                    vec![sym("vec"), sym("i32"), 8],
                                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp"), 224]
                                ]
                            ],
                            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp"), 128, sym("v4")],
                            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp"), 160, sym("v5")],
                            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp"), 192, sym("v6")],
                            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp"), 224, sym("v7")]
                        ],
                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 256]],
                        vec![sym("set!"), sym("sp"), vec![sym("ptr+"), sym("sp"), 256]],
                        vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 256]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("u>="), sym("rem"), 32],
                        vec![
                            sym("vstore"),
                            vec![sym("vec"), sym("i32"), 8],
                            sym("dp"),
                            0,
                            vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp"), 0]
                        ],
                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 32]],
                        vec![sym("set!"), sym("sp"), vec![sym("ptr+"), sym("sp"), 32]],
                        vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 32]]
                    ],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i32"), 8],
                        sym("dp_end"),
                        0,
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp_end"), 0]
                    ]
                ]
            ],
            vec![sym("vzeroupper")]
        ]
    ]]], vec![
        sym("aarch64"),
        vec![
            sym("let"),
            vec![
                vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), sym("d")]],
                vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("s")]],
                vec![sym("rem"), sym("i64"), sym("n")],
                vec![
                    sym("dp_end"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("d"), vec![sym("-"), sym("n"), 16]]]
                ],
                vec![
                    sym("sp_end"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("s"), vec![sym("-"), sym("n"), 16]]]
                ]
            ],
            vec![
                sym("while"),
                vec![sym("u>="), sym("rem"), 64],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("v0"),
                            vec![sym("vec"), sym("i32"), 4],
                            vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sp"), 0]
                        ],
                        vec![
                            sym("v1"),
                            vec![sym("vec"), sym("i32"), 4],
                            vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sp"), 16]
                        ],
                        vec![
                            sym("v2"),
                            vec![sym("vec"), sym("i32"), 4],
                            vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sp"), 32]
                        ],
                        vec![
                            sym("v3"),
                            vec![sym("vec"), sym("i32"), 4],
                            vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sp"), 48]
                        ]
                    ],
                    vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dp"), 0, sym("v0")],
                    vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dp"), 16, sym("v1")],
                    vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dp"), 32, sym("v2")],
                    vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dp"), 48, sym("v3")]
                ],
                vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 64]],
                vec![sym("set!"), sym("sp"), vec![sym("ptr+"), sym("sp"), 64]],
                vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 64]]
            ],
            vec![
                sym("while"),
                vec![sym("u>="), sym("rem"), 16],
                vec![
                    sym("vstore"),
                    vec![sym("vec"), sym("i32"), 4],
                    sym("dp"),
                    0,
                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sp"), 0]
                ],
                vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 16]],
                vec![sym("set!"), sym("sp"), vec![sym("ptr+"), sym("sp"), 16]],
                vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 16]]
            ],
            vec![
                sym("if"),
                vec![sym(">"), sym("rem"), 0],
                vec![
                    sym("vstore"),
                    vec![sym("vec"), sym("i32"), 4],
                    sym("dp_end"),
                    0,
                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sp_end"), 0]
                ]
            ]
        ]
    ], vec![
        sym("portable"),
        vec![sym("memcpy"), vec![sym("i64->ptr"), sym("d")], vec![sym("i64->ptr"), sym("s")], sym("n")]
    ]]], vec![
        sym("routine"),
        "rt_w1f_u8_copy_avx_ret",
        vec![
            vec![sym("dst"), sym("val")],
            vec![sym("d"), sym("i64")],
            vec![sym("s"), sym("i64")],
            vec![sym("n"), sym("i64")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard"), sym("noinline")],
        vec![sym("call-void"), "rt_w1f_u8_copy_avx", sym("d"), sym("s"), sym("n")],
        vec![sym("ret"), sym("dst")]
    ], vec![
        sym("routine"),
        "rt_w1f_u8_copy_short",
        vec![
            vec![sym("dst"), sym("val")],
            vec![sym("d"), sym("i64")],
            vec![sym("s"), sym("i64")],
            vec![sym("n"), sym("i64")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), sym("d")]],
                vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), sym("s")]]
            ],
            vec![
                sym("if"),
                vec![sym("u>="), sym("n"), 16],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("v0"),
                            vec![sym("vec"), sym("i8"), 16],
                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), 0]
                        ],
                        vec![
                            sym("v1"),
                            vec![sym("vec"), sym("i8"), 16],
                            vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), vec![sym("-"), sym("n"), 16]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("n"), 32],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("v2"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), 16]
                                ],
                                vec![
                                    sym("v3"),
                                    vec![sym("vec"), sym("i8"), 16],
                                    vec![sym("vload"), vec![sym("vec"), sym("i8"), 16], sym("sp"), vec![sym("-"), sym("n"), 32]]
                                ]
                            ],
                            vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("dp"), 16, sym("v2")],
                            vec![
                                sym("vstore"),
                                vec![sym("vec"), sym("i8"), 16],
                                sym("dp"),
                                vec![sym("-"), sym("n"), 32],
                                sym("v3")
                            ]
                        ]
                    ],
                    vec![sym("vstore"), vec![sym("vec"), sym("i8"), 16], sym("dp"), 0, sym("v0")],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i8"), 16],
                        sym("dp"),
                        vec![sym("-"), sym("n"), 16],
                        sym("v1")
                    ],
                    vec![sym("ret"), sym("dst")]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("u>="), sym("n"), 8],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("w0"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 0]],
                        vec![sym("w1"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), vec![sym("-"), sym("n"), 8]]]
                    ],
                    vec![sym("store"), sym("i64"), sym("dp"), 0, sym("w0")],
                    vec![sym("store"), sym("i64"), sym("dp"), vec![sym("-"), sym("n"), 8], sym("w1")],
                    vec![sym("ret"), sym("dst")]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("u>="), sym("n"), 4],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("w0"), sym("i32"), vec![sym("load"), sym("i32"), sym("sp"), 0]],
                        vec![sym("w1"), sym("i32"), vec![sym("load"), sym("i32"), sym("sp"), vec![sym("-"), sym("n"), 4]]]
                    ],
                    vec![sym("store"), sym("i32"), sym("dp"), 0, sym("w0")],
                    vec![sym("store"), sym("i32"), sym("dp"), vec![sym("-"), sym("n"), 4], sym("w1")],
                    vec![sym("ret"), sym("dst")]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("u>="), sym("n"), 2],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("w0"), sym("i16"), vec![sym("load"), sym("i16"), sym("sp"), 0]],
                        vec![sym("w1"), sym("i16"), vec![sym("load"), sym("i16"), sym("sp"), vec![sym("-"), sym("n"), 2]]]
                    ],
                    vec![sym("store"), sym("i16"), sym("dp"), 0, sym("w0")],
                    vec![sym("store"), sym("i16"), sym("dp"), vec![sym("-"), sym("n"), 2], sym("w1")],
                    vec![sym("ret"), sym("dst")]
                ]
            ],
            vec![sym("store"), sym("i8"), sym("dp"), 0, vec![sym("load"), sym("i8"), sym("sp"), 0]],
            vec![sym("ret"), sym("dst")]
        ]
    ]]
}

/// SIMD 2D row blit and u8-vec fill routines.
// local
fn xa_air_rt_w1f_blit2d_fill_avx_routines() -> Val {
    vec![vec![sym("routine"), "rt_w1f_blit2d_rows_avx", vec![
        vec![sym("dp"), sym("i64")],
        vec![sym("dst"), sym("i64")],
        vec![sym("sp"), sym("i64")],
        vec![sym("sst"), sym("i64")],
        vec![sym("w"), sym("i64")],
        vec![sym("rows"), sym("i64")]
    ], sym("->"), None, vec![sym("attrs"), sym("noguard"), sym("noinline")], vec![sym("impl"), vec![sym("x86-64"), vec![sym("if"), vec![sym("<="), sym("rows"), 0], vec![sym("ret")]], vec![sym("let*"), vec![
        vec![
            sym("k"),
            sym("i64"),
            vec![sym("if"), vec![sym("u<"), sym("dst"), sym("w")], sym("dst"), sym("w")]
        ],
        vec![
            sym("nmain"),
            sym("i64"),
            vec![sym("if"), vec![sym("=="), sym("k"), sym("w")], sym("rows"), vec![sym("-"), sym("rows"), 1]]
        ],
        vec![sym("r"), sym("i64"), sym("nmain")],
        vec![sym("d"), sym("i64"), sym("dp")],
        vec![sym("s"), sym("i64"), sym("sp")]
    ], vec![
        sym("if"),
        vec![sym("u<"), sym("k"), 128],
        vec![
            sym("while"),
            vec![sym(">"), sym("r"), 0],
            vec![
                sym("let"),
                vec![
                    vec![sym("dp0"), sym("ptr"), vec![sym("i64->ptr"), sym("d")]],
                    vec![sym("sp0"), sym("ptr"), vec![sym("i64->ptr"), sym("s")]],
                    vec![sym("rem"), sym("i64"), sym("k")]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>="), sym("rem"), 64],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("v0"),
                                vec![sym("vec"), sym("i32"), 8],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp0"), 0]
                            ],
                            vec![
                                sym("v1"),
                                vec![sym("vec"), sym("i32"), 8],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp0"), 32]
                            ]
                        ],
                        vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp0"), 0, sym("v0")],
                        vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp0"), 32, sym("v1")],
                        vec![sym("set!"), sym("dp0"), vec![sym("ptr+"), sym("dp0"), 64]],
                        vec![sym("set!"), sym("sp0"), vec![sym("ptr+"), sym("sp0"), 64]],
                        vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 64]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>="), sym("rem"), 32],
                    vec![
                        sym("progn"),
                        vec![
                            sym("vstore"),
                            vec![sym("vec"), sym("i32"), 8],
                            sym("dp0"),
                            0,
                            vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp0"), 0]
                        ],
                        vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 32]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("rem"), 0],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i32"), 8],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("d"), vec![sym("-"), sym("k"), 32]]],
                        0,
                        vec![
                            sym("vload"),
                            vec![sym("vec"), sym("i32"), 8],
                            vec![sym("i64->ptr"), vec![sym("+"), sym("s"), vec![sym("-"), sym("k"), 32]]],
                            0
                        ]
                    ]
                ]
            ],
            vec![sym("set!"), sym("d"), vec![sym("+"), sym("d"), sym("dst")]],
            vec![sym("set!"), sym("s"), vec![sym("+"), sym("s"), sym("sst")]],
            vec![sym("set!"), sym("r"), vec![sym("-"), sym("r"), 1]]
        ],
        vec![
            sym("while"),
            vec![sym(">"), sym("r"), 0],
            vec![
                sym("let*"),
                vec![
                    vec![sym("adv"), sym("i64"), vec![sym("-"), 32, vec![sym("and"), sym("d"), 31]]],
                    vec![sym("dp0"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("d"), sym("adv")]]],
                    vec![sym("sp0"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("s"), sym("adv")]]],
                    vec![sym("rem"), sym("i64"), vec![sym("-"), sym("k"), sym("adv")]]
                ],
                vec![
                    sym("vstore"),
                    vec![sym("vec"), sym("i32"), 8],
                    vec![sym("i64->ptr"), sym("d")],
                    0,
                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], vec![sym("i64->ptr"), sym("s")], 0]
                ],
                vec![
                    sym("while"),
                    vec![sym("u>="), sym("rem"), 256],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("v0"),
                                vec![sym("vec"), sym("i32"), 8],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp0"), 0]
                            ],
                            vec![
                                sym("v1"),
                                vec![sym("vec"), sym("i32"), 8],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp0"), 32]
                            ],
                            vec![
                                sym("v2"),
                                vec![sym("vec"), sym("i32"), 8],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp0"), 64]
                            ],
                            vec![
                                sym("v3"),
                                vec![sym("vec"), sym("i32"), 8],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp0"), 96]
                            ]
                        ],
                        vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp0"), 0, sym("v0")],
                        vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp0"), 32, sym("v1")],
                        vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp0"), 64, sym("v2")],
                        vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp0"), 96, sym("v3")]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("v4"),
                                vec![sym("vec"), sym("i32"), 8],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp0"), 128]
                            ],
                            vec![
                                sym("v5"),
                                vec![sym("vec"), sym("i32"), 8],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp0"), 160]
                            ],
                            vec![
                                sym("v6"),
                                vec![sym("vec"), sym("i32"), 8],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp0"), 192]
                            ],
                            vec![
                                sym("v7"),
                                vec![sym("vec"), sym("i32"), 8],
                                vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp0"), 224]
                            ]
                        ],
                        vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp0"), 128, sym("v4")],
                        vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp0"), 160, sym("v5")],
                        vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp0"), 192, sym("v6")],
                        vec![sym("vstore"), vec![sym("vec"), sym("i32"), 8], sym("dp0"), 224, sym("v7")]
                    ],
                    vec![sym("set!"), sym("dp0"), vec![sym("ptr+"), sym("dp0"), 256]],
                    vec![sym("set!"), sym("sp0"), vec![sym("ptr+"), sym("sp0"), 256]],
                    vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 256]]
                ],
                vec![
                    sym("while"),
                    vec![sym("u>="), sym("rem"), 32],
                    vec![
                        sym("vstore"),
                        vec![sym("vec"), sym("i32"), 8],
                        sym("dp0"),
                        0,
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 8], sym("sp0"), 0]
                    ],
                    vec![sym("set!"), sym("dp0"), vec![sym("ptr+"), sym("dp0"), 32]],
                    vec![sym("set!"), sym("sp0"), vec![sym("ptr+"), sym("sp0"), 32]],
                    vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 32]]
                ],
                vec![
                    sym("vstore"),
                    vec![sym("vec"), sym("i32"), 8],
                    vec![sym("i64->ptr"), vec![sym("+"), sym("d"), vec![sym("-"), sym("k"), 32]]],
                    0,
                    vec![
                        sym("vload"),
                        vec![sym("vec"), sym("i32"), 8],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("s"), vec![sym("-"), sym("k"), 32]]],
                        0
                    ]
                ]
            ],
            vec![sym("set!"), sym("d"), vec![sym("+"), sym("d"), sym("dst")]],
            vec![sym("set!"), sym("s"), vec![sym("+"), sym("s"), sym("sst")]],
            vec![sym("set!"), sym("r"), vec![sym("-"), sym("r"), 1]]
        ]
    ], vec![sym("vzeroupper")], vec![
        sym("if"),
        vec![sym("!="), sym("k"), sym("w")],
        vec![sym("tailcall"), "rt_w1f_u8_copy_avx", sym("d"), sym("s"), sym("w")]
    ]]], vec![
        sym("portable"),
        vec![
            sym("let"),
            vec![
                vec![
                    sym("k"),
                    sym("i64"),
                    vec![sym("if"), vec![sym("u<"), sym("dst"), sym("w")], sym("dst"), sym("w")]
                ],
                vec![sym("r"), sym("i64"), sym("rows")],
                vec![sym("d"), sym("i64"), sym("dp")],
                vec![sym("s"), sym("i64"), sym("sp")]
            ],
            vec![
                sym("while"),
                vec![sym(">"), sym("r"), 1],
                vec![sym("memcpy"), vec![sym("i64->ptr"), sym("d")], vec![sym("i64->ptr"), sym("s")], sym("k")],
                vec![sym("set!"), sym("d"), vec![sym("+"), sym("d"), sym("dst")]],
                vec![sym("set!"), sym("s"), vec![sym("+"), sym("s"), sym("sst")]],
                vec![sym("set!"), sym("r"), vec![sym("-"), sym("r"), 1]]
            ],
            vec![sym("memcpy"), vec![sym("i64->ptr"), sym("d")], vec![sym("i64->ptr"), sym("s")], sym("w")]
        ]
    ]]], vec![
        sym("routine"),
        "rt_w1f_u8_fill_avx",
        vec![vec![sym("d"), sym("i64")], vec![sym("bv"), sym("i64")], vec![sym("n"), sym("i64")]],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard"), sym("noinline")],
        vec![
            sym("impl"),
            vec![
                sym("x86-64"),
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                        0
                    ],
                    vec![
                        sym("memset"),
                        vec![sym("i64->ptr"), sym("d")],
                        vec![sym("trunc"), sym("i8"), sym("bv")],
                        sym("n")
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("w64"), sym("i64"), vec![sym("*"), vec![sym("and"), sym("bv"), 255], 72340172838076673]],
                            vec![
                                sym("v"),
                                vec![sym("vec"), sym("i64"), 4],
                                vec![sym("vbcast"), vec![sym("vec"), sym("i64"), 4], sym("w64")]
                            ],
                            vec![
                                sym("dp_end"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("d"), vec![sym("-"), sym("n"), 32]]]
                            ],
                            vec![sym("adv"), sym("i64"), vec![sym("-"), 32, vec![sym("and"), sym("d"), 31]]],
                            vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("d"), sym("adv")]]],
                            vec![sym("rem"), sym("i64"), vec![sym("-"), sym("n"), sym("adv")]]
                        ],
                        vec![sym("vstore"), vec![sym("vec"), sym("i64"), 4], vec![sym("i64->ptr"), sym("d")], 0, sym("v")],
                        vec![
                            sym("while"),
                            vec![sym("u>="), sym("rem"), 256],
                            vec![sym("vstore"), vec![sym("vec"), sym("i64"), 4], sym("dp"), 0, sym("v")],
                            vec![sym("vstore"), vec![sym("vec"), sym("i64"), 4], sym("dp"), 32, sym("v")],
                            vec![sym("vstore"), vec![sym("vec"), sym("i64"), 4], sym("dp"), 64, sym("v")],
                            vec![sym("vstore"), vec![sym("vec"), sym("i64"), 4], sym("dp"), 96, sym("v")],
                            vec![sym("vstore"), vec![sym("vec"), sym("i64"), 4], sym("dp"), 128, sym("v")],
                            vec![sym("vstore"), vec![sym("vec"), sym("i64"), 4], sym("dp"), 160, sym("v")],
                            vec![sym("vstore"), vec![sym("vec"), sym("i64"), 4], sym("dp"), 192, sym("v")],
                            vec![sym("vstore"), vec![sym("vec"), sym("i64"), 4], sym("dp"), 224, sym("v")],
                            vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 256]],
                            vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 256]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("u>="), sym("rem"), 32],
                            vec![sym("vstore"), vec![sym("vec"), sym("i64"), 4], sym("dp"), 0, sym("v")],
                            vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 32]],
                            vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 32]]
                        ],
                        vec![sym("vstore"), vec![sym("vec"), sym("i64"), 4], sym("dp_end"), 0, sym("v")],
                        vec![sym("vzeroupper")]
                    ]
                ]
            ],
            vec![
                sym("aarch64"),
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("w64"), sym("i64"), vec![sym("*"), vec![sym("and"), sym("bv"), 255], 72340172838076673]],
                        vec![
                            sym("v"),
                            vec![sym("vec"), sym("i64"), 2],
                            vec![sym("vbcast"), vec![sym("vec"), sym("i64"), 2], sym("w64")]
                        ],
                        vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), sym("d")]],
                        vec![sym("rem"), sym("i64"), sym("n")],
                        vec![
                            sym("dp_end"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("d"), vec![sym("-"), sym("n"), 16]]]
                        ]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("u>="), sym("rem"), 64],
                        vec![sym("vstore"), vec![sym("vec"), sym("i64"), 2], sym("dp"), 0, sym("v")],
                        vec![sym("vstore"), vec![sym("vec"), sym("i64"), 2], sym("dp"), 16, sym("v")],
                        vec![sym("vstore"), vec![sym("vec"), sym("i64"), 2], sym("dp"), 32, sym("v")],
                        vec![sym("vstore"), vec![sym("vec"), sym("i64"), 2], sym("dp"), 48, sym("v")],
                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 64]],
                        vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 64]]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("u>="), sym("rem"), 16],
                        vec![sym("vstore"), vec![sym("vec"), sym("i64"), 2], sym("dp"), 0, sym("v")],
                        vec![sym("set!"), sym("dp"), vec![sym("ptr+"), sym("dp"), 16]],
                        vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 16]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("rem"), 0],
                        vec![sym("vstore"), vec![sym("vec"), sym("i64"), 2], sym("dp_end"), 0, sym("v")]
                    ]
                ]
            ],
            vec![
                sym("portable"),
                vec![
                    sym("memset"),
                    vec![sym("i64->ptr"), sym("d")],
                    vec![sym("trunc"), sym("i8"), sym("bv")],
                    sym("n")
                ]
            ]
        ]
    ]]
}

/// Baseline 16-byte SIMD (SSE2 on x86-64, NEON on AArch64) inline fill for 16 <= n <= 128 bytes.
// local
fn xa_air_rt_w1f_u8_fill_v16_body() -> Val {
    vec![
        sym("let"),
        vec![
            vec![
                sym("v"),
                vec![sym("vec"), sym("i64"), 2],
                vec![sym("vbcast"), vec![sym("vec"), sym("i64"), 2], sym("w64")]
            ]
        ],
        vec![sym("vstore"), vec![sym("vec"), sym("i64"), 2], sym("dp"), 0, sym("v")],
        vec![
            sym("vstore"),
            vec![sym("vec"), sym("i64"), 2],
            sym("dp"),
            vec![sym("-"), sym("n"), 16],
            sym("v")
        ],
        vec![
            sym("if"),
            vec![sym("u>"), sym("n"), 32],
            vec![
                sym("progn"),
                vec![sym("vstore"), vec![sym("vec"), sym("i64"), 2], sym("dp"), 16, sym("v")],
                vec![
                    sym("vstore"),
                    vec![sym("vec"), sym("i64"), 2],
                    sym("dp"),
                    vec![sym("-"), sym("n"), 32],
                    sym("v")
                ],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("n"), 64],
                    vec![
                        sym("progn"),
                        vec![sym("vstore"), vec![sym("vec"), sym("i64"), 2], sym("dp"), 32, sym("v")],
                        vec![sym("vstore"), vec![sym("vec"), sym("i64"), 2], sym("dp"), 48, sym("v")],
                        vec![
                            sym("vstore"),
                            vec![sym("vec"), sym("i64"), 2],
                            sym("dp"),
                            vec![sym("-"), sym("n"), 64],
                            sym("v")
                        ],
                        vec![
                            sym("vstore"),
                            vec![sym("vec"), sym("i64"), 2],
                            sym("dp"),
                            vec![sym("-"), sym("n"), 48],
                            sym("v")
                        ]
                    ]
                ]
            ]
        ],
        vec![sym("ret"), sym("retv")]
    ]
}

/// Value-returning AVX2/NEON fill wrapper and frameless 1..128B short-fill routine.
// local
fn xa_air_rt_w1f_u8_fill_short_routines() -> Val {
    let v16 = xa_air_rt_w1f_u8_fill_v16_body();
    vec![
        vec![
            sym("routine"),
            "rt_w1f_u8_fill_avx_ret",
            vec![
                vec![sym("retv"), sym("val")],
                vec![sym("d"), sym("i64")],
                vec![sym("bv"), sym("i64")],
                vec![sym("n"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noinline")],
            vec![sym("call-void"), "rt_w1f_u8_fill_avx", sym("d"), sym("bv"), sym("n")],
            vec![sym("ret"), sym("retv")]
        ],
        vec![
            sym("routine"),
            "rt_w1f_u8_fill_short",
            vec![
                vec![sym("retv"), sym("val")],
                vec![sym("d"), sym("i64")],
                vec![sym("bv"), sym("i64")],
                vec![sym("n"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("dp"), sym("ptr"), vec![sym("i64->ptr"), sym("d")]],
                    vec![sym("w64"), sym("i64"), vec![sym("*"), vec![sym("and"), sym("bv"), 255], 72340172838076673]]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>="), sym("n"), 16],
                    vec![
                        sym("impl"),
                        vec![sym("x86-64"), v16],
                        vec![sym("aarch64"), v16],
                        vec![
                            sym("portable"),
                            vec![
                                sym("progn"),
                                vec![sym("memset"), sym("dp"), vec![sym("trunc"), sym("i8"), sym("bv")], sym("n")],
                                vec![sym("ret"), sym("retv")]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>="), sym("n"), 8],
                    vec![
                        sym("progn"),
                        vec![sym("store"), sym("i64"), sym("dp"), 0, sym("w64")],
                        vec![sym("store"), sym("i64"), sym("dp"), vec![sym("-"), sym("n"), 8], sym("w64")],
                        vec![sym("ret"), sym("retv")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>="), sym("n"), 4],
                    vec![
                        sym("let"),
                        vec![vec![sym("w32"), sym("i32"), vec![sym("trunc"), sym("i32"), sym("w64")]]],
                        vec![sym("store"), sym("i32"), sym("dp"), 0, sym("w32")],
                        vec![sym("store"), sym("i32"), sym("dp"), vec![sym("-"), sym("n"), 4], sym("w32")],
                        vec![sym("ret"), sym("retv")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>="), sym("n"), 2],
                    vec![
                        sym("let"),
                        vec![vec![sym("w16"), sym("i16"), vec![sym("trunc"), sym("i16"), sym("w64")]]],
                        vec![sym("store"), sym("i16"), sym("dp"), 0, sym("w16")],
                        vec![sym("store"), sym("i16"), sym("dp"), vec![sym("-"), sym("n"), 2], sym("w16")],
                        vec![sym("ret"), sym("retv")]
                    ]
                ],
                vec![sym("store"), sym("i8"), sym("dp"), 0, vec![sym("trunc"), sym("i8"), sym("bv")]],
                vec![sym("ret"), sym("retv")]
            ]
        ]
    ]
}

/// Baseline 16-byte SIMD (SSE2 on x86-64, NEON on AArch64) inline copy for 16 <= cnt <= 192 bytes.
/// Zero CPUID checks, zero vzeroupper, and zero nested call overhead.
// local
fn xa_air_rt_w1f_u8_copy_v16_body() -> Val {
    vec![
        sym("if"),
        vec![sym("u>="), sym("cnt"), 128],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("de"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("dp"), vec![sym("-"), sym("cnt"), 64]]]
                ],
                vec![
                    sym("se"),
                    sym("ptr"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("sp"), vec![sym("-"), sym("cnt"), 64]]]
                ],
                vec![
                    sym("v0"),
                    vec![sym("vec"), sym("i32"), 4],
                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sptr"), 0]
                ],
                vec![
                    sym("v1"),
                    vec![sym("vec"), sym("i32"), 4],
                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sptr"), 16]
                ],
                vec![
                    sym("v2"),
                    vec![sym("vec"), sym("i32"), 4],
                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sptr"), 32]
                ],
                vec![
                    sym("v3"),
                    vec![sym("vec"), sym("i32"), 4],
                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sptr"), 48]
                ],
                vec![
                    sym("v4"),
                    vec![sym("vec"), sym("i32"), 4],
                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sptr"), 64]
                ],
                vec![
                    sym("v5"),
                    vec![sym("vec"), sym("i32"), 4],
                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sptr"), 80]
                ],
                vec![
                    sym("v6"),
                    vec![sym("vec"), sym("i32"), 4],
                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sptr"), 96]
                ],
                vec![
                    sym("v7"),
                    vec![sym("vec"), sym("i32"), 4],
                    vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sptr"), 112]
                ]
            ],
            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dptr"), 0, sym("v0")],
            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dptr"), 16, sym("v1")],
            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dptr"), 32, sym("v2")],
            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dptr"), 48, sym("v3")],
            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dptr"), 64, sym("v4")],
            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dptr"), 80, sym("v5")],
            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dptr"), 96, sym("v6")],
            vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dptr"), 112, sym("v7")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("t0"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("se"), 0]
                    ],
                    vec![
                        sym("t1"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("se"), 16]
                    ],
                    vec![
                        sym("t2"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("se"), 32]
                    ],
                    vec![
                        sym("t3"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("se"), 48]
                    ]
                ],
                vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("de"), 0, sym("t0")],
                vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("de"), 16, sym("t1")],
                vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("de"), 32, sym("t2")],
                vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("de"), 48, sym("t3")]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("u>="), sym("cnt"), 64],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("de"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("dp"), vec![sym("-"), sym("cnt"), 64]]]
                    ],
                    vec![
                        sym("se"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("sp"), vec![sym("-"), sym("cnt"), 64]]]
                    ],
                    vec![
                        sym("v0"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sptr"), 0]
                    ],
                    vec![
                        sym("v1"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sptr"), 16]
                    ],
                    vec![
                        sym("v2"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sptr"), 32]
                    ],
                    vec![
                        sym("v3"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sptr"), 48]
                    ],
                    vec![
                        sym("v4"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("se"), 0]
                    ],
                    vec![
                        sym("v5"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("se"), 16]
                    ],
                    vec![
                        sym("v6"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("se"), 32]
                    ],
                    vec![
                        sym("v7"),
                        vec![sym("vec"), sym("i32"), 4],
                        vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("se"), 48]
                    ]
                ],
                vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dptr"), 0, sym("v0")],
                vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dptr"), 16, sym("v1")],
                vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dptr"), 32, sym("v2")],
                vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dptr"), 48, sym("v3")],
                vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("de"), 0, sym("v4")],
                vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("de"), 16, sym("v5")],
                vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("de"), 32, sym("v6")],
                vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("de"), 48, sym("v7")]
            ],
            vec![
                sym("if"),
                vec![sym("u>="), sym("cnt"), 32],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("de"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("dp"), vec![sym("-"), sym("cnt"), 32]]]
                        ],
                        vec![
                            sym("se"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("sp"), vec![sym("-"), sym("cnt"), 32]]]
                        ],
                        vec![
                            sym("v0"),
                            vec![sym("vec"), sym("i32"), 4],
                            vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sptr"), 0]
                        ],
                        vec![
                            sym("v1"),
                            vec![sym("vec"), sym("i32"), 4],
                            vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sptr"), 16]
                        ],
                        vec![
                            sym("v2"),
                            vec![sym("vec"), sym("i32"), 4],
                            vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("se"), 0]
                        ],
                        vec![
                            sym("v3"),
                            vec![sym("vec"), sym("i32"), 4],
                            vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("se"), 16]
                        ]
                    ],
                    vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dptr"), 0, sym("v0")],
                    vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dptr"), 16, sym("v1")],
                    vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("de"), 0, sym("v2")],
                    vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("de"), 16, sym("v3")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("de"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("dp"), vec![sym("-"), sym("cnt"), 16]]]
                        ],
                        vec![
                            sym("se"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("sp"), vec![sym("-"), sym("cnt"), 16]]]
                        ],
                        vec![
                            sym("v0"),
                            vec![sym("vec"), sym("i32"), 4],
                            vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("sptr"), 0]
                        ],
                        vec![
                            sym("v1"),
                            vec![sym("vec"), sym("i32"), 4],
                            vec![sym("vload"), vec![sym("vec"), sym("i32"), 4], sym("se"), 0]
                        ]
                    ],
                    vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("dptr"), 0, sym("v0")],
                    vec![sym("vstore"), vec![sym("vec"), sym("i32"), 4], sym("de"), 0, sym("v1")]
                ]
            ]
        ]
    ]
}

/// Affine in-place FBIP entry for (u8-vec-copy dst dst-off src src-off count) -> u8-vec.
/// True frameless zero-spill leaf on the nursery fast path (uses only dw/sw so zero callee-saved regs are needed).
// local
fn xa_air_rt_w1f_fbip_u8_vec_copy_routine() -> Val {
    let v16 = xa_air_rt_w1f_u8_copy_v16_body();
    vec![sym("routine"), "rt_fbip_u8_vec_copy", vec![
        vec![sym("dst"), sym("val")],
        vec![sym("doff_v"), sym("val")],
        vec![sym("src"), sym("val")],
        vec![sym("soff_v"), sym("val")],
        vec![sym("cnt_v"), sym("val")]
    ], sym("->"), vec![sym("val")], vec![sym("attrs"), sym("noguard")], vec![
        sym("let"),
        vec![
            vec![sym("dw"), sym("i64"), vec![sym("val->i64"), sym("dst")]],
            vec![sym("sw"), sym("i64"), vec![sym("val->i64"), sym("src")]]
        ],
        vec![
            sym("if"),
            vec![sym("!="), vec![sym("and"), sym("dw"), 7], 5],
            vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
        ],
        vec![
            sym("if"),
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], -5], 248],
                248
            ],
            vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
        ],
        vec![
            sym("if"),
            vec![sym("!="), vec![sym("and"), sym("sw"), 7], 5],
            vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("sw")]
        ],
        vec![
            sym("if"),
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sw")], -5], 248],
                248
            ],
            vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("sw")]
        ],
        vec![
            sym("if"),
            vec![
                sym("!="),
                vec![
                    sym("and"),
                    vec![
                        sym("or"),
                        vec![sym("val->i64"), sym("doff_v")],
                        vec![sym("or"), vec![sym("val->i64"), sym("soff_v")], vec![sym("val->i64"), sym("cnt_v")]]
                    ],
                    7
                ],
                0
            ],
            vec![sym("tailcall"), "rt_prim_oob_val"]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("doff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("doff_v")], 3]],
                vec![sym("soff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("soff_v")], 3]],
                vec![sym("cnt"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("cnt_v")], 3]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], 3]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("u>"), sym("doff"), sym("dlen")],
                        vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("dlen"), sym("doff")]]
                    ],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sw")], 3]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("u>"), sym("soff"), sym("slen")],
                        vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("slen"), sym("soff")]]
                    ],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("=="), sym("cnt"), 0],
                    vec![sym("and"), vec![sym("=="), sym("dw"), sym("sw")], vec![sym("=="), sym("doff"), sym("soff")]]
                ],
                vec![sym("ret"), vec![sym("i64->val"), sym("dw")]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("obj0"), sym("i64"), vec![sym("-"), sym("dw"), 5]]],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![sym("u<"), sym("obj0"), vec![sym("tc-load"), sym("nursery-start")]],
                        vec![sym("u<"), sym("obj0"), vec![sym("tc-load"), sym("arena-base")]],
                        vec![sym("u>="), sym("obj0"), vec![sym("tc-load"), sym("nursery-end")]]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1f_u8_copy",
                        vec![sym("i64->val"), sym("dw")],
                        sym("doff"),
                        vec![sym("i64->val"), sym("sw")],
                        sym("soff"),
                        sym("cnt"),
                        1
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("dp"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("dw"), 11], sym("doff")]],
                    vec![sym("sp"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("sw"), 11], sym("soff")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("dw"), sym("sw")],
                    vec![
                        sym("if"),
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("doff"), sym("soff")],
                            vec![sym("u<"), vec![sym("-"), sym("soff"), sym("doff")], sym("cnt")],
                            vec![sym("u<"), vec![sym("-"), sym("doff"), sym("soff")], sym("cnt")]
                        ],
                        vec![
                            sym("tailcall"),
                            "rt_w1f_u8_copy_overlap",
                            vec![sym("i64->val"), sym("dw")],
                            sym("dp"),
                            sym("sp"),
                            sym("cnt")
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("cnt"), 192],
                    vec![
                        sym("tailcall"),
                        "rt_w1f_u8_copy_avx_ret",
                        vec![sym("i64->val"), sym("dw")],
                        sym("dp"),
                        sym("sp"),
                        sym("cnt")
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("dptr"), sym("ptr"), vec![sym("i64->ptr"), sym("dp")]],
                        vec![sym("sptr"), sym("ptr"), vec![sym("i64->ptr"), sym("sp")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>="), sym("cnt"), 16],
                        vec![
                            sym("impl"),
                            vec![sym("x86-64"), v16],
                            vec![sym("aarch64"), v16],
                            vec![sym("portable"), vec![sym("memcpy"), sym("dptr"), sym("sptr"), sym("cnt")]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u>="), sym("cnt"), 8],
                            vec![
                                sym("let"),
                                vec![vec![sym("t1"), sym("i64"), vec![sym("-"), sym("cnt"), 8]]],
                                vec![sym("store"), sym("i64"), sym("dptr"), 0, vec![sym("load"), sym("i64"), sym("sptr"), 0]],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("dptr"),
                                    sym("t1"),
                                    vec![sym("load"), sym("i64"), sym("sptr"), sym("t1")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u>="), sym("cnt"), 4],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("t1"), sym("i64"), vec![sym("-"), sym("cnt"), 4]]],
                                    vec![sym("store"), sym("i32"), sym("dptr"), 0, vec![sym("load"), sym("i32"), sym("sptr"), 0]],
                                    vec![
                                        sym("store"),
                                        sym("i32"),
                                        sym("dptr"),
                                        sym("t1"),
                                        vec![sym("load"), sym("i32"), sym("sptr"), sym("t1")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("u>="), sym("cnt"), 2],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("t1"), sym("i64"), vec![sym("-"), sym("cnt"), 2]]],
                                        vec![sym("store"), sym("i16"), sym("dptr"), 0, vec![sym("load"), sym("i16"), sym("sptr"), 0]],
                                        vec![
                                            sym("store"),
                                            sym("i16"),
                                            sym("dptr"),
                                            sym("t1"),
                                            vec![sym("load"), sym("i16"), sym("sptr"), sym("t1")]
                                        ]
                                    ],
                                    vec![sym("store"), sym("i8"), sym("dptr"), 0, vec![sym("load"), sym("i8"), sym("sptr"), 0]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("i64->val"), sym("dw")]]
            ]
        ]
    ]]
}

/// Overlap/slow/public u8-vec-copy routines in exact registry order.
// local
fn xa_air_rt_w1f_u8_copy_routines() -> Val {
    xa_append_fast(vec![
        vec![
            sym("routine"),
            "rt_w1f_u8_copy_overlap",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("dp"), sym("i64")],
                vec![sym("sp"), sym("i64")],
                vec![sym("cnt"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noinline")],
            vec![
                sym("impl"),
                vec![
                    sym("x86-64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("u<"), sym("dp"), sym("sp")],
                            vec![sym("u>="), vec![sym("-"), sym("sp"), sym("dp")], 128],
                            vec![sym("u>="), sym("cnt"), 32],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                0
                            ]
                        ],
                        vec![sym("tailcall"), "rt_w1f_u8_copy_avx_ret", sym("dst"), sym("dp"), sym("sp"), sym("cnt")]
                    ]
                ],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("u<"), sym("dp"), sym("sp")],
                            vec![sym("u>="), vec![sym("-"), sym("sp"), sym("dp")], 128],
                            vec![sym("u>="), sym("cnt"), 32]
                        ],
                        vec![sym("tailcall"), "rt_w1f_u8_copy_avx_ret", sym("dst"), sym("dp"), sym("sp"), sym("cnt")]
                    ]
                ],
                vec![sym("portable"), vec![sym("progn")]]
            ],
            vec![sym("call-void"), "rt_w1d_u8_move", sym("dp"), sym("sp"), sym("cnt")],
            vec![sym("ret"), sym("dst")]
        ],
        vec![
            sym("routine"),
            "rt_w1f_u8_copy",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff"), sym("i64")],
                vec![sym("src"), sym("val")],
                vec![sym("soff"), sym("i64")],
                vec![sym("cnt"), sym("i64")],
                vec![sym("affine"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard"), sym("noinline")],
            vec![
                sym("let"),
                vec![vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("affine"), 0],
                        vec![sym("!="), sym("sb"), 2],
                        vec![
                            sym("=="),
                            vec![sym("call"), "rt_w1d_vec_writable", vec![sym("-"), vec![sym("val->i64"), sym("dst")], 5]],
                            1
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("dp"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("dst")], 11], sym("doff")]
                            ],
                            vec![
                                sym("sp"),
                                sym("i64"),
                                vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("src")], 11], sym("soff")]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), vec![sym("val->i64"), sym("dst")], vec![sym("val->i64"), sym("src")]],
                                vec![
                                    sym("if"),
                                    vec![sym("u<"), sym("doff"), sym("soff")],
                                    vec![sym("u<"), vec![sym("-"), sym("soff"), sym("doff")], sym("cnt")],
                                    vec![sym("u<"), vec![sym("-"), sym("doff"), sym("soff")], sym("cnt")]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_w1f_u8_copy_overlap", sym("dst"), sym("dp"), sym("sp"), sym("cnt")]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u>="), sym("cnt"), 32],
                            vec![sym("tailcall"), "rt_w1f_u8_copy_avx_ret", sym("dst"), sym("dp"), sym("sp"), sym("cnt")]
                        ],
                        vec![sym("memcpy"), vec![sym("i64->ptr"), sym("dp")], vec![sym("i64->ptr"), sym("sp")], sym("cnt")],
                        vec![sym("ret"), sym("dst")]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("dlen"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("val->i64"), sym("dst")]], 3]
                        ],
                        vec![sym("total"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("dlen"), 23], -8]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("sb"), 2],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            vec![
                                sym("+"),
                                1,
                                vec![sym("+"), vec![sym("shr"), sym("total"), 6], vec![sym("shr"), sym("cnt"), 6]]
                            ]
                        ]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("obj"), sym("i64"), vec![sym("call"), "rt_alloc", sym("total")]],
                            vec![sym("dsrc"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("dst")], 5]]
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 8]],
                            vec![sym("i64->ptr"), vec![sym("+"), sym("dsrc"), 8]],
                            vec![sym("-"), sym("total"), 8]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("obj")],
                            0,
                            vec![sym("or"), vec![sym("shl"), sym("total"), 8], 248]
                        ],
                        vec![
                            sym("memcpy"),
                            vec![sym("i64->ptr"), vec![sym("+"), vec![sym("+"), sym("obj"), 16], sym("doff")]],
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("src")], 11], sym("soff")]
                            ],
                            sym("cnt")
                        ],
                        vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("obj"), 5]]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_copy",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff_v"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("soff_v"), sym("val")],
                vec![sym("cnt_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("dw"), sym("i64"), vec![sym("val->i64"), sym("dst")]],
                    vec![sym("sw"), sym("i64"), vec![sym("val->i64"), sym("src")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("dw"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], -5], 248],
                        248
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("sw"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("sw")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sw")], -5], 248],
                        248
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("sw")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![
                            sym("and"),
                            vec![
                                sym("or"),
                                vec![sym("val->i64"), sym("doff_v")],
                                vec![sym("or"), vec![sym("val->i64"), sym("soff_v")], vec![sym("val->i64"), sym("cnt_v")]]
                            ],
                            7
                        ],
                        0
                    ],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("doff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("doff_v")], 3]],
                        vec![sym("soff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("soff_v")], 3]],
                        vec![sym("cnt"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("cnt_v")], 3]]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], 3]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("u>"), sym("doff"), sym("dlen")],
                                vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("dlen"), sym("doff")]]
                            ],
                            vec![sym("tailcall"), "rt_prim_oob_val"]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sw")], 3]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("u>"), sym("soff"), sym("slen")],
                                vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("slen"), sym("soff")]]
                            ],
                            vec![sym("tailcall"), "rt_prim_oob_val"]
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("cnt"), 0], vec![sym("ret"), sym("dst")]],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("=="), sym("dw"), sym("sw")], vec![sym("=="), sym("doff"), sym("soff")]],
                        vec![sym("ret"), sym("dst")]
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1f_u8_copy",
                        sym("dst"),
                        sym("doff"),
                        sym("src"),
                        sym("soff"),
                        sym("cnt"),
                        0
                    ]
                ]
            ]
        ]
    ], vec![xa_air_rt_w1f_fbip_u8_vec_copy_routine()])
}

/// u8-vec fill, eq-range, and u8-vec/i32-vec clone helpers.
// local
fn xa_air_rt_w1f_u8_fill_eq_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1f_u8_fill",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("off_v"), sym("val")],
                vec![sym("cnt_v"), sym("val")],
                vec![sym("byte_v"), sym("val")],
                vec![sym("affine"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("dw"), sym("i64"), vec![sym("val->i64"), sym("dst")]]],
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), sym("dw"), 7], 5],
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], -5], 248],
                        248
                    ],
                    vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![
                            sym("and"),
                            vec![sym("or"), vec![sym("val->i64"), sym("off_v")], vec![sym("val->i64"), sym("cnt_v")]],
                            7
                        ],
                        0
                    ],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("off"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("off_v")], 3]],
                        vec![sym("cnt"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("cnt_v")], 3]],
                        vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>"), sym("off"), sym("dlen")],
                            vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("dlen"), sym("off")]]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("byte_v")], 7], 0],
                        vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("cnt"), 0], vec![sym("ret"), sym("dst")]],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("bv"),
                                sym("i8"),
                                vec![sym("trunc"), sym("i8"), vec![sym("sar"), vec![sym("val->i64"), sym("byte_v")], 3]]
                            ],
                            vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]],
                            vec![sym("obj"), sym("i64"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("affine"), 0],
                                vec![sym("!="), sym("sb"), 2],
                                vec![
                                    sym("=="),
                                    vec![sym("call"), "rt_w1d_vec_writable", vec![sym("-"), vec![sym("val->i64"), sym("dst")], 5]],
                                    1
                                ]
                            ],
                            vec![sym("set!"), sym("obj"), vec![sym("-"), vec![sym("val->i64"), sym("dst")], 5]],
                            vec![
                                sym("let"),
                                vec![vec![sym("total"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("dlen"), 23], -8]]],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sb"), 2],
                                    vec![
                                        sym("call-void"),
                                        "rt_w1d_sb_charge",
                                        vec![
                                            sym("+"),
                                            1,
                                            vec![sym("+"), vec![sym("shr"), sym("total"), 6], vec![sym("shr"), sym("cnt"), 6]]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("obj"), vec![sym("call"), "rt_alloc", sym("total")]],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("dsrc"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("dst")], 5]]],
                                    vec![
                                        sym("memcpy"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 8]],
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("dsrc"), 8]],
                                        vec![sym("-"), sym("total"), 8]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), sym("obj")],
                                        0,
                                        vec![sym("or"), vec![sym("shl"), sym("total"), 8], 248]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("dp"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("obj"), 16], sym("off")]],
                                vec![sym("res"), sym("val"), vec![sym("i64->val"), vec![sym("or"), sym("obj"), 5]]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("cnt"), 128],
                                vec![
                                    sym("tailcall"),
                                    "rt_w1f_u8_fill_avx_ret",
                                    sym("res"),
                                    sym("dp"),
                                    vec![sym("zext"), sym("i64"), sym("bv")],
                                    sym("cnt")
                                ],
                                vec![
                                    sym("tailcall"),
                                    "rt_w1f_u8_fill_short",
                                    sym("res"),
                                    sym("dp"),
                                    vec![sym("zext"), sym("i64"), sym("bv")],
                                    sym("cnt")
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_fill",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("off"), sym("val")],
                vec![sym("cnt"), sym("val")],
                vec![sym("b"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![sym("tailcall"), "rt_w1f_u8_fill", sym("dst"), sym("off"), sym("cnt"), sym("b"), 0]
        ],
        vec![
            sym("routine"),
            "rt_fbip_u8_vec_fill",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("off_v"), sym("val")],
                vec![sym("cnt_v"), sym("val")],
                vec![sym("byte_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("dw"), sym("i64"), vec![sym("val->i64"), sym("dst")]],
                    vec![sym("wo"), sym("i64"), vec![sym("val->i64"), sym("off_v")]],
                    vec![sym("wc"), sym("i64"), vec![sym("val->i64"), sym("cnt_v")]],
                    vec![sym("wb"), sym("i64"), vec![sym("val->i64"), sym("byte_v")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("!="), vec![sym("and"), sym("dw"), 7], 5],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], -5], 248],
                            248
                        ],
                        vec![
                            sym("!="),
                            vec![sym("and"), vec![sym("or"), vec![sym("or"), sym("wo"), sym("wc")], sym("wb")], 7],
                            0
                        ]
                    ],
                    vec![sym("tailcall"), "rt_w1f_u8_fill", sym("dst"), sym("off_v"), sym("cnt_v"), sym("byte_v"), 1]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("off"), sym("i64"), vec![sym("sar"), sym("wo"), 3]],
                        vec![sym("cnt"), sym("i64"), vec![sym("sar"), sym("wc"), 3]],
                        vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>"), sym("off"), sym("dlen")],
                            vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("dlen"), sym("off")]]
                        ],
                        vec![sym("tailcall"), "rt_w1f_u8_fill", sym("dst"), sym("off_v"), sym("cnt_v"), sym("byte_v"), 1]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("cnt"), 0], vec![sym("ret"), sym("dst")]],
                    vec![
                        sym("let"),
                        vec![vec![sym("obj0"), sym("i64"), vec![sym("-"), sym("dw"), 5]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                                vec![sym("u<"), sym("obj0"), vec![sym("tc-load"), sym("nursery-start")]],
                                vec![sym("u<"), sym("obj0"), vec![sym("tc-load"), sym("arena-base")]],
                                vec![sym("u>="), sym("obj0"), vec![sym("tc-load"), sym("nursery-end")]]
                            ],
                            vec![sym("tailcall"), "rt_w1f_u8_fill", sym("dst"), sym("off_v"), sym("cnt_v"), sym("byte_v"), 1]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("dp"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("dw"), 11], sym("off")]],
                            vec![sym("bv"), sym("i64"), vec![sym("and"), vec![sym("sar"), sym("wb"), 3], 255]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u>"), sym("cnt"), 128],
                            vec![sym("tailcall"), "rt_w1f_u8_fill_avx_ret", sym("dst"), sym("dp"), sym("bv"), sym("cnt")],
                            vec![sym("tailcall"), "rt_w1f_u8_fill_short", sym("dst"), sym("dp"), sym("bv"), sym("cnt")]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1f_u8_eq_range_sb",
            vec![
                vec![sym("a"), sym("val")],
                vec![sym("aoff"), sym("i64")],
                vec![sym("b"), sym("val")],
                vec![sym("boff"), sym("i64")],
                vec![sym("cnt"), sym("i64")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("cnt"), 6]]],
            vec![sym("if"), vec![sym("=="), sym("cnt"), 0], vec![sym("ret"), vec![sym("true")]]],
            vec![
                sym("let"),
                vec![
                    vec![sym("aw"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("bw"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("=="), sym("aw"), sym("bw")], vec![sym("=="), sym("aoff"), sym("boff")]],
                    vec![sym("ret"), vec![sym("true")]]
                ],
                vec![
                    sym("tailcall"),
                    "rt_w1d_eq_bytes_val",
                    vec![sym("+"), vec![sym("+"), sym("aw"), 11], sym("aoff")],
                    sym("cnt"),
                    vec![sym("+"), vec![sym("+"), sym("bw"), 11], sym("boff")],
                    sym("cnt")
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_eq_range",
            vec![
                vec![sym("a"), sym("val")],
                vec![sym("aoff_v"), sym("val")],
                vec![sym("b"), sym("val")],
                vec![sym("boff_v"), sym("val")],
                vec![sym("cnt_v"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![
                    vec![sym("aw"), sym("i64"), vec![sym("val->i64"), sym("a")]],
                    vec![sym("bw"), sym("i64"), vec![sym("val->i64"), sym("b")]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("or"), vec![sym("and"), sym("aw"), 7], vec![sym("shl"), vec![sym("and"), sym("bw"), 7], 3]],
                        45
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("and"), sym("aw"), 7], 5],
                            vec![
                                sym("!="),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("aw")], -5], 248],
                                248
                            ]
                        ],
                        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("aw")],
                        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("bw")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![
                            sym("or"),
                            vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("aw")], -5], 248],
                            vec![
                                sym("shl"),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bw")], -5], 248],
                                8
                            ]
                        ],
                        63736
                    ],
                    vec![
                        sym("tailcall"),
                        "rt_w1d_err_not_u8v_val",
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("aw")], -5], 248],
                                248
                            ],
                            sym("aw"),
                            sym("bw")
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![
                            sym("and"),
                            vec![
                                sym("or"),
                                vec![sym("val->i64"), sym("aoff_v")],
                                vec![sym("or"), vec![sym("val->i64"), sym("boff_v")], vec![sym("val->i64"), sym("cnt_v")]]
                            ],
                            7
                        ],
                        0
                    ],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("aoff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("aoff_v")], 3]],
                        vec![sym("boff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("boff_v")], 3]],
                        vec![sym("cnt"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("cnt_v")], 3]],
                        vec![sym("alen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("aw")], 3]],
                        vec![sym("blen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bw")], 3]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>"), sym("aoff"), sym("alen")],
                            vec![sym("u>"), sym("boff"), sym("blen")],
                            vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("alen"), sym("aoff")]],
                            vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("blen"), sym("boff")]]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), vec![sym("tc-load"), sym("sandbox")], 2],
                        vec![
                            sym("tailcall"),
                            "rt_w1f_u8_eq_range_sb",
                            sym("a"),
                            sym("aoff"),
                            sym("b"),
                            sym("boff"),
                            sym("cnt")
                        ]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("cnt"), 0], vec![sym("ret"), vec![sym("true")]]],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("=="), sym("aw"), sym("bw")], vec![sym("=="), sym("aoff"), sym("boff")]],
                        vec![sym("ret"), vec![sym("true")]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("pa"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("aw"), 11], sym("aoff")]],
                            vec![sym("pb"), sym("i64"), vec![sym("+"), vec![sym("+"), sym("bw"), 11], sym("boff")]]
                        ],
                        vec![
                            sym("impl"),
                            vec![
                                sym("x86-64"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym(">="), sym("cnt"), 64],
                                        vec![
                                            sym("!="),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                            0
                                        ]
                                    ],
                                    vec![
                                        sym("tailcall"),
                                        "rt_w1x_eq_bytes_avx_val",
                                        vec![sym("i64->ptr"), sym("pa")],
                                        vec![sym("i64->ptr"), sym("pb")],
                                        sym("cnt")
                                    ]
                                ],
                                vec![sym("tailcall"), "rt_w1d_eq_bytes_val", sym("pa"), sym("cnt"), sym("pb"), sym("cnt")]
                            ],
                            vec![
                                sym("portable"),
                                vec![sym("tailcall"), "rt_w1d_eq_bytes_val", sym("pa"), sym("cnt"), sym("pb"), sym("cnt")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1f_clone_u8v",
            vec![vec![sym("dst"), sym("val")], vec![sym("dlen"), sym("i64")], vec![sym("sb"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![vec![sym("total"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("dlen"), 23], -8]]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sb"), 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("shr"), sym("total"), 6]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("obj"), sym("i64"), vec![sym("call"), "rt_alloc", sym("total")]],
                        vec![sym("dsrc"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("dst")], 5]]
                    ],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 8]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("dsrc"), 8]],
                        vec![sym("-"), sym("total"), 8]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("obj")],
                        0,
                        vec![sym("or"), vec![sym("shl"), sym("total"), 8], 248]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("obj"), 5]]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1f_clone_i32v",
            vec![vec![sym("dst"), sym("val")], vec![sym("dlen"), sym("i64")], vec![sym("sb"), sym("i64")]],
            sym("->"),
            vec![sym("val")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("total"),
                        sym("i64"),
                        vec![sym("and"), vec![sym("+"), vec![sym("shl"), sym("dlen"), 2], 23], -8]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("sb"), 2],
                    vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("shr"), sym("total"), 6]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("obj"), sym("i64"), vec![sym("call"), "rt_alloc", sym("total")]],
                        vec![sym("dsrc"), sym("i64"), vec![sym("-"), vec![sym("val->i64"), sym("dst")], 5]]
                    ],
                    vec![
                        sym("memcpy"),
                        vec![sym("i64->ptr"), vec![sym("+"), sym("obj"), 8]],
                        vec![sym("i64->ptr"), vec![sym("+"), sym("dsrc"), 8]],
                        vec![sym("-"), sym("total"), 8]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        vec![sym("i64->ptr"), sym("obj")],
                        0,
                        vec![sym("or"), vec![sym("shl"), sym("total"), 8], 184]
                    ],
                    vec![sym("ret"), vec![sym("i64->val"), vec![sym("or"), sym("obj"), 5]]]
                ]
            ]
        ]
    ]
}

/// Hardware leaf stubs for R4 byte-lane builtins (replaced by hand-assembled AVX2/SSSE3 or NEON leaves).
// local
fn xa_air_rt_w1f_r4_hw_stubs() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_r4_byte_op_hw",
            vec![
                vec![sym("op"), sym("i64")],
                vec![sym("dst"), sym("i64")],
                vec![sym("a"), sym("i64")],
                vec![sym("b"), sym("i64")],
                vec![sym("cnt"), sym("i64")],
                vec![sym("mode"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_r4_swizzle4_hw",
            vec![
                vec![sym("dst"), sym("i64")],
                vec![sym("src"), sym("i64")],
                vec![sym("perm"), sym("i64")],
                vec![sym("cnt"), sym("i64")],
                vec![sym("mode"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_r4_deinterleave_hw",
            vec![
                vec![sym("dst"), sym("i64")],
                vec![sym("dstr"), sym("i64")],
                vec![sym("src"), sym("i64")],
                vec![sym("ch"), sym("i64")],
                vec![sym("cnt"), sym("i64")],
                vec![sym("mode"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_r4_interleave_hw",
            vec![
                vec![sym("dst"), sym("i64")],
                vec![sym("src"), sym("i64")],
                vec![sym("sstr"), sym("i64")],
                vec![sym("ch"), sym("i64")],
                vec![sym("cnt"), sym("i64")],
                vec![sym("mode"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_r4_macc_u8_hw",
            vec![
                vec![sym("dst"), sym("i64")],
                vec![sym("ptrs"), sym("i64")],
                vec![sym("spec"), sym("i64")],
                vec![sym("cnt"), sym("i64")],
                vec![sym("mode"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_r4_resample_h_hw",
            vec![
                vec![sym("dst16"), sym("i64")],
                vec![sym("src"), sym("i64")],
                vec![sym("tidx"), sym("i64")],
                vec![sym("tw"), sym("i64")],
                vec![sym("toff"), sym("i64")],
                vec![sym("params"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_r4_resample_v16_hw",
            vec![
                vec![sym("dst"), sym("i64")],
                vec![sym("hbuf"), sym("i64")],
                vec![sym("hstr"), sym("i64")],
                vec![sym("tidx"), sym("i64")],
                vec![sym("tw"), sym("i64")],
                vec![sym("desc"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
            vec![sym("ret"), 0]
        ]
    ]
}

/// u8-vec byte-op and 256-entry LUT routines.
// local
fn xa_air_rt_w1f_u8_byte_lut_routines() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w1f_u8_byte_op_sw",
        vec![
            vec![sym("op"), sym("i64")],
            vec![sym("dp"), sym("i64")],
            vec![sym("ap"), sym("i64")],
            vec![sym("bp"), sym("i64")],
            vec![sym("cnt"), sym("i64")],
            vec![sym("bwd"), sym("i64")]
        ],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("i"),
                    sym("i64"),
                    vec![sym("if"), vec![sym("!="), sym("bwd"), 0], vec![sym("-"), sym("cnt"), 1], 0]
                ],
                vec![sym("step"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("bwd"), 0], -1, 1]],
                vec![sym("rem"), sym("i64"), sym("cnt")]
            ],
            vec![
                sym("while"),
                vec![sym(">"), sym("rem"), 0],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("x"),
                            sym("i64"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("ap")], sym("i")]
                            ]
                        ],
                        vec![
                            sym("y"),
                            sym("i64"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("bp")], sym("i")]
                            ]
                        ],
                        vec![
                            sym("r"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("op"), 0],
                                vec![sym("+"), sym("x"), sym("y")],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("op"), 1],
                                    vec![sym("-"), sym("x"), sym("y")],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("op"), 2],
                                        vec![sym("shr"), vec![sym("+"), sym("x"), sym("y")], 1],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("op"), 3],
                                            vec![
                                                sym("if"),
                                                vec![sym(">="), sym("x"), sym("y")],
                                                vec![sym("-"), sym("x"), sym("y")],
                                                vec![sym("-"), sym("y"), sym("x")]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("=="), sym("op"), 4],
                                                vec![sym("if"), vec![sym("<"), sym("x"), sym("y")], sym("x"), sym("y")],
                                                vec![sym("if"), vec![sym(">"), sym("x"), sym("y")], sym("x"), sym("y")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i8"),
                        vec![sym("i64->ptr"), sym("dp")],
                        sym("i"),
                        vec![sym("trunc"), sym("i8"), sym("r")]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), sym("step")]],
                vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 1]]
            ]
        ]
    ], vec![sym("routine"), "rt_w1f_u8_byte_op", vec![
        vec![sym("op_v"), sym("val")],
        vec![sym("dst"), sym("val")],
        vec![sym("doff_v"), sym("val")],
        vec![sym("a"), sym("val")],
        vec![sym("aoff_v"), sym("val")],
        vec![sym("b"), sym("val")],
        vec![sym("boff_v"), sym("val")],
        vec![sym("cnt_v"), sym("val")],
        vec![sym("affine"), sym("i64")]
    ], sym("->"), vec![sym("val")], vec![sym("let"), vec![
        vec![sym("dw"), sym("i64"), vec![sym("val->i64"), sym("dst")]],
        vec![sym("aw"), sym("i64"), vec![sym("val->i64"), sym("a")]],
        vec![sym("bw"), sym("i64"), vec![sym("val->i64"), sym("b")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("dw"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], -5], 248],
                248
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
    ], vec![sym("let"), vec![
        vec![sym("atg"), sym("i64"), vec![sym("and"), sym("aw"), 7]],
        vec![sym("btg"), sym("i64"), vec![sym("and"), sym("bw"), 7]]
    ], vec![
        sym("if"),
        vec![
            sym("and"),
            vec![sym("!="), sym("atg"), 2],
            vec![
                sym("or"),
                vec![sym("!="), sym("atg"), 5],
                vec![
                    sym("!="),
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("aw")], -5], 248],
                    248
                ]
            ]
        ],
        vec![sym("tailcall"), "rt_err_type_val"]
    ], vec![
        sym("if"),
        vec![
            sym("and"),
            vec![sym("!="), sym("btg"), 2],
            vec![
                sym("or"),
                vec![sym("!="), sym("btg"), 5],
                vec![
                    sym("!="),
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bw")], -5], 248],
                    248
                ]
            ]
        ],
        vec![sym("tailcall"), "rt_err_type_val"]
    ], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("op_v")], 7], 0],
        vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
    ], vec![
        sym("if"),
        vec![
            sym("!="),
            vec![
                sym("and"),
                vec![
                    sym("or"),
                    vec![sym("val->i64"), sym("doff_v")],
                    vec![
                        sym("or"),
                        vec![sym("val->i64"), sym("aoff_v")],
                        vec![sym("or"), vec![sym("val->i64"), sym("boff_v")], vec![sym("val->i64"), sym("cnt_v")]]
                    ]
                ],
                7
            ],
            0
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![
        sym("let*"),
        vec![
            vec![sym("op"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("op_v")], 3]],
            vec![sym("doff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("doff_v")], 3]],
            vec![sym("aoff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("aoff_v")], 3]],
            vec![sym("boff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("boff_v")], 3]],
            vec![sym("cnt"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("cnt_v")], 3]],
            vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], 3]],
            vec![
                sym("alen"),
                sym("i64"),
                vec![
                    sym("if"),
                    vec![sym("=="), sym("atg"), 2],
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("aw")], 6],
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("aw")], 3]
                ]
            ],
            vec![
                sym("blen"),
                sym("i64"),
                vec![
                    sym("if"),
                    vec![sym("=="), sym("btg"), 2],
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bw")], 6],
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bw")], 3]
                ]
            ],
            vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("u>"), sym("op"), 5],
                vec![sym("u>"), sym("doff"), sym("dlen")],
                vec![sym("u>"), sym("aoff"), sym("alen")],
                vec![sym("u>"), sym("boff"), sym("blen")],
                vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("dlen"), sym("doff")]],
                vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("alen"), sym("aoff")]],
                vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("blen"), sym("boff")]]
            ],
            vec![sym("tailcall"), "rt_prim_oob_val"]
        ],
        vec![sym("if"), vec![sym("=="), sym("cnt"), 0], vec![sym("ret"), sym("dst")]],
        vec![
            sym("if"),
            vec![sym("=="), sym("sb"), 2],
            vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("cnt"), 6]]]
        ],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("bwd_a"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("dw"), sym("aw")],
                            vec![sym("u<"), sym("aoff"), sym("doff")],
                            vec![sym("u<"), vec![sym("-"), sym("doff"), sym("aoff")], sym("cnt")]
                        ],
                        1,
                        0
                    ]
                ],
                vec![
                    sym("fwd_a"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("dw"), sym("aw")],
                            vec![sym("u<"), sym("doff"), sym("aoff")],
                            vec![sym("u<"), vec![sym("-"), sym("aoff"), sym("doff")], sym("cnt")]
                        ],
                        1,
                        0
                    ]
                ],
                vec![
                    sym("bwd_b"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("dw"), sym("bw")],
                            vec![sym("u<"), sym("boff"), sym("doff")],
                            vec![sym("u<"), vec![sym("-"), sym("doff"), sym("boff")], sym("cnt")]
                        ],
                        1,
                        0
                    ]
                ],
                vec![
                    sym("fwd_b"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("dw"), sym("bw")],
                            vec![sym("u<"), sym("doff"), sym("boff")],
                            vec![sym("u<"), vec![sym("-"), sym("boff"), sym("doff")], sym("cnt")]
                        ],
                        1,
                        0
                    ]
                ],
                vec![sym("any_bwd"), sym("i64"), vec![sym("or"), sym("bwd_a"), sym("bwd_b")]],
                vec![sym("any_fwd"), sym("i64"), vec![sym("or"), sym("fwd_a"), sym("fwd_b")]],
                vec![sym("conflict"), sym("i64"), vec![sym("and"), sym("any_bwd"), sym("any_fwd")]],
                vec![
                    sym("in_p"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("affine"), 0],
                            vec![sym("!="), sym("sb"), 2],
                            vec![sym("=="), sym("conflict"), 0],
                            vec![sym("=="), vec![sym("call"), "rt_w1d_vec_writable", vec![sym("-"), sym("dw"), 5]], 1]
                        ],
                        1,
                        0
                    ]
                ],
                vec![
                    sym("out"),
                    sym("val"),
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("in_p"), 0],
                        sym("dst"),
                        vec![sym("call"), "rt_w1f_clone_u8v", sym("dst"), sym("dlen"), sym("sb")]
                    ]
                ],
                vec![
                    sym("dp"),
                    sym("i64"),
                    vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 11], sym("doff")]
                ],
                vec![
                    sym("ap"),
                    sym("i64"),
                    vec![
                        sym("+"),
                        vec![
                            sym("+"),
                            vec![sym("val->i64"), sym("a")],
                            vec![sym("if"), vec![sym("=="), sym("atg"), 2], 14, 11]
                        ],
                        sym("aoff")
                    ]
                ],
                vec![
                    sym("bp"),
                    sym("i64"),
                    vec![
                        sym("+"),
                        vec![
                            sym("+"),
                            vec![sym("val->i64"), sym("b")],
                            vec![sym("if"), vec![sym("=="), sym("btg"), 2], 14, 11]
                        ],
                        sym("boff")
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym("!="), sym("in_p"), 0], vec![sym("!="), sym("any_bwd"), 0]],
                vec![
                    sym("progn"),
                    vec![
                        sym("call-void"),
                        "rt_w1f_u8_byte_op_sw",
                        sym("op"),
                        sym("dp"),
                        sym("ap"),
                        sym("bp"),
                        sym("cnt"),
                        1
                    ],
                    vec![sym("ret"), sym("out")]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("done"), sym("i64"), 0]],
                vec![
                    sym("impl"),
                    vec![
                        sym("wasm32"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("cnt"), 16],
                                vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 1], 0]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("done"), vec![sym("and"), sym("cnt"), -16]],
                                vec![sym("call"), "rt_r4_byte_op_hw", sym("op"), sym("dp"), sym("ap"), sym("bp"), sym("done"), 1]
                            ]
                        ]
                    ],
                    vec![sym("windows"), vec![sym("progn")]],
                    vec![
                        sym("aarch64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("cnt"), 16],
                                vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("done"), vec![sym("and"), sym("cnt"), -16]],
                                vec![sym("call"), "rt_r4_byte_op_hw", sym("op"), sym("dp"), sym("ap"), sym("bp"), sym("done"), 1]
                            ]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("cnt"), 16],
                            vec![
                                sym("let"),
                                vec![vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1f_media_hw_flags"]]],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), vec![sym("and"), sym("fl"), 4], 0],
                                        vec![sym(">="), sym("cnt"), 32]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("done"), vec![sym("and"), sym("cnt"), -32]],
                                        vec![sym("call"), "rt_r4_byte_op_hw", sym("op"), sym("dp"), sym("ap"), sym("bp"), sym("done"), 2]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("fl"), 8], 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("done"), vec![sym("and"), sym("cnt"), -16]],
                                            vec![sym("call"), "rt_r4_byte_op_hw", sym("op"), sym("dp"), sym("ap"), sym("bp"), sym("done"), 1]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("done"), sym("cnt")],
                    vec![
                        sym("call-void"),
                        "rt_w1f_u8_byte_op_sw",
                        sym("op"),
                        vec![sym("+"), sym("dp"), sym("done")],
                        vec![sym("+"), sym("ap"), sym("done")],
                        vec![sym("+"), sym("bp"), sym("done")],
                        vec![sym("-"), sym("cnt"), sym("done")],
                        0
                    ]
                ],
                vec![sym("ret"), sym("out")]
            ]
        ]
    ]]]], vec![sym("routine"), "rt_w1f_u8_lut256", vec![
        vec![sym("dst"), sym("val")],
        vec![sym("doff_v"), sym("val")],
        vec![sym("src"), sym("val")],
        vec![sym("soff_v"), sym("val")],
        vec![sym("lut"), sym("val")],
        vec![sym("cnt_v"), sym("val")],
        vec![sym("affine"), sym("i64")]
    ], sym("->"), vec![sym("val")], vec![sym("let"), vec![
        vec![sym("dw"), sym("i64"), vec![sym("val->i64"), sym("dst")]],
        vec![sym("sw"), sym("i64"), vec![sym("val->i64"), sym("src")]],
        vec![sym("lw"), sym("i64"), vec![sym("val->i64"), sym("lut")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("dw"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], -5], 248],
                248
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("sw"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sw")], -5], 248],
                248
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("sw")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("lw"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("lw")], -5], 248],
                248
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("lw")]
    ], vec![
        sym("if"),
        vec![
            sym("!="),
            vec![
                sym("and"),
                vec![
                    sym("or"),
                    vec![sym("val->i64"), sym("doff_v")],
                    vec![sym("or"), vec![sym("val->i64"), sym("soff_v")], vec![sym("val->i64"), sym("cnt_v")]]
                ],
                7
            ],
            0
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![
        sym("let*"),
        vec![
            vec![sym("doff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("doff_v")], 3]],
            vec![sym("soff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("soff_v")], 3]],
            vec![sym("cnt"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("cnt_v")], 3]],
            vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], 3]],
            vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sw")], 3]],
            vec![sym("llen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("lw")], 3]],
            vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("u<"), sym("llen"), 256],
                vec![sym("u>"), sym("doff"), sym("dlen")],
                vec![sym("u>"), sym("soff"), sym("slen")],
                vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("dlen"), sym("doff")]],
                vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("slen"), sym("soff")]]
            ],
            vec![sym("tailcall"), "rt_prim_oob_val"]
        ],
        vec![sym("if"), vec![sym("=="), sym("cnt"), 0], vec![sym("ret"), sym("dst")]],
        vec![
            sym("if"),
            vec![sym("=="), sym("sb"), 2],
            vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("cnt"), 6]]]
        ],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("ov_lut"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("=="), sym("dw"), sym("lw")], vec![sym("u<"), sym("doff"), 256]],
                        1,
                        0
                    ]
                ],
                vec![
                    sym("ov_src"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("dw"), sym("sw")],
                            vec![sym("u<"), sym("soff"), sym("doff")],
                            vec![sym("u<"), vec![sym("-"), sym("doff"), sym("soff")], sym("cnt")]
                        ],
                        1,
                        0
                    ]
                ],
                vec![
                    sym("in_p"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("affine"), 0],
                            vec![sym("!="), sym("sb"), 2],
                            vec![sym("=="), sym("ov_lut"), 0],
                            vec![sym("=="), sym("ov_src"), 0],
                            vec![sym("=="), vec![sym("call"), "rt_w1d_vec_writable", vec![sym("-"), sym("dw"), 5]], 1]
                        ],
                        1,
                        0
                    ]
                ],
                vec![
                    sym("out"),
                    sym("val"),
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("in_p"), 0],
                        sym("dst"),
                        vec![sym("call"), "rt_w1f_clone_u8v", sym("dst"), sym("dlen"), sym("sb")]
                    ]
                ],
                vec![
                    sym("dp"),
                    sym("i64"),
                    vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 11], sym("doff")]
                ],
                vec![
                    sym("sp"),
                    sym("i64"),
                    vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("src")], 11], sym("soff")]
                ],
                vec![sym("lp"), sym("i64"), vec![sym("+"), vec![sym("val->i64"), sym("lut")], 11]],
                vec![sym("i"), sym("i64"), 0],
                vec![sym("lim8"), sym("i64"), vec![sym("and"), sym("cnt"), -8]]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("lim8")],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("sptr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("sp"), sym("i")]]],
                        vec![sym("dptr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("dp"), sym("i")]]],
                        vec![sym("lptr"), sym("ptr"), vec![sym("i64->ptr"), sym("lp")]]
                    ],
                    vec![
                        sym("store"),
                        sym("i8"),
                        sym("dptr"),
                        0,
                        vec![
                            sym("load"),
                            sym("i8"),
                            sym("lptr"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sptr"), 0]]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i8"),
                        sym("dptr"),
                        1,
                        vec![
                            sym("load"),
                            sym("i8"),
                            sym("lptr"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sptr"), 1]]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i8"),
                        sym("dptr"),
                        2,
                        vec![
                            sym("load"),
                            sym("i8"),
                            sym("lptr"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sptr"), 2]]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i8"),
                        sym("dptr"),
                        3,
                        vec![
                            sym("load"),
                            sym("i8"),
                            sym("lptr"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sptr"), 3]]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i8"),
                        sym("dptr"),
                        4,
                        vec![
                            sym("load"),
                            sym("i8"),
                            sym("lptr"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sptr"), 4]]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i8"),
                        sym("dptr"),
                        5,
                        vec![
                            sym("load"),
                            sym("i8"),
                            sym("lptr"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sptr"), 5]]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i8"),
                        sym("dptr"),
                        6,
                        vec![
                            sym("load"),
                            sym("i8"),
                            sym("lptr"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sptr"), 6]]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i8"),
                        sym("dptr"),
                        7,
                        vec![
                            sym("load"),
                            sym("i8"),
                            sym("lptr"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("sptr"), 7]]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 8]]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("cnt")],
                vec![
                    sym("store"),
                    sym("i8"),
                    vec![sym("i64->ptr"), sym("dp")],
                    sym("i"),
                    vec![
                        sym("load"),
                        sym("i8"),
                        vec![sym("i64->ptr"), sym("lp")],
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sp")], sym("i")]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ],
            vec![sym("ret"), sym("out")]
        ]
    ]]]]
}

/// u8-vec and mut-bytes swizzle4 routines in exact registry order.
// local
fn xa_air_rt_w1f_u8_swizzle_mb_1() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w1f_u8_swizzle4_sw",
        vec![
            vec![sym("dp"), sym("i64")],
            vec![sym("sp"), sym("i64")],
            vec![sym("perm"), sym("i64")],
            vec![sym("cnt"), sym("i64")]
        ],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![sym("s0"), sym("i64"), vec![sym("and"), sym("perm"), 7]],
                vec![sym("s1"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("perm"), 3], 7]],
                vec![sym("s2"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("perm"), 6], 7]],
                vec![sym("s3"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("perm"), 9], 7]],
                vec![sym("i"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("cnt")],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("off"), sym("i64"), vec![sym("shl"), sym("i"), 2]],
                        vec![sym("sptr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("sp"), sym("off")]]],
                        vec![sym("dptr"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("dp"), sym("off")]]],
                        vec![
                            sym("b0"),
                            sym("i8"),
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("s0"), 4],
                                vec![sym("load"), sym("i8"), sym("sptr"), sym("s0")],
                                vec![sym("trunc"), sym("i8"), vec![sym("if"), vec![sym("=="), sym("s0"), 4], 0, 255]]
                            ]
                        ],
                        vec![
                            sym("b1"),
                            sym("i8"),
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("s1"), 4],
                                vec![sym("load"), sym("i8"), sym("sptr"), sym("s1")],
                                vec![sym("trunc"), sym("i8"), vec![sym("if"), vec![sym("=="), sym("s1"), 4], 0, 255]]
                            ]
                        ],
                        vec![
                            sym("b2"),
                            sym("i8"),
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("s2"), 4],
                                vec![sym("load"), sym("i8"), sym("sptr"), sym("s2")],
                                vec![sym("trunc"), sym("i8"), vec![sym("if"), vec![sym("=="), sym("s2"), 4], 0, 255]]
                            ]
                        ],
                        vec![
                            sym("b3"),
                            sym("i8"),
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("s3"), 4],
                                vec![sym("load"), sym("i8"), sym("sptr"), sym("s3")],
                                vec![sym("trunc"), sym("i8"), vec![sym("if"), vec![sym("=="), sym("s3"), 4], 0, 255]]
                            ]
                        ]
                    ],
                    vec![sym("store"), sym("i8"), sym("dptr"), 0, sym("b0")],
                    vec![sym("store"), sym("i8"), sym("dptr"), 1, sym("b1")],
                    vec![sym("store"), sym("i8"), sym("dptr"), 2, sym("b2")],
                    vec![sym("store"), sym("i8"), sym("dptr"), 3, sym("b3")]
                ],
                vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
            ]
        ]
    ], vec![sym("routine"), "rt_w1f_u8_swizzle4", vec![
        vec![sym("dst"), sym("val")],
        vec![sym("doff_v"), sym("val")],
        vec![sym("src"), sym("val")],
        vec![sym("soff_v"), sym("val")],
        vec![sym("perm_v"), sym("val")],
        vec![sym("cnt_v"), sym("val")],
        vec![sym("affine"), sym("i64")]
    ], sym("->"), vec![sym("val")], vec![
        sym("let"),
        vec![
            vec![sym("dw"), sym("i64"), vec![sym("val->i64"), sym("dst")]],
            vec![sym("sw"), sym("i64"), vec![sym("val->i64"), sym("src")]]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), sym("dw"), 7], 5],
                vec![
                    sym("!="),
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], -5], 248],
                    248
                ]
            ],
            vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), sym("sw"), 7], 5],
                vec![
                    sym("!="),
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sw")], -5], 248],
                    248
                ]
            ],
            vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("sw")]
        ],
        vec![
            sym("if"),
            vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("perm_v")], 7], 0],
            vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        vec![
            sym("if"),
            vec![
                sym("!="),
                vec![
                    sym("and"),
                    vec![
                        sym("or"),
                        vec![sym("val->i64"), sym("doff_v")],
                        vec![sym("or"), vec![sym("val->i64"), sym("soff_v")], vec![sym("val->i64"), sym("cnt_v")]]
                    ],
                    7
                ],
                0
            ],
            vec![sym("tailcall"), "rt_prim_oob_val"]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("doff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("doff_v")], 3]],
                vec![sym("soff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("soff_v")], 3]],
                vec![sym("perm"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("perm_v")], 3]],
                vec![sym("cnt"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("cnt_v")], 3]],
                vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], 3]],
                vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sw")], 3]],
                vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("!="), vec![sym("shr"), sym("perm"), 12], 0],
                    vec![sym("u>"), vec![sym("and"), sym("perm"), 7], 5],
                    vec![sym("u>"), vec![sym("and"), vec![sym("shr"), sym("perm"), 3], 7], 5],
                    vec![sym("u>"), vec![sym("and"), vec![sym("shr"), sym("perm"), 6], 7], 5],
                    vec![sym("u>"), vec![sym("and"), vec![sym("shr"), sym("perm"), 9], 7], 5],
                    vec![sym("u>"), sym("doff"), sym("dlen")],
                    vec![sym("u>"), sym("soff"), sym("slen")],
                    vec![sym("u>"), sym("cnt"), vec![sym("shr"), vec![sym("-"), sym("dlen"), sym("doff")], 2]],
                    vec![sym("u>"), sym("cnt"), vec![sym("shr"), vec![sym("-"), sym("slen"), sym("soff")], 2]]
                ],
                vec![sym("tailcall"), "rt_prim_oob_val"]
            ],
            vec![sym("if"), vec![sym("=="), sym("cnt"), 0], vec![sym("ret"), sym("dst")]],
            vec![
                sym("if"),
                vec![sym("=="), sym("sb"), 2],
                vec![
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    vec![sym("+"), 1, vec![sym("shr"), vec![sym("shl"), sym("cnt"), 2], 6]]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("nb"), sym("i64"), vec![sym("shl"), sym("cnt"), 2]],
                    vec![
                        sym("ov"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("dw"), sym("sw")],
                                vec![sym("!="), sym("doff"), sym("soff")],
                                vec![
                                    sym("if"),
                                    vec![sym("u<"), sym("doff"), sym("soff")],
                                    vec![sym("u<"), vec![sym("-"), sym("soff"), sym("doff")], sym("nb")],
                                    vec![sym("u<"), vec![sym("-"), sym("doff"), sym("soff")], sym("nb")]
                                ]
                            ],
                            1,
                            0
                        ]
                    ],
                    vec![
                        sym("in_p"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("affine"), 0],
                                vec![sym("!="), sym("sb"), 2],
                                vec![sym("=="), sym("ov"), 0],
                                vec![sym("=="), vec![sym("call"), "rt_w1d_vec_writable", vec![sym("-"), sym("dw"), 5]], 1]
                            ],
                            1,
                            0
                        ]
                    ],
                    vec![
                        sym("out"),
                        sym("val"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("in_p"), 0],
                            sym("dst"),
                            vec![sym("call"), "rt_w1f_clone_u8v", sym("dst"), sym("dlen"), sym("sb")]
                        ]
                    ],
                    vec![
                        sym("dp"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 11], sym("doff")]
                    ],
                    vec![
                        sym("sp"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("src")], 11], sym("soff")]
                    ],
                    vec![sym("done"), sym("i64"), 0]
                ],
                vec![
                    sym("impl"),
                    vec![
                        sym("wasm32"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("cnt"), 4],
                                vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 1], 0]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("done"), vec![sym("and"), sym("cnt"), -4]],
                                vec![sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 1]
                            ]
                        ]
                    ],
                    vec![sym("windows"), vec![sym("progn")]],
                    vec![
                        sym("aarch64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("cnt"), 4],
                                vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0]
                            ],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("done"), vec![sym("and"), sym("cnt"), -4]],
                                vec![sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 1]
                            ]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("if"),
                            vec![sym(">="), sym("cnt"), 4],
                            vec![
                                sym("let"),
                                vec![vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1f_media_hw_flags"]]],
                                vec![
                                    sym("if"),
                                    vec![sym("and"), vec![sym("!="), vec![sym("and"), sym("fl"), 4], 0], vec![sym(">="), sym("cnt"), 8]],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("done"), vec![sym("and"), sym("cnt"), -8]],
                                        vec![sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 2]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), vec![sym("and"), sym("fl"), 8], 0],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("done"), vec![sym("and"), sym("cnt"), -4]],
                                            vec![sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 1]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("done"), sym("cnt")],
                    vec![
                        sym("call-void"),
                        "rt_w1f_u8_swizzle4_sw",
                        vec![sym("+"), sym("dp"), vec![sym("shl"), sym("done"), 2]],
                        vec![sym("+"), sym("sp"), vec![sym("shl"), sym("done"), 2]],
                        sym("perm"),
                        vec![sym("-"), sym("cnt"), sym("done")]
                    ]
                ],
                vec![sym("ret"), sym("out")]
            ]
        ]
    ]], vec![
        sym("routine"),
        "rt_mut_bytes_swizzle4",
        vec![
            vec![sym("dst"), sym("val")],
            vec![sym("doff_v"), sym("val")],
            vec![sym("src"), sym("val")],
            vec![sym("soff_v"), sym("val")],
            vec![sym("perm_v"), sym("val")],
            vec![sym("cnt_v"), sym("val")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("if"),
            vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("perm_v")], 7], 0],
            vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        vec![
            sym("if"),
            vec![
                sym("!="),
                vec![
                    sym("and"),
                    vec![
                        sym("or"),
                        vec![sym("val->i64"), sym("doff_v")],
                        vec![sym("or"), vec![sym("val->i64"), sym("soff_v")], vec![sym("val->i64"), sym("cnt_v")]]
                    ],
                    7
                ],
                0
            ],
            vec![sym("tailcall"), "rt_prim_oob_val"]
        ],
        vec![
            sym("let-mv"),
            vec![vec![sym("dbase"), sym("i64")], vec![sym("dlen"), sym("i64")]],
            vec![sym("call"), "rt_mut_bytes_resolve", sym("dst")],
            vec![
                sym("let-mv"),
                vec![vec![sym("sbase"), sym("i64")], vec![sym("slen"), sym("i64")]],
                vec![sym("call"), "rt_mut_bytes_src_resolve", sym("src")],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("doff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("doff_v")], 3]],
                        vec![sym("soff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("soff_v")], 3]],
                        vec![sym("perm"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("perm_v")], 3]],
                        vec![sym("cnt"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("cnt_v")], 3]],
                        vec![sym("nb"), sym("i64"), vec![sym("shl"), sym("cnt"), 2]],
                        vec![sym("dp"), sym("i64"), vec![sym("+"), sym("dbase"), sym("doff")]],
                        vec![sym("sp"), sym("i64"), vec![sym("+"), sym("sbase"), sym("soff")]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("shr"), sym("perm"), 12], 0],
                            vec![sym("u>"), vec![sym("and"), sym("perm"), 7], 5],
                            vec![sym("u>"), vec![sym("and"), vec![sym("shr"), sym("perm"), 3], 7], 5],
                            vec![sym("u>"), vec![sym("and"), vec![sym("shr"), sym("perm"), 6], 7], 5],
                            vec![sym("u>"), vec![sym("and"), vec![sym("shr"), sym("perm"), 9], 7], 5],
                            vec![sym("u>"), sym("doff"), sym("dlen")],
                            vec![sym("u>"), sym("soff"), sym("slen")],
                            vec![sym("u>"), sym("cnt"), vec![sym("shr"), vec![sym("-"), sym("dlen"), sym("doff")], 2]],
                            vec![sym("u>"), sym("cnt"), vec![sym("shr"), vec![sym("-"), sym("slen"), sym("soff")], 2]],
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("dp"), sym("sp")],
                                vec![
                                    sym("if"),
                                    vec![sym("u<"), sym("dp"), sym("sp")],
                                    vec![sym("u<"), vec![sym("-"), sym("sp"), sym("dp")], sym("nb")],
                                    vec![sym("u<"), vec![sym("-"), sym("dp"), sym("sp")], sym("nb")]
                                ]
                            ]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![sym("if"), vec![sym("=="), sym("cnt"), 0], vec![sym("ret"), sym("dst")]],
                    vec![
                        sym("let"),
                        vec![vec![sym("done"), sym("i64"), 0]],
                        vec![
                            sym("impl"),
                            vec![
                                sym("wasm32"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym(">="), sym("cnt"), 4],
                                        vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 1], 0]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("done"), vec![sym("and"), sym("cnt"), -4]],
                                        vec![sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 1]
                                    ]
                                ]
                            ],
                            vec![sym("windows"), vec![sym("progn")]],
                            vec![
                                sym("aarch64"),
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym(">="), sym("cnt"), 4],
                                        vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("done"), vec![sym("and"), sym("cnt"), -4]],
                                        vec![sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 1]
                                    ]
                                ]
                            ],
                            vec![
                                sym("portable"),
                                vec![
                                    sym("let"),
                                    vec![vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1f_media_hw_flags"]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym(">="), sym("cnt"), 8], vec![sym("!="), vec![sym("and"), sym("fl"), 4], 0]],
                                        vec![
                                            sym("progn"),
                                            vec![sym("set!"), sym("done"), vec![sym("and"), sym("cnt"), -8]],
                                            vec![sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 2]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("and"), vec![sym(">="), sym("cnt"), 4], vec![sym("!="), vec![sym("and"), sym("fl"), 8], 0]],
                                            vec![
                                                sym("progn"),
                                                vec![sym("set!"), sym("done"), vec![sym("and"), sym("cnt"), -4]],
                                                vec![sym("call"), "rt_r4_swizzle4_hw", sym("dp"), sym("sp"), sym("perm"), sym("done"), 1]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("done"), sym("cnt")],
                            vec![
                                sym("call-void"),
                                "rt_w1f_u8_swizzle4_sw",
                                vec![sym("+"), sym("dp"), vec![sym("shl"), sym("done"), 2]],
                                vec![sym("+"), sym("sp"), vec![sym("shl"), sym("done"), 2]],
                                sym("perm"),
                                vec![sym("-"), sym("cnt"), sym("done")]
                            ]
                        ],
                        vec![sym("ret"), sym("dst")]
                    ]
                ]
            ]
        ]
    ]]
}

/// mut-bytes VP8 fancy upsample and 4:2:0 strip routines.
// local
fn xa_air_rt_w1f_mb_part_2() -> Val {
    vec![vec![sym("routine"), "rt_mut_bytes_vp8_fancy_strip", vec![
        vec![sym("dst"), sym("val")],
        vec![sym("dbase"), sym("i64")],
        vec![sym("dlen"), sym("i64")],
        vec![sym("doff"), sym("i64")],
        vec![sym("rbase"), sym("i64")],
        vec![sym("rlen"), sym("i64")],
        vec![sym("roff"), sym("i64")],
        vec![sym("pbase"), sym("i64")],
        vec![sym("plen"), sym("i64")],
        vec![sym("poff"), sym("i64")],
        vec![sym("rb"), sym("i64")]
    ], sym("->"), vec![sym("val")], vec![sym("attrs"), sym("noguard")], vec![sym("let*"), vec![
        vec![sym("slot"), sym("i64"), vec![sym("and"), sym("roff"), 255]],
        vec![sym("rend"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("roff"), 8], 255]],
        vec![sym("hnext"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("roff"), 16], 1]],
        vec![sym("htop"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("roff"), 17], 1]],
        vec![sym("nf"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("roff"), 18], 1]],
        vec![sym("yst"), sym("i64"), vec![sym("shr"), sym("roff"), 24]],
        vec![sym("uvst"), sym("i64"), sym("poff")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("<"), sym("roff"), 0],
            vec![sym("<"), sym("rb"), 1],
            vec![sym(">"), sym("rb"), 16384],
            vec![sym("<"), sym("yst"), sym("rb")],
            vec![sym(">"), sym("yst"), 32768],
            vec![sym("<"), sym("uvst"), vec![sym("shr"), vec![sym("+"), sym("rb"), 1], 1]],
            vec![sym(">"), sym("uvst"), 16384],
            vec![sym("<"), sym("slot"), 0],
            vec![sym(">"), sym("slot"), 1],
            vec![sym("<"), sym("rend"), 1],
            vec![sym(">"), sym("rend"), 16],
            vec![sym("u>"), sym("doff"), sym("dlen")]
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("let*"), vec![
        vec![sym("dreq"), sym("i64"), vec![sym("*"), sym("rend"), vec![sym("shl"), sym("rb"), 2]]],
        vec![
            sym("rreq"),
            sym("i64"),
            vec![sym("*"), vec![sym("+"), vec![sym("shl"), sym("slot"), 4], sym("rend")], sym("yst")]
        ],
        vec![sym("preq"), sym("i64"), vec![sym("*"), 20, sym("uvst")]],
        vec![sym("dp_b"), sym("i64"), vec![sym("+"), sym("dbase"), sym("doff")]],
        vec![
            sym("yp_b"),
            sym("i64"),
            vec![sym("+"), sym("rbase"), vec![sym("*"), vec![sym("shl"), sym("slot"), 4], sym("yst")]]
        ],
        vec![sym("uv_b"), sym("i64"), sym("pbase")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("u>"), sym("dreq"), vec![sym("-"), sym("dlen"), sym("doff")]],
            vec![sym("u>"), sym("rreq"), sym("rlen")],
            vec![sym("u>"), sym("preq"), sym("plen")],
            vec![
                sym("if"),
                vec![sym("u<"), sym("dp_b"), sym("rbase")],
                vec![sym("u<"), vec![sym("-"), sym("rbase"), sym("dp_b")], sym("dreq")],
                vec![sym("u<"), vec![sym("-"), sym("dp_b"), sym("rbase")], sym("rreq")]
            ],
            vec![
                sym("if"),
                vec![sym("u<"), sym("dp_b"), sym("uv_b")],
                vec![sym("u<"), vec![sym("-"), sym("uv_b"), sym("dp_b")], sym("dreq")],
                vec![sym("u<"), vec![sym("-"), sym("dp_b"), sym("uv_b")], sym("preq")]
            ]
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![
        sym("let"),
        vec![
            vec![sym("v_off"), sym("i64"), vec![sym("*"), 10, sym("uvst")]],
            vec![sym("use_avx"), sym("i64"), 0],
            vec![sym("r"), sym("i64"), 0]
        ],
        vec![
            sym("impl"),
            vec![sym("wasm32"), vec![sym("progn")]],
            vec![sym("windows"), vec![sym("progn")]],
            vec![
                sym("aarch64"),
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0],
                    vec![sym("set!"), sym("use_avx"), 1]
                ]
            ],
            vec![
                sym("portable"),
                vec![
                    sym("if"),
                    vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0],
                    vec![sym("set!"), sym("use_avx"), 1]
                ]
            ]
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("r"), sym("rend")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("dp_r"),
                        sym("i64"),
                        vec![sym("+"), sym("dp_b"), vec![sym("*"), sym("r"), vec![sym("shl"), sym("rb"), 2]]]
                    ],
                    vec![sym("yp_r"), sym("i64"), vec![sym("+"), sym("yp_b"), vec![sym("*"), sym("r"), sym("yst")]]],
                    vec![
                        sym("u0p"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            sym("uv_b"),
                            vec![sym("*"), vec![sym("+"), 1, vec![sym("shr"), sym("r"), 1]], sym("uvst")]
                        ]
                    ],
                    vec![
                        sym("dmode"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("nf"), 0],
                            3,
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("and"), sym("r"), 1], 0],
                                vec![sym("if"), vec![sym("or"), vec![sym(">"), sym("r"), 0], vec![sym("!="), sym("htop"), 0]], 2, 0],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("<"), vec![sym("+"), sym("r"), 1], sym("rend")],
                                        vec![sym("!="), sym("hnext"), 0]
                                    ],
                                    1,
                                    0
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("u1p"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("dmode"), 1],
                            vec![sym("+"), sym("u0p"), sym("uvst")],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("dmode"), 2],
                                vec![sym("-"), sym("u0p"), sym("uvst")],
                                sym("u0p")
                            ]
                        ]
                    ],
                    vec![sym("v0p"), sym("i64"), vec![sym("+"), sym("u0p"), sym("v_off")]],
                    vec![sym("v1p"), sym("i64"), vec![sym("+"), sym("u1p"), sym("v_off")]],
                    vec![sym("done"), sym("i64"), 0]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("use_avx"), 1],
                    vec![
                        sym("impl"),
                        vec![sym("wasm32"), vec![sym("progn")]],
                        vec![sym("windows"), vec![sym("progn")]],
                        vec![
                            sym("aarch64"),
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("fbm"),
                                        sym("i64"),
                                        vec![
                                            sym("or"),
                                            10,
                                            vec![
                                                sym("or"),
                                                vec![sym("shl"), 15, 4],
                                                vec![
                                                    sym("or"),
                                                    512,
                                                    vec![sym("or"), vec![sym("shl"), sym("dmode"), 12], vec![sym("shl"), sym("uvst"), 16]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("hd"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_r5_color_hw", sym("fbm"), sym("dp_r"), sym("yp_r"), sym("u0p"), sym("rb")]
                                    ]
                                ],
                                vec![sym("if"), vec![sym(">"), sym("hd"), 0], vec![sym("set!"), sym("done"), sym("hd")]]
                            ]
                        ],
                        vec![
                            sym("portable"),
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("fbm"),
                                        sym("i64"),
                                        vec![
                                            sym("or"),
                                            10,
                                            vec![
                                                sym("or"),
                                                vec![sym("shl"), 15, 4],
                                                vec![
                                                    sym("or"),
                                                    512,
                                                    vec![sym("or"), vec![sym("shl"), sym("dmode"), 12], vec![sym("shl"), sym("uvst"), 16]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("hd"),
                                        sym("i64"),
                                        vec![
                                            sym("call"),
                                            "rt_r5_png_unfilter_hw",
                                            sym("fbm"),
                                            sym("dp_r"),
                                            sym("yp_r"),
                                            sym("u0p"),
                                            sym("rb")
                                        ]
                                    ]
                                ],
                                vec![sym("if"), vec![sym(">"), sym("hd"), 0], vec![sym("set!"), sym("done"), sym("hd")]]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("done"), 0],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("d2"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym(">"), vec![sym("+"), sym("done"), 2], sym("rb")],
                                    vec![sym("-"), sym("rb"), 2],
                                    sym("done")
                                ]
                            ]
                        ],
                        vec![
                            sym("call-void"),
                            "rt_w1r5_vp8_fancy_dir_sw",
                            sym("dp_r"),
                            sym("yp_r"),
                            sym("u0p"),
                            sym("u1p"),
                            sym("v0p"),
                            sym("v1p"),
                            sym("rb"),
                            0,
                            2,
                            sym("nf")
                        ],
                        vec![
                            sym("if"),
                            vec![sym("<"), vec![sym("+"), sym("d2"), 2], sym("rb")],
                            vec![
                                sym("call-void"),
                                "rt_w1r5_vp8_fancy_dir_sw",
                                sym("dp_r"),
                                sym("yp_r"),
                                sym("u0p"),
                                sym("u1p"),
                                sym("v0p"),
                                sym("v1p"),
                                sym("rb"),
                                vec![sym("+"), sym("d2"), 2],
                                sym("rb"),
                                sym("nf")
                            ]
                        ]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_w1r5_vp8_fancy_dir_sw",
                        sym("dp_r"),
                        sym("yp_r"),
                        sym("u0p"),
                        sym("u1p"),
                        sym("v0p"),
                        sym("v1p"),
                        sym("rb"),
                        0,
                        sym("rb"),
                        sym("nf")
                    ]
                ]
            ],
            vec![sym("set!"), sym("r"), vec![sym("+"), sym("r"), 1]]
        ],
        vec![sym("ret"), sym("dst")]
    ]]]], vec![sym("routine"), "rt_mut_bytes_color_strip420", vec![
        vec![sym("dst"), sym("val")],
        vec![sym("dbase"), sym("i64")],
        vec![sym("dlen"), sym("i64")],
        vec![sym("doff"), sym("i64")],
        vec![sym("rbase"), sym("i64")],
        vec![sym("rlen"), sym("i64")],
        vec![sym("roff"), sym("i64")],
        vec![sym("pbase"), sym("i64")],
        vec![sym("plen"), sym("i64")],
        vec![sym("poff"), sym("i64")],
        vec![sym("rb"), sym("i64")]
    ], sym("->"), vec![sym("val")], vec![sym("attrs"), sym("noguard")], vec![sym("let*"), vec![
        vec![sym("r0"), sym("i64"), vec![sym("and"), sym("roff"), 255]],
        vec![sym("r1"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("roff"), 8], 255]],
        vec![sym("hprev"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("roff"), 16], 1]],
        vec![sym("pw_s"), sym("i64"), vec![sym("shr"), sym("roff"), 24]],
        vec![sym("cw_s"), sym("i64"), sym("poff")],
        vec![sym("nr"), sym("i64"), vec![sym("-"), sym("r1"), sym("r0")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("<"), sym("roff"), 0],
            vec![sym("<"), sym("rb"), 1],
            vec![sym(">"), sym("rb"), 65536],
            vec![sym("<"), sym("pw_s"), sym("rb")],
            vec![sym(">"), sym("pw_s"), 65536],
            vec![sym("<"), sym("cw_s"), vec![sym("shr"), vec![sym("+"), sym("rb"), 1], 1]],
            vec![sym(">"), sym("cw_s"), 32768],
            vec![sym("<"), sym("r0"), 0],
            vec![sym(">"), sym("r1"), 16],
            vec![sym("<"), sym("nr"), 0],
            vec![sym("u>"), sym("doff"), sym("dlen")]
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("let*"), vec![
        vec![sym("dreq"), sym("i64"), vec![sym("*"), sym("nr"), vec![sym("*"), sym("rb"), 3]]],
        vec![
            sym("rreq"),
            sym("i64"),
            vec![sym("+"), vec![sym("shl"), sym("pw_s"), 4], vec![sym("shl"), sym("cw_s"), 4]]
        ],
        vec![sym("preq"), sym("i64"), vec![sym("+"), sym("pw_s"), vec![sym("shl"), sym("cw_s"), 1]]],
        vec![sym("dp_b"), sym("i64"), vec![sym("+"), sym("dbase"), sym("doff")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("u>"), sym("dreq"), vec![sym("-"), sym("dlen"), sym("doff")]],
            vec![sym("u>"), sym("rreq"), sym("rlen")],
            vec![sym("and"), vec![sym("!="), sym("hprev"), 0], vec![sym("u>"), sym("preq"), sym("plen")]],
            vec![
                sym("and"),
                vec![sym(">"), sym("nr"), 0],
                vec![
                    sym("if"),
                    vec![sym("u<"), sym("dp_b"), sym("rbase")],
                    vec![sym("u<"), vec![sym("-"), sym("rbase"), sym("dp_b")], sym("dreq")],
                    vec![sym("u<"), vec![sym("-"), sym("dp_b"), sym("rbase")], sym("rreq")]
                ]
            ],
            vec![
                sym("and"),
                vec![sym(">"), sym("nr"), 0],
                vec![sym("!="), sym("hprev"), 0],
                vec![
                    sym("if"),
                    vec![sym("u<"), sym("dp_b"), sym("pbase")],
                    vec![sym("u<"), vec![sym("-"), sym("pbase"), sym("dp_b")], sym("dreq")],
                    vec![sym("u<"), vec![sym("-"), sym("dp_b"), sym("pbase")], sym("preq")]
                ]
            ]
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("if"), vec![sym("=="), sym("nr"), 0], vec![sym("ret"), sym("dst")]], vec![sym("let"), vec![
        vec![sym("cb_b"), sym("i64"), vec![sym("+"), sym("rbase"), vec![sym("shl"), sym("pw_s"), 4]]],
        vec![
            sym("cr_b"),
            sym("i64"),
            vec![
                sym("+"),
                vec![sym("+"), sym("rbase"), vec![sym("shl"), sym("pw_s"), 4]],
                vec![sym("shl"), sym("cw_s"), 3]
            ]
        ],
        vec![sym("use_avx"), sym("i64"), 0],
        vec![sym("r"), sym("i64"), sym("r0")]
    ], vec![
        sym("impl"),
        vec![sym("wasm32"), vec![sym("progn")]],
        vec![sym("windows"), vec![sym("progn")]],
        vec![
            sym("aarch64"),
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0],
                vec![sym("set!"), sym("use_avx"), 1]
            ]
        ],
        vec![
            sym("portable"),
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0],
                vec![sym("set!"), sym("use_avx"), 1]
            ]
        ]
    ], vec![
        sym("while"),
        vec![sym("<"), sym("r"), sym("r1")],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("dp_r"),
                    sym("i64"),
                    vec![
                        sym("+"),
                        sym("dp_b"),
                        vec![sym("*"), vec![sym("-"), sym("r"), sym("r0")], vec![sym("*"), sym("rb"), 3]]
                    ]
                ],
                vec![sym("yp_r"), sym("i64"), vec![sym("+"), sym("rbase"), vec![sym("*"), sym("r"), sym("pw_s")]]],
                vec![
                    sym("cb0p"),
                    sym("i64"),
                    vec![sym("+"), sym("cb_b"), vec![sym("*"), vec![sym("shr"), sym("r"), 1], sym("cw_s")]]
                ],
                vec![
                    sym("cr0p"),
                    sym("i64"),
                    vec![sym("+"), sym("cr_b"), vec![sym("*"), vec![sym("shr"), sym("r"), 1], sym("cw_s")]]
                ],
                vec![
                    sym("is_r0p"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("=="), sym("r"), 0], vec![sym("!="), sym("hprev"), 0]],
                        1,
                        0
                    ]
                ],
                vec![
                    sym("dmode"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("is_r0p"), 0],
                        3,
                        vec![
                            sym("if"),
                            vec![sym("=="), vec![sym("and"), sym("r"), 1], 0],
                            vec![sym("if"), vec![sym(">"), sym("r"), 0], 2, 0],
                            vec![sym("if"), vec![sym("<"), vec![sym("+"), sym("r"), 1], sym("r1")], 1, 0]
                        ]
                    ]
                ],
                vec![
                    sym("cb1p"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("is_r0p"), 1],
                        vec![sym("+"), sym("pbase"), sym("pw_s")],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("dmode"), 1],
                            vec![sym("+"), sym("cb0p"), sym("cw_s")],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("dmode"), 2],
                                vec![sym("-"), sym("cb0p"), sym("cw_s")],
                                sym("cb0p")
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("cr1p"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("is_r0p"), 1],
                        vec![sym("+"), vec![sym("+"), sym("pbase"), sym("pw_s")], sym("cw_s")],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("dmode"), 1],
                            vec![sym("+"), sym("cr0p"), sym("cw_s")],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("dmode"), 2],
                                vec![sym("-"), sym("cr0p"), sym("cw_s")],
                                sym("cr0p")
                            ]
                        ]
                    ]
                ],
                vec![sym("done"), sym("i64"), 0]
            ],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym("=="), sym("use_avx"), 1], vec![sym("<"), sym("dmode"), 3]],
                vec![
                    sym("impl"),
                    vec![sym("wasm32"), vec![sym("progn")]],
                    vec![sym("windows"), vec![sym("progn")]],
                    vec![
                        sym("aarch64"),
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("fbm"),
                                    sym("i64"),
                                    vec![
                                        sym("or"),
                                        10,
                                        vec![
                                            sym("or"),
                                            vec![sym("shl"), 11, 4],
                                            vec![
                                                sym("or"),
                                                512,
                                                vec![sym("or"), vec![sym("shl"), sym("dmode"), 12], vec![sym("shl"), sym("cw_s"), 16]]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("hd"),
                                    sym("i64"),
                                    vec![sym("call"), "rt_r5_color_hw", sym("fbm"), sym("dp_r"), sym("yp_r"), sym("cb0p"), sym("rb")]
                                ]
                            ],
                            vec![sym("if"), vec![sym(">"), sym("hd"), 0], vec![sym("set!"), sym("done"), sym("hd")]]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("fbm"),
                                    sym("i64"),
                                    vec![
                                        sym("or"),
                                        10,
                                        vec![
                                            sym("or"),
                                            vec![sym("shl"), 11, 4],
                                            vec![
                                                sym("or"),
                                                512,
                                                vec![sym("or"), vec![sym("shl"), sym("dmode"), 12], vec![sym("shl"), sym("cw_s"), 16]]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("hd"),
                                    sym("i64"),
                                    vec![
                                        sym("call"),
                                        "rt_r5_png_unfilter_hw",
                                        sym("fbm"),
                                        sym("dp_r"),
                                        sym("yp_r"),
                                        sym("cb0p"),
                                        sym("rb")
                                    ]
                                ]
                            ],
                            vec![sym("if"), vec![sym(">"), sym("hd"), 0], vec![sym("set!"), sym("done"), sym("hd")]]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym(">"), sym("done"), 0],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("d2"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym(">"), vec![sym("+"), sym("done"), 2], sym("rb")],
                                vec![sym("-"), sym("rb"), 2],
                                sym("done")
                            ]
                        ]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_w1r5_color420_dir_sw",
                        sym("dp_r"),
                        sym("yp_r"),
                        sym("cb0p"),
                        sym("cb1p"),
                        sym("cr0p"),
                        sym("cr1p"),
                        sym("rb"),
                        0,
                        2
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), vec![sym("+"), sym("d2"), 2], sym("rb")],
                        vec![
                            sym("call-void"),
                            "rt_w1r5_color420_dir_sw",
                            sym("dp_r"),
                            sym("yp_r"),
                            sym("cb0p"),
                            sym("cb1p"),
                            sym("cr0p"),
                            sym("cr1p"),
                            sym("rb"),
                            vec![sym("+"), sym("d2"), 2],
                            sym("rb")
                        ]
                    ]
                ],
                vec![
                    sym("call-void"),
                    "rt_w1r5_color420_dir_sw",
                    sym("dp_r"),
                    sym("yp_r"),
                    sym("cb0p"),
                    sym("cb1p"),
                    sym("cr0p"),
                    sym("cr1p"),
                    sym("rb"),
                    0,
                    sym("rb")
                ]
            ]
        ],
        vec![sym("set!"), sym("r"), vec![sym("+"), sym("r"), 1]]
    ], vec![sym("ret"), sym("dst")]]]]]]
}

/// mut-bytes color conversion and PNG unfilter routines.
// local
fn xa_air_rt_w1f_mb_part_3() -> Val {
    vec![vec![sym("routine"), "rt_mut_bytes_color_conv", vec![
        vec![sym("flt_v"), sym("val")],
        vec![sym("bpp_v"), sym("val")],
        vec![sym("dst"), sym("val")],
        vec![sym("doff_v"), sym("val")],
        vec![sym("raw"), sym("val")],
        vec![sym("roff_v"), sym("val")],
        vec![sym("prev"), sym("val")],
        vec![sym("poff_v"), sym("val")],
        vec![sym("rb_v"), sym("val")]
    ], sym("->"), vec![sym("val")], vec![sym("attrs"), sym("noguard")], vec![
        sym("if"),
        vec![
            sym("!="),
            vec![
                sym("and"),
                vec![sym("or"), vec![sym("val->i64"), sym("flt_v")], vec![sym("val->i64"), sym("bpp_v")]],
                7
            ],
            0
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
    ], vec![
        sym("if"),
        vec![
            sym("!="),
            vec![
                sym("and"),
                vec![
                    sym("or"),
                    vec![sym("val->i64"), sym("doff_v")],
                    vec![
                        sym("or"),
                        vec![sym("val->i64"), sym("roff_v")],
                        vec![sym("or"), vec![sym("val->i64"), sym("poff_v")], vec![sym("val->i64"), sym("rb_v")]]
                    ]
                ],
                7
            ],
            0
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("let-mv"), vec![vec![sym("dbase"), sym("i64")], vec![sym("dlen"), sym("i64")]], vec![sym("call"), "rt_mut_bytes_resolve", sym("dst")], vec![sym("let-mv"), vec![vec![sym("rbase"), sym("i64")], vec![sym("rlen"), sym("i64")]], vec![sym("call"), "rt_mut_bytes_src_resolve", sym("raw")], vec![sym("let-mv"), vec![vec![sym("pbase"), sym("i64")], vec![sym("plen"), sym("i64")]], vec![sym("call"), "rt_mut_bytes_src_resolve", sym("prev")], vec![sym("let*"), vec![
        vec![sym("flt"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("flt_v")], 3]],
        vec![sym("bpp"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("bpp_v")], 3]],
        vec![sym("doff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("doff_v")], 3]],
        vec![sym("roff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("roff_v")], 3]],
        vec![sym("poff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("poff_v")], 3]],
        vec![sym("rb"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("rb_v")], 3]]
    ], vec![
        sym("if"),
        vec![sym("and"), vec![sym("=="), sym("flt"), 10], vec![sym("=="), sym("bpp"), 11]],
        vec![
            sym("tailcall"),
            "rt_mut_bytes_color_strip420",
            sym("dst"),
            sym("dbase"),
            sym("dlen"),
            sym("doff"),
            sym("rbase"),
            sym("rlen"),
            sym("roff"),
            sym("pbase"),
            sym("plen"),
            sym("poff"),
            sym("rb")
        ]
    ], vec![
        sym("if"),
        vec![sym("and"), vec![sym("=="), sym("flt"), 10], vec![sym("=="), sym("bpp"), 15]],
        vec![
            sym("tailcall"),
            "rt_mut_bytes_vp8_fancy_strip",
            sym("dst"),
            sym("dbase"),
            sym("dlen"),
            sym("doff"),
            sym("rbase"),
            sym("rlen"),
            sym("roff"),
            sym("pbase"),
            sym("plen"),
            sym("poff"),
            sym("rb")
        ]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("<"), sym("rb"), 0],
            vec![sym("u>"), sym("doff"), sym("dlen")],
            vec![sym("u>"), sym("roff"), sym("rlen")],
            vec![sym("u>"), sym("poff"), sym("plen")]
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![
        sym("let"),
        vec![
            vec![sym("dreq"), sym("i64"), 0],
            vec![sym("rreq"), sym("i64"), 0],
            vec![sym("preq"), sym("i64"), 0]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("flt"), 9],
            vec![
                sym("progn"),
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("bpp"), 3],
                        vec![sym("!="), sym("bpp"), 4],
                        vec![sym("!="), sym("bpp"), 5]
                    ],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("db"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("bpp"), 3], 3, 4]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u>"), sym("rb"), vec![sym("udiv"), vec![sym("-"), sym("dlen"), sym("doff")], sym("db")]],
                            vec![sym("u>"), sym("rb"), vec![sym("-"), sym("rlen"), sym("roff")]],
                            vec![sym("u>"), sym("rb"), vec![sym("shr"), vec![sym("-"), sym("plen"), sym("poff")], 1]]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![sym("set!"), sym("dreq"), vec![sym("*"), sym("rb"), sym("db")]],
                    vec![sym("set!"), sym("rreq"), sym("rb")],
                    vec![sym("set!"), sym("preq"), vec![sym("shl"), sym("rb"), 1]]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("flt"), 10],
                vec![
                    sym("progn"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("bpp"), 3],
                            vec![sym("!="), sym("bpp"), 4],
                            vec![sym("!="), sym("bpp"), 5]
                        ],
                        vec![sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("cw"), sym("i64"), vec![sym("shr"), vec![sym("+"), sym("rb"), 1], 1]],
                            vec![sym("db"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("bpp"), 3], 3, 4]]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("or"),
                                vec![sym("u>"), sym("rb"), vec![sym("udiv"), vec![sym("-"), sym("dlen"), sym("doff")], sym("db")]],
                                vec![sym("u>"), sym("rb"), vec![sym("-"), sym("rlen"), sym("roff")]],
                                vec![sym("u>"), sym("cw"), vec![sym("shr"), vec![sym("-"), sym("plen"), sym("poff")], 2]]
                            ],
                            vec![sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        vec![sym("set!"), sym("dreq"), vec![sym("*"), sym("rb"), sym("db")]],
                        vec![sym("set!"), sym("rreq"), sym("rb")],
                        vec![sym("set!"), sym("preq"), vec![sym("shl"), sym("cw"), 2]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("flt"), 11],
                    vec![
                        sym("progn"),
                        vec![sym("if"), vec![sym("!="), sym("bpp"), 3], vec![sym("tailcall"), "rt_prim_oob_val"]],
                        vec![
                            sym("let"),
                            vec![vec![sym("w2"), sym("i64"), vec![sym("shr"), sym("rb"), 1]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("u>"), sym("rb"), vec![sym("udiv"), vec![sym("-"), sym("rlen"), sym("roff")], 3]],
                                    vec![sym("u>"), sym("rb"), vec![sym("udiv"), vec![sym("-"), sym("plen"), sym("poff")], 3]],
                                    vec![
                                        sym("u>"),
                                        vec![sym("+"), vec![sym("shl"), sym("rb"), 1], vec![sym("shl"), sym("w2"), 1]],
                                        vec![sym("-"), sym("dlen"), sym("doff")]
                                    ]
                                ],
                                vec![sym("tailcall"), "rt_prim_oob_val"]
                            ],
                            vec![
                                sym("set!"),
                                sym("dreq"),
                                vec![sym("+"), vec![sym("shl"), sym("rb"), 1], vec![sym("shl"), sym("w2"), 1]]
                            ],
                            vec![sym("set!"), sym("rreq"), vec![sym("*"), sym("rb"), 3]],
                            vec![sym("set!"), sym("preq"), vec![sym("*"), sym("rb"), 3]]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ]
            ]
        ],
        vec![sym("if"), vec![sym("=="), sym("rb"), 0], vec![sym("ret"), sym("dst")]],
        vec![
            sym("let"),
            vec![
                vec![sym("dp"), sym("i64"), vec![sym("+"), sym("dbase"), sym("doff")]],
                vec![sym("rp"), sym("i64"), vec![sym("+"), sym("rbase"), sym("roff")]],
                vec![sym("pp"), sym("i64"), vec![sym("+"), sym("pbase"), sym("poff")]],
                vec![sym("done"), sym("i64"), 0]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("dp"), sym("rp")],
                        vec![sym("u<"), vec![sym("-"), sym("rp"), sym("dp")], sym("dreq")],
                        vec![sym("u<"), vec![sym("-"), sym("dp"), sym("rp")], sym("rreq")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("dp"), sym("pp")],
                        vec![sym("u<"), vec![sym("-"), sym("pp"), sym("dp")], sym("dreq")],
                        vec![sym("u<"), vec![sym("-"), sym("dp"), sym("pp")], sym("preq")]
                    ]
                ],
                vec![sym("tailcall"), "rt_prim_oob_val"]
            ],
            vec![
                sym("impl"),
                vec![sym("wasm32"), vec![sym("progn")]],
                vec![sym("windows"), vec![sym("progn")]],
                vec![sym("aarch64"), vec![sym("progn")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("let"),
                        vec![vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1f_media_hw_flags"]]],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), sym("fl"), 4], 0],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("fbm"),
                                        sym("i64"),
                                        vec![sym("or"), sym("flt"), vec![sym("or"), vec![sym("shl"), sym("bpp"), 4], 512]]
                                    ],
                                    vec![
                                        sym("hd"),
                                        sym("i64"),
                                        vec![sym("call"), "rt_r5_png_unfilter_hw", sym("fbm"), sym("dp"), sym("rp"), sym("pp"), sym("rb")]
                                    ]
                                ],
                                vec![sym("if"), vec![sym(">"), sym("hd"), 0], vec![sym("set!"), sym("done"), sym("hd")]]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym("=="), sym("flt"), 10], vec![sym(">"), sym("done"), 0]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("d2"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym(">"), vec![sym("+"), sym("done"), 2], sym("rb")],
                                vec![sym("-"), sym("rb"), 2],
                                sym("done")
                            ]
                        ]
                    ],
                    vec![
                        sym("call-void"),
                        "rt_w1r5_color_sw",
                        sym("flt"),
                        sym("bpp"),
                        sym("dp"),
                        sym("rp"),
                        sym("pp"),
                        sym("rb"),
                        0,
                        2
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), vec![sym("+"), sym("d2"), 2], sym("rb")],
                        vec![
                            sym("call-void"),
                            "rt_w1r5_color_sw",
                            sym("flt"),
                            sym("bpp"),
                            sym("dp"),
                            sym("rp"),
                            sym("pp"),
                            sym("rb"),
                            vec![sym("+"), sym("d2"), 2],
                            sym("rb")
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("done"), sym("rb")],
                    vec![
                        sym("call-void"),
                        "rt_w1r5_color_sw",
                        sym("flt"),
                        sym("bpp"),
                        sym("dp"),
                        sym("rp"),
                        sym("pp"),
                        sym("rb"),
                        sym("done"),
                        sym("rb")
                    ]
                ]
            ],
            vec![sym("ret"), sym("dst")]
        ]
    ]]]]]], vec![sym("routine"), "rt_mut_bytes_png_unfilter", vec![
        vec![sym("flt_v"), sym("val")],
        vec![sym("bpp_v"), sym("val")],
        vec![sym("dst"), sym("val")],
        vec![sym("doff_v"), sym("val")],
        vec![sym("raw"), sym("val")],
        vec![sym("roff_v"), sym("val")],
        vec![sym("prev"), sym("val")],
        vec![sym("poff_v"), sym("val")],
        vec![sym("rb_v"), sym("val")]
    ], sym("->"), vec![sym("val")], vec![sym("attrs"), sym("noguard")], vec![
        sym("if"),
        vec![
            sym("!="),
            vec![
                sym("and"),
                vec![sym("or"), vec![sym("val->i64"), sym("flt_v")], vec![sym("val->i64"), sym("bpp_v")]],
                7
            ],
            0
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
    ], vec![
        sym("if"),
        vec![
            sym("!="),
            vec![
                sym("and"),
                vec![
                    sym("or"),
                    vec![sym("val->i64"), sym("doff_v")],
                    vec![
                        sym("or"),
                        vec![sym("val->i64"), sym("roff_v")],
                        vec![sym("or"), vec![sym("val->i64"), sym("poff_v")], vec![sym("val->i64"), sym("rb_v")]]
                    ]
                ],
                7
            ],
            0
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("let-mv"), vec![vec![sym("dbase"), sym("i64")], vec![sym("dlen"), sym("i64")]], vec![sym("call"), "rt_mut_bytes_resolve", sym("dst")], vec![sym("let-mv"), vec![vec![sym("rbase"), sym("i64")], vec![sym("rlen"), sym("i64")]], vec![sym("call"), "rt_mut_bytes_src_resolve", sym("raw")], vec![sym("let-mv"), vec![vec![sym("pbase"), sym("i64")], vec![sym("plen"), sym("i64")]], vec![sym("call"), "rt_mut_bytes_src_resolve", sym("prev")], vec![
        sym("let*"),
        vec![
            vec![sym("flt"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("flt_v")], 3]],
            vec![sym("bpp"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("bpp_v")], 3]],
            vec![sym("doff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("doff_v")], 3]],
            vec![sym("roff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("roff_v")], 3]],
            vec![sym("poff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("poff_v")], 3]],
            vec![sym("rb"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("rb_v")], 3]],
            vec![
                sym("bpp_ok"),
                sym("i64"),
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("=="), sym("bpp"), 1],
                        vec![sym("=="), sym("bpp"), 2],
                        vec![sym("=="), sym("bpp"), 3],
                        vec![sym("=="), sym("bpp"), 4],
                        vec![sym("=="), sym("bpp"), 6],
                        vec![sym("=="), sym("bpp"), 8]
                    ],
                    1,
                    0
                ]
            ],
            vec![
                sym("uprev"),
                sym("i64"),
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym(">="), sym("flt"), 2], vec![sym("<="), sym("flt"), 4]],
                    1,
                    0
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("u>"), sym("flt"), 6],
                vec![sym("=="), sym("bpp_ok"), 0],
                vec![sym("u>"), sym("doff"), sym("dlen")],
                vec![sym("u>"), sym("rb"), vec![sym("-"), sym("dlen"), sym("doff")]],
                vec![sym("u>"), sym("roff"), sym("rlen")],
                vec![sym("u>"), sym("rb"), vec![sym("-"), sym("rlen"), sym("roff")]],
                vec![sym("u>"), sym("poff"), sym("plen")],
                vec![
                    sym("and"),
                    vec![sym("!="), sym("uprev"), 0],
                    vec![sym("u>"), sym("rb"), vec![sym("-"), sym("plen"), sym("poff")]]
                ]
            ],
            vec![sym("tailcall"), "rt_prim_oob_val"]
        ],
        vec![sym("if"), vec![sym("=="), sym("rb"), 0], vec![sym("ret"), sym("dst")]],
        vec![
            sym("let"),
            vec![
                vec![sym("dp"), sym("i64"), vec![sym("+"), sym("dbase"), sym("doff")]],
                vec![sym("rp"), sym("i64"), vec![sym("+"), sym("rbase"), sym("roff")]],
                vec![sym("pp"), sym("i64"), vec![sym("+"), sym("pbase"), sym("poff")]],
                vec![sym("done"), sym("i64"), 0]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("uprev"), 0],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("dp"), sym("pp")],
                            vec![sym("u<"), vec![sym("-"), sym("pp"), sym("dp")], sym("rb")],
                            vec![sym("u<"), vec![sym("-"), sym("dp"), sym("pp")], sym("rb")]
                        ]
                    ],
                    vec![
                        sym("and"),
                        vec![sym("!="), sym("dp"), sym("rp")],
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("dp"), sym("rp")],
                            vec![sym("u<"), vec![sym("-"), sym("rp"), sym("dp")], sym("rb")],
                            vec![sym("u<"), vec![sym("-"), sym("dp"), sym("rp")], sym("rb")]
                        ]
                    ]
                ],
                vec![sym("tailcall"), "rt_prim_oob_val"]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("flt"), 0],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("dp"), sym("rp")],
                    vec![sym("set!"), sym("done"), sym("rb")],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("u<="), vec![sym("+"), sym("dp"), sym("rb")], sym("rp")],
                            vec![sym("u<="), vec![sym("+"), sym("rp"), sym("rb")], sym("dp")]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("memcpy"), vec![sym("i64->ptr"), sym("dp")], vec![sym("i64->ptr"), sym("rp")], sym("rb")],
                            vec![sym("set!"), sym("done"), sym("rb")]
                        ]
                    ]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("disj"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("u<="), vec![sym("+"), sym("dp"), sym("rb")], sym("rp")],
                                    vec![sym("u<="), vec![sym("+"), sym("rp"), sym("rb")], sym("dp")]
                                ],
                                4096,
                                0
                            ]
                        ],
                        vec![
                            sym("fb"),
                            sym("i64"),
                            vec![sym("or"), sym("flt"), vec![sym("or"), vec![sym("shl"), sym("bpp"), 4], sym("disj")]]
                        ]
                    ],
                    vec![
                        sym("impl"),
                        vec![
                            sym("wasm32"),
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 1], 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("hd"),
                                            sym("i64"),
                                            vec![
                                                sym("call"),
                                                "rt_r5_png_unfilter_hw",
                                                vec![sym("or"), sym("fb"), 256],
                                                sym("dp"),
                                                sym("rp"),
                                                sym("pp"),
                                                sym("rb")
                                            ]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym(">"), sym("hd"), 0], vec![sym("set!"), sym("done"), sym("hd")]]
                                ]
                            ]
                        ],
                        vec![sym("windows"), vec![sym("progn")]],
                        vec![
                            sym("aarch64"),
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("hd"),
                                            sym("i64"),
                                            vec![
                                                sym("call"),
                                                "rt_r5_png_unfilter_hw",
                                                vec![sym("or"), sym("fb"), 256],
                                                sym("dp"),
                                                sym("rp"),
                                                sym("pp"),
                                                sym("rb")
                                            ]
                                        ]
                                    ],
                                    vec![sym("if"), vec![sym(">"), sym("hd"), 0], vec![sym("set!"), sym("done"), sym("hd")]]
                                ]
                            ]
                        ],
                        vec![
                            sym("portable"),
                            vec![
                                sym("let"),
                                vec![vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1f_media_hw_flags"]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), vec![sym("and"), sym("fl"), 12], 0],
                                    vec![
                                        sym("let*"),
                                        vec![
                                            vec![
                                                sym("hm"),
                                                sym("i64"),
                                                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("fl"), 4], 0], 2, 1]
                                            ],
                                            vec![
                                                sym("hd"),
                                                sym("i64"),
                                                vec![sym("call"), "rt_r5_png_unfilter_hw", vec![sym("or"), sym("fb"), vec![sym("shl"), sym("hm"), 8]], sym("dp"), sym("rp"), sym("pp"), sym("rb")]
                                            ]
                                        ],
                                        vec![sym("if"), vec![sym(">"), sym("hd"), 0], vec![sym("set!"), sym("done"), sym("hd")]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("<"), sym("done"), sym("rb")],
                vec![
                    sym("call-void"),
                    "rt_w1r5_png_unfilter_sw",
                    sym("flt"),
                    sym("bpp"),
                    sym("dp"),
                    sym("rp"),
                    sym("pp"),
                    sym("rb"),
                    sym("done")
                ]
            ],
            vec![sym("ret"), sym("dst")]
        ]
    ]]]]]]
}

/// Semi-planar NV12/NV21 (modes 3..6) portable scalar fallback and row loop for mut-bytes-yuv420-to-rgba!.
// local
fn xa_air_rt_w1f_nv12_routines() -> Val {
    vec![vec![
        sym("routine"),
        "rt_w1r5_nv12_sw",
        vec![
            vec![sym("dp"), sym("i64")],
            vec![sym("yp"), sym("i64")],
            vec![sym("uvp"), sym("i64")],
            vec![sym("x0"), sym("i64")],
            vec![sym("x1"), sym("i64")],
            vec![sym("subm"), sym("i64")]
        ],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![sym("swap"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("subm"), 1], 1]],
                vec![sym("full"), sym("i64"), vec![sym("and"), sym("subm"), 1]],
                vec![sym("x"), sym("i64"), sym("x0")]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("x"), sym("x1")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("y"),
                            sym("i64"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("yp")], sym("x")]
                            ]
                        ],
                        vec![sym("co"), sym("i64"), vec![sym("and"), sym("x"), -2]],
                        vec![
                            sym("b0"),
                            sym("i64"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("uvp")], sym("co")]
                            ]
                        ],
                        vec![
                            sym("b1"),
                            sym("i64"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("uvp")], vec![sym("+"), sym("co"), 1]]
                            ]
                        ],
                        vec![sym("u"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("swap"), 0], sym("b0"), sym("b1")]],
                        vec![sym("v"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("swap"), 0], sym("b1"), sym("b0")]],
                        vec![sym("r"), sym("i64"), 0],
                        vec![sym("g"), sym("i64"), 0],
                        vec![sym("b"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("full"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("ym"), sym("i64"), vec![sym("shr"), vec![sym("*"), sym("y"), 19077], 8]]],
                            vec![
                                sym("set!"),
                                sym("r"),
                                vec![
                                    sym("call"),
                                    "rt_w1r5_clamp255",
                                    vec![
                                        sym("sar"),
                                        vec![
                                            sym("+"),
                                            vec![sym("+"), sym("ym"), vec![sym("shr"), vec![sym("*"), sym("v"), 26149], 8]],
                                            -14234
                                        ],
                                        6
                                    ]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("g"),
                                vec![
                                    sym("call"),
                                    "rt_w1r5_clamp255",
                                    vec![
                                        sym("sar"),
                                        vec![
                                            sym("+"),
                                            vec![
                                                sym("-"),
                                                vec![sym("-"), sym("ym"), vec![sym("shr"), vec![sym("*"), sym("u"), 6419], 8]],
                                                vec![sym("shr"), vec![sym("*"), sym("v"), 13320], 8]
                                            ],
                                            8708
                                        ],
                                        6
                                    ]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("b"),
                                vec![
                                    sym("call"),
                                    "rt_w1r5_clamp255",
                                    vec![
                                        sym("sar"),
                                        vec![
                                            sym("+"),
                                            vec![sym("+"), sym("ym"), vec![sym("shr"), vec![sym("*"), sym("u"), 33050], 8]],
                                            -17685
                                        ],
                                        6
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("cb"), sym("i64"), vec![sym("-"), sym("u"), 128]],
                                vec![sym("cr"), sym("i64"), vec![sym("-"), sym("v"), 128]]
                            ],
                            vec![
                                sym("set!"),
                                sym("r"),
                                vec![
                                    sym("call"),
                                    "rt_w1r5_clamp255",
                                    vec![
                                        sym("+"),
                                        sym("y"),
                                        vec![sym("sar"), vec![sym("+"), vec![sym("*"), 91881, sym("cr")], 32768], 16]
                                    ]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("g"),
                                vec![
                                    sym("call"),
                                    "rt_w1r5_clamp255",
                                    vec![
                                        sym("+"),
                                        sym("y"),
                                        vec![
                                            sym("sar"),
                                            vec![
                                                sym("+"),
                                                vec![sym("+"), vec![sym("*"), -22554, sym("cb")], vec![sym("*"), -46802, sym("cr")]],
                                                32768
                                            ],
                                            16
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("set!"),
                                sym("b"),
                                vec![
                                    sym("call"),
                                    "rt_w1r5_clamp255",
                                    vec![
                                        sym("+"),
                                        sym("y"),
                                        vec![sym("sar"), vec![sym("+"), vec![sym("*"), 116130, sym("cb")], 32768], 16]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i32"),
                        vec![sym("i64->ptr"), sym("dp")],
                        vec![sym("shl"), sym("x"), 2],
                        vec![
                            sym("trunc"),
                            sym("i32"),
                            vec![
                                sym("or"),
                                sym("r"),
                                vec![
                                    sym("or"),
                                    vec![sym("shl"), sym("g"), 8],
                                    vec![sym("or"), vec![sym("shl"), sym("b"), 16], -16777216]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("x"), vec![sym("+"), sym("x"), 1]]
                ]
            ],
            vec![sym("ret")]
        ]
    ], vec![
        sym("routine"),
        "rt_w1r5_nv12_rows",
        vec![
            vec![sym("dst"), sym("val")],
            vec![sym("dp"), sym("i64")],
            vec![sym("yp"), sym("i64")],
            vec![sym("up"), sym("i64")],
            vec![sym("dst_st"), sym("i64")],
            vec![sym("yst"), sym("i64")],
            vec![sym("uvst"), sym("i64")],
            vec![sym("whm"), sym("i64")]
        ],
        sym("->"),
        vec![sym("val")],
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let*"),
            vec![
                vec![sym("w"), sym("i64"), vec![sym("and"), sym("whm"), 65535]],
                vec![sym("h"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("whm"), 16], 65535]],
                vec![sym("subm"), sym("i64"), vec![sym("-"), vec![sym("shr"), sym("whm"), 32], 3]],
                vec![
                    sym("fbm"),
                    sym("i64"),
                    vec![
                        sym("or"),
                        10,
                        vec![sym("or"), vec![sym("shl"), 13, 4], vec![sym("or"), 512, vec![sym("shl"), sym("subm"), 12]]]
                    ]
                ],
                vec![sym("use_hw"), sym("i64"), 0],
                vec![sym("r"), sym("i64"), 0]
            ],
            vec![
                sym("impl"),
                vec![sym("wasm32"), vec![sym("progn")]],
                vec![sym("windows"), vec![sym("progn")]],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0],
                        vec![sym("set!"), sym("use_hw"), 1]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("if"),
                        vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0],
                        vec![sym("set!"), sym("use_hw"), 1]
                    ]
                ]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("r"), sym("h")],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("dp_r"), sym("i64"), vec![sym("+"), sym("dp"), vec![sym("*"), sym("r"), sym("dst_st")]]],
                        vec![sym("yp_r"), sym("i64"), vec![sym("+"), sym("yp"), vec![sym("*"), sym("r"), sym("yst")]]],
                        vec![
                            sym("uvp"),
                            sym("i64"),
                            vec![sym("+"), sym("up"), vec![sym("*"), vec![sym("shr"), sym("r"), 1], sym("uvst")]]
                        ],
                        vec![sym("done"), sym("i64"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("=="), sym("use_hw"), 1], vec![sym(">="), sym("w"), 16]],
                        vec![
                            sym("impl"),
                            vec![sym("wasm32"), vec![sym("progn")]],
                            vec![sym("windows"), vec![sym("progn")]],
                            vec![
                                sym("aarch64"),
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("hd"),
                                            sym("i64"),
                                            vec![sym("call"), "rt_r5_color_hw", sym("fbm"), sym("dp_r"), sym("yp_r"), sym("uvp"), sym("w")]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym(">"), sym("hd"), 0], vec![sym("<="), sym("hd"), sym("w")]],
                                        vec![sym("set!"), sym("done"), sym("hd")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("portable"),
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("hd"),
                                            sym("i64"),
                                            vec![
                                                sym("call"),
                                                "rt_r5_png_unfilter_hw",
                                                sym("fbm"),
                                                sym("dp_r"),
                                                sym("yp_r"),
                                                sym("uvp"),
                                                sym("w")
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("and"), vec![sym(">"), sym("hd"), 0], vec![sym("<="), sym("hd"), sym("w")]],
                                        vec![sym("set!"), sym("done"), sym("hd")]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("done"), sym("w")],
                        vec![
                            sym("call-void"),
                            "rt_w1r5_nv12_sw",
                            sym("dp_r"),
                            sym("yp_r"),
                            sym("uvp"),
                            sym("done"),
                            sym("w"),
                            sym("subm")
                        ]
                    ]
                ],
                vec![sym("set!"), sym("r"), vec![sym("+"), sym("r"), 1]]
            ],
            vec![sym("ret"), sym("dst")]
        ]
    ]]
}

/// mut-bytes YUV420 conversion and progressive JPEG safe/refill helpers.
// local
fn xa_air_rt_w1f_mb_yuv420_jprog_1() -> Val {
    vec![vec![sym("routine"), "rt_mut_bytes_yuv420_to_rgba", vec![
        vec![sym("dst"), sym("val")],
        vec![sym("doff_v"), sym("val")],
        vec![sym("y_v"), sym("val")],
        vec![sym("u_v"), sym("val")],
        vec![sym("v_v"), sym("val")],
        vec![sym("yost_v"), sym("val")],
        vec![sym("uost_v"), sym("val")],
        vec![sym("vods_v"), sym("val")],
        vec![sym("whm_v"), sym("val")]
    ], sym("->"), vec![sym("val")], vec![sym("attrs"), sym("noguard")], vec![
        sym("if"),
        vec![
            sym("!="),
            vec![
                sym("and"),
                vec![
                    sym("or"),
                    vec![sym("val->i64"), sym("doff_v")],
                    vec![
                        sym("or"),
                        vec![sym("val->i64"), sym("yost_v")],
                        vec![
                            sym("or"),
                            vec![sym("val->i64"), sym("uost_v")],
                            vec![sym("or"), vec![sym("val->i64"), sym("vods_v")], vec![sym("val->i64"), sym("whm_v")]]
                        ]
                    ]
                ],
                7
            ],
            0
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("let*"), vec![
        vec![sym("doff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("doff_v")], 3]],
        vec![sym("yost"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("yost_v")], 3]],
        vec![sym("uost"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("uost_v")], 3]],
        vec![sym("vods"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("vods_v")], 3]],
        vec![sym("whm"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("whm_v")], 3]],
        vec![sym("w"), sym("i64"), vec![sym("and"), sym("whm"), 65535]],
        vec![sym("h"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("whm"), 16], 65535]],
        vec![sym("mode"), sym("i64"), vec![sym("shr"), sym("whm"), 32]],
        vec![sym("yoff"), sym("i64"), vec![sym("and"), sym("yost"), 1073741823]],
        vec![sym("yst0"), sym("i64"), vec![sym("shr"), sym("yost"), 30]],
        vec![sym("uoff"), sym("i64"), vec![sym("and"), sym("uost"), 1073741823]],
        vec![sym("uvst0"), sym("i64"), vec![sym("shr"), sym("uost"), 30]],
        vec![sym("voff"), sym("i64"), vec![sym("and"), sym("vods"), 1073741823]],
        vec![sym("dst_st0"), sym("i64"), vec![sym("shr"), sym("vods"), 30]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("<"), sym("doff"), 0],
            vec![sym("<"), sym("yost"), 0],
            vec![sym("<"), sym("uost"), 0],
            vec![sym("<"), sym("vods"), 0],
            vec![sym("<"), sym("whm"), 0],
            vec![sym("u>"), sym("mode"), 6],
            vec![sym("<"), sym("w"), 1],
            vec![sym(">"), sym("w"), 16384],
            vec![sym("<"), sym("h"), 1],
            vec![sym(">"), sym("h"), 16384]
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("let*"), vec![
        vec![sym("semi"), sym("i64"), vec![sym("if"), vec![sym(">="), sym("mode"), 3], 1, 0]],
        vec![sym("dbpp"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("mode"), 1], 3, 4]],
        vec![sym("nf"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("mode"), 2], 1, 0]],
        vec![sym("cw"), sym("i64"), vec![sym("shr"), vec![sym("+"), sym("w"), 1], 1]],
        vec![sym("ch"), sym("i64"), vec![sym("shr"), vec![sym("+"), sym("h"), 1], 1]],
        vec![
            sym("uvrow"),
            sym("i64"),
            vec![sym("if"), vec![sym("!="), sym("semi"), 0], vec![sym("shl"), sym("cw"), 1], sym("cw")]
        ],
        vec![sym("uvmax"), sym("i64"), vec![sym("if"), vec![sym("!="), sym("semi"), 0], 65536, 32768]],
        vec![
            sym("yst"),
            sym("i64"),
            vec![sym("if"), vec![sym("=="), sym("yst0"), 0], sym("w"), sym("yst0")]
        ],
        vec![
            sym("uvst"),
            sym("i64"),
            vec![sym("if"), vec![sym("=="), sym("uvst0"), 0], sym("uvrow"), sym("uvst0")]
        ],
        vec![
            sym("dst_st"),
            sym("i64"),
            vec![
                sym("if"),
                vec![sym("=="), sym("dst_st0"), 0],
                vec![sym("*"), sym("w"), sym("dbpp")],
                sym("dst_st0")
            ]
        ]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("<"), sym("yst"), sym("w")],
            vec![sym(">"), sym("yst"), 65536],
            vec![sym("<"), sym("uvst"), sym("uvrow")],
            vec![sym(">"), sym("uvst"), sym("uvmax")],
            vec![sym("<"), sym("dst_st"), vec![sym("*"), sym("w"), sym("dbpp")]],
            vec![sym(">"), sym("dst_st"), 262144]
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("let-mv"), vec![vec![sym("dbase"), sym("i64")], vec![sym("dlen"), sym("i64")]], vec![sym("call"), "rt_mut_bytes_resolve", sym("dst")], vec![sym("let-mv"), vec![vec![sym("ybase"), sym("i64")], vec![sym("ylen"), sym("i64")]], vec![sym("call"), "rt_mut_bytes_src_resolve", sym("y_v")], vec![sym("let-mv"), vec![vec![sym("ubase"), sym("i64")], vec![sym("ulen"), sym("i64")]], vec![sym("call"), "rt_mut_bytes_src_resolve", sym("u_v")], vec![sym("let*"), vec![
        vec![
            sym("dreq"),
            sym("i64"),
            vec![
                sym("+"),
                vec![sym("*"), vec![sym("-"), sym("h"), 1], sym("dst_st")],
                vec![sym("*"), sym("w"), sym("dbpp")]
            ]
        ],
        vec![
            sym("yreq"),
            sym("i64"),
            vec![sym("+"), vec![sym("*"), vec![sym("-"), sym("h"), 1], sym("yst")], sym("w")]
        ],
        vec![
            sym("uvreq"),
            sym("i64"),
            vec![sym("+"), vec![sym("*"), vec![sym("-"), sym("ch"), 1], sym("uvst")], sym("uvrow")]
        ],
        vec![sym("dp"), sym("i64"), vec![sym("+"), sym("dbase"), sym("doff")]],
        vec![sym("yp"), sym("i64"), vec![sym("+"), sym("ybase"), sym("yoff")]],
        vec![sym("up"), sym("i64"), vec![sym("+"), sym("ubase"), sym("uoff")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("u>"), sym("doff"), sym("dlen")],
            vec![sym("u>"), sym("dreq"), vec![sym("-"), sym("dlen"), sym("doff")]],
            vec![sym("u>"), sym("yoff"), sym("ylen")],
            vec![sym("u>"), sym("yreq"), vec![sym("-"), sym("ylen"), sym("yoff")]],
            vec![sym("u>"), sym("uoff"), sym("ulen")],
            vec![sym("u>"), sym("uvreq"), vec![sym("-"), sym("ulen"), sym("uoff")]],
            vec![
                sym("if"),
                vec![sym("u<"), sym("dp"), sym("yp")],
                vec![sym("u<"), vec![sym("-"), sym("yp"), sym("dp")], sym("dreq")],
                vec![sym("u<"), vec![sym("-"), sym("dp"), sym("yp")], sym("yreq")]
            ],
            vec![
                sym("if"),
                vec![sym("u<"), sym("dp"), sym("up")],
                vec![sym("u<"), vec![sym("-"), sym("up"), sym("dp")], sym("dreq")],
                vec![sym("u<"), vec![sym("-"), sym("dp"), sym("up")], sym("uvreq")]
            ]
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![
        sym("if"),
        vec![sym("!="), sym("semi"), 0],
        vec![
            sym("tailcall"),
            "rt_w1r5_nv12_rows",
            sym("dst"),
            sym("dp"),
            sym("yp"),
            sym("up"),
            sym("dst_st"),
            sym("yst"),
            sym("uvst"),
            sym("whm")
        ]
    ], vec![
        sym("let-mv"),
        vec![vec![sym("vbase"), sym("i64")], vec![sym("vlen"), sym("i64")]],
        vec![sym("call"), "rt_mut_bytes_src_resolve", sym("v_v")],
        vec![
            sym("let"),
            vec![vec![sym("vp"), sym("i64"), vec![sym("+"), sym("vbase"), sym("voff")]]],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("u>"), sym("voff"), sym("vlen")],
                    vec![sym("u>"), sym("uvreq"), vec![sym("-"), sym("vlen"), sym("voff")]],
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("dp"), sym("vp")],
                        vec![sym("u<"), vec![sym("-"), sym("vp"), sym("dp")], sym("dreq")],
                        vec![sym("u<"), vec![sym("-"), sym("dp"), sym("vp")], sym("uvreq")]
                    ]
                ],
                vec![sym("tailcall"), "rt_prim_oob_val"]
            ],
            vec![
                sym("let"),
                vec![
                    vec![sym("ptrs"), sym("ptr"), vec![sym("alloca"), 32]],
                    vec![sym("use_hw"), sym("i64"), 0],
                    vec![
                        sym("fbm"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("mode"), 1],
                            vec![sym("or"), 10, vec![sym("or"), vec![sym("shl"), 12, 4], 512]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("mode"), 2],
                                vec![
                                    sym("or"),
                                    10,
                                    vec![sym("or"), vec![sym("shl"), 14, 4], vec![sym("or"), 512, vec![sym("shl"), 3, 12]]]
                                ],
                                vec![sym("or"), 10, vec![sym("or"), vec![sym("shl"), 14, 4], 512]]
                            ]
                        ]
                    ],
                    vec![sym("r"), sym("i64"), 0]
                ],
                vec![
                    sym("impl"),
                    vec![sym("wasm32"), vec![sym("progn")]],
                    vec![sym("windows"), vec![sym("progn")]],
                    vec![
                        sym("aarch64"),
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0],
                            vec![sym("set!"), sym("use_hw"), 1]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0],
                            vec![sym("set!"), sym("use_hw"), 1]
                        ]
                    ]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("r"), sym("h")],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("cy"), sym("i64"), vec![sym("shr"), sym("r"), 1]],
                            vec![
                                sym("cy1"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), vec![sym("and"), sym("r"), 1], 0],
                                    vec![sym("if"), vec![sym(">"), sym("cy"), 0], vec![sym("-"), sym("cy"), 1], 0],
                                    vec![sym("if"), vec![sym("<"), vec![sym("+"), sym("cy"), 1], sym("ch")], vec![sym("+"), sym("cy"), 1], sym("cy")]
                                ]
                            ],
                            vec![sym("dp_r"), sym("i64"), vec![sym("+"), sym("dp"), vec![sym("*"), sym("r"), sym("dst_st")]]],
                            vec![sym("yp_r"), sym("i64"), vec![sym("+"), sym("yp"), vec![sym("*"), sym("r"), sym("yst")]]],
                            vec![sym("u0p"), sym("i64"), vec![sym("+"), sym("up"), vec![sym("*"), sym("cy"), sym("uvst")]]],
                            vec![sym("u1p"), sym("i64"), vec![sym("+"), sym("up"), vec![sym("*"), sym("cy1"), sym("uvst")]]],
                            vec![sym("v0p"), sym("i64"), vec![sym("+"), sym("vp"), vec![sym("*"), sym("cy"), sym("uvst")]]],
                            vec![sym("v1p"), sym("i64"), vec![sym("+"), sym("vp"), vec![sym("*"), sym("cy1"), sym("uvst")]]],
                            vec![sym("done"), sym("i64"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("use_hw"), 1],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), sym("ptrs"), 0, sym("u0p")],
                                vec![sym("store"), sym("i64"), sym("ptrs"), 8, sym("u1p")],
                                vec![sym("store"), sym("i64"), sym("ptrs"), 16, sym("v0p")],
                                vec![sym("store"), sym("i64"), sym("ptrs"), 24, sym("v1p")],
                                vec![
                                    sym("impl"),
                                    vec![sym("wasm32"), vec![sym("progn")]],
                                    vec![sym("windows"), vec![sym("progn")]],
                                    vec![sym("aarch64"), vec![sym("let"), vec![vec![sym("hd"), sym("i64"), vec![sym("call"), "rt_r5_color_hw", sym("fbm"), sym("dp_r"), sym("yp_r"), vec![sym("ptr->i64"), sym("ptrs")], sym("w")]]], vec![sym("if"), vec![sym(">"), sym("hd"), 0], vec![sym("set!"), sym("done"), sym("hd")]]]],
                                    vec![sym("portable"), vec![sym("let"), vec![vec![sym("hd"), sym("i64"), vec![sym("call"), "rt_r5_png_unfilter_hw", sym("fbm"), sym("dp_r"), sym("yp_r"), vec![sym("ptr->i64"), sym("ptrs")], sym("w")]]], vec![sym("if"), vec![sym(">"), sym("hd"), 0], vec![sym("set!"), sym("done"), sym("hd")]]]]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("done"), 0],
                            vec![
                                sym("let"),
                                vec![vec![sym("d2"), sym("i64"), vec![sym("if"), vec![sym(">"), vec![sym("+"), sym("done"), 2], sym("w")], vec![sym("-"), sym("w"), 2], sym("done")]]],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("mode"), 1],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_w1r5_vp8_fancy_dir_sw", sym("dp_r"), sym("yp_r"), sym("u0p"), sym("u1p"), sym("v0p"), sym("v1p"), sym("w"), 0, 2, sym("nf")], vec![sym("if"), vec![sym("<"), vec![sym("+"), sym("d2"), 2], sym("w")], vec![sym("call-void"), "rt_w1r5_vp8_fancy_dir_sw", sym("dp_r"), sym("yp_r"), sym("u0p"), sym("u1p"), sym("v0p"), sym("v1p"), sym("w"), vec![sym("+"), sym("d2"), 2], sym("w"), sym("nf")]]],
                                    vec![sym("progn"), vec![sym("call-void"), "rt_w1r5_color420_dir_sw", sym("dp_r"), sym("yp_r"), sym("u0p"), sym("u1p"), sym("v0p"), sym("v1p"), sym("w"), 0, 2], vec![sym("if"), vec![sym("<"), vec![sym("+"), sym("d2"), 2], sym("w")], vec![sym("call-void"), "rt_w1r5_color420_dir_sw", sym("dp_r"), sym("yp_r"), sym("u0p"), sym("u1p"), sym("v0p"), sym("v1p"), sym("w"), vec![sym("+"), sym("d2"), 2], sym("w")]]]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("mode"), 1],
                                vec![
                                    sym("call-void"),
                                    "rt_w1r5_vp8_fancy_dir_sw",
                                    sym("dp_r"),
                                    sym("yp_r"),
                                    sym("u0p"),
                                    sym("u1p"),
                                    sym("v0p"),
                                    sym("v1p"),
                                    sym("w"),
                                    0,
                                    sym("w"),
                                    sym("nf")
                                ],
                                vec![
                                    sym("call-void"),
                                    "rt_w1r5_color420_dir_sw",
                                    sym("dp_r"),
                                    sym("yp_r"),
                                    sym("u0p"),
                                    sym("u1p"),
                                    sym("v0p"),
                                    sym("v1p"),
                                    sym("w"),
                                    0,
                                    sym("w")
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("r"), vec![sym("+"), sym("r"), 1]]
                ],
                vec![sym("ret"), sym("dst")]
            ]
        ]
    ]]]]]]]], vec![
        sym("routine"),
        "rt_w1r5_jpeg_prog_safe_sw",
        vec![
            vec![sym("dp"), sym("i64")],
            vec![sym("rp"), sym("i64")],
            vec![sym("pp"), sym("i64")],
            vec![sym("nblks"), sym("i64")]
        ],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![vec![sym("bi"), sym("i64"), 0], vec![sym("ok"), sym("i64"), 1]],
            vec![
                sym("while"),
                vec![sym("and"), vec![sym("<"), sym("bi"), sym("nblks")], vec![sym("=="), sym("ok"), 1]],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("bp"), sym("i64"), vec![sym("+"), sym("rp"), vec![sym("shl"), sym("bi"), 7]]],
                        vec![
                            sym("ac_or"),
                            sym("i64"),
                            vec![
                                sym("shr"),
                                vec![
                                    sym("load"),
                                    sym("i64"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("rp"), vec![sym("shl"), sym("bi"), 7]]],
                                    0
                                ],
                                16
                            ]
                        ],
                        vec![sym("wi"), sym("i64"), 1]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("wi"), 16],
                        vec![
                            sym("set!"),
                            sym("ac_or"),
                            vec![
                                sym("or"),
                                sym("ac_or"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bp")], vec![sym("shl"), sym("wi"), 3]]
                            ]
                        ],
                        vec![sym("set!"), sym("wi"), vec![sym("+"), sym("wi"), 1]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("ac_or"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("k"), sym("i64"), 0]],
                            vec![
                                sym("while"),
                                vec![sym("and"), vec![sym("<"), sym("k"), 64], vec![sym("=="), sym("ok"), 1]],
                                vec![
                                    sym("let"),
                                    vec![
                                        vec![
                                            sym("c"),
                                            sym("i64"),
                                            vec![
                                                sym("sext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("bp")], vec![sym("shl"), sym("k"), 1]]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("c"), 0],
                                        vec![
                                            sym("let"),
                                            vec![
                                                vec![
                                                    sym("p"),
                                                    sym("i64"),
                                                    vec![
                                                        sym("*"),
                                                        sym("c"),
                                                        vec![
                                                            sym("sext"),
                                                            sym("i64"),
                                                            vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("pp")], vec![sym("shl"), sym("k"), 1]]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            vec![
                                                sym("if"),
                                                vec![sym("or"), vec![sym("<"), sym("p"), -1024], vec![sym(">"), sym("p"), 1023]],
                                                vec![sym("set!"), sym("ok"), 0]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                            ]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("bi"), vec![sym("+"), sym("bi"), 1]]
            ],
            vec![
                sym("store"),
                sym("i8"),
                vec![sym("i64->ptr"), sym("dp")],
                0,
                vec![sym("trunc"), sym("i8"), vec![sym("if"), vec![sym("=="), sym("ok"), 1], 1, 2]]
            ],
            vec![sym("ret")]
        ]
    ], vec![
        sym("routine"),
        "rt_w1r5_jprog_refill",
        vec![
            vec![sym("st"), sym("ptr")],
            vec![sym("rp"), sym("i64")],
            vec![sym("send"), sym("i64")],
            vec![sym("minb"), sym("i64")]
        ],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let"),
            vec![
                vec![sym("pos"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 0]],
                vec![sym("bb"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 8]],
                vec![sym("bc"), sym("i64"), vec![sym("load"), sym("i64"), sym("st"), 16]]
            ],
            vec![
                sym("if"),
                vec![sym("<"), sym("bc"), sym("minb")],
                vec![
                    sym("let"),
                    vec![vec![sym("go"), sym("i64"), 1]],
                    vec![
                        sym("while"),
                        vec![
                            sym("and"),
                            vec![sym("=="), sym("go"), 1],
                            vec![sym("and"), vec![sym("<="), sym("bc"), 56], vec![sym("<"), sym("pos"), sym("send")]]
                        ],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("b"),
                                    sym("i64"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("rp")], sym("pos")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("b"), 255],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("bb"), vec![sym("or"), vec![sym("shl"), sym("bb"), 8], sym("b")]],
                                    vec![sym("set!"), sym("bc"), vec![sym("+"), sym("bc"), 8]],
                                    vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 1]]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("<"), vec![sym("+"), sym("pos"), 1], sym("send")],
                                        vec![
                                            sym("=="),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("rp")], vec![sym("+"), sym("pos"), 1]]
                                            ],
                                            0
                                        ]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("bb"), vec![sym("or"), vec![sym("shl"), sym("bb"), 8], 255]],
                                        vec![sym("set!"), sym("bc"), vec![sym("+"), sym("bc"), 8]],
                                        vec![sym("set!"), sym("pos"), vec![sym("+"), sym("pos"), 2]]
                                    ],
                                    vec![sym("set!"), sym("go"), 0]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![sym("store"), sym("i64"), sym("st"), 0, sym("pos")],
            vec![sym("store"), sym("i64"), sym("st"), 8, sym("bb")],
            vec![sym("store"), sym("i64"), sym("st"), 16, sym("bc")],
            vec![sym("ret")]
        ]
    ]]
}

/// Progressive JPEG DC scan and AC Huffman lookup routines.
// local
fn xa_air_rt_w1f_jprog_2() -> Val {
    vec![vec![sym("routine"), "rt_w1r5_jpeg_prog_dc_sw", vec![
        vec![sym("dp"), sym("i64")],
        vec![sym("rp"), sym("i64")],
        vec![sym("pp"), sym("i64")],
        vec![sym("st_off"), sym("i64")]
    ], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![sym("let*"), vec![
        vec![sym("sp"), sym("i64"), vec![sym("+"), sym("dp"), sym("st_off")]],
        vec![sym("ah"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 8]],
        vec![sym("al"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 16]],
        vec![sym("gm"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 24]],
        vec![sym("mc"), sym("i64"), vec![sym("and"), sym("gm"), 65535]],
        vec![sym("mr"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("gm"), 16], 65535]],
        vec![sym("bw0"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("gm"), 32], 65535]],
        vec![sym("bw1"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("gm"), 48], 65535]],
        vec![sym("off1"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 32]],
        vec![sym("off2"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 40]],
        vec![sym("tds"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 48]],
        vec![sym("send"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 56]],
        vec![sym("br"), sym("ptr"), vec![sym("alloca"), 24]],
        vec![sym("pdc"), sym("ptr"), vec![sym("alloca"), 24]],
        vec![sym("ok"), sym("i64"), 1],
        vec![sym("my"), sym("i64"), 0]
    ], vec![
        sym("store"),
        sym("i64"),
        sym("br"),
        0,
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 0]
    ], vec![sym("store"), sym("i64"), sym("br"), 8, 0], vec![sym("store"), sym("i64"), sym("br"), 16, 0], vec![sym("store"), sym("i64"), sym("pdc"), 0, 0], vec![sym("store"), sym("i64"), sym("pdc"), 8, 0], vec![sym("store"), sym("i64"), sym("pdc"), 16, 0], vec![sym("while"), vec![sym("and"), vec![sym("<"), sym("my"), sym("mr")], vec![sym("=="), sym("ok"), 1]], vec![sym("let"), vec![vec![sym("mx"), sym("i64"), 0]], vec![sym("while"), vec![sym("and"), vec![sym("<"), sym("mx"), sym("mc")], vec![sym("=="), sym("ok"), 1]], vec![sym("if"), vec![sym("!="), sym("ah"), 0], vec![
        sym("progn"),
        vec![sym("call-void"), "rt_w1r5_jprog_refill", sym("br"), sym("rp"), sym("send"), 6],
        vec![
            sym("let"),
            vec![vec![sym("bc"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 16]]],
            vec![
                sym("if"),
                vec![sym("<"), sym("bc"), 6],
                vec![sym("set!"), sym("ok"), 0],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("bb"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 8]],
                        vec![sym("bc1"), sym("i64"), vec![sym("-"), sym("bc"), 6]],
                        vec![sym("bits"), sym("i64"), vec![sym("shr"), sym("bb"), sym("bc1")]],
                        vec![sym("v"), sym("i64"), vec![sym("shl"), 1, sym("al")]],
                        vec![
                            sym("yb"),
                            sym("i64"),
                            vec![
                                sym("shl"),
                                vec![
                                    sym("+"),
                                    vec![sym("*"), vec![sym("shl"), sym("my"), 1], sym("bw0")],
                                    vec![sym("shl"), sym("mx"), 1]
                                ],
                                1
                            ]
                        ],
                        vec![
                            sym("cb"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                sym("off1"),
                                vec![sym("shl"), vec![sym("+"), vec![sym("*"), sym("my"), sym("bw1")], sym("mx")], 1]
                            ]
                        ],
                        vec![
                            sym("cr"),
                            sym("i64"),
                            vec![
                                sym("+"),
                                sym("off2"),
                                vec![sym("shl"), vec![sym("+"), vec![sym("*"), sym("my"), sym("bw1")], sym("mx")], 1]
                            ]
                        ]
                    ],
                    vec![sym("store"), sym("i64"), sym("br"), 16, sym("bc1")],
                    vec![
                        sym("store"),
                        sym("i16"),
                        vec![sym("i64->ptr"), sym("dp")],
                        sym("yb"),
                        vec![
                            sym("trunc"),
                            sym("i16"),
                            vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("bits"), 32], 0], sym("v"), 0]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i16"),
                        vec![sym("i64->ptr"), sym("dp")],
                        vec![sym("+"), sym("yb"), 2],
                        vec![
                            sym("trunc"),
                            sym("i16"),
                            vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("bits"), 16], 0], sym("v"), 0]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i16"),
                        vec![sym("i64->ptr"), sym("dp")],
                        vec![sym("+"), sym("yb"), vec![sym("shl"), sym("bw0"), 1]],
                        vec![
                            sym("trunc"),
                            sym("i16"),
                            vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("bits"), 8], 0], sym("v"), 0]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i16"),
                        vec![sym("i64->ptr"), sym("dp")],
                        vec![sym("+"), vec![sym("+"), sym("yb"), vec![sym("shl"), sym("bw0"), 1]], 2],
                        vec![
                            sym("trunc"),
                            sym("i16"),
                            vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("bits"), 4], 0], sym("v"), 0]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i16"),
                        vec![sym("i64->ptr"), sym("dp")],
                        sym("cb"),
                        vec![
                            sym("trunc"),
                            sym("i16"),
                            vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("bits"), 2], 0], sym("v"), 0]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i16"),
                        vec![sym("i64->ptr"), sym("dp")],
                        sym("cr"),
                        vec![
                            sym("trunc"),
                            sym("i16"),
                            vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("bits"), 1], 0], sym("v"), 0]
                        ]
                    ]
                ]
            ]
        ]
    ], vec![sym("let"), vec![vec![sym("b"), sym("i64"), 0]], vec![sym("while"), vec![sym("and"), vec![sym("<"), sym("b"), 6], vec![sym("=="), sym("ok"), 1]], vec![sym("call-void"), "rt_w1r5_jprog_refill", sym("br"), sym("rp"), sym("send"), 31], vec![
        sym("let*"),
        vec![
            vec![
                sym("c"),
                sym("i64"),
                vec![sym("if"), vec![sym("<"), sym("b"), 4], 0, vec![sym("-"), sym("b"), 3]]
            ],
            vec![
                sym("td"),
                sym("i64"),
                vec![sym("and"), vec![sym("shr"), sym("tds"), vec![sym("shl"), sym("c"), 3]], 1]
            ],
            vec![sym("ft"), sym("i64"), vec![sym("+"), sym("pp"), vec![sym("shl"), sym("td"), 12]]],
            vec![
                sym("st"),
                sym("i64"),
                vec![sym("+"), vec![sym("+"), sym("pp"), 8192], vec![sym("shl"), sym("td"), 9]]
            ],
            vec![sym("bb"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 8]],
            vec![sym("bc"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 16]],
            vec![sym("got"), sym("i64"), 0],
            vec![sym("diff"), sym("i64"), 0],
            vec![sym("sym"), sym("i64"), -1]
        ],
        vec![
            sym("if"),
            vec![sym(">="), sym("bc"), 10],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("e"),
                        sym("i64"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("ft")],
                                vec![sym("shl"), vec![sym("and"), vec![sym("shr"), sym("bb"), vec![sym("-"), sym("bc"), 10]], 1023], 2]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("e"), 0],
                    vec![
                        sym("let"),
                        vec![vec![sym("ln"), sym("i64"), vec![sym("and"), sym("e"), 31]]],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("ln"), sym("bc")],
                            vec![sym("set!"), sym("ok"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("set!"), sym("bc"), vec![sym("-"), sym("bc"), sym("ln")]],
                                vec![sym("if"), vec![sym("!="), vec![sym("and"), sym("e"), 32], 0], vec![sym("progn"), vec![sym("set!"), sym("diff"), vec![sym("-"), vec![sym("shr"), sym("e"), 10], 2048]], vec![sym("set!"), sym("got"), 1]], vec![sym("set!"), sym("sym"), vec![sym("shr"), sym("e"), 6]]]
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
                vec![sym("=="), sym("ok"), 1],
                vec![sym("and"), vec![sym("=="), sym("got"), 0], vec![sym("<"), sym("sym"), 0]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("l"), sym("i64"), 1]],
                vec![
                    sym("while"),
                    vec![sym("and"), vec![sym("<="), sym("l"), 16], vec![sym("<"), sym("sym"), 0]],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("l"), sym("bc")],
                        vec![sym("set!"), sym("l"), 17],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("cd"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("bb"), vec![sym("-"), sym("bc"), sym("l")]], vec![sym("-"), vec![sym("shl"), 1, sym("l")], 1]]],
                                vec![sym("mc_l"), sym("i64"), vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("st")], vec![sym("shl"), vec![sym("-"), sym("l"), 1], 2]]]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("cd"), sym("mc_l")],
                                vec![sym("let"), vec![vec![sym("idx"), sym("i64"), vec![sym("+"), sym("cd"), vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), vec![sym("i64->ptr"), sym("st")], vec![sym("+"), 64, vec![sym("shl"), vec![sym("-"), sym("l"), 1], 2]]]]]]], vec![sym("if"), vec![sym("or"), vec![sym("<"), sym("idx"), 0], vec![sym(">"), sym("idx"), 255]], vec![sym("set!"), sym("l"), 17], vec![sym("progn"), vec![sym("set!"), sym("bc"), vec![sym("-"), sym("bc"), sym("l")]], vec![sym("set!"), sym("sym"), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("st")], vec![sym("+"), 128, sym("idx")]]]]]]],
                                vec![sym("set!"), sym("l"), vec![sym("+"), sym("l"), 1]]
                            ]
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("<"), sym("sym"), 0], vec![sym("set!"), sym("ok"), 0]]
            ]
        ],
        vec![sym("store"), sym("i64"), sym("br"), 16, sym("bc")],
        vec![
            sym("if"),
            vec![sym("and"), vec![sym("=="), sym("ok"), 1], vec![sym("=="), sym("got"), 0]],
            vec![
                sym("if"),
                vec![sym(">"), sym("sym"), 11],
                vec![sym("set!"), sym("ok"), 0],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("sym"), 0],
                    vec![
                        sym("progn"),
                        vec![sym("call-void"), "rt_w1r5_jprog_refill", sym("br"), sym("rp"), sym("send"), sym("sym")],
                        vec![
                            sym("let"),
                            vec![vec![sym("bc2"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 16]]],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("bc2"), sym("sym")],
                                vec![sym("set!"), sym("ok"), 0],
                                vec![sym("let*"), vec![vec![sym("bc3"), sym("i64"), vec![sym("-"), sym("bc2"), sym("sym")]], vec![sym("m"), sym("i64"), vec![sym("-"), vec![sym("shl"), 1, sym("sym")], 1]], vec![sym("ex"), sym("i64"), vec![sym("and"), vec![sym("shr"), vec![sym("load"), sym("i64"), sym("br"), 8], sym("bc3")], sym("m")]]], vec![sym("store"), sym("i64"), sym("br"), 16, sym("bc3")], vec![sym("set!"), sym("diff"), vec![sym("if"), vec![sym("<"), sym("ex"), vec![sym("shl"), 1, vec![sym("-"), sym("sym"), 1]]], vec![sym("-"), sym("ex"), sym("m")], sym("ex")]]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("ok"), 1],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("nv"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("load"), sym("i64"), sym("pdc"), vec![sym("shl"), sym("c"), 3]],
                            sym("diff")
                        ]
                    ],
                    vec![sym("sv"), sym("i64"), vec![sym("shl"), sym("nv"), sym("al")]]
                ],
                vec![sym("store"), sym("i64"), sym("pdc"), vec![sym("shl"), sym("c"), 3], sym("nv")],
                vec![
                    sym("if"),
                    vec![sym("<"), sym("b"), 4],
                    vec![
                        sym("store"),
                        sym("i16"),
                        vec![sym("i64->ptr"), sym("dp")],
                        vec![
                            sym("shl"),
                            vec![
                                sym("+"),
                                vec![sym("*"), vec![sym("+"), vec![sym("shl"), sym("my"), 1], vec![sym("shr"), sym("b"), 1]], sym("bw0")],
                                vec![sym("+"), vec![sym("shl"), sym("mx"), 1], vec![sym("and"), sym("b"), 1]]
                            ],
                            1
                        ],
                        vec![sym("trunc"), sym("i16"), sym("sv")]
                    ],
                    vec![
                        sym("store"),
                        sym("i16"),
                        vec![sym("i64->ptr"), sym("dp")],
                        vec![
                            sym("+"),
                            vec![sym("if"), vec![sym("=="), sym("b"), 4], sym("off1"), sym("off2")],
                            vec![sym("shl"), vec![sym("+"), vec![sym("*"), sym("my"), sym("bw1")], sym("mx")], 1]
                        ],
                        vec![sym("trunc"), sym("i16"), sym("sv")]
                    ]
                ]
            ]
        ]
    ], vec![sym("set!"), sym("b"), vec![sym("+"), sym("b"), 1]]]]], vec![sym("set!"), sym("mx"), vec![sym("+"), sym("mx"), 1]]]], vec![sym("set!"), sym("my"), vec![sym("+"), sym("my"), 1]]], vec![
        sym("store"),
        sym("i64"),
        vec![sym("i64->ptr"), sym("sp")],
        0,
        vec![
            sym("-"),
            vec![sym("load"), sym("i64"), sym("br"), 0],
            vec![sym("shr"), vec![sym("load"), sym("i64"), sym("br"), 16], 3]
        ]
    ], vec![
        sym("store"),
        sym("i64"),
        vec![sym("i64->ptr"), sym("sp")],
        56,
        vec![sym("if"), vec![sym("=="), sym("ok"), 1], 1, 2]
    ], vec![sym("ret")]]], vec![
        sym("routine"),
        "rt_w1r5_jprog_achuff",
        vec![
            vec![sym("br"), sym("ptr")],
            vec![sym("rp"), sym("i64")],
            vec![sym("pp"), sym("i64")],
            vec![sym("send"), sym("i64")]
        ],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard")],
        vec![sym("call-void"), "rt_w1r5_jprog_refill", sym("br"), sym("rp"), sym("send"), 31],
        vec![
            sym("let"),
            vec![
                vec![sym("bb"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 8]],
                vec![sym("bc"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 16]],
                vec![sym("sym"), sym("i64"), -1],
                vec![sym("bad"), sym("i64"), 0]
            ],
            vec![
                sym("if"),
                vec![sym(">="), sym("bc"), 10],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("e"),
                            sym("i64"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![
                                    sym("load"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("pp")],
                                    vec![
                                        sym("shl"),
                                        vec![sym("and"), vec![sym("shr"), sym("bb"), vec![sym("-"), sym("bc"), 10]], 1023],
                                        2
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("e"), 0],
                        vec![
                            sym("let"),
                            vec![vec![sym("ln"), sym("i64"), vec![sym("and"), sym("e"), 31]]],
                            vec![
                                sym("if"),
                                vec![sym("<="), sym("ln"), sym("bc")],
                                vec![
                                    sym("progn"),
                                    vec![sym("store"), sym("i64"), sym("br"), 16, vec![sym("-"), sym("bc"), sym("ln")]],
                                    vec![sym("set!"), sym("sym"), vec![sym("shr"), sym("e"), 6]]
                                ],
                                vec![sym("set!"), sym("bad"), 1]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym("=="), sym("bad"), 0], vec![sym("<"), sym("sym"), 0]],
                vec![
                    sym("let"),
                    vec![vec![sym("l"), sym("i64"), 1]],
                    vec![
                        sym("while"),
                        vec![sym("and"), vec![sym("<="), sym("l"), 16], vec![sym("<"), sym("sym"), 0]],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("l"), sym("bc")],
                            vec![sym("set!"), sym("l"), 17],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("cd"),
                                        sym("i64"),
                                        vec![
                                            sym("and"),
                                            vec![sym("shr"), sym("bb"), vec![sym("-"), sym("bc"), sym("l")]],
                                            vec![sym("-"), vec![sym("shl"), 1, sym("l")], 1]
                                        ]
                                    ],
                                    vec![
                                        sym("mc_l"),
                                        sym("i64"),
                                        vec![
                                            sym("sext"),
                                            sym("i64"),
                                            vec![
                                                sym("load"),
                                                sym("i32"),
                                                vec![sym("i64->ptr"), sym("pp")],
                                                vec![sym("+"), 4096, vec![sym("shl"), vec![sym("-"), sym("l"), 1], 2]]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("cd"), sym("mc_l")],
                                    vec![
                                        sym("let"),
                                        vec![
                                            vec![
                                                sym("idx"),
                                                sym("i64"),
                                                vec![
                                                    sym("+"),
                                                    sym("cd"),
                                                    vec![
                                                        sym("sext"),
                                                        sym("i64"),
                                                        vec![
                                                            sym("load"),
                                                            sym("i32"),
                                                            vec![sym("i64->ptr"), sym("pp")],
                                                            vec![sym("+"), 4160, vec![sym("shl"), vec![sym("-"), sym("l"), 1], 2]]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("if"),
                                            vec![sym("or"), vec![sym("<"), sym("idx"), 0], vec![sym(">"), sym("idx"), 255]],
                                            vec![sym("set!"), sym("l"), 17],
                                            vec![
                                                sym("progn"),
                                                vec![sym("store"), sym("i64"), sym("br"), 16, vec![sym("-"), sym("bc"), sym("l")]],
                                                vec![
                                                    sym("set!"),
                                                    sym("sym"),
                                                    vec![
                                                        sym("zext"),
                                                        sym("i64"),
                                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("pp")], vec![sym("+"), 4224, sym("idx")]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("l"), vec![sym("+"), sym("l"), 1]]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![sym("ret"), sym("sym")]
        ]
    ]]
}

/// Progressive JPEG AC scan routine.
// local
fn xa_air_rt_w1f_jprog_ac_routines() -> Val {
    vec![vec![sym("routine"), "rt_w1r5_jpeg_prog_ac_sw", vec![
        vec![sym("mode"), sym("i64")],
        vec![sym("dp"), sym("i64")],
        vec![sym("rp"), sym("i64")],
        vec![sym("pp"), sym("i64")],
        vec![sym("st_off"), sym("i64")],
        vec![sym("send"), sym("i64")]
    ], sym("->"), None, vec![sym("attrs"), sym("noguard")], vec![sym("let*"), vec![
        vec![sym("sp"), sym("i64"), vec![sym("+"), sym("dp"), sym("st_off")]],
        vec![sym("blk"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 24]],
        vec![sym("nblks"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 32]],
        vec![sym("eb"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 40]],
        vec![sym("prm"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 48]],
        vec![sym("ss"), sym("i64"), vec![sym("and"), sym("prm"), 63]],
        vec![sym("se"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("prm"), 8], 63]],
        vec![sym("al"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("prm"), 16], 15]],
        vec![sym("p1v"), sym("i64"), vec![sym("shl"), 1, sym("al")]],
        vec![sym("m1v"), sym("i64"), vec![sym("-"), 0, sym("p1v")]],
        vec![sym("bw"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("prm"), 24], 65535]],
        vec![sym("cbw"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("prm"), 40], 65535]],
        vec![sym("by"), sym("i64"), vec![sym("udiv"), sym("blk"), sym("cbw")]],
        vec![sym("bx"), sym("i64"), vec![sym("-"), sym("blk"), vec![sym("*"), sym("by"), sym("cbw")]]],
        vec![sym("br"), sym("ptr"), vec![sym("alloca"), 24]],
        vec![sym("snap"), sym("ptr"), vec![sym("alloca"), 128]],
        vec![sym("ok"), sym("i64"), 1]
    ], vec![
        sym("store"),
        sym("i64"),
        sym("br"),
        0,
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 0]
    ], vec![
        sym("store"),
        sym("i64"),
        sym("br"),
        8,
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 8]
    ], vec![
        sym("store"),
        sym("i64"),
        sym("br"),
        16,
        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 16]
    ], vec![sym("while"), vec![sym("and"), vec![sym("<"), sym("blk"), sym("nblks")], vec![sym("=="), sym("ok"), 1]], vec![sym("let"), vec![
        vec![sym("s_pos"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 0]],
        vec![sym("s_bb"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 8]],
        vec![sym("s_bc"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 16]],
        vec![sym("s_eb"), sym("i64"), sym("eb")],
        vec![
            sym("bp"),
            sym("i64"),
            vec![
                sym("+"),
                sym("dp"),
                vec![sym("shl"), vec![sym("+"), vec![sym("*"), sym("by"), sym("bw")], sym("bx")], 7]
            ]
        ],
        vec![sym("snapped"), sym("i64"), 0]
    ], vec![sym("if"), vec![sym("=="), sym("mode"), 0], vec![
        sym("if"),
        vec![sym(">"), sym("eb"), 0],
        vec![sym("set!"), sym("eb"), vec![sym("-"), sym("eb"), 1]],
        vec![
            sym("let"),
            vec![vec![sym("k"), sym("i64"), sym("ss")]],
            vec![
                sym("while"),
                vec![sym("and"), vec![sym("<="), sym("k"), sym("se")], vec![sym("=="), sym("ok"), 1]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("sym"),
                            sym("i64"),
                            vec![sym("call"), "rt_w1r5_jprog_achuff", sym("br"), sym("rp"), sym("pp"), sym("send")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("sym"), 0],
                        vec![sym("set!"), sym("ok"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("r"), sym("i64"), vec![sym("shr"), sym("sym"), 4]],
                                vec![sym("sz"), sym("i64"), vec![sym("and"), sym("sym"), 15]]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("sz"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("r"), 15],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 16]],
                                        vec![
                                            sym("if"),
                                            vec![sym(">"), sym("k"), vec![sym("+"), sym("se"), 1]],
                                            vec![sym("set!"), sym("ok"), 0]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("r"), 0],
                                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("se"), 1]],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("bc"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 16]]],
                                            vec![sym("if"), vec![sym("<"), sym("bc"), sym("r")], vec![sym("set!"), sym("ok"), 0], vec![sym("let*"), vec![vec![sym("bc1"), sym("i64"), vec![sym("-"), sym("bc"), sym("r")]], vec![sym("ex"), sym("i64"), vec![sym("and"), vec![sym("shr"), vec![sym("load"), sym("i64"), sym("br"), 8], sym("bc1")], vec![sym("-"), vec![sym("shl"), 1, sym("r")], 1]]]], vec![sym("store"), sym("i64"), sym("br"), 16, sym("bc1")], vec![sym("set!"), sym("eb"), vec![sym("-"), vec![sym("+"), vec![sym("shl"), 1, sym("r")], sym("ex")], 1]], vec![sym("set!"), sym("k"), vec![sym("+"), sym("se"), 1]]]]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym(">"), sym("sz"), 10],
                                        vec![sym(">"), vec![sym("+"), sym("k"), sym("r")], sym("se")]
                                    ],
                                    vec![sym("set!"), sym("ok"), 0],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("bc"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 16]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("bc"), sym("sz")],
                                            vec![sym("set!"), sym("ok"), 0],
                                            vec![sym("let*"), vec![vec![sym("bc1"), sym("i64"), vec![sym("-"), sym("bc"), sym("sz")]], vec![sym("m"), sym("i64"), vec![sym("-"), vec![sym("shl"), 1, sym("sz")], 1]], vec![sym("ex"), sym("i64"), vec![sym("and"), vec![sym("shr"), vec![sym("load"), sym("i64"), sym("br"), 8], sym("bc1")], sym("m")]], vec![sym("v"), sym("i64"), vec![sym("shl"), vec![sym("if"), vec![sym("<"), sym("ex"), vec![sym("shl"), 1, vec![sym("-"), sym("sz"), 1]]], vec![sym("-"), sym("ex"), sym("m")], sym("ex")], sym("al")]]], vec![sym("store"), sym("i64"), sym("br"), 16, sym("bc1")], vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), sym("r")]], vec![sym("store"), sym("i16"), vec![sym("i64->ptr"), sym("bp")], vec![sym("shl"), sym("k"), 1], vec![sym("trunc"), sym("i16"), sym("v")]], vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("let"),
        vec![vec![sym("k"), sym("i64"), sym("ss")], vec![sym("ci"), sym("i64"), 0]],
        vec![
            sym("while"),
            vec![sym("<"), sym("ci"), 16],
            vec![
                sym("store"),
                sym("i64"),
                sym("snap"),
                vec![sym("shl"), sym("ci"), 3],
                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("bp")], vec![sym("shl"), sym("ci"), 3]]
            ],
            vec![sym("set!"), sym("ci"), vec![sym("+"), sym("ci"), 1]]
        ],
        vec![sym("set!"), sym("snapped"), 1],
        vec![
            sym("if"),
            vec![sym("=="), sym("eb"), 0],
            vec![
                sym("while"),
                vec![
                    sym("and"),
                    vec![sym("<="), sym("k"), sym("se")],
                    vec![sym("and"), vec![sym("=="), sym("eb"), 0], vec![sym("=="), sym("ok"), 1]]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("sym"),
                            sym("i64"),
                            vec![sym("call"), "rt_w1r5_jprog_achuff", sym("br"), sym("rp"), sym("pp"), sym("send")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("sym"), 0],
                        vec![sym("set!"), sym("ok"), 0],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("r"), sym("i64"), vec![sym("shr"), sym("sym"), 4]],
                                vec![sym("sz"), sym("i64"), vec![sym("and"), sym("sym"), 15]],
                                vec![sym("nv"), sym("i64"), 0],
                                vec![sym("ins"), sym("i64"), 0]
                            ],
                            vec![
                                sym("if"),
                                vec![sym(">"), sym("sz"), 1],
                                vec![sym("set!"), sym("ok"), 0],
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("sz"), 1],
                                    vec![
                                        sym("let"),
                                        vec![vec![sym("bc"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 16]]],
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("bc"), 1],
                                            vec![sym("set!"), sym("ok"), 0],
                                            vec![sym("let"), vec![vec![sym("bc1"), sym("i64"), vec![sym("-"), sym("bc"), 1]]], vec![sym("store"), sym("i64"), sym("br"), 16, sym("bc1")], vec![sym("set!"), sym("nv"), vec![sym("if"), vec![sym("!="), vec![sym("and"), vec![sym("shr"), vec![sym("load"), sym("i64"), sym("br"), 8], sym("bc1")], 1], 0], sym("p1v"), sym("m1v")]], vec![sym("set!"), sym("ins"), 1]]
                                        ]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("!="), sym("r"), 15],
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("r"), 0],
                                            vec![sym("set!"), sym("eb"), 1],
                                            vec![sym("let"), vec![vec![sym("bc"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 16]]], vec![sym("if"), vec![sym("<"), sym("bc"), sym("r")], vec![sym("set!"), sym("ok"), 0], vec![sym("let*"), vec![vec![sym("bc1"), sym("i64"), vec![sym("-"), sym("bc"), sym("r")]], vec![sym("ex"), sym("i64"), vec![sym("and"), vec![sym("shr"), vec![sym("load"), sym("i64"), sym("br"), 8], sym("bc1")], vec![sym("-"), vec![sym("shl"), 1, sym("r")], 1]]]], vec![sym("store"), sym("i64"), sym("br"), 16, sym("bc1")], vec![sym("set!"), sym("eb"), vec![sym("+"), vec![sym("shl"), 1, sym("r")], sym("ex")]]]]]
                                        ]
                                    ]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("=="), sym("ok"), 1], vec![sym("=="), sym("eb"), 0]],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("rem"), sym("i64"), sym("r")], vec![sym("done_sc"), sym("i64"), 0]],
                                    vec![
                                        sym("while"),
                                        vec![sym("and"), vec![sym("=="), sym("done_sc"), 0], vec![sym("=="), sym("ok"), 1]],
                                        vec![
                                            sym("if"),
                                            vec![sym(">"), sym("k"), sym("se")],
                                            vec![sym("set!"), sym("ok"), 0],
                                            vec![sym("let"), vec![vec![sym("cv"), sym("i64"), vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("bp")], vec![sym("shl"), sym("k"), 1]]]]], vec![sym("if"), vec![sym("!="), sym("cv"), 0], vec![sym("progn"), vec![sym("call-void"), "rt_w1r5_jprog_refill", sym("br"), sym("rp"), sym("send"), 1], vec![sym("let"), vec![vec![sym("bc"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 16]]], vec![sym("if"), vec![sym("<"), sym("bc"), 1], vec![sym("set!"), sym("ok"), 0], vec![sym("let"), vec![vec![sym("bc1"), sym("i64"), vec![sym("-"), sym("bc"), 1]]], vec![sym("store"), sym("i64"), sym("br"), 16, sym("bc1")], vec![sym("if"), vec![sym("!="), vec![sym("and"), vec![sym("shr"), vec![sym("load"), sym("i64"), sym("br"), 8], sym("bc1")], 1], 0], vec![sym("store"), sym("i16"), vec![sym("i64->ptr"), sym("bp")], vec![sym("shl"), sym("k"), 1], vec![sym("trunc"), sym("i16"), vec![sym("+"), sym("cv"), vec![sym("if"), vec![sym("<"), sym("cv"), 0], sym("m1v"), sym("p1v")]]]]], vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]]]]], vec![sym("if"), vec![sym(">"), sym("rem"), 0], vec![sym("progn"), vec![sym("set!"), sym("rem"), vec![sym("-"), sym("rem"), 1]], vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]], vec![sym("progn"), vec![sym("if"), vec![sym("!="), sym("ins"), 0], vec![sym("store"), sym("i16"), vec![sym("i64->ptr"), sym("bp")], vec![sym("shl"), sym("k"), 1], vec![sym("trunc"), sym("i16"), sym("nv")]]], vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]], vec![sym("set!"), sym("done_sc"), 1]]]]]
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
            vec![sym("and"), vec![sym("=="), sym("ok"), 1], vec![sym(">"), sym("eb"), 0]],
            vec![
                sym("progn"),
                vec![
                    sym("while"),
                    vec![sym("and"), vec![sym("<="), sym("k"), sym("se")], vec![sym("=="), sym("ok"), 1]],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("cv"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("bp")], vec![sym("shl"), sym("k"), 1]]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("cv"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_w1r5_jprog_refill", sym("br"), sym("rp"), sym("send"), 1],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("bc"), sym("i64"), vec![sym("load"), sym("i64"), sym("br"), 16]]],
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("bc"), 1],
                                        vec![sym("set!"), sym("ok"), 0],
                                        vec![
                                            sym("let"),
                                            vec![vec![sym("bc1"), sym("i64"), vec![sym("-"), sym("bc"), 1]]],
                                            vec![sym("store"), sym("i64"), sym("br"), 16, sym("bc1")],
                                            vec![sym("if"), vec![sym("!="), vec![sym("and"), vec![sym("shr"), vec![sym("load"), sym("i64"), sym("br"), 8], sym("bc1")], 1], 0], vec![sym("store"), sym("i16"), vec![sym("i64->ptr"), sym("bp")], vec![sym("shl"), sym("k"), 1], vec![sym("trunc"), sym("i16"), vec![sym("+"), sym("cv"), vec![sym("if"), vec![sym("<"), sym("cv"), 0], sym("m1v"), sym("p1v")]]]]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("ok"), 1],
                    vec![sym("set!"), sym("eb"), vec![sym("-"), sym("eb"), 1]]
                ]
            ]
        ]
    ]], vec![
        sym("if"),
        vec![sym("=="), sym("ok"), 0],
        vec![
            sym("progn"),
            vec![
                sym("if"),
                vec![sym("!="), sym("snapped"), 0],
                vec![
                    sym("let"),
                    vec![vec![sym("ci"), sym("i64"), 0]],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("ci"), 16],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("bp")],
                            vec![sym("shl"), sym("ci"), 3],
                            vec![sym("load"), sym("i64"), sym("snap"), vec![sym("shl"), sym("ci"), 3]]
                        ],
                        vec![sym("set!"), sym("ci"), vec![sym("+"), sym("ci"), 1]]
                    ]
                ]
            ],
            vec![sym("store"), sym("i64"), sym("br"), 0, sym("s_pos")],
            vec![sym("store"), sym("i64"), sym("br"), 8, sym("s_bb")],
            vec![sym("store"), sym("i64"), sym("br"), 16, sym("s_bc")],
            vec![sym("set!"), sym("eb"), sym("s_eb")]
        ],
        vec![
            sym("progn"),
            vec![sym("set!"), sym("blk"), vec![sym("+"), sym("blk"), 1]],
            vec![sym("set!"), sym("bx"), vec![sym("+"), sym("bx"), 1]],
            vec![
                sym("if"),
                vec![sym(">="), sym("bx"), sym("cbw")],
                vec![
                    sym("progn"),
                    vec![sym("set!"), sym("bx"), 0],
                    vec![sym("set!"), sym("by"), vec![sym("+"), sym("by"), 1]]
                ]
            ]
        ]
    ]]], vec![
        sym("store"),
        sym("i64"),
        vec![sym("i64->ptr"), sym("sp")],
        0,
        vec![sym("load"), sym("i64"), sym("br"), 0]
    ], vec![
        sym("store"),
        sym("i64"),
        vec![sym("i64->ptr"), sym("sp")],
        8,
        vec![sym("load"), sym("i64"), sym("br"), 8]
    ], vec![
        sym("store"),
        sym("i64"),
        vec![sym("i64->ptr"), sym("sp")],
        16,
        vec![sym("load"), sym("i64"), sym("br"), 16]
    ], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 24, sym("blk")], vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("sp")], 40, sym("eb")], vec![
        sym("store"),
        sym("i64"),
        vec![sym("i64->ptr"), sym("sp")],
        56,
        vec![sym("if"), vec![sym("=="), sym("ok"), 1], 1, 2]
    ], vec![sym("ret")]]]]
}

/// Portable scalar deinterleave/interleave loops for ch in {2, 3, 4}.
// local
fn xa_air_rt_w1f_u8_interleave_sw_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_w1f_u8_deinterleave_sw",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("dstr"), sym("i64")],
                vec![sym("sp"), sym("i64")],
                vec![sym("ch"), sym("i64")],
                vec![sym("cnt"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("i"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("cnt")],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("c"), sym("i64"), 0],
                            vec![sym("sb"), sym("i64"), vec![sym("+"), sym("sp"), vec![sym("*"), sym("i"), sym("ch")]]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("c"), sym("ch")],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("dp"), vec![sym("*"), sym("c"), sym("dstr")]]],
                                sym("i"),
                                vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sb")], sym("c")]
                            ],
                            vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 1]]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1f_u8_interleave_sw",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("sp"), sym("i64")],
                vec![sym("sstr"), sym("i64")],
                vec![sym("ch"), sym("i64")],
                vec![sym("cnt"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let"),
                vec![vec![sym("i"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("cnt")],
                    vec![
                        sym("let"),
                        vec![
                            vec![sym("c"), sym("i64"), 0],
                            vec![sym("db"), sym("i64"), vec![sym("+"), sym("dp"), vec![sym("*"), sym("i"), sym("ch")]]]
                        ],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("c"), sym("ch")],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("db")],
                                sym("c"),
                                vec![
                                    sym("load"),
                                    sym("i8"),
                                    vec![sym("i64->ptr"), vec![sym("+"), sym("sp"), vec![sym("*"), sym("c"), sym("sstr")]]],
                                    sym("i")
                                ]
                            ],
                            vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 1]]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ]
            ]
        ]
    ]
}

/// Checked u8-vec deinterleave/interleave and macc scalar/lane-check helpers.
// local
fn xa_air_rt_w1f_u8_interleave_macc_1() -> Val {
    xa_append_fast(xa_air_rt_sub_rows(vec![sym("routine"), sym("__nm__"), sym("__params__"), sym("->"), vec![sym("val")], vec![
        sym("let"),
        vec![
            vec![sym("dw"), sym("i64"), vec![sym("val->i64"), sym("dst")]],
            vec![sym("sw"), sym("i64"), vec![sym("val->i64"), sym("src")]]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), sym("dw"), 7], 5],
                vec![
                    sym("!="),
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], -5], 248],
                    248
                ]
            ],
            vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("!="), vec![sym("and"), sym("sw"), 7], 5],
                vec![
                    sym("!="),
                    vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sw")], -5], 248],
                    248
                ]
            ],
            vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("sw")]
        ],
        vec![
            sym("if"),
            vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("ch_v")], 7], 0],
            vec![sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        vec![
            sym("if"),
            vec![
                sym("!="),
                vec![
                    sym("and"),
                    vec![
                        sym("or"),
                        vec![sym("val->i64"), sym("doff_v")],
                        vec![
                            sym("or"),
                            vec![sym("val->i64"), sym("__p1__")],
                            vec![sym("or"), vec![sym("val->i64"), sym("__p2__")], vec![sym("val->i64"), sym("cnt_v")]]
                        ]
                    ],
                    7
                ],
                0
            ],
            vec![sym("tailcall"), "rt_prim_oob_val"]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("doff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("doff_v")], 3]],
                sym("__b1__"),
                sym("__b2__"),
                vec![sym("ch"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("ch_v")], 3]],
                vec![sym("cnt"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("cnt_v")], 3]],
                vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], 3]],
                vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sw")], 3]],
                vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]
            ],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("<"), sym("ch"), 2],
                    vec![sym(">"), sym("ch"), 4],
                    vec![sym("<"), sym("cnt"), 0],
                    vec![sym("<"), sym("__str__"), sym("cnt")],
                    vec![sym("u>"), sym("doff"), sym("dlen")],
                    vec![sym("u>"), sym("soff"), sym("slen")],
                    vec![sym("u>"), sym("cnt"), vec![sym("udiv"), sym("__pack_rem__"), sym("ch")]]
                ],
                vec![sym("tailcall"), "rt_prim_oob_val"]
            ],
            vec![
                sym("if"),
                vec![sym(">"), sym("cnt"), 0],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![sym("u>"), sym("cnt"), sym("__planar_rem__")],
                        vec![
                            sym("u>"),
                            vec![sym("-"), sym("ch"), 1],
                            vec![sym("udiv"), vec![sym("-"), sym("__planar_rem__"), sym("cnt")], sym("__str__")]
                        ]
                    ],
                    vec![sym("tailcall"), "rt_prim_oob_val"]
                ]
            ],
            vec![sym("if"), vec![sym("=="), sym("cnt"), 0], vec![sym("ret"), sym("dst")]],
            vec![
                sym("if"),
                vec![sym("=="), sym("sb"), 2],
                vec![
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    vec![sym("+"), 1, vec![sym("shr"), vec![sym("*"), sym("ch"), sym("cnt")], 6]]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![sym("dspan"), sym("i64"), sym("__dspan__")],
                    vec![sym("sspan"), sym("i64"), sym("__sspan__")],
                    vec![
                        sym("ov"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("dw"), sym("sw")],
                                vec![
                                    sym("if"),
                                    vec![sym("u<"), sym("doff"), sym("soff")],
                                    vec![sym("u<"), vec![sym("-"), sym("soff"), sym("doff")], sym("dspan")],
                                    vec![sym("u<"), vec![sym("-"), sym("doff"), sym("soff")], sym("sspan")]
                                ]
                            ],
                            1,
                            0
                        ]
                    ],
                    vec![
                        sym("in_p"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("affine"), 0],
                                vec![sym("!="), sym("sb"), 2],
                                vec![sym("=="), sym("ov"), 0],
                                vec![sym("=="), vec![sym("call"), "rt_w1d_vec_writable", vec![sym("-"), sym("dw"), 5]], 1]
                            ],
                            1,
                            0
                        ]
                    ],
                    vec![
                        sym("out"),
                        sym("val"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("in_p"), 0],
                            sym("dst"),
                            vec![sym("call"), "rt_w1f_clone_u8v", sym("dst"), sym("dlen"), sym("sb")]
                        ]
                    ],
                    vec![
                        sym("dp"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 11], sym("doff")]
                    ],
                    vec![
                        sym("sp"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("src")], 11], sym("soff")]
                    ],
                    vec![sym("done"), sym("i64"), 0]
                ],
                vec![
                    sym("impl"),
                    vec![
                        sym("wasm32"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("cnt"), 16],
                                vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 1], 0]
                            ],
                            vec![sym("progn"), vec![sym("set!"), sym("done"), vec![sym("and"), sym("cnt"), -16]], sym("__hw__")]
                        ]
                    ],
                    vec![sym("windows"), vec![sym("progn")]],
                    vec![
                        sym("aarch64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("cnt"), 16],
                                vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0]
                            ],
                            vec![sym("progn"), vec![sym("set!"), sym("done"), vec![sym("and"), sym("cnt"), -16]], sym("__hw__")]
                        ]
                    ],
                    vec![
                        sym("portable"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym(">="), sym("cnt"), 16],
                                vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 12], 0]
                            ],
                            vec![sym("progn"), vec![sym("set!"), sym("done"), vec![sym("and"), sym("cnt"), -16]], sym("__hw__")]
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("<"), sym("done"), sym("cnt")], sym("__sw__")],
                vec![sym("ret"), sym("out")]
            ]
        ]
    ]], vec![
        sym("__nm__"),
        sym("__params__"),
        sym("__p1__"),
        sym("__p2__"),
        sym("__b1__"),
        sym("__b2__"),
        sym("__str__"),
        sym("__pack_rem__"),
        sym("__planar_rem__"),
        sym("__dspan__"),
        sym("__sspan__"),
        sym("__hw__"),
        sym("__sw__")
    ], vec![
        vec![
            sym("routine"),
            "rt_w1f_u8_deinterleave",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff_v"), sym("val")],
                vec![sym("dstr_v"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("soff_v"), sym("val")],
                vec![sym("ch_v"), sym("val")],
                vec![sym("cnt_v"), sym("val")],
                vec![sym("affine"), sym("i64")]
            ],
            sym("dstr_v"),
            sym("soff_v"),
            vec![sym("dstr"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("dstr_v")], 3]],
            vec![sym("soff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("soff_v")], 3]],
            sym("dstr"),
            vec![sym("-"), sym("slen"), sym("soff")],
            vec![sym("-"), sym("dlen"), sym("doff")],
            vec![sym("+"), vec![sym("*"), vec![sym("-"), sym("ch"), 1], sym("dstr")], sym("cnt")],
            vec![sym("*"), sym("ch"), sym("cnt")],
            vec![
                sym("call"),
                "rt_r4_deinterleave_hw",
                sym("dp"),
                sym("dstr"),
                sym("sp"),
                sym("ch"),
                sym("done"),
                1
            ],
            vec![
                sym("call-void"),
                "rt_w1f_u8_deinterleave_sw",
                vec![sym("+"), sym("dp"), sym("done")],
                sym("dstr"),
                vec![sym("+"), sym("sp"), vec![sym("*"), sym("done"), sym("ch")]],
                sym("ch"),
                vec![sym("-"), sym("cnt"), sym("done")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1f_u8_interleave",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff_v"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("soff_v"), sym("val")],
                vec![sym("sstr_v"), sym("val")],
                vec![sym("ch_v"), sym("val")],
                vec![sym("cnt_v"), sym("val")],
                vec![sym("affine"), sym("i64")]
            ],
            sym("soff_v"),
            sym("sstr_v"),
            vec![sym("soff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("soff_v")], 3]],
            vec![sym("sstr"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("sstr_v")], 3]],
            sym("sstr"),
            vec![sym("-"), sym("dlen"), sym("doff")],
            vec![sym("-"), sym("slen"), sym("soff")],
            vec![sym("*"), sym("ch"), sym("cnt")],
            vec![sym("+"), vec![sym("*"), vec![sym("-"), sym("ch"), 1], sym("sstr")], sym("cnt")],
            vec![
                sym("call"),
                "rt_r4_interleave_hw",
                sym("dp"),
                sym("sp"),
                sym("sstr"),
                sym("ch"),
                sym("done"),
                1
            ],
            vec![
                sym("call-void"),
                "rt_w1f_u8_interleave_sw",
                vec![sym("+"), sym("dp"), vec![sym("*"), sym("done"), sym("ch")]],
                vec![sym("+"), sym("sp"), sym("done")],
                sym("sstr"),
                sym("ch"),
                vec![sym("-"), sym("cnt"), sym("done")]
            ]
        ]
    ], None), vec![
        vec![
            sym("routine"),
            "rt_w1f_u8_macc_sw",
            vec![
                vec![sym("dp"), sym("i64")],
                vec![sym("ptrs"), sym("i64")],
                vec![sym("spec"), sym("i64")],
                vec![sym("start"), sym("i64")],
                vec![sym("cnt"), sym("i64")]
            ],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("nl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("spec")], 0]],
                    vec![sym("bias"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("spec")], 80]],
                    vec![sym("sh"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("spec")], 88]],
                    vec![sym("i"), sym("i64"), sym("start")],
                    vec![sym("end"), sym("i64"), vec![sym("+"), sym("start"), sym("cnt")]]
                ],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("end")],
                    vec![
                        sym("let"),
                        vec![vec![sym("acc"), sym("i64"), sym("bias")], vec![sym("k"), sym("i64"), 0]],
                        vec![
                            sym("while"),
                            vec![sym("<"), sym("k"), sym("nl")],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("sp"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ptrs")], vec![sym("shl"), sym("k"), 3]]
                                    ],
                                    vec![
                                        sym("ck"),
                                        sym("i64"),
                                        vec![
                                            sym("load"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("spec")],
                                            vec![sym("shl"), vec![sym("+"), 2, sym("k")], 3]
                                        ]
                                    ],
                                    vec![
                                        sym("stk"),
                                        sym("i64"),
                                        vec![
                                            sym("load"),
                                            sym("i64"),
                                            vec![sym("i64->ptr"), sym("spec")],
                                            vec![sym("shl"), vec![sym("+"), 6, sym("k")], 3]
                                        ]
                                    ],
                                    vec![
                                        sym("idx"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("stk"), 0],
                                            0,
                                            vec![
                                                sym("if"),
                                                vec![sym(">"), sym("stk"), 0],
                                                vec![sym("*"), sym("stk"), sym("i")],
                                                vec![
                                                    sym("if"),
                                                    vec![sym("=="), sym("stk"), -2],
                                                    vec![sym("shr"), sym("i"), 1],
                                                    vec![sym("shl"), vec![sym("shr"), sym("i"), 1], 1]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![
                                        sym("bv"),
                                        sym("i64"),
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("sp")], sym("idx")]
                                        ]
                                    ]
                                ],
                                vec![sym("set!"), sym("acc"), vec![sym("+"), sym("acc"), vec![sym("*"), sym("ck"), sym("bv")]]]
                            ],
                            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("v"), sym("i64"), vec![sym("sar"), sym("acc"), sym("sh")]],
                                vec![
                                    sym("cl"),
                                    sym("i64"),
                                    vec![
                                        sym("if"),
                                        vec![sym("<"), sym("v"), 0],
                                        0,
                                        vec![sym("if"), vec![sym(">"), sym("v"), 255], 255, sym("v")]
                                    ]
                                ]
                            ],
                            vec![
                                sym("store"),
                                sym("i8"),
                                vec![sym("i64->ptr"), sym("dp")],
                                sym("i"),
                                vec![sym("trunc"), sym("i8"), sym("cl")]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_w1f_u8_macc_lane_chk",
            vec![
                vec![sym("ck"), sym("i64")],
                vec![sym("stk"), sym("i64")],
                vec![sym("ok"), sym("i64")],
                vec![sym("slen"), sym("i64")],
                vec![sym("cnt"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("<"), sym("ck"), -65535],
                    vec![sym(">"), sym("ck"), 65535],
                    vec![sym("u>"), sym("ok"), sym("slen")]
                ],
                vec![sym("ret"), -1]
            ],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), sym("stk"), 0],
                    vec![sym("!="), sym("stk"), 1],
                    vec![sym("!="), sym("stk"), 2],
                    vec![sym("!="), sym("stk"), 3],
                    vec![sym("!="), sym("stk"), 4],
                    vec![sym("!="), sym("stk"), -2],
                    vec![sym("!="), sym("stk"), -4]
                ],
                vec![sym("ret"), -1]
            ],
            vec![sym("if"), vec![sym("=="), sym("cnt"), 0], vec![sym("ret"), 0]],
            vec![
                sym("let"),
                vec![vec![sym("rem"), sym("i64"), vec![sym("-"), sym("slen"), sym("ok")]]],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("stk"), 0],
                    vec![sym("ret"), vec![sym("if"), vec![sym("u>="), sym("rem"), 1], 1, -1]]
                ],
                vec![
                    sym("if"),
                    vec![sym(">"), sym("stk"), 0],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("rem"), 0],
                            vec![
                                sym("u>"),
                                vec![sym("-"), sym("cnt"), 1],
                                vec![sym("udiv"), vec![sym("-"), sym("rem"), 1], sym("stk")]
                            ]
                        ],
                        vec![sym("ret"), -1],
                        vec![sym("ret"), vec![sym("+"), vec![sym("*"), vec![sym("-"), sym("cnt"), 1], sym("stk")], 1]]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("req"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("stk"), -2],
                                vec![sym("+"), vec![sym("shr"), vec![sym("-"), sym("cnt"), 1], 1], 1],
                                vec![sym("+"), vec![sym("shl"), vec![sym("shr"), vec![sym("-"), sym("cnt"), 1], 1], 1], 1]
                            ]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("if"), vec![sym("u<="), sym("req"), sym("rem")], sym("req"), -1]]
                ]
            ]
        ]
    ])
}

/// u8-vec macc entry and horizontal resampler scalar/check helpers.
// local
fn xa_air_rt_w1f_u8_macc_resample_h_1() -> Val {
    vec![vec![sym("routine"), "rt_w1f_u8_macc", vec![
        vec![sym("dst"), sym("val")],
        vec![sym("doff_v"), sym("val")],
        vec![sym("s0"), sym("val")],
        vec![sym("s1"), sym("val")],
        vec![sym("s2"), sym("val")],
        vec![sym("s3"), sym("val")],
        vec![sym("offs"), sym("val")],
        vec![sym("spec"), sym("val")],
        vec![sym("affine"), sym("i64")]
    ], sym("->"), vec![sym("val")], vec![sym("let"), vec![
        vec![sym("dw"), sym("i64"), vec![sym("val->i64"), sym("dst")]],
        vec![sym("w0"), sym("i64"), vec![sym("val->i64"), sym("s0")]],
        vec![sym("w1"), sym("i64"), vec![sym("val->i64"), sym("s1")]],
        vec![sym("w2"), sym("i64"), vec![sym("val->i64"), sym("s2")]],
        vec![sym("w3"), sym("i64"), vec![sym("val->i64"), sym("s3")]],
        vec![sym("ow"), sym("i64"), vec![sym("val->i64"), sym("offs")]],
        vec![sym("pw"), sym("i64"), vec![sym("val->i64"), sym("spec")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("dw"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], -5], 248],
                248
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("w0"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w0")], -5], 248],
                248
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w0")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("w1"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w1")], -5], 248],
                248
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w1")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("w2"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w2")], -5], 248],
                248
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w2")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("w3"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("w3")], -5], 248],
                248
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w3")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("ow"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ow")], -5], 248],
                136
            ]
        ],
        vec![sym("tailcall"), "rt_err_type_val"]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("pw"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pw")], -5], 248],
                136
            ]
        ],
        vec![sym("tailcall"), "rt_err_type_val"]
    ], vec![
        sym("if"),
        vec![sym("!="), vec![sym("and"), vec![sym("val->i64"), sym("doff_v")], 7], 0],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ow")], 3], 4],
            vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pw")], 3], 12]
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("let*"), vec![
        vec![sym("doff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("doff_v")], 3]],
        vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], 3]],
        vec![sym("sp_p"), sym("i64"), vec![sym("+"), sym("pw"), 11]],
        vec![sym("op_p"), sym("i64"), vec![sym("+"), sym("ow"), 11]],
        vec![sym("nl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_p")], 0]],
        vec![sym("cnt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_p")], 8]],
        vec![sym("bias"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_p")], 80]],
        vec![sym("sh"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sp_p")], 88]],
        vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("<"), sym("nl"), 1],
            vec![sym(">"), sym("nl"), 4],
            vec![sym("<"), sym("cnt"), 0],
            vec![sym("<"), sym("bias"), -536870912],
            vec![sym(">"), sym("bias"), 536870912],
            vec![sym("<"), sym("sh"), 0],
            vec![sym(">"), sym("sh"), 31],
            vec![sym("u>"), sym("doff"), sym("dlen")],
            vec![sym("u>"), sym("cnt"), vec![sym("-"), sym("dlen"), sym("doff")]]
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![
        sym("let"),
        vec![
            vec![sym("ov"), sym("i64"), 0],
            vec![sym("wide"), sym("i64"), 0],
            vec![sym("hw_done"), sym("i64"), vec![sym("and"), sym("cnt"), -16]],
            vec![sym("k"), sym("i64"), 0]
        ],
        vec![
            sym("while"),
            vec![sym("<"), sym("k"), sym("nl")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("skw"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("k"), 0],
                            sym("w0"),
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("k"), 1],
                                sym("w1"),
                                vec![sym("if"), vec![sym("=="), sym("k"), 2], sym("w2"), sym("w3")]
                            ]
                        ]
                    ],
                    vec![
                        sym("ck"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("sp_p")],
                            vec![sym("shl"), vec![sym("+"), 2, sym("k")], 3]
                        ]
                    ],
                    vec![
                        sym("stk"),
                        sym("i64"),
                        vec![
                            sym("load"),
                            sym("i64"),
                            vec![sym("i64->ptr"), sym("sp_p")],
                            vec![sym("shl"), vec![sym("+"), 6, sym("k")], 3]
                        ]
                    ],
                    vec![
                        sym("ok"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("op_p")], vec![sym("shl"), sym("k"), 3]]
                    ],
                    vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("skw")], 3]],
                    vec![
                        sym("req"),
                        sym("i64"),
                        vec![
                            sym("call"),
                            "rt_w1f_u8_macc_lane_chk",
                            sym("ck"),
                            sym("stk"),
                            sym("ok"),
                            sym("slen"),
                            sym("cnt")
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("<"), sym("req"), 0], vec![sym("tailcall"), "rt_prim_oob_val"]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("<"), sym("ck"), -32767], vec![sym(">"), sym("ck"), 32767]],
                    vec![sym("set!"), sym("wide"), 1]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym(">"), sym("hw_done"), 0],
                        vec![sym("or"), vec![sym("=="), sym("stk"), -4], vec![sym(">="), sym("stk"), 2]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("need"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("stk"), -4],
                                    sym("hw_done"),
                                    vec![sym("*"), sym("hw_done"), sym("stk")]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("u<"), vec![sym("-"), sym("slen"), sym("ok")], sym("need")],
                            vec![sym("set!"), sym("hw_done"), vec![sym("and"), vec![sym("-"), sym("cnt"), 1], -16]]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("and"),
                        vec![sym("=="), sym("dw"), sym("skw")],
                        vec![sym(">"), sym("cnt"), 0],
                        vec![sym("or"), vec![sym("!="), sym("stk"), 1], vec![sym("!="), sym("doff"), sym("ok")]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("if"),
                            vec![sym("u<"), sym("doff"), sym("ok")],
                            vec![sym("u<"), vec![sym("-"), sym("ok"), sym("doff")], sym("cnt")],
                            vec![sym("u<"), vec![sym("-"), sym("doff"), sym("ok")], sym("req")]
                        ],
                        vec![sym("set!"), sym("ov"), 1]
                    ]
                ]
            ],
            vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
        ],
        vec![sym("if"), vec![sym("=="), sym("cnt"), 0], vec![sym("ret"), sym("dst")]],
        vec![
            sym("if"),
            vec![sym("=="), sym("sb"), 2],
            vec![
                sym("call-void"),
                "rt_w1d_sb_charge",
                vec![sym("+"), 1, vec![sym("shr"), vec![sym("*"), sym("nl"), sym("cnt")], 6]]
            ]
        ],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("in_p"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("affine"), 0],
                            vec![sym("!="), sym("sb"), 2],
                            vec![sym("=="), sym("ov"), 0],
                            vec![sym("=="), vec![sym("call"), "rt_w1d_vec_writable", vec![sym("-"), sym("dw"), 5]], 1]
                        ],
                        1,
                        0
                    ]
                ],
                vec![
                    sym("out"),
                    sym("val"),
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("in_p"), 0],
                        sym("dst"),
                        vec![sym("call"), "rt_w1f_clone_u8v", sym("dst"), sym("dlen"), sym("sb")]
                    ]
                ],
                vec![
                    sym("dp"),
                    sym("i64"),
                    vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 11], sym("doff")]
                ],
                vec![sym("o2"), sym("i64"), vec![sym("+"), vec![sym("val->i64"), sym("offs")], 11]],
                vec![sym("p2"), sym("i64"), vec![sym("+"), vec![sym("val->i64"), sym("spec")], 11]],
                vec![sym("ptrs"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 32]]],
                vec![sym("done"), sym("i64"), 0]
            ],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), sym("ptrs")],
                0,
                vec![
                    sym("+"),
                    vec![sym("+"), vec![sym("val->i64"), sym("s0")], 11],
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("o2")], 0]
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), sym("ptrs")],
                8,
                vec![
                    sym("+"),
                    vec![sym("+"), vec![sym("val->i64"), sym("s1")], 11],
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("o2")], 8]
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), sym("ptrs")],
                16,
                vec![
                    sym("+"),
                    vec![sym("+"), vec![sym("val->i64"), sym("s2")], 11],
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("o2")], 16]
                ]
            ],
            vec![
                sym("store"),
                sym("i64"),
                vec![sym("i64->ptr"), sym("ptrs")],
                24,
                vec![
                    sym("+"),
                    vec![sym("+"), vec![sym("val->i64"), sym("s3")], 11],
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("o2")], 24]
                ]
            ],
            vec![
                sym("impl"),
                vec![
                    sym("wasm32"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym(">="), sym("hw_done"), 16],
                            vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 1], 0]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("done"), sym("hw_done")],
                            vec![sym("call"), "rt_r4_macc_u8_hw", sym("dp"), sym("ptrs"), sym("p2"), sym("done"), 1]
                        ]
                    ]
                ],
                vec![sym("windows"), vec![sym("progn")]],
                vec![
                    sym("aarch64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym(">="), sym("hw_done"), 16],
                            vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0]
                        ],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("done"), sym("hw_done")],
                            vec![sym("call"), "rt_r4_macc_u8_hw", sym("dp"), sym("ptrs"), sym("p2"), sym("done"), 1]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("hw_done"), 16],
                        vec![
                            sym("let"),
                            vec![vec![sym("fl"), sym("i64"), vec![sym("call"), "rt_w1f_media_hw_flags"]]],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("and"), sym("fl"), 4], 0],
                                vec![
                                    sym("progn"),
                                    vec![sym("set!"), sym("done"), sym("hw_done")],
                                    vec![sym("call"), "rt_r4_macc_u8_hw", sym("dp"), sym("ptrs"), sym("p2"), sym("done"), 2]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), vec![sym("and"), sym("fl"), 8], 0],
                                        vec![sym("=="), sym("wide"), 0]
                                    ],
                                    vec![
                                        sym("progn"),
                                        vec![sym("set!"), sym("done"), sym("hw_done")],
                                        vec![sym("call"), "rt_r4_macc_u8_hw", sym("dp"), sym("ptrs"), sym("p2"), sym("done"), 1]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("<"), sym("done"), sym("cnt")],
                vec![
                    sym("call-void"),
                    "rt_w1f_u8_macc_sw",
                    sym("dp"),
                    sym("ptrs"),
                    sym("p2"),
                    sym("done"),
                    vec![sym("-"), sym("cnt"), sym("done")]
                ]
            ],
            vec![sym("ret"), sym("out")]
        ]
    ]]]], vec![
        sym("routine"),
        "rt_w1f_resample_h_sw",
        vec![
            vec![sym("dp"), sym("i64")],
            vec![sym("sp"), sym("i64")],
            vec![sym("tidx"), sym("i64")],
            vec![sym("tw"), sym("i64")],
            vec![sym("toff"), sym("i64")],
            vec![sym("pp"), sym("i64")]
        ],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let*"),
            vec![
                vec![sym("ocnt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 0]],
                vec![sym("ch"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 8]],
                vec![sym("mode"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 16]],
                vec![sym("rbias"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 24]],
                vec![sym("sdiv"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 32]],
                vec![sym("d"), sym("i64"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("d"), sym("ocnt")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("t0"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("toff")], vec![sym("shl"), sym("d"), 3]]
                        ],
                        vec![
                            sym("t1"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("toff")],
                                vec![sym("shl"), vec![sym("+"), sym("d"), 1], 3]
                            ]
                        ],
                        vec![sym("c"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), sym("c"), sym("ch")],
                        vec![
                            sym("let"),
                            vec![vec![sym("sum"), sym("i64"), 0], vec![true, sym("i64"), sym("t0")]],
                            vec![
                                sym("while"),
                                vec![sym("<"), true, sym("t1")],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("ti"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tidx")], vec![sym("shl"), true, 3]]
                                        ],
                                        vec![
                                            sym("w"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tw")], vec![sym("shl"), true, 3]]
                                        ],
                                        vec![
                                            sym("px"),
                                            sym("i64"),
                                            vec![
                                                sym("zext"),
                                                sym("i64"),
                                                vec![
                                                    sym("load"),
                                                    sym("i8"),
                                                    vec![sym("i64->ptr"), sym("sp")],
                                                    vec![sym("+"), vec![sym("*"), sym("ti"), sym("ch")], sym("c")]
                                                ]
                                            ]
                                        ]
                                    ],
                                    vec![sym("set!"), sym("sum"), vec![sym("+"), sym("sum"), vec![sym("*"), sym("w"), sym("px")]]]
                                ],
                                vec![sym("set!"), true, vec![sym("+"), true, 1]]
                            ],
                            vec![
                                sym("let*"),
                                vec![
                                    vec![
                                        sym("res"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("=="), sym("mode"), 0],
                                            vec![sym("sar"), vec![sym("+"), sym("sum"), sym("rbias")], sym("sdiv")],
                                            vec![sym("udiv"), vec![sym("+"), vec![sym("shl"), sym("sum"), 8], sym("rbias")], sym("sdiv")]
                                        ]
                                    ],
                                    vec![
                                        sym("cl"),
                                        sym("i64"),
                                        vec![
                                            sym("if"),
                                            vec![sym("<"), sym("res"), -2147483648],
                                            -2147483648,
                                            vec![sym("if"), vec![sym(">"), sym("res"), 2147483647], 2147483647, sym("res")]
                                        ]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i32"),
                                    vec![sym("i64->ptr"), sym("dp")],
                                    vec![sym("shl"), vec![sym("+"), vec![sym("*"), sym("d"), sym("ch")], sym("c")], 2],
                                    vec![sym("trunc"), sym("i32"), sym("cl")]
                                ]
                            ]
                        ],
                        vec![sym("set!"), sym("c"), vec![sym("+"), sym("c"), 1]]
                    ]
                ],
                vec![sym("set!"), sym("d"), vec![sym("+"), sym("d"), 1]]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1f_resample_h_chk",
        vec![
            vec![sym("ocnt"), sym("i64")],
            vec![sym("mode"), sym("i64")],
            vec![sym("max_px"), sym("i64")],
            vec![sym("tidx"), sym("i64")],
            vec![sym("tw"), sym("i64")],
            vec![sym("toff"), sym("i64")],
            vec![sym("min_t"), sym("i64")],
            vec![sym("sb"), sym("i64")]
        ],
        sym("->"),
        vec![sym("i64")],
        vec![
            sym("if"),
            vec![sym("=="), sym("sb"), 2],
            vec![
                sym("call-void"),
                "rt_w1d_sb_charge",
                vec![sym("+"), 1, vec![sym("shr"), vec![sym("+"), sym("ocnt"), 1], 6]]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("prev"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("toff")], 0]],
                vec![sym("tot"), sym("i64"), 0],
                vec![sym("d"), sym("i64"), 0]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("prev"), 0], vec![sym("u>"), sym("prev"), sym("min_t")]],
                vec![sym("ret"), -1]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("d"), sym("ocnt")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("nxt"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("toff")],
                                vec![sym("shl"), vec![sym("+"), sym("d"), 1], 3]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("nxt"), sym("prev")],
                            vec![sym("u>"), sym("nxt"), sym("min_t")],
                            vec![sym("u>"), vec![sym("-"), sym("nxt"), sym("prev")], 65536]
                        ],
                        vec![sym("ret"), -1]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("nt"), sym("i64"), vec![sym("-"), sym("nxt"), sym("prev")]]],
                        vec![
                            sym("if"),
                            vec![sym("u>"), vec![sym("-"), 4611686018427387903, sym("tot")], sym("nt")],
                            vec![sym("set!"), sym("tot"), vec![sym("+"), sym("tot"), sym("nt")]],
                            vec![sym("set!"), sym("tot"), 4611686018427387903]
                        ]
                    ],
                    vec![sym("set!"), sym("prev"), sym("nxt")]
                ],
                vec![sym("set!"), sym("d"), vec![sym("+"), sym("d"), 1]]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("sb"), 2],
                vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("tot"), 6]]]
            ],
            vec![sym("set!"), sym("d"), 0],
            vec![
                sym("while"),
                vec![sym("<"), sym("d"), sym("ocnt")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            true,
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("toff")], vec![sym("shl"), sym("d"), 3]]
                        ],
                        vec![
                            sym("t1"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("toff")],
                                vec![sym("shl"), vec![sym("+"), sym("d"), 1], 3]
                            ]
                        ],
                        vec![sym("saw"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), true, sym("t1")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("ti"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tidx")], vec![sym("shl"), true, 3]]
                                ],
                                vec![
                                    sym("w"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tw")], vec![sym("shl"), true, 3]]
                                ],
                                vec![
                                    sym("aw"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym("<"), sym("w"), 0], vec![sym("-"), 0, sym("w")], sym("w")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("or"),
                                    vec![sym("<"), sym("ti"), 0],
                                    vec![sym("u>="), sym("ti"), sym("max_px")],
                                    vec![sym("u>"), sym("aw"), 1048576],
                                    vec![sym("and"), vec![sym("=="), sym("mode"), 1], vec![sym("<"), sym("w"), 0]]
                                ],
                                vec![sym("ret"), -1]
                            ],
                            vec![sym("set!"), sym("saw"), vec![sym("+"), sym("saw"), sym("aw")]],
                            vec![sym("if"), vec![sym("u>"), sym("saw"), 1073741824], vec![sym("ret"), -1]]
                        ],
                        vec![sym("set!"), true, vec![sym("+"), true, 1]]
                    ]
                ],
                vec![sym("set!"), sym("d"), vec![sym("+"), sym("d"), 1]]
            ],
            vec![sym("ret"), sym("tot")]
        ]
    ]]
}

/// Horizontal resampler entry and vertical 16-bit resampler scalar/check helpers.
// local
fn xa_air_rt_w1f_resample_h_v16_1() -> Val {
    vec![vec![sym("routine"), "rt_w1f_resample_h", vec![
        vec![sym("dst16"), sym("val")],
        vec![sym("doff_v"), sym("val")],
        vec![sym("src"), sym("val")],
        vec![sym("soff_v"), sym("val")],
        vec![sym("tidx"), sym("val")],
        vec![sym("tw"), sym("val")],
        vec![sym("toff"), sym("val")],
        vec![sym("params"), sym("val")],
        vec![sym("affine"), sym("i64")]
    ], sym("->"), vec![sym("val")], vec![sym("let"), vec![
        vec![sym("dw"), sym("i64"), vec![sym("val->i64"), sym("dst16")]],
        vec![sym("sw"), sym("i64"), vec![sym("val->i64"), sym("src")]],
        vec![sym("iw"), sym("i64"), vec![sym("val->i64"), sym("tidx")]],
        vec![sym("ww"), sym("i64"), vec![sym("val->i64"), sym("tw")]],
        vec![sym("ow"), sym("i64"), vec![sym("val->i64"), sym("toff")]],
        vec![sym("pw"), sym("i64"), vec![sym("val->i64"), sym("params")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("dw"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], -5], 248],
                184
            ]
        ],
        vec![sym("tailcall"), "rt_err_type_val"]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("sw"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sw")], -5], 248],
                248
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("sw")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("iw"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("iw")], -5], 248],
                136
            ],
            vec![sym("!="), vec![sym("and"), sym("ww"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ww")], -5], 248],
                136
            ],
            vec![sym("!="), vec![sym("and"), sym("ow"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ow")], -5], 248],
                136
            ],
            vec![sym("!="), vec![sym("and"), sym("pw"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pw")], -5], 248],
                136
            ]
        ],
        vec![sym("tailcall"), "rt_err_type_val"]
    ], vec![
        sym("if"),
        vec![
            sym("!="),
            vec![
                sym("and"),
                vec![sym("or"), vec![sym("val->i64"), sym("doff_v")], vec![sym("val->i64"), sym("soff_v")]],
                7
            ],
            0
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![
        sym("if"),
        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pw")], 3], 5],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![
        sym("let*"),
        vec![
            vec![sym("doff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("doff_v")], 3]],
            vec![sym("soff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("soff_v")], 3]],
            vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], 3]],
            vec![sym("slen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("sw")], 3]],
            vec![sym("pp"), sym("i64"), vec![sym("+"), sym("pw"), 11]],
            vec![sym("ocnt"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 0]],
            vec![sym("ch"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 8]],
            vec![sym("mode"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 16]],
            vec![sym("rbias"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 24]],
            vec![sym("sdiv"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 32]],
            vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]
        ],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("<"), sym("ch"), 1],
                vec![sym(">"), sym("ch"), 4],
                vec![sym("<"), sym("ocnt"), 0],
                vec![sym("<"), sym("mode"), 0],
                vec![sym(">"), sym("mode"), 1],
                vec![sym("u>"), sym("soff"), sym("slen")],
                vec![sym("u>"), sym("doff"), sym("dlen")],
                vec![sym("u>"), sym("ocnt"), vec![sym("udiv"), vec![sym("-"), sym("dlen"), sym("doff")], sym("ch")]],
                vec![sym("<"), sym("rbias"), -536870912],
                vec![sym(">"), sym("rbias"), 536870912],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("mode"), 0],
                    vec![sym("or"), vec![sym("<"), sym("sdiv"), 0], vec![sym(">"), sym("sdiv"), 30]],
                    vec![sym("or"), vec![sym("<"), sym("sdiv"), 1], vec![sym("<"), sym("rbias"), 0]]
                ],
                vec![sym("u>="), sym("ocnt"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ow")], 3]]
            ],
            vec![sym("tailcall"), "rt_prim_oob_val"]
        ],
        vec![
            sym("let*"),
            vec![
                vec![sym("il"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("iw")], 3]],
                vec![sym("wl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ww")], 3]],
                vec![
                    sym("min_t"),
                    sym("i64"),
                    vec![sym("if"), vec![sym("<"), sym("il"), sym("wl")], sym("il"), sym("wl")]
                ],
                vec![
                    sym("tot"),
                    sym("i64"),
                    vec![
                        sym("call"),
                        "rt_w1f_resample_h_chk",
                        sym("ocnt"),
                        sym("mode"),
                        vec![sym("udiv"), vec![sym("-"), sym("slen"), sym("soff")], sym("ch")],
                        vec![sym("+"), sym("iw"), 11],
                        vec![sym("+"), sym("ww"), 11],
                        vec![sym("+"), sym("ow"), 11],
                        sym("min_t"),
                        sym("sb")
                    ]
                ]
            ],
            vec![sym("if"), vec![sym("<"), sym("tot"), 0], vec![sym("tailcall"), "rt_prim_oob_val"]],
            vec![sym("if"), vec![sym("=="), sym("ocnt"), 0], vec![sym("ret"), sym("dst16")]],
            vec![
                sym("if"),
                vec![sym("=="), sym("sb"), 2],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("m"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("u>"), sym("tot"), sym("ocnt")], sym("tot"), sym("ocnt")]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("m"), vec![sym("udiv"), 72057594037927935, sym("ch")]],
                        vec![sym("call-void"), "rt_w1d_sb_charge", 72057594037927935],
                        vec![
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            vec![sym("+"), 1, vec![sym("shr"), vec![sym("*"), sym("ch"), sym("m")], 6]]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("in_p"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("!="), sym("affine"), 0],
                                vec![sym("!="), sym("sb"), 2],
                                vec![
                                    sym("=="),
                                    vec![sym("call"), "rt_w1d_vec_writable", vec![sym("-"), vec![sym("val->i64"), sym("dst16")], 5]],
                                    1
                                ]
                            ],
                            1,
                            0
                        ]
                    ],
                    vec![
                        sym("out"),
                        sym("val"),
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("in_p"), 0],
                            sym("dst16"),
                            vec![sym("call"), "rt_w1f_clone_i32v", sym("dst16"), sym("dlen"), sym("sb")]
                        ]
                    ],
                    vec![
                        sym("dp"),
                        sym("i64"),
                        vec![
                            sym("+"),
                            vec![sym("+"), vec![sym("val->i64"), sym("out")], 11],
                            vec![sym("shl"), sym("doff"), 2]
                        ]
                    ],
                    vec![
                        sym("sp"),
                        sym("i64"),
                        vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("src")], 11], sym("soff")]
                    ],
                    vec![sym("ip2"), sym("i64"), vec![sym("+"), vec![sym("val->i64"), sym("tidx")], 11]],
                    vec![sym("wp2"), sym("i64"), vec![sym("+"), vec![sym("val->i64"), sym("tw")], 11]],
                    vec![sym("op2"), sym("i64"), vec![sym("+"), vec![sym("val->i64"), sym("toff")], 11]],
                    vec![sym("pp2"), sym("i64"), vec![sym("+"), vec![sym("val->i64"), sym("params")], 11]],
                    vec![sym("ran_hw"), sym("i64"), 0]
                ],
                vec![
                    sym("impl"),
                    vec![
                        sym("wasm32"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("ch"), 4],
                                vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 1], 0]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("call"),
                                    "rt_r4_resample_h_hw",
                                    sym("dp"),
                                    sym("sp"),
                                    sym("ip2"),
                                    sym("wp2"),
                                    sym("op2"),
                                    sym("pp2")
                                ],
                                vec![sym("set!"), sym("ran_hw"), 1]
                            ]
                        ]
                    ],
                    vec![sym("windows"), vec![sym("progn")]],
                    vec![
                        sym("portable"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("ch"), 4],
                                vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0]
                            ],
                            vec![
                                sym("progn"),
                                vec![
                                    sym("call"),
                                    "rt_r4_resample_h_hw",
                                    sym("dp"),
                                    sym("sp"),
                                    sym("ip2"),
                                    sym("wp2"),
                                    sym("op2"),
                                    sym("pp2")
                                ],
                                vec![sym("set!"), sym("ran_hw"), 1]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("ran_hw"), 0],
                    vec![
                        sym("call-void"),
                        "rt_w1f_resample_h_sw",
                        sym("dp"),
                        sym("sp"),
                        sym("ip2"),
                        sym("wp2"),
                        sym("op2"),
                        sym("pp2")
                    ]
                ],
                vec![sym("ret"), sym("out")]
            ]
        ]
    ]]], vec![
        sym("routine"),
        "rt_w1f_resample_v16_sw",
        vec![
            vec![sym("dp"), sym("i64")],
            vec![sym("hp"), sym("i64")],
            vec![sym("hstr"), sym("i64")],
            vec![sym("tidx"), sym("i64")],
            vec![sym("tw"), sym("i64")],
            vec![sym("desc"), sym("i64")]
        ],
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("let*"),
            vec![
                vec![sym("k0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 0]],
                vec![sym("re"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 8]],
                vec![sym("t0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 16]],
                vec![sym("t1"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 24]],
                vec![sym("sy0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 32]],
                vec![sym("mode"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 40]],
                vec![
                    sym("rbias"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 48]
                ],
                vec![sym("sdiv"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 56]],
                vec![sym("k"), sym("i64"), sym("k0")]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("k"), sym("re")],
                vec![
                    sym("let"),
                    vec![vec![sym("sum"), sym("i64"), 0], vec![true, sym("i64"), sym("t0")]],
                    vec![
                        sym("while"),
                        vec![sym("<"), true, sym("t1")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("ty"),
                                    sym("i64"),
                                    vec![
                                        sym("-"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tidx")], vec![sym("shl"), true, 3]],
                                        sym("sy0")
                                    ]
                                ],
                                vec![
                                    sym("w"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tw")], vec![sym("shl"), true, 3]]
                                ],
                                vec![
                                    sym("hv"),
                                    sym("i64"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![
                                            sym("load"),
                                            sym("i32"),
                                            vec![sym("i64->ptr"), sym("hp")],
                                            vec![sym("shl"), vec![sym("+"), vec![sym("*"), sym("ty"), sym("hstr")], sym("k")], 2]
                                        ]
                                    ]
                                ]
                            ],
                            vec![sym("set!"), sym("sum"), vec![sym("+"), sym("sum"), vec![sym("*"), sym("w"), sym("hv")]]]
                        ],
                        vec![sym("set!"), true, vec![sym("+"), true, 1]]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("num"), sym("i64"), vec![sym("+"), sym("sum"), sym("rbias")]],
                            vec![
                                sym("v"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("=="), sym("mode"), 0],
                                    vec![sym("sar"), sym("num"), sym("sdiv")],
                                    vec![sym("if"), vec![sym("<="), sym("num"), 0], 0, vec![sym("udiv"), sym("num"), sym("sdiv")]]
                                ]
                            ],
                            vec![
                                sym("cl"),
                                sym("i64"),
                                vec![
                                    sym("if"),
                                    vec![sym("<"), sym("v"), 0],
                                    0,
                                    vec![sym("if"), vec![sym(">"), sym("v"), 255], 255, sym("v")]
                                ]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i8"),
                            vec![sym("i64->ptr"), sym("dp")],
                            sym("k"),
                            vec![sym("trunc"), sym("i8"), sym("cl")]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("k"), vec![sym("+"), sym("k"), 1]]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_w1f_resample_v16_chk",
        vec![
            vec![sym("dh"), sym("i64")],
            vec![sym("dw_pos"), sym("i64")],
            vec![sym("sy0"), sym("i64")],
            vec![sym("y0"), sym("i64")],
            vec![sym("h_rows"), sym("i64")],
            vec![sym("tidx"), sym("i64")],
            vec![sym("tw"), sym("i64")],
            vec![sym("toff"), sym("i64")],
            vec![sym("min_t"), sym("i64")],
            vec![sym("sb"), sym("i64")]
        ],
        sym("->"),
        vec![sym("i64")],
        vec![
            sym("if"),
            vec![sym("=="), sym("sb"), 2],
            vec![
                sym("call-void"),
                "rt_w1d_sb_charge",
                vec![sym("+"), 1, vec![sym("shr"), vec![sym("+"), sym("dh"), 1], 6]]
            ]
        ],
        vec![
            sym("let"),
            vec![
                vec![
                    sym("prev"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("toff")], vec![sym("shl"), sym("y0"), 3]]
                ],
                vec![sym("tot"), sym("i64"), 0],
                vec![sym("r"), sym("i64"), 0]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("prev"), 0], vec![sym("u>"), sym("prev"), sym("min_t")]],
                vec![sym("ret"), -1]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("r"), sym("dh")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("nxt"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("toff")],
                                vec![sym("shl"), vec![sym("+"), vec![sym("+"), sym("y0"), sym("r")], 1], 3]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("<"), sym("nxt"), sym("prev")],
                            vec![sym("u>"), sym("nxt"), sym("min_t")],
                            vec![sym("u>"), vec![sym("-"), sym("nxt"), sym("prev")], 65536]
                        ],
                        vec![sym("ret"), -1]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("nt"), sym("i64"), vec![sym("-"), sym("nxt"), sym("prev")]]],
                        vec![
                            sym("if"),
                            vec![sym("u>"), vec![sym("-"), 4611686018427387903, sym("tot")], sym("nt")],
                            vec![sym("set!"), sym("tot"), vec![sym("+"), sym("tot"), sym("nt")]],
                            vec![sym("set!"), sym("tot"), 4611686018427387903]
                        ]
                    ],
                    vec![sym("set!"), sym("prev"), sym("nxt")]
                ],
                vec![sym("set!"), sym("r"), vec![sym("+"), sym("r"), 1]]
            ],
            vec![
                sym("if"),
                vec![sym("=="), sym("sb"), 2],
                vec![sym("call-void"), "rt_w1d_sb_charge", vec![sym("+"), 1, vec![sym("shr"), sym("tot"), 6]]]
            ],
            vec![sym("set!"), sym("r"), 0],
            vec![
                sym("while"),
                vec![sym("<"), sym("r"), sym("dh")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            true,
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("toff")],
                                vec![sym("shl"), vec![sym("+"), sym("y0"), sym("r")], 3]
                            ]
                        ],
                        vec![
                            sym("t1"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("toff")],
                                vec![sym("shl"), vec![sym("+"), vec![sym("+"), sym("y0"), sym("r")], 1], 3]
                            ]
                        ],
                        vec![sym("saw"), sym("i64"), 0]
                    ],
                    vec![
                        sym("while"),
                        vec![sym("<"), true, sym("t1")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("ti"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tidx")], vec![sym("shl"), true, 3]]
                                ],
                                vec![
                                    sym("w"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("tw")], vec![sym("shl"), true, 3]]
                                ],
                                vec![
                                    sym("aw"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym("<"), sym("w"), 0], vec![sym("-"), 0, sym("w")], sym("w")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("dw_pos"), 0],
                                    vec![
                                        sym("or"),
                                        vec![sym("<"), sym("ti"), sym("sy0")],
                                        vec![sym("u>="), vec![sym("-"), sym("ti"), sym("sy0")], sym("h_rows")]
                                    ]
                                ],
                                vec![sym("ret"), -1]
                            ],
                            vec![sym("if"), vec![sym("u>"), sym("aw"), 1048576], vec![sym("ret"), -1]],
                            vec![sym("set!"), sym("saw"), vec![sym("+"), sym("saw"), sym("aw")]],
                            vec![sym("if"), vec![sym("u>"), sym("saw"), 1073741824], vec![sym("ret"), -1]]
                        ],
                        vec![sym("set!"), true, vec![sym("+"), true, 1]]
                    ]
                ],
                vec![sym("set!"), sym("r"), vec![sym("+"), sym("r"), 1]]
            ],
            vec![sym("ret"), sym("tot")]
        ]
    ]]
}

/// Vertical 16-bit resampler entry routine.
// local
fn xa_air_rt_w1f_resample_v16_routines() -> Val {
    vec![vec![sym("routine"), "rt_w1f_resample_v16", vec![
        vec![sym("dst"), sym("val")],
        vec![sym("doff_v"), sym("val")],
        vec![sym("hbuf"), sym("val")],
        vec![sym("hstr_v"), sym("val")],
        vec![sym("tidx"), sym("val")],
        vec![sym("tw"), sym("val")],
        vec![sym("toff"), sym("val")],
        vec![sym("params"), sym("val")],
        vec![sym("affine"), sym("i64")]
    ], sym("->"), vec![sym("val")], vec![sym("let"), vec![
        vec![sym("dw"), sym("i64"), vec![sym("val->i64"), sym("dst")]],
        vec![sym("hw"), sym("i64"), vec![sym("val->i64"), sym("hbuf")]],
        vec![sym("iw"), sym("i64"), vec![sym("val->i64"), sym("tidx")]],
        vec![sym("ww"), sym("i64"), vec![sym("val->i64"), sym("tw")]],
        vec![sym("ow"), sym("i64"), vec![sym("val->i64"), sym("toff")]],
        vec![sym("pw"), sym("i64"), vec![sym("val->i64"), sym("params")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("dw"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], -5], 248],
                248
            ]
        ],
        vec![sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("hw"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hw")], -5], 248],
                184
            ]
        ],
        vec![sym("tailcall"), "rt_err_type_val"]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("!="), vec![sym("and"), sym("iw"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("iw")], -5], 248],
                136
            ],
            vec![sym("!="), vec![sym("and"), sym("ww"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ww")], -5], 248],
                136
            ],
            vec![sym("!="), vec![sym("and"), sym("ow"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ow")], -5], 248],
                136
            ],
            vec![sym("!="), vec![sym("and"), sym("pw"), 7], 5],
            vec![
                sym("!="),
                vec![sym("and"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pw")], -5], 248],
                136
            ]
        ],
        vec![sym("tailcall"), "rt_err_type_val"]
    ], vec![
        sym("if"),
        vec![
            sym("!="),
            vec![
                sym("and"),
                vec![sym("or"), vec![sym("val->i64"), sym("doff_v")], vec![sym("val->i64"), sym("hstr_v")]],
                7
            ],
            0
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![
        sym("if"),
        vec![sym("!="), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pw")], 3], 9],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("let*"), vec![
        vec![sym("doff"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("doff_v")], 3]],
        vec![sym("hstr"), sym("i64"), vec![sym("sar"), vec![sym("val->i64"), sym("hstr_v")], 3]],
        vec![sym("dlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("dw")], 3]],
        vec![sym("hlen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("hw")], 3]],
        vec![sym("olen"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ow")], 3]],
        vec![sym("pp"), sym("i64"), vec![sym("+"), sym("pw"), 11]],
        vec![sym("dst_w"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 0]],
        vec![sym("dst_h"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 8]],
        vec![sym("ch"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 16]],
        vec![sym("sy0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 24]],
        vec![sym("y0"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 32]],
        vec![sym("dstr"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 40]],
        vec![sym("mode"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 48]],
        vec![sym("rbias"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 56]],
        vec![sym("sdiv"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("pp")], 64]],
        vec![sym("sb"), sym("i64"), vec![sym("tc-load"), sym("sandbox")]]
    ], vec![
        sym("if"),
        vec![
            sym("or"),
            vec![sym("<"), sym("ch"), 1],
            vec![sym(">"), sym("ch"), 4],
            vec![sym("<"), sym("dst_w"), 0],
            vec![sym("<"), sym("dst_h"), 0],
            vec![sym("<"), sym("sy0"), 0],
            vec![sym("<"), sym("y0"), 0],
            vec![sym("<"), sym("mode"), 0],
            vec![sym(">"), sym("mode"), 1],
            vec![sym("u>"), sym("doff"), sym("dlen")],
            vec![sym("<"), sym("rbias"), -536870912],
            vec![sym(">"), sym("rbias"), 536870912],
            vec![
                sym("if"),
                vec![sym("=="), sym("mode"), 0],
                vec![sym("or"), vec![sym("<"), sym("sdiv"), 0], vec![sym(">"), sym("sdiv"), 30]],
                vec![sym("<"), sym("sdiv"), 1]
            ],
            vec![
                sym("and"),
                vec![sym(">"), sym("dst_w"), 0],
                vec![sym("u>"), sym("dst_w"), vec![sym("udiv"), 268435456, sym("ch")]]
            ],
            vec![sym("u>="), sym("y0"), sym("olen")],
            vec![sym("u>"), sym("dst_h"), vec![sym("-"), vec![sym("-"), sym("olen"), 1], sym("y0")]]
        ],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![sym("let"), vec![vec![sym("re"), sym("i64"), vec![sym("*"), sym("dst_w"), sym("ch")]]], vec![
        sym("if"),
        vec![sym("or"), vec![sym("<"), sym("hstr"), sym("re")], vec![sym("<"), sym("dstr"), sym("re")]],
        vec![sym("tailcall"), "rt_prim_oob_val"]
    ], vec![
        sym("if"),
        vec![sym("and"), vec![sym(">"), sym("dst_h"), 0], vec![sym(">"), sym("dst_w"), 0]],
        vec![
            sym("if"),
            vec![
                sym("or"),
                vec![sym("u>"), sym("re"), vec![sym("-"), sym("dlen"), sym("doff")]],
                vec![
                    sym("u>"),
                    vec![sym("-"), sym("dst_h"), 1],
                    vec![sym("udiv"), vec![sym("-"), vec![sym("-"), sym("dlen"), sym("doff")], sym("re")], sym("dstr")]
                ]
            ],
            vec![sym("tailcall"), "rt_prim_oob_val"]
        ]
    ], vec![
        sym("let*"),
        vec![
            vec![
                sym("h_rows"),
                sym("i64"),
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("dst_w"), 0], vec![sym("u<"), sym("hlen"), sym("re")]],
                    0,
                    vec![
                        sym("+"),
                        1,
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("hstr"), 0],
                            0,
                            vec![sym("udiv"), vec![sym("-"), sym("hlen"), sym("re")], sym("hstr")]
                        ]
                    ]
                ]
            ],
            vec![sym("il"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("iw")], 3]],
            vec![sym("wl"), sym("i64"), vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), sym("ww")], 3]],
            vec![
                sym("min_t"),
                sym("i64"),
                vec![sym("if"), vec![sym("<"), sym("il"), sym("wl")], sym("il"), sym("wl")]
            ],
            vec![
                sym("tot"),
                sym("i64"),
                vec![
                    sym("call"),
                    "rt_w1f_resample_v16_chk",
                    sym("dst_h"),
                    vec![sym("if"), vec![sym(">"), sym("dst_w"), 0], 1, 0],
                    sym("sy0"),
                    sym("y0"),
                    sym("h_rows"),
                    vec![sym("+"), sym("iw"), 11],
                    vec![sym("+"), sym("ww"), 11],
                    vec![sym("+"), sym("ow"), 11],
                    sym("min_t"),
                    sym("sb")
                ]
            ]
        ],
        vec![sym("if"), vec![sym("<"), sym("tot"), 0], vec![sym("tailcall"), "rt_prim_oob_val"]],
        vec![
            sym("if"),
            vec![sym("or"), vec![sym("=="), sym("dst_h"), 0], vec![sym("=="), sym("dst_w"), 0]],
            vec![sym("ret"), sym("dst")]
        ],
        vec![
            sym("if"),
            vec![sym("=="), sym("sb"), 2],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("m"),
                        sym("i64"),
                        vec![sym("if"), vec![sym("u>"), sym("tot"), sym("dst_h")], sym("tot"), sym("dst_h")]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("u>"), sym("m"), vec![sym("udiv"), 72057594037927935, sym("re")]],
                    vec![sym("call-void"), "rt_w1d_sb_charge", 72057594037927935],
                    vec![
                        sym("call-void"),
                        "rt_w1d_sb_charge",
                        vec![sym("+"), 1, vec![sym("shr"), vec![sym("*"), sym("re"), sym("m")], 6]]
                    ]
                ]
            ]
        ],
        vec![
            sym("let*"),
            vec![
                vec![
                    sym("in_p"),
                    sym("i64"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("!="), sym("affine"), 0],
                            vec![sym("!="), sym("sb"), 2],
                            vec![
                                sym("=="),
                                vec![sym("call"), "rt_w1d_vec_writable", vec![sym("-"), vec![sym("val->i64"), sym("dst")], 5]],
                                1
                            ]
                        ],
                        1,
                        0
                    ]
                ],
                vec![
                    sym("out"),
                    sym("val"),
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("in_p"), 0],
                        sym("dst"),
                        vec![sym("call"), "rt_w1f_clone_u8v", sym("dst"), sym("dlen"), sym("sb")]
                    ]
                ],
                vec![
                    sym("dp"),
                    sym("i64"),
                    vec![sym("+"), vec![sym("+"), vec![sym("val->i64"), sym("out")], 11], sym("doff")]
                ],
                vec![sym("hp"), sym("i64"), vec![sym("+"), vec![sym("val->i64"), sym("hbuf")], 11]],
                vec![sym("ip2"), sym("i64"), vec![sym("+"), vec![sym("val->i64"), sym("tidx")], 11]],
                vec![sym("wp2"), sym("i64"), vec![sym("+"), vec![sym("val->i64"), sym("tw")], 11]],
                vec![sym("op2"), sym("i64"), vec![sym("+"), vec![sym("val->i64"), sym("toff")], 11]],
                vec![sym("desc"), sym("i64"), vec![sym("ptr->i64"), vec![sym("alloca"), 64]]],
                vec![sym("use_hw"), sym("i64"), 0],
                vec![sym("r"), sym("i64"), 0]
            ],
            vec![
                sym("impl"),
                vec![
                    sym("wasm32"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym(">="), sym("re"), 4],
                            vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 1], 0]
                        ],
                        vec![sym("set!"), sym("use_hw"), 1]
                    ]
                ],
                vec![sym("windows"), vec![sym("progn")]],
                vec![
                    sym("portable"),
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym(">="), sym("re"), 4],
                            vec![sym("!="), vec![sym("and"), vec![sym("call"), "rt_w1f_media_hw_flags"], 4], 0]
                        ],
                        vec![sym("set!"), sym("use_hw"), 1]
                    ]
                ]
            ],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 32, sym("sy0")],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 40, sym("mode")],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 48, sym("rbias")],
            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 56, sym("sdiv")],
            vec![
                sym("while"),
                vec![sym("<"), sym("r"), sym("dst_h")],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("t0"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("op2")],
                                vec![sym("shl"), vec![sym("+"), sym("y0"), sym("r")], 3]
                            ]
                        ],
                        vec![
                            sym("t1"),
                            sym("i64"),
                            vec![
                                sym("load"),
                                sym("i64"),
                                vec![sym("i64->ptr"), sym("op2")],
                                vec![sym("shl"), vec![sym("+"), vec![sym("+"), sym("y0"), sym("r")], 1], 3]
                            ]
                        ],
                        vec![sym("rdp"), sym("i64"), vec![sym("+"), sym("dp"), vec![sym("*"), sym("r"), sym("dstr")]]],
                        vec![sym("done"), sym("i64"), 0]
                    ],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 16, sym("t0")],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 24, sym("t1")],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("use_hw"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("set!"), sym("done"), vec![sym("and"), sym("re"), -4]],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 0, 0],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 8, sym("done")],
                            vec![
                                sym("call"),
                                "rt_r4_resample_v16_hw",
                                sym("rdp"),
                                sym("hp"),
                                sym("hstr"),
                                sym("ip2"),
                                sym("wp2"),
                                sym("desc")
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("done"), sym("re")],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 0, sym("done")],
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), sym("desc")], 8, sym("re")],
                            vec![
                                sym("call-void"),
                                "rt_w1f_resample_v16_sw",
                                sym("rdp"),
                                sym("hp"),
                                sym("hstr"),
                                sym("ip2"),
                                sym("wp2"),
                                sym("desc")
                            ]
                        ]
                    ]
                ],
                vec![sym("set!"), sym("r"), vec![sym("+"), sym("r"), 1]]
            ],
            vec![sym("ret"), sym("out")]
        ]
    ]]]]]]
}

/// Shared and affine FBIP entrypoints for all 8 R4 byte-lane builtins.
// local
fn xa_air_rt_w1f_r4_entries() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_b_u8_vec_byte_op",
            vec![
                vec![sym("op"), sym("val")],
                vec![sym("dst"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("a"), sym("val")],
                vec![sym("aoff"), sym("val")],
                vec![sym("b"), sym("val")],
                vec![sym("boff"), sym("val")],
                vec![sym("cnt"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_u8_byte_op",
                sym("op"),
                sym("dst"),
                sym("doff"),
                sym("a"),
                sym("aoff"),
                sym("b"),
                sym("boff"),
                sym("cnt"),
                0
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_u8_vec_byte_op",
            vec![
                vec![sym("op"), sym("val")],
                vec![sym("dst"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("a"), sym("val")],
                vec![sym("aoff"), sym("val")],
                vec![sym("b"), sym("val")],
                vec![sym("boff"), sym("val")],
                vec![sym("cnt"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_u8_byte_op",
                sym("op"),
                sym("dst"),
                sym("doff"),
                sym("a"),
                sym("aoff"),
                sym("b"),
                sym("boff"),
                sym("cnt"),
                1
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_lut256",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("soff"), sym("val")],
                vec![sym("lut"), sym("val")],
                vec![sym("cnt"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_u8_lut256",
                sym("dst"),
                sym("doff"),
                sym("src"),
                sym("soff"),
                sym("lut"),
                sym("cnt"),
                0
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_u8_vec_lut256",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("soff"), sym("val")],
                vec![sym("lut"), sym("val")],
                vec![sym("cnt"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_u8_lut256",
                sym("dst"),
                sym("doff"),
                sym("src"),
                sym("soff"),
                sym("lut"),
                sym("cnt"),
                1
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_swizzle4",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("soff"), sym("val")],
                vec![sym("perm"), sym("val")],
                vec![sym("cnt"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_u8_swizzle4",
                sym("dst"),
                sym("doff"),
                sym("src"),
                sym("soff"),
                sym("perm"),
                sym("cnt"),
                0
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_u8_vec_swizzle4",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("soff"), sym("val")],
                vec![sym("perm"), sym("val")],
                vec![sym("cnt"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_u8_swizzle4",
                sym("dst"),
                sym("doff"),
                sym("src"),
                sym("soff"),
                sym("perm"),
                sym("cnt"),
                1
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_deinterleave",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("dstr"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("soff"), sym("val")],
                vec![sym("ch"), sym("val")],
                vec![sym("cnt"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_u8_deinterleave",
                sym("dst"),
                sym("doff"),
                sym("dstr"),
                sym("src"),
                sym("soff"),
                sym("ch"),
                sym("cnt"),
                0
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_u8_vec_deinterleave",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("dstr"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("soff"), sym("val")],
                vec![sym("ch"), sym("val")],
                vec![sym("cnt"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_u8_deinterleave",
                sym("dst"),
                sym("doff"),
                sym("dstr"),
                sym("src"),
                sym("soff"),
                sym("ch"),
                sym("cnt"),
                1
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_interleave",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("soff"), sym("val")],
                vec![sym("sstr"), sym("val")],
                vec![sym("ch"), sym("val")],
                vec![sym("cnt"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_u8_interleave",
                sym("dst"),
                sym("doff"),
                sym("src"),
                sym("soff"),
                sym("sstr"),
                sym("ch"),
                sym("cnt"),
                0
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_u8_vec_interleave",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("soff"), sym("val")],
                vec![sym("sstr"), sym("val")],
                vec![sym("ch"), sym("val")],
                vec![sym("cnt"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_u8_interleave",
                sym("dst"),
                sym("doff"),
                sym("src"),
                sym("soff"),
                sym("sstr"),
                sym("ch"),
                sym("cnt"),
                1
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_macc_u8",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("s0"), sym("val")],
                vec![sym("s1"), sym("val")],
                vec![sym("s2"), sym("val")],
                vec![sym("s3"), sym("val")],
                vec![sym("offs"), sym("val")],
                vec![sym("spec"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_u8_macc",
                sym("dst"),
                sym("doff"),
                sym("s0"),
                sym("s1"),
                sym("s2"),
                sym("s3"),
                sym("offs"),
                sym("spec"),
                0
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_u8_vec_macc_u8",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("s0"), sym("val")],
                vec![sym("s1"), sym("val")],
                vec![sym("s2"), sym("val")],
                vec![sym("s3"), sym("val")],
                vec![sym("offs"), sym("val")],
                vec![sym("spec"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_u8_macc",
                sym("dst"),
                sym("doff"),
                sym("s0"),
                sym("s1"),
                sym("s2"),
                sym("s3"),
                sym("offs"),
                sym("spec"),
                1
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_resample_h",
            vec![
                vec![sym("dst16"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("soff"), sym("val")],
                vec![sym("tidx"), sym("val")],
                vec![sym("tw"), sym("val")],
                vec![sym("toff"), sym("val")],
                vec![sym("params"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_resample_h",
                sym("dst16"),
                sym("doff"),
                sym("src"),
                sym("soff"),
                sym("tidx"),
                sym("tw"),
                sym("toff"),
                sym("params"),
                0
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_u8_vec_resample_h",
            vec![
                vec![sym("dst16"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("src"), sym("val")],
                vec![sym("soff"), sym("val")],
                vec![sym("tidx"), sym("val")],
                vec![sym("tw"), sym("val")],
                vec![sym("toff"), sym("val")],
                vec![sym("params"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_resample_h",
                sym("dst16"),
                sym("doff"),
                sym("src"),
                sym("soff"),
                sym("tidx"),
                sym("tw"),
                sym("toff"),
                sym("params"),
                1
            ]
        ],
        vec![
            sym("routine"),
            "rt_b_u8_vec_resample_v16",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("hbuf"), sym("val")],
                vec![sym("hstr"), sym("val")],
                vec![sym("tidx"), sym("val")],
                vec![sym("tw"), sym("val")],
                vec![sym("toff"), sym("val")],
                vec![sym("params"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_resample_v16",
                sym("dst"),
                sym("doff"),
                sym("hbuf"),
                sym("hstr"),
                sym("tidx"),
                sym("tw"),
                sym("toff"),
                sym("params"),
                0
            ]
        ],
        vec![
            sym("routine"),
            "rt_fbip_u8_vec_resample_v16",
            vec![
                vec![sym("dst"), sym("val")],
                vec![sym("doff"), sym("val")],
                vec![sym("hbuf"), sym("val")],
                vec![sym("hstr"), sym("val")],
                vec![sym("tidx"), sym("val")],
                vec![sym("tw"), sym("val")],
                vec![sym("toff"), sym("val")],
                vec![sym("params"), sym("val")]
            ],
            sym("->"),
            vec![sym("val")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("tailcall"),
                "rt_w1f_resample_v16",
                sym("dst"),
                sym("doff"),
                sym("hbuf"),
                sym("hstr"),
                sym("tidx"),
                sym("tw"),
                sym("toff"),
                sym("params"),
                1
            ]
        ]
    ]
}

/// Assembles all fd I/O, CRC32C, IEEE CRC-32, Adler-32, u8-vec word/copy/fill, and R4 byte-lane routines into one flat list.
pub fn xa_air_rt_w1f_routines() -> Val {
    let __th_1 = xa_air_rt_w1r5_routines();
    let __th_2 = xa_append_fast(xa_air_rt_w1f_r4_entries(), __th_1);
    let __th_3 = xa_append_fast(xa_air_rt_w1f_u8_interleave_sw_routines(), __th_2);
    let __th_4 = xa_append_fast(xa_air_rt_w1f_r4_hw_stubs(), __th_3);
    let __th_5 = xa_append_fast(xa_air_rt_w1f_resample_v16_routines(), __th_4);
    let __th_6 = xa_append_fast(xa_air_rt_w1f_resample_h_v16_1(), __th_5);
    let __th_7 = xa_append_fast(xa_air_rt_w1f_u8_macc_resample_h_1(), __th_6);
    let __th_8 = xa_append_fast(xa_air_rt_w1f_u8_interleave_macc_1(), __th_7);
    let __th_9 = xa_append_fast(xa_air_rt_w1f_jprog_ac_routines(), __th_8);
    let __th_10 = xa_append_fast(xa_air_rt_w1f_jprog_2(), __th_9);
    let __th_11 = xa_append_fast(xa_air_rt_w1f_mb_yuv420_jprog_1(), __th_10);
    let __th_12 = xa_append_fast(xa_air_rt_w1f_nv12_routines(), __th_11);
    let __th_13 = xa_append_fast(xa_air_rt_w1f_mb_part_3(), __th_12);
    let __th_14 = xa_append_fast(xa_air_rt_w1f_mb_part_2(), __th_13);
    let __th_15 = xa_append_fast(xa_air_rt_w1f_u8_swizzle_mb_1(), __th_14);
    let __th_16 = xa_append_fast(xa_air_rt_w1f_u8_byte_lut_routines(), __th_15);
    let __th_17 = xa_append_fast(xa_air_rt_w1f_u8_fill_eq_routines(), __th_16);
    let __th_18 = xa_append_fast(xa_air_rt_w1f_u8_copy_routines(), __th_17);
    let __th_19 = xa_append_fast(xa_air_rt_w1f_u8_fill_short_routines(), __th_18);
    let __th_20 = xa_append_fast(xa_air_rt_w1f_blit2d_fill_avx_routines(), __th_19);
    let __th_21 = xa_append_fast(xa_air_rt_w1f_u8_copy_avx_routines(), __th_20);
    let __th_22 = xa_append_fast(xa_air_rt_w1f_u8_word_routines(), __th_21);
    let __th_23 = xa_append_fast(xa_air_rt_w1f_adler32_routines(), __th_22);
    let __th_24 = xa_append_fast(xa_air_rt_w1f_crc32_ieee_routines(), __th_23);
    let __th_25 = xa_append_fast(xa_air_rt_w1f_media_hw_routines(), __th_24);
    let __th_26 = xa_append_fast(xa_air_rt_w1f_crc32c_routines(), __th_25);
    let __th_27 = xa_append_fast(xa_air_rt_w1f_fd_part_3(), __th_26);
    let __th_28 = xa_append_fast(xa_air_rt_w1f_fd_part_2(), __th_27);
    xa_append_fast(xa_air_rt_w1f_fd_part_1(), __th_28)
}

