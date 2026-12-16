// [Alien pure view (rust) | 21 fns, 0 structs | 0 effectful]

/// Return static (data ...) forms for the Win32 PAL (all Win32 PAL state lives inside rt_pal_futex_table).
pub fn xa_air_rt_pal_win_data() -> Val {
    None
}

/// Normalize Win32 errors and provide virtual memory wrappers.
// local
fn xa_air_rt_pal_win_core() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_init_fsgsbase",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("buf"), sym("ptr"), vec![sym("alloca"), 8]],
                    vec![
                        sym("$x2"),
                        sym("n_avx"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("call-ext-raw"),
                                    "GetEnvironmentVariableA",
                                    0,
                                    vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_pal_no_avx2"]], 14],
                                    vec![sym("ptr->i64"), sym("buf")],
                                    4
                                ]
                            ]
                        ],
                        sym("no_avx"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("n_avx"), 1],
                                vec![sym("=="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("buf"), 0]], 49]
                            ],
                            1,
                            0
                        ],
                        sym("n_fma"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("call-ext-raw"),
                                    "GetEnvironmentVariableA",
                                    0,
                                    vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_pal_no_fma3"]], 14],
                                    vec![sym("ptr->i64"), sym("buf")],
                                    4
                                ]
                            ]
                        ],
                        sym("no_fma"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("n_fma"), 1],
                                vec![sym("=="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("buf"), 0]], 49]
                            ],
                            1,
                            0
                        ],
                        sym("n_sse"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("call-ext-raw"),
                                    "GetEnvironmentVariableA",
                                    0,
                                    vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_pal_no_sse42"]], 14],
                                    vec![sym("ptr->i64"), sym("buf")],
                                    4
                                ]
                            ]
                        ],
                        sym("no_sse"),
                        vec![
                            sym("if"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("n_sse"), 1],
                                vec![sym("=="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("buf"), 0]], 49]
                            ],
                            1,
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("no_sse"), 0],
                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sse42"]], 0, 2],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("no_avx"), 0],
                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_has_sse42"]], 0, 8]
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("and"), vec![sym("=="), sym("no_avx"), 0], vec![sym("=="), sym("no_fma"), 0]],
                    vec![sym("call-void"), "rt_x64_detect_avx2_fma"],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("n_512"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![
                                    sym("trunc"),
                                    sym("i32"),
                                    vec![
                                        sym("call-ext-raw"),
                                        "GetEnvironmentVariableA",
                                        0,
                                        vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_pal_no_avx512"]], 14],
                                        vec![sym("ptr->i64"), sym("buf")],
                                        4
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("not"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("n_512"), 1],
                                    vec![sym("=="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("buf"), 0]], 49]
                                ]
                            ],
                            vec![sym("call-void"), "rt_x64_detect_avx512vl_dq"]
                        ]
                    ]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("n_s41"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("call-ext-raw"),
                                    "GetEnvironmentVariableA",
                                    0,
                                    vec![sym("+"), vec![sym("val->i64"), vec![sym("data"), "rt_d_pal_no_sse41"]], 14],
                                    vec![sym("ptr->i64"), sym("buf")],
                                    4
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("not"),
                            vec![
                                sym("and"),
                                vec![sym("=="), sym("n_s41"), 1],
                                vec![sym("=="), vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), sym("buf"), 0]], 49]
                            ]
                        ],
                        vec![sym("call-void"), "rt_x64_detect_sse41"]
                    ]
                ],
                vec![sym("ret")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_map_os_errno",
            vec![vec![sym("e"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("if"), vec![sym("=="), sym("e"), 0], vec![sym("ret"), 0]],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("e"), 2], vec![sym("=="), sym("e"), 3]],
                vec![sym("ret"), 2]
            ],
            vec![sym("if"), vec![sym("=="), sym("e"), 4], vec![sym("ret"), 24]],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("e"), 5], vec![sym("=="), sym("e"), 32]],
                vec![sym("ret"), 13]
            ],
            vec![sym("if"), vec![sym("=="), sym("e"), 6], vec![sym("ret"), 9]],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("e"), 8], vec![sym("=="), sym("e"), 14]],
                vec![sym("ret"), 12]
            ],
            vec![sym("if"), vec![sym("=="), sym("e"), 87], vec![sym("ret"), 22]],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("e"), 80], vec![sym("=="), sym("e"), 183]],
                vec![sym("ret"), 17]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("=="), sym("e"), 109], vec![sym("=="), sym("e"), 232]],
                vec![sym("ret"), 32]
            ],
            vec![sym("$x14"), vec![sym("=="), sym("e"), 112], 28],
            vec![
                sym("$x14"),
                vec![sym("or"), vec![sym("=="), sym("e"), 122], vec![sym("=="), sym("e"), 206]],
                34
            ],
            vec![sym("if"), vec![sym("=="), sym("e"), 145], vec![sym("ret"), 39]],
            vec![sym("if"), vec![sym("=="), sym("e"), 267], vec![sym("ret"), 20]],
            vec![
                sym("if"),
                vec![
                    sym("or"),
                    vec![sym("=="), sym("e"), 258],
                    vec![sym("=="), sym("e"), 1460],
                    vec![sym("=="), sym("e"), 10060]
                ],
                vec![sym("ret"), 110]
            ],
            vec![sym("if"), vec![sym("=="), sym("e"), 10004], vec![sym("ret"), 4]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10009], vec![sym("ret"), 9]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10013], vec![sym("ret"), 13]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10014], vec![sym("ret"), 14]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10022], vec![sym("ret"), 22]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10024], vec![sym("ret"), 24]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10035], vec![sym("ret"), 11]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10036], vec![sym("ret"), 115]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10037], vec![sym("ret"), 114]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10038], vec![sym("ret"), 88]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10040], vec![sym("ret"), 90]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10042], vec![sym("ret"), 92]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10047], vec![sym("ret"), 97]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10048], vec![sym("ret"), 98]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10049], vec![sym("ret"), 99]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10051], vec![sym("ret"), 101]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10053], vec![sym("ret"), 103]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10054], vec![sym("ret"), 104]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10055], vec![sym("ret"), 105]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10056], vec![sym("ret"), 106]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10057], vec![sym("ret"), 107]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10058], vec![sym("ret"), 32]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10061], vec![sym("ret"), 111]],
            vec![sym("if"), vec![sym("=="), sym("e"), 10065], vec![sym("ret"), 113]],
            vec![sym("ret"), 5]
        ],
        vec![
            sym("routine"),
            "rt_pal_neg_errno",
            None,
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("e"),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "GetLastError", 0]]
                    ]
                ],
                vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("e")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_neg_errno_raw",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("$x9"),
                vec![
                    sym("e"),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "GetLastError", 0]]
                    ]
                ],
                vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("e")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_mmap_anon",
            vec![vec![sym("sz"), sym("i64")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("p"), vec![sym("call-ext-raw"), "VirtualAlloc", 0, 0, sym("sz"), 12288, 4]],
                vec![sym("if"), vec![sym("=="), sym("p"), 0], vec![sym("ret"), -12], vec![sym("ret"), sym("p")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_mmap_anon_raw",
            vec![vec![sym("sz"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("$x9"),
                vec![sym("p"), vec![sym("call-ext-raw"), "VirtualAlloc", 0, 0, sym("sz"), 12288, 4]],
                vec![sym("if"), vec![sym("=="), sym("p"), 0], vec![sym("ret"), -12], vec![sym("ret"), sym("p")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_munmap",
            vec![vec![sym("$x7"), sym("addr"), sym("sz")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("ok"),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "VirtualFree", 0, sym("addr"), 0, 32768]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("ok"), 0],
                    vec![sym("ret"), vec![sym("call"), "rt_pal_neg_errno"]],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_munmap_raw",
            vec![vec![sym("$x7"), sym("addr"), sym("sz")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("$x9"),
                vec![
                    sym("ok"),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "VirtualFree", 0, sym("addr"), 0, 32768]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("ok"), 0],
                    vec![sym("ret"), vec![sym("call"), "rt_pal_neg_errno_raw"]],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_win_prot",
            vec![vec![sym("prot"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("$x9"),
                vec![sym("p"), vec![sym("and"), sym("prot"), 7]],
                vec![sym("if"), vec![sym("=="), sym("p"), 0], vec![sym("ret"), 1]],
                vec![sym("if"), vec![sym("=="), sym("p"), 1], vec![sym("ret"), 2]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("p"), 2], vec![sym("=="), sym("p"), 3]],
                    vec![sym("ret"), 4]
                ],
                vec![sym("if"), vec![sym("=="), sym("p"), 4], vec![sym("ret"), 16]],
                vec![sym("if"), vec![sym("=="), sym("p"), 5], vec![sym("ret"), 32]],
                vec![sym("ret"), 64]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_mprotect",
            vec![vec![sym("$x7"), sym("addr"), sym("sz"), sym("prot")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![
                    vec![sym("wp"), sym("i64"), vec![sym("call"), "rt_pal_win_prot", sym("prot")]],
                    vec![sym("oldp"), sym("ptr"), vec![sym("alloca"), 8]]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("ok"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("call-ext-raw"),
                                    "VirtualProtect",
                                    0,
                                    sym("addr"),
                                    sym("sz"),
                                    sym("wp"),
                                    vec![sym("ptr->i64"), sym("oldp")]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("ok"), 0],
                        vec![sym("ret"), vec![sym("call"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_mmap_file_ro",
            vec![vec![sym("$x7"), sym("fd"), sym("sz")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_jit_wx",
            vec![vec![sym("write_p"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("ret")]
        ]
    ]
}

/// Store native handles and sockets behind PAL descriptors.
// local
fn xa_air_rt_pal_win_fd_table() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_win_fdt",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("sp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("sym-addr"), "rt_pal_futex_table"], 1568]]
                    ],
                    vec![sym("cur"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("sp"), 0]]
                ],
                vec![sym("if"), vec![sym("!="), sym("cur"), 0], vec![sym("ret"), sym("cur")]],
                vec![
                    sym("$x9"),
                    vec![sym("nt"), vec![sym("call-ext-raw"), "VirtualAlloc", 0, 0, 65536, 12288, 4]],
                    vec![sym("$x13"), sym("nt"), vec![sym("ret"), 0]],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                        vec![sym("cas"), sym("i64"), sym("sp"), 0, 0, sym("nt")],
                        vec![sym("$x14"), sym("ok"), sym("nt")],
                        vec![sym("call-ext-raw-void"), "VirtualFree", 0, sym("nt"), 0, 32768],
                        vec![sym("ret"), sym("old")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_win_fd_alloc",
            vec![vec![sym("$x7"), sym("h"), sym("kind")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("$x9"),
                vec![sym("ft"), vec![sym("call"), "rt_win_fdt"], sym("i"), 3],
                vec![sym("$x13"), sym("ft"), vec![sym("ret"), -12]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), 4096],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("kp"),
                                sym("ptr"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("ft"), vec![sym("+"), vec![sym("shl"), sym("i"), 4], 8]]]
                            ]
                        ],
                        vec![
                            sym("$x13"),
                            vec![sym("load-acq"), sym("i64"), sym("kp"), 0],
                            vec![
                                sym("let-mv"),
                                vec![vec![sym("old"), sym("i64")], vec![sym("ok"), sym("b1")]],
                                vec![sym("cas"), sym("i64"), sym("kp"), 0, 0, -1],
                                vec![
                                    sym("$x11"),
                                    sym("ok"),
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("ft"), vec![sym("shl"), sym("i"), 4]]],
                                        0,
                                        sym("h")
                                    ],
                                    vec![sym("store-rel"), sym("i64"), sym("kp"), 0, sym("kind")],
                                    vec![sym("ret"), sym("i")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), -24]
            ]
        ],
        vec![
            sym("routine"),
            "rt_win_fd_kind",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("if"),
                vec![sym("and"), vec![sym(">="), sym("fd"), 0], vec![sym("<"), sym("fd"), 3]],
                vec![sym("ret"), 1]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("fd"), 3], vec![sym(">="), sym("fd"), 4096]],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("ft"),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("sym-addr"), "rt_pal_futex_table"], 1568]],
                        0
                    ]
                ],
                vec![sym("$x13"), sym("ft"), vec![sym("ret"), 0]],
                vec![
                    sym("$x9"),
                    vec![
                        sym("k"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("ft"), vec![sym("+"), vec![sym("shl"), sym("fd"), 4], 8]]],
                            0
                        ]
                    ],
                    vec![sym("if"), vec![sym("<"), sym("k"), 0], vec![sym("ret"), 0], vec![sym("ret"), sym("k")]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_win_fd_to_handle",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("$x14"), vec![sym("=="), sym("fd"), 0], vec![sym("call-ext-raw"), "GetStdHandle", 0, -10]],
            vec![sym("$x14"), vec![sym("=="), sym("fd"), 1], vec![sym("call-ext-raw"), "GetStdHandle", 0, -11]],
            vec![sym("$x14"), vec![sym("=="), sym("fd"), 2], vec![sym("call-ext-raw"), "GetStdHandle", 0, -12]],
            vec![sym("$x13"), vec![sym("call"), "rt_win_fd_kind", sym("fd")], vec![sym("ret"), -1]],
            vec![
                sym("$x9"),
                vec![
                    sym("ft"),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("sym-addr"), "rt_pal_futex_table"], 1568]],
                        0
                    ]
                ],
                vec![sym("ret"), vec![sym("$x6"), vec![sym("+"), sym("ft"), vec![sym("shl"), sym("fd"), 4]], 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_win_fd_release",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("fd"), 3], vec![sym(">="), sym("fd"), 4096]],
                vec![sym("ret")]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("ft"),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("sym-addr"), "rt_pal_futex_table"], 1568]],
                        0
                    ]
                ],
                vec![sym("$x13"), sym("ft"), vec![sym("ret")]],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("ft"), vec![sym("shl"), sym("fd"), 4]]],
                    0,
                    0
                ],
                vec![
                    sym("store-rel"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("+"), sym("ft"), vec![sym("+"), vec![sym("shl"), sym("fd"), 4], 8]]],
                    0,
                    0
                ],
                vec![sym("ret")]
            ]
        ]
    ]
}

/// Open, close, read, write, and stat Win32 files and console handles.
// local
fn xa_air_rt_pal_win_fd_io() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_open",
            vec![vec![sym("$x7"), sym("path"), sym("pal_flags"), sym("mode")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("amode"),
                    vec![sym("and"), sym("pal_flags"), 3],
                    sym("access"),
                    2147483648,
                    sym("disp"),
                    3,
                    sym("kind"),
                    1
                ],
                vec![sym("$x15"), vec![sym("=="), sym("amode"), 1], sym("access"), 1073741824],
                vec![sym("$x15"), vec![sym("=="), sym("amode"), 2], sym("access"), 3221225472],
                vec![
                    sym("$x9"),
                    vec![
                        sym("creat"),
                        vec![sym("and"), sym("pal_flags"), 4],
                        sym("trunc_f"),
                        vec![sym("and"), sym("pal_flags"), 8]
                    ],
                    vec![
                        sym("$x12"),
                        vec![sym("and"), sym("pal_flags"), 16],
                        vec![
                            sym("$x13"),
                            sym("trunc_f"),
                            vec![
                                sym("set!"),
                                sym("access"),
                                vec![sym("or"), vec![sym("if"), vec![sym("=="), sym("amode"), 2], 2147483648, 0], 1048580]
                            ],
                            vec![sym("set!"), sym("kind"), 3]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("creat"), 0], vec![sym("!="), sym("trunc_f"), 0]],
                        vec![sym("set!"), sym("disp"), 2],
                        vec![
                            sym("$x12"),
                            sym("creat"),
                            vec![sym("set!"), sym("disp"), 4],
                            vec![sym("$x12"), sym("trunc_f"), vec![sym("set!"), sym("disp"), 5]]
                        ]
                    ]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("h"),
                        vec![sym("call-ext-raw"), "CreateFileA", 0, sym("path"), sym("access"), 7, 0, sym("disp"), 128, 0]
                    ],
                    vec![sym("$x14"), vec![sym("=="), sym("h"), -1], vec![sym("call"), "rt_pal_neg_errno"]],
                    vec![
                        sym("$x9"),
                        vec![sym("fd"), vec![sym("call"), "rt_win_fd_alloc", sym("h"), sym("kind")]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("fd"), 0],
                            vec![sym("call-ext-raw-void"), "CloseHandle", 0, sym("h")]
                        ],
                        vec![sym("ret"), sym("fd")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_close",
            vec![vec![sym("fd"), sym("i64")]],
            sym("i64"),
            vec![
                sym("if"),
                vec![sym("and"), vec![sym(">="), sym("fd"), 0], vec![sym("<"), sym("fd"), 3]],
                vec![
                    sym("$x9"),
                    vec![sym("h"), vec![sym("call"), "rt_win_fd_to_handle", sym("fd")]],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("ok"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "CloseHandle", 0, sym("h")]]
                            ]
                        ],
                        vec![sym("$x14"), vec![sym("=="), sym("ok"), 0], vec![sym("call"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![sym("or"), vec![sym("<"), sym("fd"), 3], vec![sym(">="), sym("fd"), 4096]],
                vec![sym("ret"), -9]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("ft"),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("sym-addr"), "rt_pal_futex_table"], 1568]],
                        0
                    ]
                ],
                vec![sym("$x13"), sym("ft"), vec![sym("ret"), -9]],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("kp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("ft"), vec![sym("+"), vec![sym("shl"), sym("fd"), 4], 8]]]
                        ],
                        vec![sym("k"), sym("i64"), vec![sym("load-acq"), sym("i64"), sym("kp"), 0]]
                    ],
                    vec![sym("if"), vec![sym("<="), sym("k"), 0], vec![sym("ret"), -9]],
                    vec![
                        sym("let-mv"),
                        vec![vec![sym("old"), sym("i64")], vec![sym("ok_cas"), sym("b1")]],
                        vec![sym("cas"), sym("i64"), sym("kp"), 0, sym("k"), -1],
                        vec![sym("if"), vec![sym("not"), sym("ok_cas")], vec![sym("ret"), -9]]
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("h"),
                            vec![sym("$x6"), vec![sym("+"), sym("ft"), vec![sym("shl"), sym("fd"), 4]], 0],
                            sym("res"),
                            0
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("k"), 2],
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("rc"),
                                    vec![
                                        sym("sext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "closesocket", 0, sym("h")]]
                                    ]
                                ],
                                vec![
                                    sym("$x15"),
                                    vec![sym("!="), sym("rc"), 0],
                                    sym("res"),
                                    vec![sym("call"), "rt_win_wsa_neg_errno"]
                                ]
                            ],
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("ok"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "CloseHandle", 0, sym("h")]]
                                    ]
                                ],
                                vec![sym("$x15"), vec![sym("=="), sym("ok"), 0], sym("res"), vec![sym("call"), "rt_pal_neg_errno"]]
                            ]
                        ],
                        vec![sym("call-void"), "rt_win_fd_release", sym("fd")],
                        vec![sym("ret"), sym("res")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_read",
            vec![vec![sym("$x7"), sym("fd"), sym("buf"), sym("n")]],
            sym("i64"),
            vec![sym("if"), vec![sym("<"), sym("n"), 0], vec![sym("ret"), -22]],
            vec![
                sym("$x9"),
                vec![sym("k"), vec![sym("call"), "rt_win_fd_kind", sym("fd")]],
                vec![sym("if"), vec![sym("=="), sym("k"), 0], vec![sym("ret"), -9]],
                vec![
                    sym("$x14"),
                    vec![sym("=="), sym("k"), 2],
                    vec![sym("call"), "rt_pal_recvfrom", sym("fd"), sym("buf"), sym("n"), 0, 0, 0]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("h"), sym("i64"), vec![sym("call"), "rt_win_fd_to_handle", sym("fd")]],
                        vec![sym("nr"), sym("ptr"), vec![sym("alloca"), 8]],
                        vec![sym("cnt"), sym("i64"), sym("n")]
                    ],
                    vec![sym("$x15"), vec![sym(">"), sym("cnt"), 2147483647], sym("cnt"), 2147483647],
                    vec![sym("store"), sym("i64"), sym("nr"), 0, 0],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("ok"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![
                                    sym("trunc"),
                                    sym("i32"),
                                    vec![
                                        sym("call-ext-raw"),
                                        "ReadFile",
                                        0,
                                        sym("h"),
                                        sym("buf"),
                                        sym("cnt"),
                                        vec![sym("ptr->i64"), sym("nr")],
                                        0
                                    ]
                                ]
                            ]
                        ],
                        vec![
                            sym("$x13"),
                            sym("ok"),
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("e"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "GetLastError", 0]]
                                    ]
                                ],
                                vec![sym("if"), vec![sym("=="), sym("e"), 109], vec![sym("ret"), 0]],
                                vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("e")]]]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("$x29"), sym("nr"), 0]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_write",
            vec![vec![sym("$x7"), sym("fd"), sym("buf"), sym("n")]],
            sym("i64"),
            vec![sym("if"), vec![sym("<"), sym("n"), 0], vec![sym("ret"), -22]],
            vec![
                sym("$x9"),
                vec![sym("k"), vec![sym("call"), "rt_win_fd_kind", sym("fd")]],
                vec![sym("if"), vec![sym("=="), sym("k"), 0], vec![sym("ret"), -9]],
                vec![
                    sym("$x14"),
                    vec![sym("=="), sym("k"), 2],
                    vec![sym("call"), "rt_pal_sendto", sym("fd"), sym("buf"), sym("n"), 0, 0, 0]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![sym("h"), sym("i64"), vec![sym("call"), "rt_win_fd_to_handle", sym("fd")]],
                        vec![sym("nw"), sym("ptr"), vec![sym("alloca"), 8]],
                        vec![sym("cnt"), sym("i64"), sym("n")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("k"), 3],
                        vec![
                            sym("$x9"),
                            vec![
                                sym("sk"),
                                vec![
                                    sym("zext"),
                                    sym("i64"),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "SetFilePointerEx", 0, sym("h"), 0, 0, 2]]
                                ]
                            ],
                            vec![sym("$x14"), vec![sym("=="), sym("sk"), 0], vec![sym("call"), "rt_pal_neg_errno"]]
                        ]
                    ],
                    vec![sym("$x15"), vec![sym(">"), sym("cnt"), 2147483647], sym("cnt"), 2147483647],
                    vec![sym("store"), sym("i64"), sym("nw"), 0, 0],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("ok"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![
                                    sym("trunc"),
                                    sym("i32"),
                                    vec![
                                        sym("call-ext-raw"),
                                        "WriteFile",
                                        0,
                                        sym("h"),
                                        sym("buf"),
                                        sym("cnt"),
                                        vec![sym("ptr->i64"), sym("nw")],
                                        0
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("$x14"), vec![sym("=="), sym("ok"), 0], vec![sym("call"), "rt_pal_neg_errno"]],
                        vec![sym("ret"), vec![sym("$x29"), sym("nw"), 0]]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_stat",
            vec![vec![sym("$x7"), sym("path"), sym("nofollow"), sym("out_i")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![vec![sym("fad"), sym("ptr"), vec![sym("alloca"), 40]]],
                vec![
                    sym("$x9"),
                    vec![
                        sym("ok"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("call-ext-raw"),
                                    "GetFileAttributesExA",
                                    0,
                                    sym("path"),
                                    0,
                                    vec![sym("ptr->i64"), sym("fad")]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("$x14"), vec![sym("=="), sym("ok"), 0], vec![sym("call"), "rt_pal_neg_errno"]],
                    vec![
                        sym("let*"),
                        vec![
                            vec![
                                sym("$x2"),
                                sym("attrs"),
                                vec![sym("$x29"), sym("fad"), 0],
                                sym("sz_hi"),
                                vec![sym("$x29"), sym("fad"), 28],
                                sym("sz_lo"),
                                vec![sym("$x29"), sym("fad"), 32],
                                sym("sz"),
                                vec![sym("$x28"), sym("sz_hi"), 32, sym("sz_lo")],
                                sym("ft_lo"),
                                vec![sym("$x29"), sym("fad"), 20],
                                sym("ft_hi"),
                                vec![sym("$x29"), sym("fad"), 24],
                                sym("ft"),
                                vec![sym("$x28"), sym("ft_hi"), 32, sym("ft_lo")],
                                sym("unix_100ns"),
                                vec![sym("-"), sym("ft"), 116444736000000000],
                                sym("mtime_ns"),
                                vec![sym("*"), sym("unix_100ns"), 100],
                                sym("mode"),
                                vec![sym("$x12"), vec![sym("and"), sym("attrs"), 16], 16877, 33188]
                            ],
                            vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("out_i")]]
                        ],
                        vec![sym("$x3"), sym("op"), 0, sym("sz"), 8, sym("mode"), 16, sym("mtime_ns")],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_fstat",
            vec![vec![sym("$x7"), sym("fd"), sym("out_i")]],
            sym("i64"),
            vec![sym("$x13"), vec![sym("call"), "rt_win_fd_kind", sym("fd")], vec![sym("ret"), -9]],
            vec![
                sym("let"),
                vec![
                    vec![sym("h"), sym("i64"), vec![sym("call"), "rt_win_fd_to_handle", sym("fd")]],
                    vec![sym("szp"), sym("ptr"), vec![sym("alloca"), 8]]
                ],
                vec![sym("store"), sym("i64"), sym("szp"), 0, 0],
                vec![
                    sym("$x9"),
                    vec![
                        sym("ok"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![sym("call-ext-raw"), "GetFileSizeEx", 0, sym("h"), vec![sym("ptr->i64"), sym("szp")]]
                            ]
                        ]
                    ],
                    vec![sym("$x14"), vec![sym("=="), sym("ok"), 0], vec![sym("call"), "rt_pal_neg_errno"]],
                    vec![
                        sym("let"),
                        vec![vec![sym("op"), sym("ptr"), vec![sym("i64->ptr"), sym("out_i")]]],
                        vec![sym("$x3"), sym("op"), 0, vec![sym("load"), sym("i64"), sym("szp"), 0], 8, 33188, 16, 0],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ]
    ]
}

/// Wrap Windows path operations and descriptor flags; stub unsupported calls.
// local
fn xa_air_rt_pal_win_paths_and_flags() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_mkdir",
            vec![vec![sym("$x7"), sym("path"), sym("mode")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("ok"),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "CreateDirectoryA", 0, sym("path"), 0]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("ok"), 0],
                    vec![sym("ret"), vec![sym("call"), "rt_pal_neg_errno"]],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_unlink",
            vec![vec![sym("path"), sym("i64")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("ok"),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "DeleteFileA", 0, sym("path")]]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("ok"), 0],
                    vec![sym("ret"), vec![sym("call"), "rt_pal_neg_errno"]],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_rename",
            vec![vec![sym("$x7"), sym("src"), sym("dst")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("ok"),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![
                            sym("trunc"),
                            sym("i32"),
                            vec![sym("call-ext-raw"), "MoveFileExA", 0, sym("src"), sym("dst"), 1]
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("ok"), 0],
                    vec![sym("ret"), vec![sym("call"), "rt_pal_neg_errno"]],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_getcwd",
            vec![vec![sym("$x7"), sym("buf"), sym("buflen")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("n"),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![
                            sym("trunc"),
                            sym("i32"),
                            vec![sym("call-ext-raw"), "GetCurrentDirectoryA", 0, sym("buflen"), sym("buf")]
                        ]
                    ]
                ],
                vec![sym("$x14"), vec![sym("=="), sym("n"), 0], vec![sym("call"), "rt_pal_neg_errno"]],
                vec![sym("if"), vec![sym(">="), sym("n"), sym("buflen")], vec![sym("ret"), -34]],
                vec![sym("ret"), vec![sym("+"), sym("n"), 1]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_self_exe",
            vec![vec![sym("$x7"), sym("buf"), sym("buflen")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("n"),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![
                            sym("trunc"),
                            sym("i32"),
                            vec![sym("call-ext-raw"), "GetModuleFileNameA", 0, 0, sym("buf"), sym("buflen")]
                        ]
                    ]
                ],
                vec![sym("$x14"), vec![sym("=="), sym("n"), 0], vec![sym("call"), "rt_pal_neg_errno"]],
                vec![sym("if"), vec![sym(">="), sym("n"), sym("buflen")], vec![sym("ret"), -34]],
                vec![sym("ret"), sym("n")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_readlink",
            vec![vec![sym("$x7"), sym("path"), sym("buf"), sym("buflen")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_chmod",
            vec![vec![sym("$x7"), sym("path"), sym("mode")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_fcntl_cloexec",
            vec![vec![sym("fd"), sym("i64")]],
            sym("i64"),
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_pal_pipe",
            vec![vec![sym("fds_ptr"), sym("i64")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_posix_spawn",
            vec![
                vec![
                    sym("$x7"),
                    sym("pid_out"),
                    sym("path"),
                    sym("file_actions"),
                    sym("attrp"),
                    sym("argv"),
                    sym("envp")
                ]
            ],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_fcntl_nonblock",
            vec![vec![sym("$x7"), sym("fd"), sym("on")]],
            sym("i64"),
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("call"), "rt_win_fd_kind", sym("fd")], 2],
                vec![sym("ret"), -38]
            ],
            vec![
                sym("let"),
                vec![vec![sym("argp"), sym("ptr"), vec![sym("alloca"), 8]]],
                vec![sym("store"), sym("i64"), sym("argp"), 0, vec![sym("if"), vec![sym("!="), sym("on"), 0], 1, 0]],
                vec![
                    sym("$x9"),
                    vec![
                        sym("rc"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("call-ext-raw"),
                                    "ioctlsocket",
                                    0,
                                    vec![sym("call"), "rt_win_fd_to_handle", sym("fd")],
                                    2147772030,
                                    vec![sym("ptr->i64"), sym("argp")]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("rc"), 0],
                        vec![sym("ret"), vec![sym("call"), "rt_win_wsa_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ]
    ]
}

/// Provide clocks, RNG, process operations, and thread stack bounds.
// local
fn xa_air_rt_pal_win_process_and_threads() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_clock_ns",
            None,
            sym("i64"),
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("fp"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("+"), vec![sym("sym-addr"), "rt_pal_futex_table"], 1032]]
                    ],
                    vec![sym("freq"), sym("i64"), vec![sym("load"), sym("i64"), sym("fp"), 0]]
                ],
                vec![
                    sym("$x13"),
                    sym("freq"),
                    vec![
                        sym("let"),
                        vec![vec![sym("fbuf"), sym("ptr"), vec![sym("alloca"), 8]]],
                        vec![sym("call-ext-raw-void"), "QueryPerformanceFrequency", 0, vec![sym("ptr->i64"), sym("fbuf")]],
                        vec![sym("set!"), sym("freq"), vec![sym("load"), sym("i64"), sym("fbuf"), 0]],
                        vec![sym("$x15"), vec![sym("<="), sym("freq"), 0], sym("freq"), 10000000],
                        vec![sym("store"), sym("i64"), sym("fp"), 0, sym("freq")]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("cbuf"), sym("ptr"), vec![sym("alloca"), 8]]],
                    vec![sym("call-ext-raw-void"), "QueryPerformanceCounter", 0, vec![sym("ptr->i64"), sym("cbuf")]],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("cnt"),
                            vec![sym("load"), sym("i64"), sym("cbuf"), 0],
                            sym("sec"),
                            vec![sym("sdiv"), sym("cnt"), sym("freq")],
                            sym("rem"),
                            vec![sym("srem"), sym("cnt"), sym("freq")]
                        ],
                        vec![
                            sym("ret"),
                            vec![
                                sym("+"),
                                vec![sym("*"), sym("sec"), 1000000000],
                                vec![sym("sdiv"), vec![sym("*"), sym("rem"), 1000000000], sym("freq")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_nanosleep",
            vec![vec![sym("ns"), sym("i64")]],
            sym("i64"),
            vec![
                sym("$x11"),
                vec![sym("<="), sym("ns"), 0],
                vec![sym("call-ext-raw-void"), "Sleep", 0, 0],
                vec![sym("ret"), 0]
            ],
            vec![
                sym("$x9"),
                vec![sym("ms"), vec![sym("sdiv"), sym("ns"), 1000000]],
                vec![sym("$x15"), vec![sym("=="), sym("ms"), 0], sym("ms"), 1],
                vec![
                    sym("while"),
                    vec![sym(">"), sym("ms"), 0],
                    vec![
                        sym("$x9"),
                        vec![sym("chunk"), vec![sym("if"), vec![sym(">"), sym("ms"), 2147483647], 2147483647, sym("ms")]],
                        vec![sym("call-ext-raw-void"), "Sleep", 0, sym("chunk")],
                        vec![sym("$x24"), sym("ms"), sym("chunk")]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_getrandom",
            vec![vec![sym("$x7"), sym("buf"), sym("n")]],
            sym("i64"),
            vec![sym("if"), vec![sym("<"), sym("n"), 0], vec![sym("ret"), -22]],
            vec![
                sym("let"),
                vec![vec![sym("off"), sym("i64"), 0]],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("off"), sym("n")],
                    vec![
                        sym("$x8"),
                        vec![
                            sym("rem"),
                            vec![sym("-"), sym("n"), sym("off")],
                            sym("chunk"),
                            vec![sym("if"), vec![sym(">"), sym("rem"), 2147483647], 2147483647, sym("rem")],
                            sym("st"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![
                                    sym("trunc"),
                                    sym("i32"),
                                    vec![
                                        sym("call-ext-raw"),
                                        "BCryptGenRandom",
                                        0,
                                        0,
                                        vec![sym("+"), sym("buf"), sym("off")],
                                        sym("chunk"),
                                        2
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("!="), sym("st"), 0], vec![sym("ret"), -5]],
                        vec![sym("set!"), sym("off"), vec![sym("+"), sym("off"), sym("chunk")]]
                    ]
                ],
                vec![sym("ret"), sym("n")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_exit",
            vec![vec![sym("code"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-ext-raw-void"), "ExitProcess", 0, sym("code")],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_pal_tid",
            None,
            sym("i64"),
            vec![
                sym("ret"),
                vec![
                    sym("zext"),
                    sym("i64"),
                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "GetCurrentThreadId", 0]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sched_yield",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![sym("call-ext-raw-void"), "SwitchToThread", 0],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_pal_stack_limit",
            None,
            sym("i64"),
            vec![
                sym("let"),
                vec![
                    vec![sym("lo"), sym("ptr"), vec![sym("alloca"), 8]],
                    vec![sym("hi"), sym("ptr"), vec![sym("alloca"), 8]]
                ],
                vec![sym("store"), sym("i64"), sym("lo"), 0, 0],
                vec![sym("store"), sym("i64"), sym("hi"), 0, 0],
                vec![
                    sym("call-ext-raw-void"),
                    "GetCurrentThreadStackLimits",
                    0,
                    vec![sym("ptr->i64"), sym("lo")],
                    vec![sym("ptr->i64"), sym("hi")]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("v"),
                        vec![sym("load"), sym("i64"), sym("lo"), 0],
                        sym("h"),
                        vec![sym("load"), sym("i64"), sym("hi"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("v"), 0], vec![sym("u>"), sym("h"), sym("v")]],
                        vec![
                            sym("$x9"),
                            vec![sym("sz"), vec![sym("-"), sym("h"), sym("v")]],
                            vec![sym("$x14"), vec![sym("u>="), sym("sz"), 131072], vec![sym("+"), sym("v"), 65536]],
                            vec![
                                sym("$x14"),
                                vec![sym("u>="), sym("sz"), 16384],
                                vec![sym("+"), sym("v"), vec![sym("shr"), sym("sz"), 1]]
                            ]
                        ]
                    ],
                    vec![sym("ret"), vec![sym("-"), vec![sym("fp-get")], 524288]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_stack_limit_raw",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let"),
                vec![
                    vec![sym("fp"), sym("i64"), vec![sym("fp-get")]],
                    vec![sym("lo"), sym("ptr"), vec![sym("alloca"), 8]],
                    vec![sym("hi"), sym("ptr"), vec![sym("alloca"), 8]]
                ],
                vec![sym("store"), sym("i64"), sym("lo"), 0, 0],
                vec![sym("store"), sym("i64"), sym("hi"), 0, 0],
                vec![
                    sym("call-ext-raw-void"),
                    "GetCurrentThreadStackLimits",
                    0,
                    vec![sym("ptr->i64"), sym("lo")],
                    vec![sym("ptr->i64"), sym("hi")]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("v"),
                        vec![sym("load"), sym("i64"), sym("lo"), 0],
                        sym("h"),
                        vec![sym("load"), sym("i64"), sym("hi"), 0]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("!="), sym("v"), 0], vec![sym("u>"), sym("h"), sym("v")]],
                        vec![
                            sym("$x9"),
                            vec![sym("sz"), vec![sym("-"), sym("h"), sym("v")]],
                            vec![
                                sym("$x11"),
                                vec![sym("and"), vec![sym("u>"), sym("fp"), sym("v")], vec![sym("u<"), sym("fp"), sym("h")]],
                                vec![sym("$x14"), vec![sym("u>="), sym("sz"), 131072], vec![sym("+"), sym("v"), 65536]],
                                vec![
                                    sym("$x14"),
                                    vec![sym("u>="), sym("sz"), 16384],
                                    vec![sym("+"), sym("v"), vec![sym("shr"), sym("sz"), 1]]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("ret"), -1]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_spawn_thread",
            vec![vec![sym("$x7"), sym("entry"), sym("arg"), sym("sbase"), sym("ssz"), sym("tc"), sym("counted")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_thread_handle",
            None,
            sym("i64"),
            vec![
                sym("ret"),
                vec![
                    sym("zext"),
                    sym("i64"),
                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "GetCurrentThreadId", 0]]
                ]
            ]
        ]
    ]
}

/// Provide Win32 futex waits and wakes using SRW locks and condition variables.
// local
fn xa_air_rt_pal_win_futex() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_futex_table_init",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_pal_futex_table_destroy",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_pal_futex_wait",
            vec![vec![sym("$x7"), sym("addr"), sym("expected"), sym("timeout_ns")]],
            sym("i64"),
            vec![sym("if"), vec![sym("<"), sym("timeout_ns"), -1], vec![sym("ret"), -22]],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("tbl"),
                        vec![sym("sym-addr"), "rt_pal_futex_table"],
                        sym("b"),
                        vec![
                            sym("and"),
                            vec![sym("xor"), vec![sym("shr"), sym("addr"), 3], vec![sym("shr"), sym("addr"), 11]],
                            63
                        ],
                        sym("srw"),
                        vec![sym("+"), sym("tbl"), vec![sym("*"), sym("b"), 8]],
                        sym("cv"),
                        vec![sym("$x40"), sym("tbl"), 512, vec![sym("*"), sym("b"), 8]]
                    ],
                    vec![
                        sym("wc"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("$x40"), sym("tbl"), 2048, vec![sym("*"), sym("b"), 8]]]
                    ]
                ],
                vec![sym("call-ext-raw-void"), "AcquireSRWLockExclusive", 0, sym("srw")],
                vec![
                    sym("$x9"),
                    vec![
                        sym("cur"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![sym("load-acq"), sym("i32"), vec![sym("i64->ptr"), sym("addr")], 0]
                        ]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("!="), sym("cur"), vec![sym("and"), sym("expected"), 4294967295]],
                        vec![sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0, sym("srw")],
                        vec![sym("ret"), -11]
                    ]
                ],
                vec![
                    sym("$x13"),
                    sym("timeout_ns"),
                    vec![
                        sym("progn"),
                        vec![sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0, sym("srw")],
                        vec![sym("ret"), -110]
                    ]
                ],
                vec![
                    sym("$x9"),
                    vec![sym("tms"), 4294967295],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("timeout_ns"), 0],
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("timeout_ns"), 4294967294000000],
                            vec![
                                sym("$x10"),
                                sym("tms"),
                                4294967294,
                                sym("tms"),
                                vec![sym("sdiv"), vec![sym("+"), sym("timeout_ns"), 999999], 1000000]
                            ]
                        ]
                    ],
                    vec![
                        sym("store"),
                        sym("i64"),
                        sym("wc"),
                        0,
                        vec![sym("+"), vec![sym("load"), sym("i64"), sym("wc"), 0], 1]
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("ok"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![
                                    sym("trunc"),
                                    sym("i32"),
                                    vec![sym("call-ext-raw"), "SleepConditionVariableSRW", 0, sym("cv"), sym("srw"), sym("tms"), 0]
                                ]
                            ]
                        ],
                        vec![
                            sym("$x13"),
                            sym("ok"),
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("e"),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "GetLastError", 0]]
                                    ]
                                ],
                                vec![
                                    sym("store"),
                                    sym("i64"),
                                    sym("wc"),
                                    0,
                                    vec![sym("-"), vec![sym("load"), sym("i64"), sym("wc"), 0], 1]
                                ],
                                vec![sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0, sym("srw")],
                                vec![sym("$x14"), vec![sym("=="), sym("e"), 1460], -110],
                                vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("e")]]]
                            ]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("wc"),
                            0,
                            vec![sym("-"), vec![sym("load"), sym("i64"), sym("wc"), 0], 1]
                        ],
                        vec![sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0, sym("srw")],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_futex_wake",
            vec![vec![sym("$x7"), sym("addr"), sym("count")]],
            sym("i64"),
            vec![sym("if"), vec![sym("<="), sym("count"), 0], vec![sym("ret"), 0]],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("tbl"),
                        vec![sym("sym-addr"), "rt_pal_futex_table"],
                        sym("b"),
                        vec![
                            sym("and"),
                            vec![sym("xor"), vec![sym("shr"), sym("addr"), 3], vec![sym("shr"), sym("addr"), 11]],
                            63
                        ],
                        sym("srw"),
                        vec![sym("+"), sym("tbl"), vec![sym("*"), sym("b"), 8]],
                        sym("cv"),
                        vec![sym("$x40"), sym("tbl"), 512, vec![sym("*"), sym("b"), 8]]
                    ],
                    vec![
                        sym("wc"),
                        sym("ptr"),
                        vec![sym("i64->ptr"), vec![sym("$x40"), sym("tbl"), 2048, vec![sym("*"), sym("b"), 8]]]
                    ]
                ],
                vec![sym("call-ext-raw-void"), "AcquireSRWLockExclusive", 0, sym("srw")],
                vec![
                    sym("$x9"),
                    vec![sym("w"), vec![sym("load"), sym("i64"), sym("wc"), 0]],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("w"), 0],
                        vec![sym("call-ext-raw-void"), "WakeAllConditionVariable", 0, sym("cv")]
                    ],
                    vec![sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0, sym("srw")],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("w"), sym("count")],
                        vec![sym("ret"), sym("w")],
                        vec![sym("ret"), sym("count")]
                    ]
                ]
            ]
        ]
    ]
}

/// Initialize Winsock and translate PAL socket handles, addresses, and flags.
// local
fn xa_air_rt_pal_win_socket_helpers() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_win_wsa_ensure",
            None,
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("let*"),
                vec![
                    vec![sym("tbl"), sym("i64"), vec![sym("sym-addr"), "rt_pal_futex_table"]],
                    vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("tbl"), 1040]]]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), vec![sym("load-acq"), sym("i64"), sym("sp"), 0], 0],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("wsa"), sym("ptr"), vec![sym("alloca"), 408]],
                            vec![
                                sym("rc"),
                                sym("i64"),
                                vec![
                                    sym("sext"),
                                    sym("i64"),
                                    vec![
                                        sym("trunc"),
                                        sym("i32"),
                                        vec![sym("call-ext-raw"), "WSAStartup", 0, 514, vec![sym("ptr->i64"), sym("wsa")]]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rc"), 0], vec![sym("store-rel"), sym("i64"), sym("sp"), 0, 1]]
                    ]
                ]
            ],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_win_wsa_neg_errno",
            None,
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("e"),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "WSAGetLastError", 0]]
                    ]
                ],
                vec![sym("ret"), vec![sym("-"), 0, vec![sym("call"), "rt_pal_map_os_errno", sym("e")]]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_win_sock_of",
            vec![vec![sym("fd"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("call"), "rt_win_fd_kind", sym("fd")], 2],
                vec![sym("ret"), -1]
            ],
            vec![sym("ret"), vec![sym("call"), "rt_win_fd_to_handle", sym("fd")]]
        ],
        vec![
            sym("routine"),
            "rt_win_sa_in",
            vec![vec![sym("$x7"), sym("addr"), sym("len"), sym("tmp")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("$x14"),
                vec![
                    sym("or"),
                    vec![sym("=="), sym("addr"), 0],
                    vec![sym("<"), sym("len"), 2],
                    vec![sym(">"), sym("len"), 128]
                ],
                sym("addr")
            ],
            vec![
                sym("memcpy"),
                vec![sym("i64->ptr"), sym("tmp")],
                vec![sym("i64->ptr"), sym("addr")],
                sym("len")
            ],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("tmp")], 0]],
                    10
                ],
                vec![
                    sym("store"),
                    sym("i16"),
                    vec![sym("i64->ptr"), sym("tmp")],
                    0,
                    vec![sym("trunc"), sym("i16"), 23]
                ]
            ],
            vec![sym("ret"), sym("tmp")]
        ],
        vec![
            sym("routine"),
            "rt_win_sa_out",
            vec![vec![sym("addr"), sym("i64")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("if"),
                vec![sym("!="), sym("addr"), 0],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), vec![sym("i64->ptr"), sym("addr")], 0]],
                        23
                    ],
                    vec![
                        sym("store"),
                        sym("i16"),
                        vec![sym("i64->ptr"), sym("addr")],
                        0,
                        vec![sym("trunc"), sym("i16"), 10]
                    ]
                ]
            ],
            vec![sym("ret")]
        ],
        vec![
            sym("routine"),
            "rt_win_msg_flags",
            vec![vec![sym("fl"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("$x9"),
                vec![sym("w"), vec![sym("and"), sym("fl"), 3]],
                vec![
                    sym("$x12"),
                    vec![sym("and"), sym("fl"), 256],
                    vec![sym("set!"), sym("w"), vec![sym("or"), sym("w"), 8]]
                ],
                vec![sym("ret"), sym("w")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_win_sock_ready",
            vec![vec![sym("$x7"), sym("s"), sym("want")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![vec![sym("p"), sym("ptr"), vec![sym("alloca"), 16]]],
                vec![sym("store"), sym("i64"), sym("p"), 0, sym("s")],
                vec![sym("store"), sym("i16"), sym("p"), 8, vec![sym("trunc"), sym("i16"), sym("want")]],
                vec![sym("store"), sym("i16"), sym("p"), 10, vec![sym("trunc"), sym("i16"), 0]],
                vec![
                    sym("$x9"),
                    vec![
                        sym("rc"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![sym("call-ext-raw"), "WSAPoll", 0, vec![sym("ptr->i64"), sym("p")], 1, 0]
                            ]
                        ]
                    ],
                    vec![sym("if"), vec![sym(">"), sym("rc"), 0], vec![sym("ret"), 1], vec![sym("ret"), 0]]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_win_sock_flags",
            vec![vec![sym("$x7"), sym("s"), sym("fl")]],
            sym("->"),
            None,
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("if"),
                vec![sym("!="), vec![sym("and"), sym("fl"), 2048], 0],
                vec![
                    sym("let"),
                    vec![vec![sym("argp"), sym("ptr"), vec![sym("alloca"), 8]]],
                    vec![sym("store"), sym("i64"), sym("argp"), 0, 1],
                    vec![
                        sym("call-ext-raw-void"),
                        "ioctlsocket",
                        0,
                        sym("s"),
                        2147772030,
                        vec![sym("ptr->i64"), sym("argp")]
                    ]
                ]
            ],
            vec![sym("ret")]
        ]
    ]
}

/// Provide Winsock connection setup and datagram I/O.
// local
fn xa_air_rt_pal_win_socket_io() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_socket",
            vec![vec![sym("$x7"), sym("domain"), sym("stype"), sym("proto")]],
            sym("i64"),
            vec![sym("call-void"), "rt_win_wsa_ensure"],
            vec![
                sym("$x8"),
                vec![
                    sym("wd"),
                    vec![sym("if"), vec![sym("=="), sym("domain"), 10], 23, sym("domain")],
                    sym("s"),
                    vec![sym("call-ext-raw"), "socket", 0, sym("wd"), vec![sym("and"), sym("stype"), 15], sym("proto")]
                ],
                vec![sym("$x14"), vec![sym("=="), sym("s"), -1], vec![sym("call"), "rt_win_wsa_neg_errno"]],
                vec![sym("call-void"), "rt_win_sock_flags", sym("s"), sym("stype")],
                vec![
                    sym("$x9"),
                    vec![sym("fd"), vec![sym("call"), "rt_win_fd_alloc", sym("s"), 2]],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("fd"), 0],
                        vec![sym("call-ext-raw-void"), "closesocket", 0, sym("s")]
                    ],
                    vec![sym("ret"), sym("fd")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_bind",
            vec![vec![sym("$x7"), sym("fd"), sym("addr"), sym("addrlen")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![
                    vec![sym("s"), sym("i64"), vec![sym("call"), "rt_win_sock_of", sym("fd")]],
                    vec![sym("tmp"), sym("ptr"), vec![sym("alloca"), 128]]
                ],
                vec![sym("$x14"), vec![sym("=="), sym("s"), -1], -88],
                vec![
                    sym("$x9"),
                    vec![
                        sym("rc"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("call-ext-raw"),
                                    "bind",
                                    0,
                                    sym("s"),
                                    vec![sym("call"), "rt_win_sa_in", sym("addr"), sym("addrlen"), vec![sym("ptr->i64"), sym("tmp")]],
                                    sym("addrlen")
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("rc"), 0],
                        vec![sym("ret"), vec![sym("call"), "rt_win_wsa_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_listen",
            vec![vec![sym("$x7"), sym("fd"), sym("backlog")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("s"), vec![sym("call"), "rt_win_sock_of", sym("fd")]],
                vec![sym("$x14"), vec![sym("=="), sym("s"), -1], -88],
                vec![
                    sym("$x9"),
                    vec![
                        sym("rc"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "listen", 0, sym("s"), sym("backlog")]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("rc"), 0],
                        vec![sym("ret"), vec![sym("call"), "rt_win_wsa_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_accept",
            vec![vec![sym("$x7"), sym("fd"), sym("addr"), sym("addrlen_ptr"), sym("flags")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("ls"), vec![sym("call"), "rt_win_sock_of", sym("fd")]],
                vec![sym("$x14"), vec![sym("=="), sym("ls"), -1], -88],
                vec![
                    sym("$x9"),
                    vec![sym("s"), vec![sym("call-ext-raw"), "accept", 0, sym("ls"), sym("addr"), sym("addrlen_ptr")]],
                    vec![sym("$x14"), vec![sym("=="), sym("s"), -1], vec![sym("call"), "rt_win_wsa_neg_errno"]],
                    vec![sym("call-void"), "rt_win_sa_out", sym("addr")],
                    vec![sym("call-void"), "rt_win_sock_flags", sym("s"), sym("flags")],
                    vec![
                        sym("$x9"),
                        vec![sym("nfd"), vec![sym("call"), "rt_win_fd_alloc", sym("s"), 2]],
                        vec![
                            sym("if"),
                            vec![sym("<"), sym("nfd"), 0],
                            vec![sym("call-ext-raw-void"), "closesocket", 0, sym("s")]
                        ],
                        vec![sym("ret"), sym("nfd")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_connect",
            vec![vec![sym("$x7"), sym("fd"), sym("addr"), sym("addrlen")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![
                    vec![sym("s"), sym("i64"), vec![sym("call"), "rt_win_sock_of", sym("fd")]],
                    vec![sym("tmp"), sym("ptr"), vec![sym("alloca"), 128]]
                ],
                vec![sym("$x14"), vec![sym("=="), sym("s"), -1], -88],
                vec![
                    sym("$x9"),
                    vec![
                        sym("rc"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("call-ext-raw"),
                                    "connect",
                                    0,
                                    sym("s"),
                                    vec![sym("call"), "rt_win_sa_in", sym("addr"), sym("addrlen"), vec![sym("ptr->i64"), sym("tmp")]],
                                    sym("addrlen")
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("rc"), 0],
                        vec![sym("ret"), vec![sym("call"), "rt_win_wsa_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sendto",
            vec![vec![sym("$x7"), sym("fd"), sym("buf"), sym("n"), sym("flags"), sym("addr"), sym("addrlen")]],
            sym("i64"),
            vec![sym("if"), vec![sym("<"), sym("n"), 0], vec![sym("ret"), -22]],
            vec![
                sym("let"),
                vec![
                    vec![sym("s"), sym("i64"), vec![sym("call"), "rt_win_sock_of", sym("fd")]],
                    vec![sym("tmp"), sym("ptr"), vec![sym("alloca"), 128]],
                    vec![sym("cnt"), sym("i64"), sym("n")]
                ],
                vec![sym("$x14"), vec![sym("=="), sym("s"), -1], -88],
                vec![sym("$x15"), vec![sym(">"), sym("cnt"), 2147483647], sym("cnt"), 2147483647],
                vec![
                    sym("$x12"),
                    vec![sym("and"), sym("flags"), 64],
                    vec![sym("$x13"), vec![sym("call"), "rt_win_sock_ready", sym("s"), 16], vec![sym("ret"), -11]]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("rc"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("call-ext-raw"),
                                    "sendto",
                                    0,
                                    sym("s"),
                                    sym("buf"),
                                    sym("cnt"),
                                    vec![sym("call"), "rt_win_msg_flags", sym("flags")],
                                    vec![sym("call"), "rt_win_sa_in", sym("addr"), sym("addrlen"), vec![sym("ptr->i64"), sym("tmp")]],
                                    sym("addrlen")
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("rc"), 0],
                        vec![sym("ret"), vec![sym("call"), "rt_win_wsa_neg_errno"]],
                        vec![sym("ret"), sym("rc")]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_recvfrom",
            vec![vec![sym("$x7"), sym("fd"), sym("buf"), sym("n"), sym("flags"), sym("addr"), sym("addrlen_ptr")]],
            sym("i64"),
            vec![sym("if"), vec![sym("<"), sym("n"), 0], vec![sym("ret"), -22]],
            vec![
                sym("$x9"),
                vec![sym("s"), vec![sym("call"), "rt_win_sock_of", sym("fd")], sym("cnt"), sym("n")],
                vec![sym("$x14"), vec![sym("=="), sym("s"), -1], -88],
                vec![sym("$x15"), vec![sym(">"), sym("cnt"), 2147483647], sym("cnt"), 2147483647],
                vec![
                    sym("$x12"),
                    vec![sym("and"), sym("flags"), 64],
                    vec![sym("$x13"), vec![sym("call"), "rt_win_sock_ready", sym("s"), 256], vec![sym("ret"), -11]]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("rc"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("call-ext-raw"),
                                    "recvfrom",
                                    0,
                                    sym("s"),
                                    sym("buf"),
                                    sym("cnt"),
                                    vec![sym("call"), "rt_win_msg_flags", sym("flags")],
                                    sym("addr"),
                                    sym("addrlen_ptr")
                                ]
                            ]
                        ]
                    ],
                    vec![sym("$x14"), vec![sym("<"), sym("rc"), 0], vec![sym("call"), "rt_win_wsa_neg_errno"]],
                    vec![sym("call-void"), "rt_win_sa_out", sym("addr")],
                    vec![sym("ret"), sym("rc")]
                ]
            ]
        ]
    ]
}

/// Translate socket options and provide option access and shutdown.
// local
fn xa_air_rt_pal_win_socket_options() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_win_sol_opt",
            vec![vec![sym("opt"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("if"), vec![sym("=="), sym("opt"), 2], vec![sym("ret"), 4]],
            vec![sym("if"), vec![sym("=="), sym("opt"), 3], vec![sym("ret"), 4104]],
            vec![sym("if"), vec![sym("=="), sym("opt"), 4], vec![sym("ret"), 4103]],
            vec![sym("if"), vec![sym("=="), sym("opt"), 6], vec![sym("ret"), 32]],
            vec![sym("if"), vec![sym("=="), sym("opt"), 7], vec![sym("ret"), 4097]],
            vec![sym("if"), vec![sym("=="), sym("opt"), 8], vec![sym("ret"), 4098]],
            vec![sym("if"), vec![sym("=="), sym("opt"), 9], vec![sym("ret"), 8]],
            vec![sym("if"), vec![sym("=="), sym("opt"), 13], vec![sym("ret"), 128]],
            vec![sym("if"), vec![sym("=="), sym("opt"), 20], vec![sym("ret"), 4102]],
            vec![sym("if"), vec![sym("=="), sym("opt"), 21], vec![sym("ret"), 4101]],
            vec![sym("ret"), -1]
        ],
        vec![
            sym("routine"),
            "rt_pal_setsockopt",
            vec![vec![sym("$x7"), sym("fd"), sym("level"), sym("optname"), sym("optval"), sym("optlen")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("$x2"),
                        sym("s"),
                        vec![sym("call"), "rt_win_sock_of", sym("fd")],
                        sym("wl"),
                        sym("level"),
                        sym("wo"),
                        sym("optname"),
                        sym("vp"),
                        sym("optval"),
                        sym("vl"),
                        sym("optlen")
                    ],
                    vec![sym("tmp"), sym("ptr"), vec![sym("alloca"), 16]]
                ],
                vec![sym("$x14"), vec![sym("=="), sym("s"), -1], -88],
                vec![
                    sym("$x11"),
                    vec![sym("=="), sym("level"), 1],
                    vec![sym("$x10"), sym("wl"), 65535, sym("wo"), vec![sym("call"), "rt_win_sol_opt", sym("optname")]],
                    vec![sym("if"), vec![sym("<"), sym("wo"), 0], vec![sym("ret"), -92]],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            vec![sym("or"), vec![sym("=="), sym("optname"), 20], vec![sym("=="), sym("optname"), 21]],
                            vec![sym(">="), sym("optlen"), 16]
                        ],
                        vec![
                            sym("let*"),
                            vec![
                                vec![sym("tv"), sym("ptr"), vec![sym("i64->ptr"), sym("optval")]],
                                vec![
                                    sym("ms"),
                                    sym("i64"),
                                    vec![
                                        sym("$x22"),
                                        vec![sym("load"), sym("i64"), sym("tv"), 0],
                                        1000,
                                        vec![sym("sdiv"), vec![sym("load"), sym("i64"), sym("tv"), 8], 1000]
                                    ]
                                ]
                            ],
                            vec![
                                sym("$x15"),
                                vec![
                                    sym("and"),
                                    vec![sym("=="), sym("ms"), 0],
                                    vec![sym(">"), vec![sym("load"), sym("i64"), sym("tv"), 8], 0]
                                ],
                                sym("ms"),
                                1
                            ],
                            vec![sym("store"), sym("i32"), sym("tmp"), 0, vec![sym("trunc"), sym("i32"), sym("ms")]],
                            vec![sym("$x10"), sym("vp"), vec![sym("ptr->i64"), sym("tmp")], sym("vl"), 4]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("=="), sym("optname"), 13], vec![sym(">="), sym("optlen"), 8]],
                        vec![
                            sym("let"),
                            vec![vec![sym("lp"), sym("ptr"), vec![sym("i64->ptr"), sym("optval")]]],
                            vec![
                                sym("store"),
                                sym("i16"),
                                sym("tmp"),
                                0,
                                vec![sym("trunc"), sym("i16"), vec![sym("load"), sym("i32"), sym("lp"), 0]]
                            ],
                            vec![
                                sym("store"),
                                sym("i16"),
                                sym("tmp"),
                                2,
                                vec![sym("trunc"), sym("i16"), vec![sym("load"), sym("i32"), sym("lp"), 4]]
                            ],
                            vec![sym("$x10"), sym("vp"), vec![sym("ptr->i64"), sym("tmp")], sym("vl"), 4]
                        ]
                    ]
                ],
                vec![
                    sym("$x15"),
                    vec![sym("and"), vec![sym("=="), sym("level"), 41], vec![sym("=="), sym("optname"), 26]],
                    sym("wo"),
                    27
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("rc"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![sym("call-ext-raw"), "setsockopt", 0, sym("s"), sym("wl"), sym("wo"), sym("vp"), sym("vl")]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("rc"), 0],
                        vec![sym("ret"), vec![sym("call"), "rt_win_wsa_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_getsockopt",
            vec![vec![sym("$x7"), sym("fd"), sym("level"), sym("optname"), sym("optval"), sym("optlen_ptr")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![
                    sym("s"),
                    vec![sym("call"), "rt_win_sock_of", sym("fd")],
                    sym("wl"),
                    sym("level"),
                    sym("wo"),
                    sym("optname")
                ],
                vec![sym("$x14"), vec![sym("=="), sym("s"), -1], -88],
                vec![
                    sym("$x11"),
                    vec![sym("=="), sym("level"), 1],
                    vec![sym("$x10"), sym("wl"), 65535, sym("wo"), vec![sym("call"), "rt_win_sol_opt", sym("optname")]],
                    vec![sym("if"), vec![sym("<"), sym("wo"), 0], vec![sym("ret"), -92]]
                ],
                vec![
                    sym("$x15"),
                    vec![sym("and"), vec![sym("=="), sym("level"), 41], vec![sym("=="), sym("optname"), 26]],
                    sym("wo"),
                    27
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("rc"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![
                                    sym("call-ext-raw"),
                                    "getsockopt",
                                    0,
                                    sym("s"),
                                    sym("wl"),
                                    sym("wo"),
                                    sym("optval"),
                                    sym("optlen_ptr")
                                ]
                            ]
                        ]
                    ],
                    vec![sym("$x14"), vec![sym("<"), sym("rc"), 0], vec![sym("call"), "rt_win_wsa_neg_errno"]],
                    vec![
                        sym("if"),
                        vec![sym("and"), vec![sym("=="), sym("level"), 1], vec![sym("=="), sym("optname"), 4]],
                        vec![
                            sym("$x9"),
                            vec![sym("ev"), vec![sym("$x29"), vec![sym("i64->ptr"), sym("optval")], 0]],
                            vec![
                                sym("store"),
                                sym("i32"),
                                vec![sym("i64->ptr"), sym("optval")],
                                0,
                                vec![sym("trunc"), sym("i32"), vec![sym("call"), "rt_pal_map_os_errno", sym("ev")]]
                            ]
                        ]
                    ],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_getsockname",
            vec![vec![sym("$x7"), sym("fd"), sym("addr"), sym("addrlen_ptr")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("s"), vec![sym("call"), "rt_win_sock_of", sym("fd")]],
                vec![sym("$x14"), vec![sym("=="), sym("s"), -1], -88],
                vec![
                    sym("$x9"),
                    vec![
                        sym("rc"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![sym("call-ext-raw"), "getsockname", 0, sym("s"), sym("addr"), sym("addrlen_ptr")]
                            ]
                        ]
                    ],
                    vec![sym("$x14"), vec![sym("<"), sym("rc"), 0], vec![sym("call"), "rt_win_wsa_neg_errno"]],
                    vec![sym("call-void"), "rt_win_sa_out", sym("addr")],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_getpeername",
            vec![vec![sym("$x7"), sym("fd"), sym("addr"), sym("addrlen_ptr")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("s"), vec![sym("call"), "rt_win_sock_of", sym("fd")]],
                vec![sym("$x14"), vec![sym("=="), sym("s"), -1], -88],
                vec![
                    sym("$x9"),
                    vec![
                        sym("rc"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![
                                sym("trunc"),
                                sym("i32"),
                                vec![sym("call-ext-raw"), "getpeername", 0, sym("s"), sym("addr"), sym("addrlen_ptr")]
                            ]
                        ]
                    ],
                    vec![sym("$x14"), vec![sym("<"), sym("rc"), 0], vec![sym("call"), "rt_win_wsa_neg_errno"]],
                    vec![sym("call-void"), "rt_win_sa_out", sym("addr")],
                    vec![sym("ret"), 0]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_shutdown",
            vec![vec![sym("$x7"), sym("fd"), sym("how")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("s"), vec![sym("call"), "rt_win_sock_of", sym("fd")]],
                vec![sym("$x14"), vec![sym("=="), sym("s"), -1], -88],
                vec![
                    sym("$x9"),
                    vec![
                        sym("rc"),
                        vec![
                            sym("sext"),
                            sym("i64"),
                            vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "shutdown", 0, sym("s"), sym("how")]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("<"), sym("rc"), 0],
                        vec![sym("ret"), vec![sym("call"), "rt_win_wsa_neg_errno"]],
                        vec![sym("ret"), 0]
                    ]
                ]
            ]
        ]
    ]
}

/// Translate poll event masks and poll Win32 sockets.
// local
fn xa_air_rt_pal_win_poll() -> Val {
    vec![vec![
        sym("routine"),
        "rt_win_poll_rev",
        vec![vec![sym("w"), sym("i64")]],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("no-tc")],
        vec![
            sym("let"),
            vec![vec![sym("r"), sym("i64"), 0]],
            vec![
                sym("$x12"),
                vec![sym("and"), sym("w"), 768],
                vec![sym("set!"), sym("r"), vec![sym("or"), sym("r"), 1]]
            ],
            vec![
                sym("$x12"),
                vec![sym("and"), sym("w"), 1024],
                vec![sym("set!"), sym("r"), vec![sym("or"), sym("r"), 2]]
            ],
            vec![
                sym("$x12"),
                vec![sym("and"), sym("w"), 48],
                vec![sym("set!"), sym("r"), vec![sym("or"), sym("r"), 4]]
            ],
            vec![
                sym("$x12"),
                vec![sym("and"), sym("w"), 1],
                vec![sym("set!"), sym("r"), vec![sym("or"), sym("r"), 8]]
            ],
            vec![
                sym("$x12"),
                vec![sym("and"), sym("w"), 2],
                vec![sym("set!"), sym("r"), vec![sym("or"), sym("r"), 16]]
            ],
            vec![
                sym("$x12"),
                vec![sym("and"), sym("w"), 4],
                vec![sym("set!"), sym("r"), vec![sym("or"), sym("r"), 32]]
            ],
            vec![sym("ret"), sym("r")]
        ]
    ], vec![
        sym("routine"),
        "rt_pal_poll",
        vec![vec![sym("$x7"), sym("fds"), sym("nfds"), sym("timeout_ms")]],
        sym("i64"),
        vec![
            sym("if"),
            vec![sym("or"), vec![sym("<"), sym("nfds"), 0], vec![sym(">"), sym("nfds"), 64]],
            vec![sym("ret"), -22]
        ],
        vec![
            sym("let"),
            vec![
                vec![sym("wp"), sym("ptr"), vec![sym("alloca"), 1024]],
                vec![sym("$x2"), sym("i"), 0, sym("nsock"), 0, sym("nready"), 0]
            ],
            vec![
                sym("while"),
                vec![sym("<"), sym("i"), sym("nfds")],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("lp"),
                            sym("ptr"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("fds"), vec![sym("*"), sym("i"), 8]]]
                        ],
                        vec![
                            sym("$x2"),
                            sym("fd"),
                            vec![sym("sext"), sym("i64"), vec![sym("load"), sym("i32"), sym("lp"), 0]],
                            sym("ev"),
                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("lp"), 4]]
                        ],
                        vec![
                            sym("wq"),
                            sym("ptr"),
                            vec![
                                sym("i64->ptr"),
                                vec![sym("+"), vec![sym("ptr->i64"), sym("wp")], vec![sym("*"), sym("i"), 16]]
                            ]
                        ]
                    ],
                    vec![sym("store"), sym("i16"), sym("lp"), 6, vec![sym("trunc"), sym("i16"), 0]],
                    vec![sym("store"), sym("i64"), sym("wq"), 0, -1],
                    vec![sym("store"), sym("i16"), sym("wq"), 8, vec![sym("trunc"), sym("i16"), 0]],
                    vec![sym("store"), sym("i16"), sym("wq"), 10, vec![sym("trunc"), sym("i16"), 0]],
                    vec![
                        sym("if"),
                        vec![sym(">="), sym("fd"), 0],
                        vec![
                            sym("$x9"),
                            vec![sym("k"), vec![sym("call"), "rt_win_fd_kind", sym("fd")]],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("k"), 2],
                                vec![
                                    sym("$x9"),
                                    vec![sym("wev"), 0],
                                    vec![
                                        sym("$x12"),
                                        vec![sym("and"), sym("ev"), 1],
                                        vec![sym("set!"), sym("wev"), vec![sym("or"), sym("wev"), 256]]
                                    ],
                                    vec![
                                        sym("$x12"),
                                        vec![sym("and"), sym("ev"), 4],
                                        vec![sym("set!"), sym("wev"), vec![sym("or"), sym("wev"), 16]]
                                    ],
                                    vec![sym("store"), sym("i64"), sym("wq"), 0, vec![sym("call"), "rt_win_fd_to_handle", sym("fd")]],
                                    vec![sym("store"), sym("i16"), sym("wq"), 8, vec![sym("trunc"), sym("i16"), sym("wev")]],
                                    vec![sym("$x23"), sym("nsock"), 1]
                                ],
                                vec![
                                    sym("$x13"),
                                    sym("k"),
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i16"), sym("lp"), 6, vec![sym("trunc"), sym("i16"), 32]],
                                        vec![sym("$x23"), sym("nready"), 1]
                                    ],
                                    vec![
                                        sym("$x9"),
                                        vec![sym("rv"), vec![sym("and"), sym("ev"), 5]],
                                        vec![
                                            sym("$x12"),
                                            sym("rv"),
                                            vec![
                                                sym("progn"),
                                                vec![sym("store"), sym("i16"), sym("lp"), 6, vec![sym("trunc"), sym("i16"), sym("rv")]],
                                                vec![sym("$x23"), sym("nready"), 1]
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
            vec![
                sym("$x13"),
                sym("nsock"),
                vec![
                    sym("progn"),
                    vec![
                        sym("$x13"),
                        sym("nready"),
                        vec![
                            sym("if"),
                            vec![sym(">"), sym("timeout_ms"), 0],
                            vec![sym("call-ext-raw-void"), "Sleep", 0, sym("timeout_ms")],
                            vec![
                                sym("if"),
                                vec![sym("<"), sym("timeout_ms"), 0],
                                vec![sym("call-ext-raw-void"), "Sleep", 0, 4294967295]
                            ]
                        ]
                    ],
                    vec![sym("ret"), sym("nready")]
                ]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("rc"),
                    vec![
                        sym("sext"),
                        sym("i64"),
                        vec![
                            sym("trunc"),
                            sym("i32"),
                            vec![
                                sym("call-ext-raw"),
                                "WSAPoll",
                                0,
                                vec![sym("ptr->i64"), sym("wp")],
                                sym("nfds"),
                                vec![sym("if"), vec![sym(">"), sym("nready"), 0], 0, sym("timeout_ms")]
                            ]
                        ]
                    ]
                ],
                vec![sym("$x14"), vec![sym("<"), sym("rc"), 0], vec![sym("call"), "rt_win_wsa_neg_errno"]],
                vec![sym("set!"), sym("i"), 0],
                vec![
                    sym("while"),
                    vec![sym("<"), sym("i"), sym("nfds")],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("wq"),
                                sym("ptr"),
                                vec![
                                    sym("i64->ptr"),
                                    vec![sym("+"), vec![sym("ptr->i64"), sym("wp")], vec![sym("*"), sym("i"), 16]]
                                ]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), vec![sym("load"), sym("i64"), sym("wq"), 0], -1],
                            vec![
                                sym("$x9"),
                                vec![
                                    sym("lr"),
                                    vec![
                                        sym("call"),
                                        "rt_win_poll_rev",
                                        vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i16"), sym("wq"), 10]]
                                    ]
                                ],
                                vec![
                                    sym("$x12"),
                                    sym("lr"),
                                    vec![
                                        sym("progn"),
                                        vec![
                                            sym("store"),
                                            sym("i16"),
                                            vec![sym("i64->ptr"), vec![sym("+"), sym("fds"), vec![sym("*"), sym("i"), 8]]],
                                            6,
                                            vec![sym("trunc"), sym("i16"), sym("lr")]
                                        ],
                                        vec![sym("$x23"), sym("nready"), 1]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![sym("set!"), sym("i"), vec![sym("+"), sym("i"), 1]]
                ],
                vec![sym("ret"), sym("nready")]
            ]
        ]
    ]]
}

/// Bridge the legacy Linux syscall surface or report unsupported calls.
// local
fn xa_air_rt_pal_win_compat() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_sys_mmap",
            vec![vec![sym("$x7"), sym("addr"), sym("sz"), sym("prot"), sym("flags"), sym("fd"), sym("off")]],
            sym("i64"),
            vec![
                sym("$x14"),
                vec![sym("!="), vec![sym("and"), sym("flags"), 32], 0],
                vec![sym("call"), "rt_pal_mmap_anon", sym("sz")]
            ],
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_openat",
            vec![vec![sym("$x7"), sym("dirfd"), sym("path"), sym("lfl"), sym("mode")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("pf"), vec![sym("and"), sym("lfl"), 3]],
                vec![
                    sym("$x15"),
                    vec![sym("!="), vec![sym("and"), sym("lfl"), 64], 0],
                    sym("pf"),
                    vec![sym("or"), sym("pf"), 4]
                ],
                vec![
                    sym("$x15"),
                    vec![sym("!="), vec![sym("and"), sym("lfl"), 512], 0],
                    sym("pf"),
                    vec![sym("or"), sym("pf"), 8]
                ],
                vec![
                    sym("$x15"),
                    vec![sym("!="), vec![sym("and"), sym("lfl"), 1024], 0],
                    sym("pf"),
                    vec![sym("or"), sym("pf"), 16]
                ],
                vec![sym("ret"), vec![sym("call"), "rt_pal_open", sym("path"), sym("pf"), sym("mode")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_getrandom",
            vec![vec![sym("$x7"), sym("buf"), sym("n"), sym("flags")]],
            sym("i64"),
            vec![sym("ret"), vec![sym("call"), "rt_pal_getrandom", sym("buf"), sym("n")]]
        ],
        vec![
            sym("routine"),
            "rt_win_ft_sum_ns",
            vec![vec![sym("$x7"), sym("kp"), sym("up")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("ret"),
                vec![sym("*"), vec![sym("+"), vec![sym("$x6"), sym("kp"), 0], vec![sym("$x6"), sym("up"), 0]], 100]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_clock_gettime",
            vec![vec![sym("$x7"), sym("clk"), sym("ts_i")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![vec![sym("ns"), sym("i64"), 0], vec![sym("fb"), sym("ptr"), vec![sym("alloca"), 32]]],
                vec![
                    sym("if"),
                    vec![sym("or"), vec![sym("=="), sym("clk"), 0], vec![sym("=="), sym("clk"), 5]],
                    vec![
                        sym("progn"),
                        vec![
                            sym("call-ext-raw-void"),
                            "GetSystemTimePreciseAsFileTime",
                            0,
                            vec![sym("ptr->i64"), sym("fb")]
                        ],
                        vec![
                            sym("set!"),
                            sym("ns"),
                            vec![sym("*"), vec![sym("-"), vec![sym("load"), sym("i64"), sym("fb"), 0], 116444736000000000], 100]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("=="), sym("clk"), 1],
                            vec![sym("=="), sym("clk"), 4],
                            vec![sym("=="), sym("clk"), 6],
                            vec![sym("=="), sym("clk"), 7]
                        ],
                        vec![sym("set!"), sym("ns"), vec![sym("call"), "rt_pal_clock_ns"]],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("=="), sym("clk"), 2], vec![sym("=="), sym("clk"), 3]],
                            vec![
                                sym("$x8"),
                                vec![
                                    sym("hp"),
                                    vec![sym("if"), vec![sym("=="), sym("clk"), 2], -1, -2],
                                    sym("b"),
                                    vec![sym("ptr->i64"), sym("fb")],
                                    sym("ok"),
                                    vec![
                                        sym("if"),
                                        vec![sym("=="), sym("clk"), 2],
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![
                                                sym("trunc"),
                                                sym("i32"),
                                                vec![
                                                    sym("call-ext-raw"),
                                                    "GetProcessTimes",
                                                    0,
                                                    sym("hp"),
                                                    sym("b"),
                                                    vec![sym("+"), sym("b"), 8],
                                                    vec![sym("+"), sym("b"), 16],
                                                    vec![sym("+"), sym("b"), 24]
                                                ]
                                            ]
                                        ],
                                        vec![
                                            sym("zext"),
                                            sym("i64"),
                                            vec![
                                                sym("trunc"),
                                                sym("i32"),
                                                vec![
                                                    sym("call-ext-raw"),
                                                    "GetThreadTimes",
                                                    0,
                                                    sym("hp"),
                                                    sym("b"),
                                                    vec![sym("+"), sym("b"), 8],
                                                    vec![sym("+"), sym("b"), 16],
                                                    vec![sym("+"), sym("b"), 24]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                vec![sym("$x14"), vec![sym("=="), sym("ok"), 0], vec![sym("call"), "rt_pal_neg_errno"]],
                                vec![
                                    sym("set!"),
                                    sym("ns"),
                                    vec![sym("call"), "rt_win_ft_sum_ns", vec![sym("+"), sym("b"), 16], vec![sym("+"), sym("b"), 24]]
                                ]
                            ],
                            vec![sym("ret"), -22]
                        ]
                    ]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("tsp"), sym("ptr"), vec![sym("i64->ptr"), sym("ts_i")]]],
                    vec![
                        sym("$x3"),
                        sym("tsp"),
                        0,
                        vec![sym("sdiv"), sym("ns"), 1000000000],
                        8,
                        vec![sym("srem"), sym("ns"), 1000000000]
                    ]
                ],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_nanosleep",
            vec![vec![sym("$x7"), sym("req"), sym("rem")]],
            sym("i64"),
            vec![
                sym("let*"),
                vec![
                    vec![sym("rp"), sym("ptr"), vec![sym("i64->ptr"), sym("req")]],
                    vec![
                        sym("ns"),
                        sym("i64"),
                        vec![
                            sym("$x22"),
                            vec![sym("load"), sym("i64"), sym("rp"), 0],
                            1000000000,
                            vec![sym("load"), sym("i64"), sym("rp"), 8]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("call"), "rt_pal_nanosleep", sym("ns")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_futex",
            vec![vec![sym("$x7"), sym("addr"), sym("op"), sym("val"), sym("ts_i"), sym("u2"), sym("v3")]],
            sym("i64"),
            vec![
                sym("let"),
                vec![vec![sym("cmd"), sym("i64"), vec![sym("and"), sym("op"), 127]]],
                vec![
                    sym("$x13"),
                    sym("cmd"),
                    vec![
                        sym("$x9"),
                        vec![sym("tns"), -1],
                        vec![
                            sym("$x12"),
                            sym("ts_i"),
                            vec![
                                sym("let*"),
                                vec![
                                    vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("ts_i")]],
                                    vec![
                                        sym("$x2"),
                                        sym("sec"),
                                        vec![sym("load"), sym("i64"), sym("tp"), 0],
                                        sym("nsec"),
                                        vec![sym("load"), sym("i64"), sym("tp"), 8]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("or"),
                                        vec![sym("<"), sym("sec"), 0],
                                        vec![sym("<"), sym("nsec"), 0],
                                        vec![sym(">="), sym("nsec"), 1000000000]
                                    ],
                                    vec![sym("ret"), -22]
                                ],
                                vec![
                                    sym("set!"),
                                    sym("tns"),
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("or"),
                                            vec![sym(">"), sym("sec"), 9223372036],
                                            vec![sym("and"), vec![sym("=="), sym("sec"), 9223372036], vec![sym(">"), sym("nsec"), 854775807]]
                                        ],
                                        9223372036854775807,
                                        vec![sym("+"), vec![sym("*"), sym("sec"), 1000000000], sym("nsec")]
                                    ]
                                ]
                            ]
                        ],
                        vec![sym("ret"), vec![sym("call"), "rt_pal_futex_wait", sym("addr"), sym("val"), sym("tns")]]
                    ]
                ],
                vec![
                    sym("$x14"),
                    vec![sym("=="), sym("cmd"), 1],
                    vec![sym("call"), "rt_pal_futex_wake", sym("addr"), sym("val")]
                ],
                vec![sym("ret"), -38]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_fcntl",
            vec![vec![sym("$x7"), sym("fd"), sym("cmd"), sym("arg")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_accept4",
            vec![vec![sym("$x7"), sym("fd"), sym("addr"), sym("addrlen"), sym("flags")]],
            sym("i64"),
            vec![
                sym("ret"),
                vec![sym("call"), "rt_pal_accept", sym("fd"), sym("addr"), sym("addrlen"), sym("flags")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_ppoll",
            vec![vec![sym("$x7"), sym("fds"), sym("nfds"), sym("ts_i"), sym("sm"), sym("ssz")]],
            sym("i64"),
            vec![
                sym("$x9"),
                vec![sym("ms"), -1],
                vec![
                    sym("$x12"),
                    sym("ts_i"),
                    vec![
                        sym("let"),
                        vec![vec![sym("tp"), sym("ptr"), vec![sym("i64->ptr"), sym("ts_i")]]],
                        vec![
                            sym("set!"),
                            sym("ms"),
                            vec![
                                sym("+"),
                                vec![sym("*"), vec![sym("load"), sym("i64"), sym("tp"), 0], 1000],
                                vec![sym("sdiv"), vec![sym("load"), sym("i64"), sym("tp"), 8], 1000000]
                            ]
                        ]
                    ]
                ],
                vec![sym("ret"), vec![sym("call"), "rt_pal_poll", sym("fds"), sym("nfds"), sym("ms")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_pipe2",
            vec![vec![sym("$x7"), sym("fds"), sym("flags")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_mkdirat",
            vec![vec![sym("$x7"), sym("dirfd"), sym("path"), sym("mode")]],
            sym("i64"),
            vec![sym("ret"), vec![sym("call"), "rt_pal_mkdir", sym("path"), sym("mode")]]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_unlinkat",
            vec![vec![sym("$x7"), sym("dirfd"), sym("path"), sym("flags")]],
            sym("i64"),
            vec![sym("ret"), vec![sym("call"), "rt_pal_unlink", sym("path")]]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_renameat",
            vec![vec![sym("$x7"), sym("d1"), sym("src"), sym("d2"), sym("dst")]],
            sym("i64"),
            vec![sym("ret"), vec![sym("call"), "rt_pal_rename", sym("src"), sym("dst")]]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_readlinkat",
            vec![vec![sym("$x7"), sym("dirfd"), sym("path"), sym("buf"), sym("buflen")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_fchmod",
            vec![vec![sym("$x7"), sym("fd"), sym("mode")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_fchmodat",
            vec![vec![sym("$x7"), sym("dirfd"), sym("path"), sym("mode"), sym("flags")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_wait4",
            vec![vec![sym("$x7"), sym("pid"), sym("st_ptr"), sym("opts"), sym("ru")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_kill",
            vec![vec![sym("$x7"), sym("pid"), sym("sig")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_dup3",
            vec![vec![sym("$x7"), sym("oldfd"), sym("newfd"), sym("flags")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_ioctl",
            vec![vec![sym("$x7"), sym("fd"), sym("req"), sym("arg")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_sigaction",
            vec![vec![sym("$x7"), sym("sig"), sym("act"), sym("oldact"), sym("sigsetsize")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_prlimit64",
            vec![vec![sym("$x7"), sym("pid"), sym("res"), sym("newlim"), sym("oldlim")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_getrlimit",
            vec![vec![sym("$x7"), sym("res"), sym("rlim")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_statx",
            vec![vec![sym("$x7"), sym("dirfd"), sym("path"), sym("flags"), sym("mask"), sym("out_buf")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ],
        vec![
            sym("routine"),
            "rt_pal_sys_fstatat",
            vec![vec![sym("$x7"), sym("dirfd"), sym("path"), sym("out_buf"), sym("flags")]],
            sym("i64"),
            vec![sym("ret"), -38]
        ]
    ]
}

/// Initialize library TLS and attach caller threads under the lifecycle lock.
// local
fn xa_air_rt_pal_win_init_and_attach() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_lib_ensure_init_locked",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("st"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                            0
                        ]
                    ]
                ],
                vec![sym("if"), vec![sym("=="), sym("st"), 1], vec![sym("ret"), 0]],
                vec![sym("if"), vec![sym("!="), sym("st"), 0], vec![sym("ret"), -1]]
            ],
            vec![
                sym("let"),
                vec![vec![sym("frc"), sym("i64"), vec![sym("call"), "rt_pal_futex_table_init"]]],
                vec![
                    sym("$x11"),
                    vec![sym("!="), sym("frc"), 0],
                    vec![
                        sym("call-void"),
                        "rt_lib_set_init_err",
                        vec![
                            sym("+"),
                            vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_init_fail"]], 2],
                            16
                        ]
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                        0,
                        -1
                    ],
                    vec![sym("ret"), -1]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("itc"), sym("i64"), vec![sym("call"), "rt_lib_alloc_tc_raw", 1]]],
                vec![
                    sym("$x11"),
                    vec![sym("=="), sym("itc"), 0],
                    vec![sym("call-void"), "rt_pal_futex_table_destroy"],
                    vec![
                        sym("call-void"),
                        "rt_lib_set_init_err",
                        vec![
                            sym("+"),
                            vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_init_fail"]], 2],
                            16
                        ]
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                        0,
                        -1
                    ],
                    vec![sym("ret"), -1]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("irc"), sym("i64"), vec![sym("call"), "rt_lib_run_init_on_tc", sym("itc")]]],
                    vec![
                        sym("$x12"),
                        sym("irc"),
                        vec![
                            sym("progn"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![
                                        sym("zext"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), vec![sym("+"), sym("itc"), 65536]], 0]
                                    ],
                                    0
                                ],
                                vec![sym("call-void"), "rt_lib_set_init_err", vec![sym("+"), sym("itc"), 65536]],
                                vec![
                                    sym("call-void"),
                                    "rt_lib_set_init_err",
                                    vec![
                                        sym("+"),
                                        vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_init_fail"]], 2],
                                        16
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_lib_tc_free", sym("itc")],
                            vec![
                                sym("let"),
                                vec![
                                    vec![
                                        sym("sb"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![sym("!="), sym("sb"), 0],
                                    vec![
                                        sym("progn"),
                                        vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0, 0],
                                        vec![sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 135168]
                                    ]
                                ]
                            ],
                            vec![sym("call-void"), "rt_lib_free_perm_slabs"],
                            vec![sym("call-void"), "rt_pal_futex_table_destroy"],
                            vec![
                                sym("store-rel"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                                0,
                                -1
                            ],
                            vec![sym("ret"), -1]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_lib_tc_free", sym("itc")]
            ],
            vec![
                sym("$x9"),
                vec![
                    sym("tidx"),
                    vec![
                        sym("zext"),
                        sym("i64"),
                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "TlsAlloc", 0]]
                    ]
                ],
                vec![
                    sym("$x11"),
                    vec![sym("=="), sym("tidx"), 4294967295],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("sb"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("!="), sym("sb"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0, 0],
                                vec![sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 135168]
                            ]
                        ]
                    ],
                    vec![sym("call-void"), "rt_pal_futex_table_destroy"],
                    vec![sym("call-void"), "rt_lib_free_perm_slabs"],
                    vec![
                        sym("call-void"),
                        "rt_lib_set_init_err",
                        vec![
                            sym("+"),
                            vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_init_fail"]], 2],
                            16
                        ]
                    ],
                    vec![
                        sym("store-rel"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                        0,
                        -1
                    ],
                    vec![sym("ret"), -1]
                ],
                vec![
                    sym("store"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]],
                    0,
                    sym("tidx")
                ]
            ],
            vec![
                sym("store-rel"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_const_frozen"]],
                0,
                1
            ],
            vec![
                sym("store-rel"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_multicore_active"]],
                0,
                1
            ],
            vec![
                sym("store"),
                sym("i8"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_errbuf"]],
                0,
                vec![sym("trunc"), sym("i8"), 0]
            ],
            vec![
                sym("store-rel"),
                sym("i64"),
                vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                0,
                1
            ],
            vec![sym("ret"), 0]
        ],
        vec![
            sym("routine"),
            "rt_lib_init",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("call-void"), "rt_lib_lock_acquire"],
            vec![
                sym("$x9"),
                vec![sym("rc"), vec![sym("call"), "rt_lib_ensure_init_locked"]],
                vec![sym("call-void"), "rt_lib_lock_release"],
                vec![sym("ret"), sym("rc")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_attach_tc_slow",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("call-void"), "rt_lib_lock_acquire"],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("st"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                            0
                        ]
                    ]
                ],
                vec![
                    sym("$x13"),
                    sym("st"),
                    vec![
                        sym("$x9"),
                        vec![sym("irc"), vec![sym("call"), "rt_lib_ensure_init_locked"]],
                        vec![
                            sym("$x12"),
                            sym("irc"),
                            vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), 0]]
                        ]
                    ],
                    vec![
                        sym("$x11"),
                        vec![sym("!="), sym("st"), 1],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("st"), -2],
                            vec![
                                sym("call-void"),
                                "rt_lib_set_init_err",
                                vec![
                                    sym("+"),
                                    vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_shutdown_msg"]], 2],
                                    16
                                ]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_lock_release"],
                        vec![sym("ret"), 0]
                    ]
                ]
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("key"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0],
                    sym("tc0"),
                    vec![sym("call-ext-raw"), "TlsGetValue", 0, sym("key")]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("tc0"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), sym("tc0")]]
                ],
                vec![
                    sym("let"),
                    vec![vec![sym("tc"), sym("i64"), vec![sym("call"), "rt_lib_alloc_tc_raw", 1]]],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("tc"), 0],
                        vec![
                            sym("progn"),
                            vec![
                                sym("call-void"),
                                "rt_lib_set_init_err",
                                vec![
                                    sym("+"),
                                    vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_attach_fail"]], 2],
                                    16
                                ]
                            ],
                            vec![sym("call-void"), "rt_lib_lock_release"],
                            vec![sym("ret"), 0]
                        ]
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("ok"),
                            vec![
                                sym("zext"),
                                sym("i64"),
                                vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "TlsSetValue", 0, sym("key"), sym("tc")]]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("=="), sym("ok"), 0],
                            vec![
                                sym("progn"),
                                vec![sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                vec![
                                    sym("call-void"),
                                    "rt_lib_set_init_err",
                                    vec![
                                        sym("+"),
                                        vec![sym("-"), vec![sym("val->i64"), vec![sym("data"), "rt_d_lib_attach_fail"]], 2],
                                        16
                                    ]
                                ],
                                vec![sym("call-void"), "rt_lib_lock_release"],
                                vec![sym("ret"), 0]
                            ]
                        ]
                    ],
                    vec![
                        sym("let"),
                        vec![vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_count"]]]],
                        vec![
                            sym("store"),
                            sym("i64"),
                            sym("cp"),
                            0,
                            vec![sym("+"), vec![sym("load"), sym("i64"), sym("cp"), 0], 1]
                        ]
                    ],
                    vec![sym("call-void"), "rt_lib_lock_release"],
                    vec![sym("ret"), sym("tc")]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_attach_tc",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                        0
                    ],
                    1
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("key"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0],
                        sym("tc"),
                        vec![sym("call-ext-raw"), "TlsGetValue", 0, sym("key")]
                    ],
                    vec![sym("if"), vec![sym("!="), sym("tc"), 0], vec![sym("ret"), sym("tc")]]
                ]
            ],
            vec![sym("tailcall"), "rt_lib_attach_tc_slow"]
        ]
    ]
}

/// Detach threads, tear down library TLS, and report the last error.
// local
fn xa_air_rt_pal_win_shutdown_and_error() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_lib_thread_detach",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("call-void"), "rt_lib_lock_acquire"],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                        0
                    ],
                    1
                ],
                vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), 0]]
            ],
            vec![
                sym("$x8"),
                vec![
                    sym("key"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0],
                    sym("tc"),
                    vec![sym("call-ext-raw"), "TlsGetValue", 0, sym("key")]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("tc"), 0],
                    vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("or"),
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70040]], 0],
                            0
                        ],
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70072]], 0],
                            0
                        ]
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), -1]]
                ],
                vec![
                    sym("$x9"),
                    vec![
                        sym("ok"),
                        vec![
                            sym("zext"),
                            sym("i64"),
                            vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "TlsSetValue", 0, sym("key"), 0]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("ok"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), -1]]
                    ]
                ],
                vec![sym("call-void"), "rt_lib_lock_release"],
                vec![sym("call-void"), "rt_lib_tc_free", sym("tc")],
                vec![sym("call-void"), "rt_lib_lock_acquire"],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("cp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_count"]]],
                        vec![sym("c"), sym("i64"), vec![sym("load"), sym("i64"), sym("cp"), 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym(">"), sym("c"), 0],
                        vec![sym("store"), sym("i64"), sym("cp"), 0, vec![sym("-"), sym("c"), 1]]
                    ]
                ],
                vec![sym("call-void"), "rt_lib_lock_release"],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_thread_trim",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("if"),
                vec![
                    sym("!="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                        0
                    ],
                    1
                ],
                vec![sym("ret"), -1]
            ],
            vec![sym("call-void"), "rt_lib_lock_acquire"],
            vec![
                sym("$x9"),
                vec![sym("res"), -1],
                vec![
                    sym("if"),
                    vec![
                        sym("=="),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                            0
                        ],
                        1
                    ],
                    vec![
                        sym("$x9"),
                        vec![
                            sym("tc"),
                            vec![
                                sym("call-ext-raw"),
                                "TlsGetValue",
                                0,
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                            ]
                        ],
                        vec![
                            sym("$x15"),
                            vec![
                                sym("or"),
                                vec![sym("=="), sym("tc"), 0],
                                vec![
                                    sym("and"),
                                    vec![
                                        sym("=="),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70040]], 0],
                                        0
                                    ],
                                    vec![
                                        sym("=="),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70072]], 0],
                                        0
                                    ]
                                ]
                            ],
                            sym("res"),
                            0
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_lib_lock_release"],
                vec![sym("ret"), sym("res")]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_shutdown",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![sym("call-void"), "rt_lib_lock_acquire"],
            vec![
                sym("let"),
                vec![
                    vec![
                        sym("st"),
                        sym("i64"),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                            0
                        ]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![sym("=="), sym("st"), -2],
                    vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), 0]]
                ],
                vec![
                    sym("if"),
                    vec![sym("!="), sym("st"), 1],
                    vec![
                        sym("progn"),
                        vec![
                            sym("store-rel"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                            0,
                            -2
                        ],
                        vec![sym("call-void"), "rt_lib_lock_release"],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_count"]], 0],
                        0
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), -1]]
                ],
                vec![
                    sym("store-rel"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                    0,
                    -2
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("key"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                        ]
                    ],
                    vec![sym("call-ext-raw-void"), "TlsFree", 0, sym("key")]
                ],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("sb"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("sb"), 0],
                        vec![
                            sym("progn"),
                            vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_sym_buckets"]], 0, 0],
                            vec![sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 135168]
                        ]
                    ]
                ],
                vec![
                    sym("store-rel"),
                    sym("i64"),
                    vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_const_frozen"]],
                    0,
                    0
                ],
                vec![sym("call-void"), "rt_lib_free_perm_slabs"],
                vec![sym("call-void"), "rt_ffi_slab_shutdown"],
                vec![sym("call-void"), "rt_pal_futex_table_destroy"],
                vec![sym("call-void"), "rt_lib_lock_release"],
                vec![sym("ret"), 0]
            ]
        ],
        vec![
            sym("routine"),
            "rt_lib_last_error",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("if"),
                vec![
                    sym("=="),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                        0
                    ],
                    1
                ],
                vec![
                    sym("$x8"),
                    vec![
                        sym("key"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0],
                        sym("tc"),
                        vec![sym("call-ext-raw"), "TlsGetValue", 0, sym("key")]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("tc"), 0],
                        vec![
                            sym("ret"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70048]], 0],
                                    0
                                ],
                                vec![sym("+"), sym("tc"), 65536],
                                0
                            ]
                        ]
                    ]
                ]
            ],
            vec![sym("call-void"), "rt_lib_lock_acquire"],
            vec![
                sym("$x9"),
                vec![
                    sym("st"),
                    vec![
                        sym("load-acq"),
                        sym("i64"),
                        vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                        0
                    ],
                    sym("res"),
                    0
                ],
                vec![
                    sym("$x13"),
                    sym("st"),
                    vec![sym("set!"), sym("res"), 0],
                    vec![
                        sym("if"),
                        vec![sym("!="), sym("st"), 1],
                        vec![
                            sym("let"),
                            vec![vec![sym("eb"), sym("i64"), vec![sym("sym-addr"), "rt_lib_init_errbuf"]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("eb")], 0]],
                                    0
                                ],
                                vec![sym("set!"), sym("res"), sym("eb")]
                            ]
                        ],
                        vec![
                            sym("$x8"),
                            vec![
                                sym("key"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0],
                                sym("tc"),
                                vec![sym("call-ext-raw"), "TlsGetValue", 0, sym("key")]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("=="), sym("tc"), 0],
                                vec![
                                    sym("let"),
                                    vec![vec![sym("eb"), sym("i64"), vec![sym("sym-addr"), "rt_lib_init_errbuf"]]],
                                    vec![
                                        sym("if"),
                                        vec![
                                            sym("!="),
                                            vec![sym("zext"), sym("i64"), vec![sym("load"), sym("i8"), vec![sym("i64->ptr"), sym("eb")], 0]],
                                            0
                                        ],
                                        vec![sym("set!"), sym("res"), sym("eb")]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("!="),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70048]], 0],
                                        0
                                    ],
                                    vec![sym("set!"), sym("res"), vec![sym("+"), sym("tc"), 65536]]
                                ]
                            ]
                        ]
                    ]
                ],
                vec![sym("call-void"), "rt_lib_lock_release"],
                vec![sym("ret"), sym("res")]
            ]
        ]
    ]
}

/// Return Win32 PAL (routine ...) overrides for x86-64-pc-windows-msvc.
/// Raw compacted Windows PAL routine overrides.
// local
fn xa_air_rt_pal_win_raw() -> Val {
    let __th_1 = xa_air_rt_pal_win_shutdown_and_error();
    let __th_2 = xa_append_fast(xa_air_rt_pal_win_init_and_attach(), __th_1);
    let __th_3 = xa_append_fast(xa_air_rt_pal_win_compat(), __th_2);
    let __th_4 = xa_append_fast(xa_air_rt_pal_win_poll(), __th_3);
    let __th_5 = xa_append_fast(xa_air_rt_pal_win_socket_options(), __th_4);
    let __th_6 = xa_append_fast(xa_air_rt_pal_win_socket_io(), __th_5);
    let __th_7 = xa_append_fast(xa_air_rt_pal_win_socket_helpers(), __th_6);
    let __th_8 = xa_append_fast(xa_air_rt_pal_win_futex(), __th_7);
    let __th_9 = xa_append_fast(xa_air_rt_pal_win_process_and_threads(), __th_8);
    let __th_10 = xa_append_fast(xa_air_rt_pal_win_paths_and_flags(), __th_9);
    let __th_11 = xa_append_fast(xa_air_rt_pal_win_fd_io(), __th_10);
    let __th_12 = xa_append_fast(xa_air_rt_pal_win_fd_table(), __th_11);
    xa_append_fast(xa_air_rt_pal_win_core(), __th_12)
}

/// Public export assembling all Windows PAL routine overrides (eagerly expanded).
pub fn xa_air_rt_pal_win_routines() -> Val {
    xa_air_rt_w1n_expand_list(xa_air_rt_pal_win_raw(), None, xa_air_rt_w1n_stmpl(), None)
}

/// Lazy Windows PAL routine overrides keeping compacted bodies unexpanded until reachable.
pub fn xa_air_rt_pal_win_routines_lazy() -> Val {
    xa_air_rt_w1n_lazy_list(xa_air_rt_pal_win_raw(), sym("w2p"), None, None)
}

/// Return the deduplicated Win32 symbols the Windows PAL overrides import (every call-ext target): the extra legitimate
/// external references of a Windows relocatable object. Scans raw compact forms directly (no $x* shorthand introduces call-ext).
pub fn xa_air_rt_pal_win_import_names() -> Val {
    xa_air_rt_pal_ext_names_loop(xa_air_rt_pal_win_raw(), None)
}

/// Pure-OSS OS page-advising & Darwin paired `MADV_FREE_REUSABLE (7)` <-> `MADV_FREE_REUSE (8)` helpers.
pub fn xa_air_rt_pal_darwin_reuse_routines() -> Val {
    vec![
        vec![
            sym("routine"),
            "rt_pal_madvise_dontneed_inward",
            vec![vec![sym("lo"), sym("i64")], vec![sym("hi"), sym("i64")]],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("windows"), vec![sym("ret"), 0]],
                vec![sym("wasm32"), vec![sym("ret"), 0]],
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("a"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("lo"), 65535], -65536]],
                            vec![sym("b"), sym("i64"), vec![sym("and"), sym("hi"), -65536]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("u<"), sym("a"), sym("lo")], vec![sym("u<="), sym("b"), sym("a")]],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("n"), sym("i64"), vec![sym("-"), sym("b"), sym("a")]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "madvise", 0, sym("a"), sym("n"), 5]],
                                    0
                                ],
                                vec![sym("ret"), sym("n")],
                                vec![sym("ret"), 0]
                            ]
                        ]
                    ]
                ],
                vec![
                    sym("portable"),
                    vec![
                        sym("if"),
                        vec![
                            sym("!="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_opt_sbworker"]], 0],
                            0
                        ],
                        vec![sym("ret"), 0]
                    ],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("a"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("lo"), 65535], -65536]],
                            vec![sym("b"), sym("i64"), vec![sym("and"), sym("hi"), -65536]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("u<"), sym("a"), sym("lo")], vec![sym("u<="), sym("b"), sym("a")]],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("n"), sym("i64"), vec![sym("-"), sym("b"), sym("a")]]],
                            vec![
                                sym("if"),
                                vec![sym("=="), vec![sym("sys"), sym("madvise"), sym("a"), sym("n"), 4], 0],
                                vec![sym("ret"), sym("n")],
                                vec![sym("ret"), 0]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_trim_region",
            vec![
                vec![sym("tc"), sym("i64")],
                vec![sym("slot_off"), sym("i64")],
                vec![sym("lo"), sym("i64")],
                vec![sym("hi"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![sym("windows"), vec![sym("ret"), 0]],
                vec![sym("wasm32"), vec![sym("ret"), 0]],
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("a"), sym("i64"), vec![sym("and"), vec![sym("+"), sym("lo"), 65535], -65536]],
                            vec![sym("b"), sym("i64"), vec![sym("and"), sym("hi"), -65536]]
                        ],
                        vec![
                            sym("if"),
                            vec![sym("or"), vec![sym("u<"), sym("a"), sym("lo")], vec![sym("u<="), sym("b"), sym("a")]],
                            vec![sym("ret"), 0]
                        ],
                        vec![
                            sym("let"),
                            vec![vec![sym("n"), sym("i64"), vec![sym("-"), sym("b"), sym("a")]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("slot_off"), 0],
                                    vec![
                                        sym("=="),
                                        vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "madvise", 0, sym("a"), sym("n"), 7]],
                                        0
                                    ]
                                ],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), sym("slot_off")]]],
                                        vec![sym("prev"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 0]]
                                    ],
                                    vec![
                                        sym("if"),
                                        vec![sym("or"), vec![sym("=="), sym("prev"), 0], vec![sym("u<"), sym("a"), sym("prev")]],
                                        vec![sym("store"), sym("i64"), sym("sp"), 0, sym("a")]
                                    ],
                                    vec![sym("ret"), sym("n")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("=="),
                                    vec![sym("trunc"), sym("i32"), vec![sym("call-ext-raw"), "madvise", 0, sym("a"), sym("n"), 5]],
                                    0
                                ],
                                vec![sym("ret"), sym("n")],
                                vec![sym("ret"), 0]
                            ]
                        ]
                    ]
                ],
                vec![sym("portable"), vec![sym("tailcall"), "rt_pal_madvise_dontneed_inward", sym("lo"), sym("hi")]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_darwin_reuse_slot",
            vec![
                vec![sym("tc"), sym("i64")],
                vec![sym("slot_off"), sym("i64")],
                vec![sym("base"), sym("i64")],
                vec![sym("end"), sym("i64")]
            ],
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard"), sym("no-tc")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("sp"), sym("ptr"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), sym("slot_off")]]],
                            vec![sym("rlo"), sym("i64"), vec![sym("load"), sym("i64"), sym("sp"), 0]]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rlo"), 0], vec![sym("ret"), 0]],
                        vec![
                            sym("let"),
                            vec![vec![sym("b"), sym("i64"), vec![sym("and"), sym("end"), -65536]]],
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("base"), 0],
                                    vec![sym("u>="), sym("rlo"), sym("base")],
                                    vec![sym("u<"), sym("rlo"), sym("b")]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("=="),
                                        vec![
                                            sym("trunc"),
                                            sym("i32"),
                                            vec![sym("call-ext-raw"), "madvise", 0, sym("rlo"), vec![sym("-"), sym("b"), sym("rlo")], 8]
                                        ],
                                        0
                                    ],
                                    vec![sym("progn"), vec![sym("store"), sym("i64"), sym("sp"), 0, 0], vec![sym("ret"), 0]]
                                ]
                            ]
                        ],
                        vec![sym("ret"), -1]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_darwin_reuse_nur",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                            vec![
                                sym("rlo"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73776]], 0]
                            ]
                        ],
                        vec![sym("if"), vec![sym("=="), sym("rlo"), 0], vec![sym("ret"), 0]],
                        vec![
                            sym("let"),
                            vec![
                                vec![sym("ns"), sym("i64"), vec![sym("tc-load"), sym("nursery-start")]],
                                vec![sym("ne"), sym("i64"), vec![sym("tc-load"), sym("nursery-end")]]
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![sym("call"), "rt_pal_darwin_reuse_slot", sym("tc"), 73776, sym("ns"), sym("ne")],
                                    0
                                ],
                                vec![sym("ret"), -1]
                            ],
                            vec![sym("if"), vec![sym("=="), vec![sym("hl-get")], sym("rlo")], vec![sym("hl-set"), sym("ne")]]
                        ],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_darwin_reuse_old",
            None,
            sym("->"),
            vec![sym("i64")],
            vec![sym("attrs"), sym("noguard")],
            vec![
                sym("impl"),
                vec![
                    sym("apple"),
                    vec![
                        sym("let"),
                        vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73784]], 0],
                                0
                            ],
                            vec![
                                sym("ret"),
                                vec![
                                    sym("call"),
                                    "rt_pal_darwin_reuse_slot",
                                    sym("tc"),
                                    73784,
                                    vec![sym("tc-load"), sym("old-start")],
                                    vec![sym("tc-load"), sym("old-end")]
                                ]
                            ]
                        ],
                        vec![sym("ret"), 0]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), 0]]
            ]
        ],
        vec![
            sym("routine"),
            "rt_pal_darwin_reuse_all",
            None,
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
                            vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]],
                            vec![sym("err"), sym("i64"), 0]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73776]], 0],
                                0
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), vec![sym("call"), "rt_pal_darwin_reuse_nur"], 0],
                                vec![sym("set!"), sym("err"), -1]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73784]], 0],
                                0
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![
                                        sym("call"),
                                        "rt_pal_darwin_reuse_slot",
                                        sym("tc"),
                                        73784,
                                        vec![sym("tc-load"), sym("old-start")],
                                        vec![sym("tc-load"), sym("old-end")]
                                    ],
                                    0
                                ],
                                vec![sym("set!"), sym("err"), -1]
                            ]
                        ],
                        vec![
                            sym("if"),
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73792]], 0],
                                0
                            ],
                            vec![
                                sym("if"),
                                vec![
                                    sym("!="),
                                    vec![
                                        sym("call"),
                                        "rt_pal_darwin_reuse_slot",
                                        sym("tc"),
                                        73792,
                                        vec![sym("and"), vec![sym("tc-load"), sym("old-alt-start")], -2],
                                        vec![sym("tc-load"), sym("old-alt-end")]
                                    ],
                                    0
                                ],
                                vec![sym("set!"), sym("err"), -1]
                            ]
                        ],
                        vec![sym("ret"), sym("err")]
                    ]
                ],
                vec![sym("portable"), vec![sym("ret"), 0]]
            ]
        ]
    ]
}

/// Core page-trim, major-GC, and pre-GC planner routines for `--lib` attached-thread trimming.
// local
fn xa_air_rt_pal_lib_trim_core_routines() -> Val {
    vec![vec![
        sym("routine"),
        "rt_lib_trim_tc_unused",
        vec![
            vec![sym("tc"), sym("i64")],
            vec![sym("hp"), sym("i64")],
            vec![sym("old_floor"), sym("i64")],
            vec![sym("nur_floor"), sym("i64")]
        ],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("no-tc")],
        vec![sym("if"), vec![sym("=="), sym("tc"), 0], vec![sym("ret"), 0]],
        vec![
            sym("let"),
            vec![
                vec![sym("tot"), sym("i64"), 0],
                vec![
                    sym("as0"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 64]], 0]
                ],
                vec![
                    sym("ae"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 72]], 0]
                ],
                vec![
                    sym("os"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 40]], 0]
                ],
                vec![
                    sym("oe"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 48]], 0]
                ],
                vec![
                    sym("ob"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 56]], 0]
                ],
                vec![
                    sym("ns"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 16]], 0]
                ],
                vec![
                    sym("ne"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 24]], 0]
                ],
                vec![
                    sym("adep"),
                    sym("i64"),
                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65496]], 0]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("as"), sym("i64"), vec![sym("and"), sym("as0"), -2]]],
                vec![
                    sym("if"),
                    vec![sym("and"), vec![sym("!="), sym("as"), 0], vec![sym("u>"), sym("ae"), sym("as")]],
                    vec![
                        sym("set!"),
                        sym("tot"),
                        vec![
                            sym("+"),
                            sym("tot"),
                            vec![sym("call"), "rt_pal_trim_region", sym("tc"), 73792, sym("as"), sym("ae")]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), sym("os"), 0],
                    vec![sym("u>="), sym("ob"), sym("os")],
                    vec![sym("u<="), sym("ob"), sym("oe")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("ofl"), sym("i64"), vec![sym("+"), sym("os"), sym("old_floor")]],
                        vec![
                            sym("olo"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("u>="), sym("ofl"), sym("os")], vec![sym("u>"), sym("ofl"), sym("ob")]],
                                sym("ofl"),
                                sym("ob")
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("oe"), sym("olo")],
                        vec![
                            sym("set!"),
                            sym("tot"),
                            vec![
                                sym("+"),
                                sym("tot"),
                                vec![sym("call"), "rt_pal_trim_region", sym("tc"), 73784, sym("olo"), sym("oe")]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("if"),
                vec![
                    sym("and"),
                    vec![sym("!="), sym("ns"), 0],
                    vec![sym("u>="), sym("hp"), sym("ns")],
                    vec![sym("u<="), sym("hp"), sym("ne")]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("nfl"), sym("i64"), vec![sym("+"), sym("ns"), sym("nur_floor")]],
                        vec![
                            sym("nlo"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("and"), vec![sym("u>="), sym("nfl"), sym("ns")], vec![sym("u>"), sym("nfl"), sym("hp")]],
                                sym("nfl"),
                                sym("hp")
                            ]
                        ],
                        vec![sym("nslot"), sym("i64"), vec![sym("if"), vec![sym("=="), sym("adep"), 0], 73776, 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u>"), sym("ne"), sym("nlo")],
                        vec![
                            sym("set!"),
                            sym("tot"),
                            vec![
                                sym("+"),
                                sym("tot"),
                                vec![sym("call"), "rt_pal_trim_region", sym("tc"), sym("nslot"), sym("nlo"), sym("ne")]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let"),
                vec![vec![sym("_dr"), sym("i64"), vec![sym("call"), "rt_w1s_slab_pool_op", 2, 0, 0]]],
                vec![sym("ret"), sym("tot")]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_lib_trim_gc_body",
        None,
        sym("->"),
        None,
        vec![sym("attrs"), sym("noguard")],
        vec![
            sym("impl"),
            vec![sym("windows"), vec![sym("ret")]],
            vec![sym("wasm32"), vec![sym("ret")]],
            vec![
                sym("portable"),
                vec![
                    sym("let"),
                    vec![vec![sym("tc"), sym("i64"), vec![sym("tc-load"), sym("base")]]],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![sym("!="), vec![sym("tc-load"), sym("arena-depth")], 0],
                            vec![sym("!="), vec![sym("tc-load"), sym("catch-top")], 0],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70064]], 0],
                                0
                            ]
                        ],
                        vec![sym("ret")]
                    ],
                    vec![sym("tc-store"), sym("is-major"), 1],
                    vec![sym("call-void"), "rt_gc_run"],
                    vec![
                        sym("let*"),
                        vec![
                            vec![sym("l1"), sym("i64"), vec![sym("tc-load"), sym("gc-bytes-live")]],
                            vec![
                                sym("l2"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69992]], 0]
                            ],
                            vec![sym("m48"), sym("i64"), 281474976710655]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73800]],
                            0,
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("l1"), vec![sym("-"), sym("m48"), sym("l2")]],
                                sym("m48"),
                                vec![sym("+"), sym("l1"), sym("l2")]
                            ]
                        ],
                        vec![sym("ret")]
                    ]
                ]
            ]
        ]
    ], vec![
        sym("routine"),
        "rt_lib_thread_trim_plan",
        vec![vec![sym("tc"), sym("i64")], vec![sym("hp0"), sym("i64")], vec![sym("ct0"), sym("i64")]],
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("no-tc")],
        vec![
            sym("impl"),
            vec![sym("windows"), vec![sym("ret"), 0]],
            vec![sym("wasm32"), vec![sym("ret"), 0]],
            vec![
                sym("portable"),
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("ad0"),
                            sym("b1"),
                            vec![
                                sym("=="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65496]], 0],
                                0
                            ]
                        ],
                        vec![
                            sym("cln0"),
                            sym("b1"),
                            vec![
                                sym("=="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70064]], 0],
                                0
                            ]
                        ],
                        vec![
                            sym("ns0"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 16]], 0]
                        ],
                        vec![
                            sym("ne0"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 24]], 0]
                        ],
                        vec![
                            sym("os0"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 40]], 0]
                        ],
                        vec![
                            sym("oe0"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 48]], 0]
                        ],
                        vec![
                            sym("ob0"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 56]], 0]
                        ],
                        vec![
                            sym("u_nur"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("ns0"), 0],
                                    vec![sym("u>="), sym("hp0"), sym("ns0")],
                                    vec![sym("u<="), sym("hp0"), sym("ne0")]
                                ],
                                vec![sym("-"), sym("hp0"), sym("ns0")],
                                0
                            ]
                        ],
                        vec![
                            sym("u_old"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![
                                    sym("and"),
                                    vec![sym("!="), sym("os0"), 0],
                                    vec![sym("u>="), sym("ob0"), sym("os0")],
                                    vec![sym("u<="), sym("ob0"), sym("oe0")]
                                ],
                                vec![sym("-"), sym("ob0"), sym("os0")],
                                0
                            ]
                        ],
                        vec![
                            sym("u_los"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 69992]], 0]
                        ],
                        vec![sym("m48"), sym("i64"), 281474976710655],
                        vec![
                            sym("u_ten"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("u_old"), vec![sym("-"), sym("m48"), sym("u_los")]],
                                sym("m48"),
                                vec![sym("+"), sym("u_old"), sym("u_los")]
                            ]
                        ],
                        vec![
                            sym("idle_raw"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73800]], 0]
                        ],
                        vec![sym("root_dirty"), sym("b1"), vec![sym("<"), sym("idle_raw"), 0]],
                        vec![sym("idle0"), sym("i64"), vec![sym("and"), sym("idle_raw"), sym("m48")]],
                        vec![sym("cd"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("idle_raw"), 48], 255]],
                        vec![sym("ex"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("idle_raw"), 56], 15]],
                        vec![
                            sym("idle_live"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("u<"), sym("u_ten"), sym("idle0")], sym("u_ten"), sym("idle0")]
                        ],
                        vec![
                            sym("delta_ten"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("u_ten"), sym("idle_live")],
                                vec![sym("-"), sym("u_ten"), sym("idle_live")],
                                0
                            ]
                        ],
                        vec![sym("gc_thr0"), sym("i64"), vec![sym("shr"), sym("idle_live"), 3]],
                        vec![
                            sym("gc_thr1"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("u>"), sym("gc_thr0"), 4194304], 4194304, sym("gc_thr0")]
                        ],
                        vec![
                            sym("gc_thr"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("u>"), sym("gc_thr1"), 65536], sym("gc_thr1"), 65536]
                        ],
                        vec![
                            sym("need_alloc"),
                            sym("b1"),
                            vec![
                                sym("or"),
                                vec![sym("u>"), sym("u_nur"), sym("gc_thr")],
                                vec![sym("u>"), sym("delta_ten"), sym("gc_thr")]
                            ]
                        ],
                        vec![
                            sym("dirty_due"),
                            sym("b1"),
                            vec![
                                sym("and"),
                                vec![sym("not"), sym("need_alloc")],
                                sym("root_dirty"),
                                vec![sym("u>"), sym("u_ten"), 65536]
                            ]
                        ],
                        vec![
                            sym("need_dirty"),
                            sym("b1"),
                            vec![sym("and"), sym("dirty_due"), vec![sym("=="), sym("cd"), 0]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("u_ten"), sym("idle0")],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73800]],
                            0,
                            vec![sym("or"), sym("u_ten"), vec![sym("and"), sym("idle_raw"), -281474976710656]]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("and"),
                            sym("ad0"),
                            sym("cln0"),
                            vec![sym("=="), sym("ct0"), 0],
                            sym("dirty_due"),
                            vec![sym("not"), sym("need_dirty")]
                        ],
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73800]],
                            0,
                            vec![
                                sym("or"),
                                vec![
                                    sym("or"),
                                    vec![sym("or"), sym("idle_live"), vec![sym("shl"), vec![sym("-"), sym("cd"), 1], 48]],
                                    vec![sym("shl"), sym("ex"), 56]
                                ],
                                -9223372036854775808
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("and"), sym("ad0"), sym("cln0"), vec![sym("=="), sym("ct0"), 0]],
                        vec![
                            sym("if"),
                            sym("need_alloc"),
                            vec![sym("ret"), -1],
                            vec![sym("if"), sym("need_dirty"), vec![sym("ret"), sym("u_ten")]]
                        ]
                    ],
                    vec![sym("ret"), 0]
                ]
            ]
        ]
    ]]
}

/// Pure-OSS C-FFI attached-thread RSS/VMA page trimming (`rt_lib_trim_tc_unused`, `rt_lib_thread_trim`).
pub fn xa_air_rt_pal_lib_trim_routines() -> Val {
    append(xa_air_rt_pal_lib_trim_core_routines(), vec![vec![sym("routine"), "rt_lib_thread_trim_finish", vec![vec![sym("tc"), sym("i64")], vec![sym("old_raw"), sym("i64")], vec![sym("plan"), sym("i64")]], sym("->"), vec![sym("i64")], vec![sym("attrs"), sym("noguard"), sym("no-tc")], vec![
        sym("impl"),
        vec![sym("windows"), vec![sym("ret"), 0]],
        vec![sym("wasm32"), vec![sym("ret"), 0]],
        vec![
            sym("portable"),
            vec![
                sym("if"),
                vec![sym(">"), sym("plan"), 0],
                vec![
                    sym("let*"),
                    vec![
                        vec![sym("m48"), sym("i64"), 281474976710655],
                        vec![sym("idle0"), sym("i64"), vec![sym("and"), sym("old_raw"), sym("m48")]],
                        vec![sym("ex"), sym("i64"), vec![sym("and"), vec![sym("shr"), sym("old_raw"), 56], 15]],
                        vec![
                            sym("idle_live"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("u<"), sym("plan"), sym("idle0")], sym("plan"), sym("idle0")]
                        ],
                        vec![sym("gc_thr0"), sym("i64"), vec![sym("shr"), sym("idle_live"), 3]],
                        vec![
                            sym("gc_thr1"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("u>"), sym("gc_thr0"), 4194304], 4194304, sym("gc_thr0")]
                        ],
                        vec![
                            sym("gc_thr"),
                            sym("i64"),
                            vec![sym("if"), vec![sym("u>"), sym("gc_thr1"), 65536], sym("gc_thr1"), 65536]
                        ],
                        vec![
                            sym("live_a"),
                            sym("i64"),
                            vec![
                                sym("and"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73800]], 0],
                                sym("m48")
                            ]
                        ],
                        vec![
                            sym("recl"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("plan"), sym("live_a")],
                                vec![sym("-"), sym("plan"), sym("live_a")],
                                0
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("u<"), sym("recl"), sym("gc_thr")],
                        vec![
                            sym("let*"),
                            vec![
                                vec![
                                    sym("nex"),
                                    sym("i64"),
                                    vec![sym("if"), vec![sym("<"), sym("ex"), 5], vec![sym("+"), sym("ex"), 1], 5]
                                ],
                                vec![sym("ncd"), sym("i64"), vec![sym("-"), vec![sym("shl"), 1, sym("nex")], 1]]
                            ],
                            vec![
                                sym("store"),
                                sym("i64"),
                                vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73800]],
                                0,
                                vec![
                                    sym("or"),
                                    vec![sym("or"), sym("live_a"), vec![sym("shl"), sym("ncd"), 48]],
                                    vec![sym("shl"), sym("nex"), 56]
                                ]
                            ]
                        ]
                    ]
                ]
            ],
            vec![
                sym("let*"),
                vec![
                    vec![
                        sym("ad0"),
                        sym("b1"),
                        vec![
                            sym("=="),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65496]], 0],
                            0
                        ]
                    ],
                    vec![
                        sym("hp"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70016]], 0]
                    ],
                    vec![
                        sym("advised"),
                        sym("i64"),
                        vec![sym("call"), "rt_lib_trim_tc_unused", sym("tc"), sym("hp"), 262144, 262144]
                    ],
                    vec![
                        sym("ns2"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 16]], 0]
                    ],
                    vec![
                        sym("ne2"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 24]], 0]
                    ],
                    vec![
                        sym("nsz2"),
                        sym("i64"),
                        vec![
                            sym("if"),
                            vec![sym("and"), vec![sym("!="), sym("ns2"), 0], vec![sym("u>"), sym("ne2"), sym("ns2")]],
                            vec![sym("-"), sym("ne2"), sym("ns2")],
                            0
                        ]
                    ],
                    vec![
                        sym("mn2"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 144]], 0]
                    ],
                    vec![
                        sym("mj2"),
                        sym("i64"),
                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 152]], 0]
                    ],
                    vec![sym("nf_loc"), sym("i64"), 8388608]
                ],
                vec![sym("impl"), vec![sym("apple"), vec![sym("set!"), sym("nf_loc"), 4194304]]],
                vec![
                    sym("let"),
                    vec![
                        vec![
                            sym("ep2"),
                            sym("i64"),
                            vec![
                                sym("if"),
                                vec![sym("u>"), sym("nsz2"), sym("nf_loc")],
                                vec![sym("or"), vec![sym("+"), vec![sym("+"), sym("mn2"), sym("mj2")], 1], 4611686018427387904],
                                vec![sym("+"), sym("mj2"), 1]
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
                                    vec![
                                        sym("rlo"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73776]], 0]
                                    ],
                                    vec![
                                        sym("shl"),
                                        sym("i64"),
                                        vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70024]], 0]
                                    ]
                                ],
                                vec![
                                    sym("if"),
                                    vec![
                                        sym("and"),
                                        vec![sym("!="), sym("rlo"), 0],
                                        vec![sym("u>="), sym("rlo"), sym("hp")],
                                        vec![sym("u<"), sym("rlo"), sym("shl")]
                                    ],
                                    vec![
                                        sym("store"),
                                        sym("i64"),
                                        vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70024]],
                                        0,
                                        sym("rlo")
                                    ]
                                ]
                            ]
                        ]
                    ],
                    vec![
                        sym("if"),
                        sym("ad0"),
                        vec![
                            sym("store"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70136]],
                            0,
                            sym("ep2")
                        ]
                    ],
                    vec![sym("ret"), sym("advised")]
                ]
            ]
        ]
    ]], vec![
        sym("routine"),
        "rt_lib_thread_trim",
        None,
        sym("->"),
        vec![sym("i64")],
        vec![sym("attrs"), sym("noguard"), sym("no-tc")],
        vec![
            sym("impl"),
            vec![sym("static"), vec![sym("ret"), 0]],
            vec![sym("windows"), vec![sym("ret"), 0]],
            vec![sym("wasm32"), vec![sym("ret"), 0]],
            vec![
                sym("portable"),
                vec![sym("call-void"), "rt_lib_lock_acquire"],
                vec![
                    sym("if"),
                    vec![
                        sym("!="),
                        vec![
                            sym("load-acq"),
                            sym("i64"),
                            vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_init_state"]],
                            0
                        ],
                        1
                    ],
                    vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), -1]]
                ],
                vec![
                    sym("let*"),
                    vec![
                        vec![
                            sym("key"),
                            sym("i64"),
                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("sym-addr"), "rt_lib_tc_key"]], 0]
                        ],
                        vec![sym("tc"), sym("i64"), vec![sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
                    ],
                    vec![
                        sym("if"),
                        vec![sym("=="), sym("tc"), 0],
                        vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), 0]]
                    ],
                    vec![
                        sym("if"),
                        vec![
                            sym("or"),
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70040]], 0],
                                0
                            ],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70072]], 0],
                                0
                            ],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 65496]], 0],
                                0
                            ],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70064]], 0],
                                0
                            ],
                            vec![
                                sym("!="),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70056]], 0],
                                0
                            ]
                        ],
                        vec![sym("progn"), vec![sym("call-void"), "rt_lib_lock_release"], vec![sym("ret"), -1]]
                    ],
                    vec![
                        sym("let"),
                        vec![
                            vec![
                                sym("hp0"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 70016]], 0]
                            ],
                            vec![
                                sym("ct0"),
                                sym("i64"),
                                vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 208]], 0]
                            ]
                        ],
                        vec![sym("call-void"), "rt_lib_lock_release"],
                        vec![
                            sym("let"),
                            vec![
                                vec![
                                    sym("old_raw"),
                                    sym("i64"),
                                    vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 73800]], 0]
                                ],
                                vec![
                                    sym("plan"),
                                    sym("i64"),
                                    vec![sym("call"), "rt_lib_thread_trim_plan", sym("tc"), sym("hp0"), sym("ct0")]
                                ]
                            ],
                            vec![
                                sym("if"),
                                vec![sym("!="), sym("plan"), 0],
                                vec![
                                    sym("let*"),
                                    vec![
                                        vec![
                                            sym("em0"),
                                            sym("i64"),
                                            vec![sym("load"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 320]], 0]
                                        ],
                                        vec![sym("rc"), sym("i64"), vec![sym("call"), "rt_lib_run_trim_gc_on_tc", sym("tc")]]
                                    ],
                                    vec![sym("store"), sym("i64"), vec![sym("i64->ptr"), vec![sym("+"), sym("tc"), 320]], 0, sym("em0")],
                                    vec![sym("if"), vec![sym("!="), sym("rc"), 0], vec![sym("ret"), -1]]
                                ]
                            ],
                            vec![sym("tailcall"), "rt_lib_thread_trim_finish", sym("tc"), sym("old_raw"), sym("plan")]
                        ]
                    ]
                ]
            ]
        ]
    ]])
}

