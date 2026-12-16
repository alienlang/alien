# [Alien pure view (python) | 21 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Return static (data ...) forms for the Win32 PAL (all Win32 PAL state lives inside rt_pal_futex_table).
def xa_air_rt_pal_win_data():
    return None

# Normalize Win32 errors and provide virtual memory wrappers.
# local
def xa_air_rt_pal_win_core():
    return [
        [
            sym("routine"),
            "rt_pal_init_fsgsbase",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let*"),
                [
                    [sym("buf"), sym("ptr"), [sym("alloca"), 8]],
                    [
                        sym("$x2"),
                        sym("n_avx"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [
                                    sym("call-ext-raw"),
                                    "GetEnvironmentVariableA",
                                    0,
                                    [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_pal_no_avx2"]], 14],
                                    [sym("ptr->i64"), sym("buf")],
                                    4
                                ]
                            ]
                        ],
                        sym("no_avx"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), sym("n_avx"), 1],
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), 0]], 49]
                            ],
                            1,
                            0
                        ],
                        sym("n_fma"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [
                                    sym("call-ext-raw"),
                                    "GetEnvironmentVariableA",
                                    0,
                                    [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_pal_no_fma3"]], 14],
                                    [sym("ptr->i64"), sym("buf")],
                                    4
                                ]
                            ]
                        ],
                        sym("no_fma"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), sym("n_fma"), 1],
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), 0]], 49]
                            ],
                            1,
                            0
                        ],
                        sym("n_sse"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [
                                    sym("call-ext-raw"),
                                    "GetEnvironmentVariableA",
                                    0,
                                    [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_pal_no_sse42"]], 14],
                                    [sym("ptr->i64"), sym("buf")],
                                    4
                                ]
                            ]
                        ],
                        sym("no_sse"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), sym("n_sse"), 1],
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), 0]], 49]
                            ],
                            1,
                            0
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("no_sse"), 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sse42"]], 0, 2],
                    [
                        sym("if"),
                        [sym("!="), sym("no_avx"), 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sse42"]], 0, 8]
                    ]
                ],
                [
                    sym("$x11"),
                    [sym("and"), [sym("=="), sym("no_avx"), 0], [sym("=="), sym("no_fma"), 0]],
                    [sym("call-void"), "rt_x64_detect_avx2_fma"],
                    [
                        sym("$x9"),
                        [
                            sym("n_512"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [
                                    sym("trunc"),
                                    sym("i32"),
                                    [
                                        sym("call-ext-raw"),
                                        "GetEnvironmentVariableA",
                                        0,
                                        [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_pal_no_avx512"]], 14],
                                        [sym("ptr->i64"), sym("buf")],
                                        4
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("not"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("n_512"), 1],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), 0]], 49]
                                ]
                            ],
                            [sym("call-void"), "rt_x64_detect_avx512vl_dq"]
                        ]
                    ]
                ],
                [
                    sym("$x9"),
                    [
                        sym("n_s41"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [
                                    sym("call-ext-raw"),
                                    "GetEnvironmentVariableA",
                                    0,
                                    [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_pal_no_sse41"]], 14],
                                    [sym("ptr->i64"), sym("buf")],
                                    4
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("not"),
                            [
                                sym("and"),
                                [sym("=="), sym("n_s41"), 1],
                                [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("buf"), 0]], 49]
                            ]
                        ],
                        [sym("call-void"), "rt_x64_detect_sse41"]
                    ]
                ],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_map_os_errno",
            [[sym("e"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("=="), sym("e"), 0], [sym("ret"), 0]],
            [sym("if"), [sym("or"), [sym("=="), sym("e"), 2], [sym("=="), sym("e"), 3]], [sym("ret"), 2]],
            [sym("if"), [sym("=="), sym("e"), 4], [sym("ret"), 24]],
            [sym("if"), [sym("or"), [sym("=="), sym("e"), 5], [sym("=="), sym("e"), 32]], [sym("ret"), 13]],
            [sym("if"), [sym("=="), sym("e"), 6], [sym("ret"), 9]],
            [sym("if"), [sym("or"), [sym("=="), sym("e"), 8], [sym("=="), sym("e"), 14]], [sym("ret"), 12]],
            [sym("if"), [sym("=="), sym("e"), 87], [sym("ret"), 22]],
            [sym("if"), [sym("or"), [sym("=="), sym("e"), 80], [sym("=="), sym("e"), 183]], [sym("ret"), 17]],
            [sym("if"), [sym("or"), [sym("=="), sym("e"), 109], [sym("=="), sym("e"), 232]], [sym("ret"), 32]],
            [sym("$x14"), [sym("=="), sym("e"), 112], 28],
            [sym("$x14"), [sym("or"), [sym("=="), sym("e"), 122], [sym("=="), sym("e"), 206]], 34],
            [sym("if"), [sym("=="), sym("e"), 145], [sym("ret"), 39]],
            [sym("if"), [sym("=="), sym("e"), 267], [sym("ret"), 20]],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("e"), 258], [sym("=="), sym("e"), 1460], [sym("=="), sym("e"), 10060]],
                [sym("ret"), 110]
            ],
            [sym("if"), [sym("=="), sym("e"), 10004], [sym("ret"), 4]],
            [sym("if"), [sym("=="), sym("e"), 10009], [sym("ret"), 9]],
            [sym("if"), [sym("=="), sym("e"), 10013], [sym("ret"), 13]],
            [sym("if"), [sym("=="), sym("e"), 10014], [sym("ret"), 14]],
            [sym("if"), [sym("=="), sym("e"), 10022], [sym("ret"), 22]],
            [sym("if"), [sym("=="), sym("e"), 10024], [sym("ret"), 24]],
            [sym("if"), [sym("=="), sym("e"), 10035], [sym("ret"), 11]],
            [sym("if"), [sym("=="), sym("e"), 10036], [sym("ret"), 115]],
            [sym("if"), [sym("=="), sym("e"), 10037], [sym("ret"), 114]],
            [sym("if"), [sym("=="), sym("e"), 10038], [sym("ret"), 88]],
            [sym("if"), [sym("=="), sym("e"), 10040], [sym("ret"), 90]],
            [sym("if"), [sym("=="), sym("e"), 10042], [sym("ret"), 92]],
            [sym("if"), [sym("=="), sym("e"), 10047], [sym("ret"), 97]],
            [sym("if"), [sym("=="), sym("e"), 10048], [sym("ret"), 98]],
            [sym("if"), [sym("=="), sym("e"), 10049], [sym("ret"), 99]],
            [sym("if"), [sym("=="), sym("e"), 10051], [sym("ret"), 101]],
            [sym("if"), [sym("=="), sym("e"), 10053], [sym("ret"), 103]],
            [sym("if"), [sym("=="), sym("e"), 10054], [sym("ret"), 104]],
            [sym("if"), [sym("=="), sym("e"), 10055], [sym("ret"), 105]],
            [sym("if"), [sym("=="), sym("e"), 10056], [sym("ret"), 106]],
            [sym("if"), [sym("=="), sym("e"), 10057], [sym("ret"), 107]],
            [sym("if"), [sym("=="), sym("e"), 10058], [sym("ret"), 32]],
            [sym("if"), [sym("=="), sym("e"), 10061], [sym("ret"), 111]],
            [sym("if"), [sym("=="), sym("e"), 10065], [sym("ret"), 113]],
            [sym("ret"), 5]
        ],
        [
            sym("routine"),
            "rt_pal_neg_errno",
            None,
            sym("i64"),
            [
                sym("$x9"),
                [
                    sym("e"),
                    [sym("zext"), sym("i64"), [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "GetLastError", 0]]]
                ],
                [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_neg_errno_raw",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("$x9"),
                [
                    sym("e"),
                    [sym("zext"), sym("i64"), [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "GetLastError", 0]]]
                ],
                [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_mmap_anon",
            [[sym("sz"), sym("i64")]],
            sym("i64"),
            [
                sym("$x9"),
                [sym("p"), [sym("call-ext-raw"), "VirtualAlloc", 0, 0, sym("sz"), 12288, 4]],
                [sym("if"), [sym("=="), sym("p"), 0], [sym("ret"), -12], [sym("ret"), sym("p")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_mmap_anon_raw",
            [[sym("sz"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("$x9"),
                [sym("p"), [sym("call-ext-raw"), "VirtualAlloc", 0, 0, sym("sz"), 12288, 4]],
                [sym("if"), [sym("=="), sym("p"), 0], [sym("ret"), -12], [sym("ret"), sym("p")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_munmap",
            [[sym("$x7"), sym("addr"), sym("sz")]],
            sym("i64"),
            [
                sym("$x9"),
                [
                    sym("ok"),
                    [
                        sym("zext"),
                        sym("i64"),
                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "VirtualFree", 0, sym("addr"), 0, 32768]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("ok"), 0],
                    [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_munmap_raw",
            [[sym("$x7"), sym("addr"), sym("sz")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("$x9"),
                [
                    sym("ok"),
                    [
                        sym("zext"),
                        sym("i64"),
                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "VirtualFree", 0, sym("addr"), 0, 32768]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("ok"), 0],
                    [sym("ret"), [sym("call"), "rt_pal_neg_errno_raw"]],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_win_prot",
            [[sym("prot"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("$x9"),
                [sym("p"), [sym("and"), sym("prot"), 7]],
                [sym("if"), [sym("=="), sym("p"), 0], [sym("ret"), 1]],
                [sym("if"), [sym("=="), sym("p"), 1], [sym("ret"), 2]],
                [sym("if"), [sym("or"), [sym("=="), sym("p"), 2], [sym("=="), sym("p"), 3]], [sym("ret"), 4]],
                [sym("if"), [sym("=="), sym("p"), 4], [sym("ret"), 16]],
                [sym("if"), [sym("=="), sym("p"), 5], [sym("ret"), 32]],
                [sym("ret"), 64]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_mprotect",
            [[sym("$x7"), sym("addr"), sym("sz"), sym("prot")]],
            sym("i64"),
            [
                sym("let"),
                [
                    [sym("wp"), sym("i64"), [sym("call"), "rt_pal_win_prot", sym("prot")]],
                    [sym("oldp"), sym("ptr"), [sym("alloca"), 8]]
                ],
                [
                    sym("$x9"),
                    [
                        sym("ok"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [
                                    sym("call-ext-raw"),
                                    "VirtualProtect",
                                    0,
                                    sym("addr"),
                                    sym("sz"),
                                    sym("wp"),
                                    [sym("ptr->i64"), sym("oldp")]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("ok"), 0],
                        [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_mmap_file_ro",
            [[sym("$x7"), sym("fd"), sym("sz")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_jit_wx",
            [[sym("write_p"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
        ]
    ]

# Store native handles and sockets behind PAL descriptors.
# local
def xa_air_rt_pal_win_fd_table():
    return [
        [
            sym("routine"),
            "rt_win_fdt",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let*"),
                [
                    [
                        sym("sp"),
                        sym("ptr"),
                        [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_pal_futex_table"], 1568]]
                    ],
                    [sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0]]
                ],
                [sym("if"), [sym("!="), sym("cur"), 0], [sym("ret"), sym("cur")]],
                [
                    sym("$x9"),
                    [sym("nt"), [sym("call-ext-raw"), "VirtualAlloc", 0, 0, 65536, 12288, 4]],
                    [sym("$x13"), sym("nt"), [sym("ret"), 0]],
                    [
                        sym("let-mv"),
                        [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                        [sym("cas"), sym("i64"), sym("sp"), 0, 0, sym("nt")],
                        [sym("$x14"), sym("ok"), sym("nt")],
                        [sym("call-ext-raw-void"), "VirtualFree", 0, sym("nt"), 0, 32768],
                        [sym("ret"), sym("old")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_win_fd_alloc",
            [[sym("$x7"), sym("h"), sym("kind")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("$x9"),
                [sym("ft"), [sym("call"), "rt_win_fdt"], sym("i"), 3],
                [sym("$x13"), sym("ft"), [sym("ret"), -12]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 4096],
                    [
                        sym("let"),
                        [
                            [
                                sym("kp"),
                                sym("ptr"),
                                [sym("i64->ptr"), [sym("+"), sym("ft"), [sym("+"), [sym("shl"), sym("i"), 4], 8]]]
                            ]
                        ],
                        [
                            sym("$x13"),
                            [sym("load-acq"), sym("i64"), sym("kp"), 0],
                            [
                                sym("let-mv"),
                                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                [sym("cas"), sym("i64"), sym("kp"), 0, 0, -1],
                                [
                                    sym("$x11"),
                                    sym("ok"),
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("ft"), [sym("shl"), sym("i"), 4]]],
                                        0,
                                        sym("h")
                                    ],
                                    [sym("store-rel"), sym("i64"), sym("kp"), 0, sym("kind")],
                                    [sym("ret"), sym("i")]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret"), -24]
            ]
        ],
        [
            sym("routine"),
            "rt_win_fd_kind",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("and"), [sym(">="), sym("fd"), 0], [sym("<"), sym("fd"), 3]], [sym("ret"), 1]],
            [sym("if"), [sym("or"), [sym("<"), sym("fd"), 3], [sym(">="), sym("fd"), 4096]], [sym("ret"), 0]],
            [
                sym("$x9"),
                [
                    sym("ft"),
                    [
                        sym("load-acq"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_pal_futex_table"], 1568]],
                        0
                    ]
                ],
                [sym("$x13"), sym("ft"), [sym("ret"), 0]],
                [
                    sym("$x9"),
                    [
                        sym("k"),
                        [
                            sym("load-acq"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("ft"), [sym("+"), [sym("shl"), sym("fd"), 4], 8]]],
                            0
                        ]
                    ],
                    [sym("if"), [sym("<"), sym("k"), 0], [sym("ret"), 0], [sym("ret"), sym("k")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_win_fd_to_handle",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("$x14"), [sym("=="), sym("fd"), 0], [sym("call-ext-raw"), "GetStdHandle", 0, -10]],
            [sym("$x14"), [sym("=="), sym("fd"), 1], [sym("call-ext-raw"), "GetStdHandle", 0, -11]],
            [sym("$x14"), [sym("=="), sym("fd"), 2], [sym("call-ext-raw"), "GetStdHandle", 0, -12]],
            [sym("$x13"), [sym("call"), "rt_win_fd_kind", sym("fd")], [sym("ret"), -1]],
            [
                sym("$x9"),
                [
                    sym("ft"),
                    [
                        sym("load-acq"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_pal_futex_table"], 1568]],
                        0
                    ]
                ],
                [sym("ret"), [sym("$x6"), [sym("+"), sym("ft"), [sym("shl"), sym("fd"), 4]], 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_win_fd_release",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("or"), [sym("<"), sym("fd"), 3], [sym(">="), sym("fd"), 4096]], [sym("ret")]],
            [
                sym("$x9"),
                [
                    sym("ft"),
                    [
                        sym("load-acq"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_pal_futex_table"], 1568]],
                        0
                    ]
                ],
                [sym("$x13"), sym("ft"), [sym("ret")]],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("ft"), [sym("shl"), sym("fd"), 4]]],
                    0,
                    0
                ],
                [
                    sym("store-rel"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), sym("ft"), [sym("+"), [sym("shl"), sym("fd"), 4], 8]]],
                    0,
                    0
                ],
                [sym("ret")]
            ]
        ]
    ]

# Open, close, read, write, and stat Win32 files and console handles.
# local
def xa_air_rt_pal_win_fd_io():
    return [
        [
            sym("routine"),
            "rt_pal_open",
            [[sym("$x7"), sym("path"), sym("pal_flags"), sym("mode")]],
            sym("i64"),
            [
                sym("$x9"),
                [
                    sym("amode"),
                    [sym("and"), sym("pal_flags"), 3],
                    sym("access"),
                    2147483648,
                    sym("disp"),
                    3,
                    sym("kind"),
                    1
                ],
                [sym("$x15"), [sym("=="), sym("amode"), 1], sym("access"), 1073741824],
                [sym("$x15"), [sym("=="), sym("amode"), 2], sym("access"), 3221225472],
                [
                    sym("$x9"),
                    [sym("creat"), [sym("and"), sym("pal_flags"), 4], sym("trunc_f"), [sym("and"), sym("pal_flags"), 8]],
                    [
                        sym("$x12"),
                        [sym("and"), sym("pal_flags"), 16],
                        [
                            sym("$x13"),
                            sym("trunc_f"),
                            [
                                sym("set!"),
                                sym("access"),
                                [sym("or"), [sym("if"), [sym("=="), sym("amode"), 2], 2147483648, 0], 1048580]
                            ],
                            [sym("set!"), sym("kind"), 3]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("creat"), 0], [sym("!="), sym("trunc_f"), 0]],
                        [sym("set!"), sym("disp"), 2],
                        [
                            sym("$x12"),
                            sym("creat"),
                            [sym("set!"), sym("disp"), 4],
                            [sym("$x12"), sym("trunc_f"), [sym("set!"), sym("disp"), 5]]
                        ]
                    ]
                ],
                [
                    sym("$x9"),
                    [
                        sym("h"),
                        [sym("call-ext-raw"), "CreateFileA", 0, sym("path"), sym("access"), 7, 0, sym("disp"), 128, 0]
                    ],
                    [sym("$x14"), [sym("=="), sym("h"), -1], [sym("call"), "rt_pal_neg_errno"]],
                    [
                        sym("$x9"),
                        [sym("fd"), [sym("call"), "rt_win_fd_alloc", sym("h"), sym("kind")]],
                        [sym("if"), [sym("<"), sym("fd"), 0], [sym("call-ext-raw-void"), "CloseHandle", 0, sym("h")]],
                        [sym("ret"), sym("fd")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_close",
            [[sym("fd"), sym("i64")]],
            sym("i64"),
            [
                sym("if"),
                [sym("and"), [sym(">="), sym("fd"), 0], [sym("<"), sym("fd"), 3]],
                [
                    sym("$x9"),
                    [sym("h"), [sym("call"), "rt_win_fd_to_handle", sym("fd")]],
                    [
                        sym("$x9"),
                        [
                            sym("ok"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "CloseHandle", 0, sym("h")]]
                            ]
                        ],
                        [sym("$x14"), [sym("=="), sym("ok"), 0], [sym("call"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ]
            ],
            [sym("if"), [sym("or"), [sym("<"), sym("fd"), 3], [sym(">="), sym("fd"), 4096]], [sym("ret"), -9]],
            [
                sym("$x9"),
                [
                    sym("ft"),
                    [
                        sym("load-acq"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_pal_futex_table"], 1568]],
                        0
                    ]
                ],
                [sym("$x13"), sym("ft"), [sym("ret"), -9]],
                [
                    sym("let*"),
                    [
                        [
                            sym("kp"),
                            sym("ptr"),
                            [sym("i64->ptr"), [sym("+"), sym("ft"), [sym("+"), [sym("shl"), sym("fd"), 4], 8]]]
                        ],
                        [sym("k"), sym("i64"), [sym("load-acq"), sym("i64"), sym("kp"), 0]]
                    ],
                    [sym("if"), [sym("<="), sym("k"), 0], [sym("ret"), -9]],
                    [
                        sym("let-mv"),
                        [[sym("old"), sym("i64")], [sym("ok_cas"), sym("b1")]],
                        [sym("cas"), sym("i64"), sym("kp"), 0, sym("k"), -1],
                        [sym("if"), [sym("not"), sym("ok_cas")], [sym("ret"), -9]]
                    ],
                    [
                        sym("$x9"),
                        [sym("h"), [sym("$x6"), [sym("+"), sym("ft"), [sym("shl"), sym("fd"), 4]], 0], sym("res"), 0],
                        [
                            sym("if"),
                            [sym("=="), sym("k"), 2],
                            [
                                sym("$x9"),
                                [
                                    sym("rc"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "closesocket", 0, sym("h")]]
                                    ]
                                ],
                                [sym("$x15"), [sym("!="), sym("rc"), 0], sym("res"), [sym("call"), "rt_win_wsa_neg_errno"]]
                            ],
                            [
                                sym("$x9"),
                                [
                                    sym("ok"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "CloseHandle", 0, sym("h")]]
                                    ]
                                ],
                                [sym("$x15"), [sym("=="), sym("ok"), 0], sym("res"), [sym("call"), "rt_pal_neg_errno"]]
                            ]
                        ],
                        [sym("call-void"), "rt_win_fd_release", sym("fd")],
                        [sym("ret"), sym("res")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_read",
            [[sym("$x7"), sym("fd"), sym("buf"), sym("n")]],
            sym("i64"),
            [sym("if"), [sym("<"), sym("n"), 0], [sym("ret"), -22]],
            [
                sym("$x9"),
                [sym("k"), [sym("call"), "rt_win_fd_kind", sym("fd")]],
                [sym("if"), [sym("=="), sym("k"), 0], [sym("ret"), -9]],
                [
                    sym("$x14"),
                    [sym("=="), sym("k"), 2],
                    [sym("call"), "rt_pal_recvfrom", sym("fd"), sym("buf"), sym("n"), 0, 0, 0]
                ],
                [
                    sym("let"),
                    [
                        [sym("h"), sym("i64"), [sym("call"), "rt_win_fd_to_handle", sym("fd")]],
                        [sym("nr"), sym("ptr"), [sym("alloca"), 8]],
                        [sym("cnt"), sym("i64"), sym("n")]
                    ],
                    [sym("$x15"), [sym(">"), sym("cnt"), 2147483647], sym("cnt"), 2147483647],
                    [sym("store"), sym("i64"), sym("nr"), 0, 0],
                    [
                        sym("$x9"),
                        [
                            sym("ok"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [
                                    sym("trunc"),
                                    sym("i32"),
                                    [
                                        sym("call-ext-raw"),
                                        "ReadFile",
                                        0,
                                        sym("h"),
                                        sym("buf"),
                                        sym("cnt"),
                                        [sym("ptr->i64"), sym("nr")],
                                        0
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("$x13"),
                            sym("ok"),
                            [
                                sym("$x9"),
                                [
                                    sym("e"),
                                    [sym("zext"), sym("i64"), [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "GetLastError", 0]]]
                                ],
                                [sym("if"), [sym("=="), sym("e"), 109], [sym("ret"), 0]],
                                [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
                            ]
                        ],
                        [sym("ret"), [sym("$x29"), sym("nr"), 0]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_write",
            [[sym("$x7"), sym("fd"), sym("buf"), sym("n")]],
            sym("i64"),
            [sym("if"), [sym("<"), sym("n"), 0], [sym("ret"), -22]],
            [
                sym("$x9"),
                [sym("k"), [sym("call"), "rt_win_fd_kind", sym("fd")]],
                [sym("if"), [sym("=="), sym("k"), 0], [sym("ret"), -9]],
                [
                    sym("$x14"),
                    [sym("=="), sym("k"), 2],
                    [sym("call"), "rt_pal_sendto", sym("fd"), sym("buf"), sym("n"), 0, 0, 0]
                ],
                [
                    sym("let"),
                    [
                        [sym("h"), sym("i64"), [sym("call"), "rt_win_fd_to_handle", sym("fd")]],
                        [sym("nw"), sym("ptr"), [sym("alloca"), 8]],
                        [sym("cnt"), sym("i64"), sym("n")]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("k"), 3],
                        [
                            sym("$x9"),
                            [
                                sym("sk"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "SetFilePointerEx", 0, sym("h"), 0, 0, 2]]
                                ]
                            ],
                            [sym("$x14"), [sym("=="), sym("sk"), 0], [sym("call"), "rt_pal_neg_errno"]]
                        ]
                    ],
                    [sym("$x15"), [sym(">"), sym("cnt"), 2147483647], sym("cnt"), 2147483647],
                    [sym("store"), sym("i64"), sym("nw"), 0, 0],
                    [
                        sym("$x9"),
                        [
                            sym("ok"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [
                                    sym("trunc"),
                                    sym("i32"),
                                    [
                                        sym("call-ext-raw"),
                                        "WriteFile",
                                        0,
                                        sym("h"),
                                        sym("buf"),
                                        sym("cnt"),
                                        [sym("ptr->i64"), sym("nw")],
                                        0
                                    ]
                                ]
                            ]
                        ],
                        [sym("$x14"), [sym("=="), sym("ok"), 0], [sym("call"), "rt_pal_neg_errno"]],
                        [sym("ret"), [sym("$x29"), sym("nw"), 0]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_stat",
            [[sym("$x7"), sym("path"), sym("nofollow"), sym("out_i")]],
            sym("i64"),
            [
                sym("let"),
                [[sym("fad"), sym("ptr"), [sym("alloca"), 40]]],
                [
                    sym("$x9"),
                    [
                        sym("ok"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [sym("call-ext-raw"), "GetFileAttributesExA", 0, sym("path"), 0, [sym("ptr->i64"), sym("fad")]]
                            ]
                        ]
                    ],
                    [sym("$x14"), [sym("=="), sym("ok"), 0], [sym("call"), "rt_pal_neg_errno"]],
                    [
                        sym("let*"),
                        [
                            [
                                sym("$x2"),
                                sym("attrs"),
                                [sym("$x29"), sym("fad"), 0],
                                sym("sz_hi"),
                                [sym("$x29"), sym("fad"), 28],
                                sym("sz_lo"),
                                [sym("$x29"), sym("fad"), 32],
                                sym("sz"),
                                [sym("$x28"), sym("sz_hi"), 32, sym("sz_lo")],
                                sym("ft_lo"),
                                [sym("$x29"), sym("fad"), 20],
                                sym("ft_hi"),
                                [sym("$x29"), sym("fad"), 24],
                                sym("ft"),
                                [sym("$x28"), sym("ft_hi"), 32, sym("ft_lo")],
                                sym("unix_100ns"),
                                [sym("-"), sym("ft"), 116444736000000000],
                                sym("mtime_ns"),
                                [sym("*"), sym("unix_100ns"), 100],
                                sym("mode"),
                                [sym("$x12"), [sym("and"), sym("attrs"), 16], 16877, 33188]
                            ],
                            [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]]
                        ],
                        [sym("$x3"), sym("op"), 0, sym("sz"), 8, sym("mode"), 16, sym("mtime_ns")],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_fstat",
            [[sym("$x7"), sym("fd"), sym("out_i")]],
            sym("i64"),
            [sym("$x13"), [sym("call"), "rt_win_fd_kind", sym("fd")], [sym("ret"), -9]],
            [
                sym("let"),
                [
                    [sym("h"), sym("i64"), [sym("call"), "rt_win_fd_to_handle", sym("fd")]],
                    [sym("szp"), sym("ptr"), [sym("alloca"), 8]]
                ],
                [sym("store"), sym("i64"), sym("szp"), 0, 0],
                [
                    sym("$x9"),
                    [
                        sym("ok"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [sym("call-ext-raw"), "GetFileSizeEx", 0, sym("h"), [sym("ptr->i64"), sym("szp")]]
                            ]
                        ]
                    ],
                    [sym("$x14"), [sym("=="), sym("ok"), 0], [sym("call"), "rt_pal_neg_errno"]],
                    [
                        sym("let"),
                        [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]]],
                        [sym("$x3"), sym("op"), 0, [sym("load"), sym("i64"), sym("szp"), 0], 8, 33188, 16, 0],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ]
    ]

# Wrap Windows path operations and descriptor flags; stub unsupported calls.
# local
def xa_air_rt_pal_win_paths_and_flags():
    return [
        [
            sym("routine"),
            "rt_pal_mkdir",
            [[sym("$x7"), sym("path"), sym("mode")]],
            sym("i64"),
            [
                sym("$x9"),
                [
                    sym("ok"),
                    [
                        sym("zext"),
                        sym("i64"),
                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "CreateDirectoryA", 0, sym("path"), 0]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("ok"), 0],
                    [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_unlink",
            [[sym("path"), sym("i64")]],
            sym("i64"),
            [
                sym("$x9"),
                [
                    sym("ok"),
                    [
                        sym("zext"),
                        sym("i64"),
                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "DeleteFileA", 0, sym("path")]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("ok"), 0],
                    [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_rename",
            [[sym("$x7"), sym("src"), sym("dst")]],
            sym("i64"),
            [
                sym("$x9"),
                [
                    sym("ok"),
                    [
                        sym("zext"),
                        sym("i64"),
                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "MoveFileExA", 0, sym("src"), sym("dst"), 1]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("ok"), 0],
                    [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_getcwd",
            [[sym("$x7"), sym("buf"), sym("buflen")]],
            sym("i64"),
            [
                sym("$x9"),
                [
                    sym("n"),
                    [
                        sym("zext"),
                        sym("i64"),
                        [
                            sym("trunc"),
                            sym("i32"),
                            [sym("call-ext-raw"), "GetCurrentDirectoryA", 0, sym("buflen"), sym("buf")]
                        ]
                    ]
                ],
                [sym("$x14"), [sym("=="), sym("n"), 0], [sym("call"), "rt_pal_neg_errno"]],
                [sym("if"), [sym(">="), sym("n"), sym("buflen")], [sym("ret"), -34]],
                [sym("ret"), [sym("+"), sym("n"), 1]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_self_exe",
            [[sym("$x7"), sym("buf"), sym("buflen")]],
            sym("i64"),
            [
                sym("$x9"),
                [
                    sym("n"),
                    [
                        sym("zext"),
                        sym("i64"),
                        [
                            sym("trunc"),
                            sym("i32"),
                            [sym("call-ext-raw"), "GetModuleFileNameA", 0, 0, sym("buf"), sym("buflen")]
                        ]
                    ]
                ],
                [sym("$x14"), [sym("=="), sym("n"), 0], [sym("call"), "rt_pal_neg_errno"]],
                [sym("if"), [sym(">="), sym("n"), sym("buflen")], [sym("ret"), -34]],
                [sym("ret"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_readlink",
            [[sym("$x7"), sym("path"), sym("buf"), sym("buflen")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_chmod",
            [[sym("$x7"), sym("path"), sym("mode")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [sym("routine"), "rt_pal_fcntl_cloexec", [[sym("fd"), sym("i64")]], sym("i64"), [sym("ret"), 0]],
        [sym("routine"), "rt_pal_pipe", [[sym("fds_ptr"), sym("i64")]], sym("i64"), [sym("ret"), -38]],
        [
            sym("routine"),
            "rt_pal_posix_spawn",
            [
                [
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
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_fcntl_nonblock",
            [[sym("$x7"), sym("fd"), sym("on")]],
            sym("i64"),
            [sym("if"), [sym("!="), [sym("call"), "rt_win_fd_kind", sym("fd")], 2], [sym("ret"), -38]],
            [
                sym("let"),
                [[sym("argp"), sym("ptr"), [sym("alloca"), 8]]],
                [sym("store"), sym("i64"), sym("argp"), 0, [sym("if"), [sym("!="), sym("on"), 0], 1, 0]],
                [
                    sym("$x9"),
                    [
                        sym("rc"),
                        [
                            sym("sext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [
                                    sym("call-ext-raw"),
                                    "ioctlsocket",
                                    0,
                                    [sym("call"), "rt_win_fd_to_handle", sym("fd")],
                                    2147772030,
                                    [sym("ptr->i64"), sym("argp")]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("rc"), 0],
                        [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ]
    ]

# Provide clocks, RNG, process operations, and thread stack bounds.
# local
def xa_air_rt_pal_win_process_and_threads():
    return [
        [
            sym("routine"),
            "rt_pal_clock_ns",
            None,
            sym("i64"),
            [
                sym("let*"),
                [
                    [
                        sym("fp"),
                        sym("ptr"),
                        [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_pal_futex_table"], 1032]]
                    ],
                    [sym("freq"), sym("i64"), [sym("load"), sym("i64"), sym("fp"), 0]]
                ],
                [
                    sym("$x13"),
                    sym("freq"),
                    [
                        sym("let"),
                        [[sym("fbuf"), sym("ptr"), [sym("alloca"), 8]]],
                        [sym("call-ext-raw-void"), "QueryPerformanceFrequency", 0, [sym("ptr->i64"), sym("fbuf")]],
                        [sym("set!"), sym("freq"), [sym("load"), sym("i64"), sym("fbuf"), 0]],
                        [sym("$x15"), [sym("<="), sym("freq"), 0], sym("freq"), 10000000],
                        [sym("store"), sym("i64"), sym("fp"), 0, sym("freq")]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("cbuf"), sym("ptr"), [sym("alloca"), 8]]],
                    [sym("call-ext-raw-void"), "QueryPerformanceCounter", 0, [sym("ptr->i64"), sym("cbuf")]],
                    [
                        sym("$x8"),
                        [
                            sym("cnt"),
                            [sym("load"), sym("i64"), sym("cbuf"), 0],
                            sym("sec"),
                            [sym("sdiv"), sym("cnt"), sym("freq")],
                            sym("rem"),
                            [sym("srem"), sym("cnt"), sym("freq")]
                        ],
                        [
                            sym("ret"),
                            [
                                sym("+"),
                                [sym("*"), sym("sec"), 1000000000],
                                [sym("sdiv"), [sym("*"), sym("rem"), 1000000000], sym("freq")]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_nanosleep",
            [[sym("ns"), sym("i64")]],
            sym("i64"),
            [sym("$x11"), [sym("<="), sym("ns"), 0], [sym("call-ext-raw-void"), "Sleep", 0, 0], [sym("ret"), 0]],
            [
                sym("$x9"),
                [sym("ms"), [sym("sdiv"), sym("ns"), 1000000]],
                [sym("$x15"), [sym("=="), sym("ms"), 0], sym("ms"), 1],
                [
                    sym("while"),
                    [sym(">"), sym("ms"), 0],
                    [
                        sym("$x9"),
                        [sym("chunk"), [sym("if"), [sym(">"), sym("ms"), 2147483647], 2147483647, sym("ms")]],
                        [sym("call-ext-raw-void"), "Sleep", 0, sym("chunk")],
                        [sym("$x24"), sym("ms"), sym("chunk")]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_getrandom",
            [[sym("$x7"), sym("buf"), sym("n")]],
            sym("i64"),
            [sym("if"), [sym("<"), sym("n"), 0], [sym("ret"), -22]],
            [
                sym("let"),
                [[sym("off"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("off"), sym("n")],
                    [
                        sym("$x8"),
                        [
                            sym("rem"),
                            [sym("-"), sym("n"), sym("off")],
                            sym("chunk"),
                            [sym("if"), [sym(">"), sym("rem"), 2147483647], 2147483647, sym("rem")],
                            sym("st"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [
                                    sym("trunc"),
                                    sym("i32"),
                                    [sym("call-ext-raw"), "BCryptGenRandom", 0, 0, [sym("+"), sym("buf"), sym("off")], sym("chunk"), 2]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("!="), sym("st"), 0], [sym("ret"), -5]],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("chunk")]]
                    ]
                ],
                [sym("ret"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_exit",
            [[sym("code"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("call-ext-raw-void"), "ExitProcess", 0, sym("code")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_pal_tid",
            None,
            sym("i64"),
            [
                sym("ret"),
                [
                    sym("zext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "GetCurrentThreadId", 0]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sched_yield",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("call-ext-raw-void"), "SwitchToThread", 0],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_pal_stack_limit",
            None,
            sym("i64"),
            [
                sym("let"),
                [[sym("lo"), sym("ptr"), [sym("alloca"), 8]], [sym("hi"), sym("ptr"), [sym("alloca"), 8]]],
                [sym("store"), sym("i64"), sym("lo"), 0, 0],
                [sym("store"), sym("i64"), sym("hi"), 0, 0],
                [
                    sym("call-ext-raw-void"),
                    "GetCurrentThreadStackLimits",
                    0,
                    [sym("ptr->i64"), sym("lo")],
                    [sym("ptr->i64"), sym("hi")]
                ],
                [
                    sym("$x9"),
                    [
                        sym("v"),
                        [sym("load"), sym("i64"), sym("lo"), 0],
                        sym("h"),
                        [sym("load"), sym("i64"), sym("hi"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("v"), 0], [sym("u>"), sym("h"), sym("v")]],
                        [
                            sym("$x9"),
                            [sym("sz"), [sym("-"), sym("h"), sym("v")]],
                            [sym("$x14"), [sym("u>="), sym("sz"), 131072], [sym("+"), sym("v"), 65536]],
                            [sym("$x14"), [sym("u>="), sym("sz"), 16384], [sym("+"), sym("v"), [sym("shr"), sym("sz"), 1]]]
                        ]
                    ],
                    [sym("ret"), [sym("-"), [sym("fp-get")], 524288]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_stack_limit_raw",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [
                    [sym("fp"), sym("i64"), [sym("fp-get")]],
                    [sym("lo"), sym("ptr"), [sym("alloca"), 8]],
                    [sym("hi"), sym("ptr"), [sym("alloca"), 8]]
                ],
                [sym("store"), sym("i64"), sym("lo"), 0, 0],
                [sym("store"), sym("i64"), sym("hi"), 0, 0],
                [
                    sym("call-ext-raw-void"),
                    "GetCurrentThreadStackLimits",
                    0,
                    [sym("ptr->i64"), sym("lo")],
                    [sym("ptr->i64"), sym("hi")]
                ],
                [
                    sym("$x9"),
                    [
                        sym("v"),
                        [sym("load"), sym("i64"), sym("lo"), 0],
                        sym("h"),
                        [sym("load"), sym("i64"), sym("hi"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("v"), 0], [sym("u>"), sym("h"), sym("v")]],
                        [
                            sym("$x9"),
                            [sym("sz"), [sym("-"), sym("h"), sym("v")]],
                            [
                                sym("$x11"),
                                [sym("and"), [sym("u>"), sym("fp"), sym("v")], [sym("u<"), sym("fp"), sym("h")]],
                                [sym("$x14"), [sym("u>="), sym("sz"), 131072], [sym("+"), sym("v"), 65536]],
                                [sym("$x14"), [sym("u>="), sym("sz"), 16384], [sym("+"), sym("v"), [sym("shr"), sym("sz"), 1]]]
                            ]
                        ]
                    ],
                    [sym("ret"), -1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_spawn_thread",
            [[sym("$x7"), sym("entry"), sym("arg"), sym("sbase"), sym("ssz"), sym("tc"), sym("counted")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_thread_handle",
            None,
            sym("i64"),
            [
                sym("ret"),
                [
                    sym("zext"),
                    sym("i64"),
                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "GetCurrentThreadId", 0]]
                ]
            ]
        ]
    ]

# Provide Win32 futex waits and wakes using SRW locks and condition variables.
# local
def xa_air_rt_pal_win_futex():
    return [
        [
            sym("routine"),
            "rt_pal_futex_table_init",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_pal_futex_table_destroy",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_pal_futex_wait",
            [[sym("$x7"), sym("addr"), sym("expected"), sym("timeout_ns")]],
            sym("i64"),
            [sym("if"), [sym("<"), sym("timeout_ns"), -1], [sym("ret"), -22]],
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("tbl"),
                        [sym("sym-addr"), "rt_pal_futex_table"],
                        sym("b"),
                        [sym("and"), [sym("xor"), [sym("shr"), sym("addr"), 3], [sym("shr"), sym("addr"), 11]], 63],
                        sym("srw"),
                        [sym("+"), sym("tbl"), [sym("*"), sym("b"), 8]],
                        sym("cv"),
                        [sym("$x40"), sym("tbl"), 512, [sym("*"), sym("b"), 8]]
                    ],
                    [sym("wc"), sym("ptr"), [sym("i64->ptr"), [sym("$x40"), sym("tbl"), 2048, [sym("*"), sym("b"), 8]]]]
                ],
                [sym("call-ext-raw-void"), "AcquireSRWLockExclusive", 0, sym("srw")],
                [
                    sym("$x9"),
                    [
                        sym("cur"),
                        [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("addr")], 0]]
                    ],
                    [
                        sym("$x11"),
                        [sym("!="), sym("cur"), [sym("and"), sym("expected"), 4294967295]],
                        [sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0, sym("srw")],
                        [sym("ret"), -11]
                    ]
                ],
                [
                    sym("$x13"),
                    sym("timeout_ns"),
                    [
                        sym("progn"),
                        [sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0, sym("srw")],
                        [sym("ret"), -110]
                    ]
                ],
                [
                    sym("$x9"),
                    [sym("tms"), 4294967295],
                    [
                        sym("if"),
                        [sym(">"), sym("timeout_ns"), 0],
                        [
                            sym("if"),
                            [sym(">"), sym("timeout_ns"), 4294967294000000],
                            [
                                sym("$x10"),
                                sym("tms"),
                                4294967294,
                                sym("tms"),
                                [sym("sdiv"), [sym("+"), sym("timeout_ns"), 999999], 1000000]
                            ]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("wc"), 0, [sym("+"), [sym("load"), sym("i64"), sym("wc"), 0], 1]],
                    [
                        sym("$x9"),
                        [
                            sym("ok"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [
                                    sym("trunc"),
                                    sym("i32"),
                                    [sym("call-ext-raw"), "SleepConditionVariableSRW", 0, sym("cv"), sym("srw"), sym("tms"), 0]
                                ]
                            ]
                        ],
                        [
                            sym("$x13"),
                            sym("ok"),
                            [
                                sym("$x9"),
                                [
                                    sym("e"),
                                    [sym("zext"), sym("i64"), [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "GetLastError", 0]]]
                                ],
                                [sym("store"), sym("i64"), sym("wc"), 0, [sym("-"), [sym("load"), sym("i64"), sym("wc"), 0], 1]],
                                [sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0, sym("srw")],
                                [sym("$x14"), [sym("=="), sym("e"), 1460], -110],
                                [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
                            ]
                        ],
                        [sym("store"), sym("i64"), sym("wc"), 0, [sym("-"), [sym("load"), sym("i64"), sym("wc"), 0], 1]],
                        [sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0, sym("srw")],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_futex_wake",
            [[sym("$x7"), sym("addr"), sym("count")]],
            sym("i64"),
            [sym("if"), [sym("<="), sym("count"), 0], [sym("ret"), 0]],
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("tbl"),
                        [sym("sym-addr"), "rt_pal_futex_table"],
                        sym("b"),
                        [sym("and"), [sym("xor"), [sym("shr"), sym("addr"), 3], [sym("shr"), sym("addr"), 11]], 63],
                        sym("srw"),
                        [sym("+"), sym("tbl"), [sym("*"), sym("b"), 8]],
                        sym("cv"),
                        [sym("$x40"), sym("tbl"), 512, [sym("*"), sym("b"), 8]]
                    ],
                    [sym("wc"), sym("ptr"), [sym("i64->ptr"), [sym("$x40"), sym("tbl"), 2048, [sym("*"), sym("b"), 8]]]]
                ],
                [sym("call-ext-raw-void"), "AcquireSRWLockExclusive", 0, sym("srw")],
                [
                    sym("$x9"),
                    [sym("w"), [sym("load"), sym("i64"), sym("wc"), 0]],
                    [
                        sym("if"),
                        [sym(">"), sym("w"), 0],
                        [sym("call-ext-raw-void"), "WakeAllConditionVariable", 0, sym("cv")]
                    ],
                    [sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0, sym("srw")],
                    [sym("if"), [sym("<"), sym("w"), sym("count")], [sym("ret"), sym("w")], [sym("ret"), sym("count")]]
                ]
            ]
        ]
    ]

# Initialize Winsock and translate PAL socket handles, addresses, and flags.
# local
def xa_air_rt_pal_win_socket_helpers():
    return [
        [
            sym("routine"),
            "rt_win_wsa_ensure",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tbl"), sym("i64"), [sym("sym-addr"), "rt_pal_futex_table"]],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), 1040]]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("load-acq"), sym("i64"), sym("sp"), 0], 0],
                    [
                        sym("let*"),
                        [
                            [sym("wsa"), sym("ptr"), [sym("alloca"), 408]],
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sext"),
                                    sym("i64"),
                                    [
                                        sym("trunc"),
                                        sym("i32"),
                                        [sym("call-ext-raw"), "WSAStartup", 0, 514, [sym("ptr->i64"), sym("wsa")]]
                                    ]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), 0], [sym("store-rel"), sym("i64"), sym("sp"), 0, 1]]
                    ]
                ]
            ],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_win_wsa_neg_errno",
            None,
            sym("i64"),
            [
                sym("$x9"),
                [
                    sym("e"),
                    [sym("zext"), sym("i64"), [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "WSAGetLastError", 0]]]
                ],
                [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_win_sock_of",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("!="), [sym("call"), "rt_win_fd_kind", sym("fd")], 2], [sym("ret"), -1]],
            [sym("ret"), [sym("call"), "rt_win_fd_to_handle", sym("fd")]]
        ],
        [
            sym("routine"),
            "rt_win_sa_in",
            [[sym("$x7"), sym("addr"), sym("len"), sym("tmp")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("$x14"),
                [sym("or"), [sym("=="), sym("addr"), 0], [sym("<"), sym("len"), 2], [sym(">"), sym("len"), 128]],
                sym("addr")
            ],
            [sym("memcpy"), [sym("i64->ptr"), sym("tmp")], [sym("i64->ptr"), sym("addr")], sym("len")],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("tmp")], 0]],
                    10
                ],
                [sym("store"), sym("i16"), [sym("i64->ptr"), sym("tmp")], 0, [sym("trunc"), sym("i16"), 23]]
            ],
            [sym("ret"), sym("tmp")]
        ],
        [
            sym("routine"),
            "rt_win_sa_out",
            [[sym("addr"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("if"),
                [sym("!="), sym("addr"), 0],
                [
                    sym("if"),
                    [
                        sym("=="),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i16"), [sym("i64->ptr"), sym("addr")], 0]],
                        23
                    ],
                    [sym("store"), sym("i16"), [sym("i64->ptr"), sym("addr")], 0, [sym("trunc"), sym("i16"), 10]]
                ]
            ],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_win_msg_flags",
            [[sym("fl"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("$x9"),
                [sym("w"), [sym("and"), sym("fl"), 3]],
                [sym("$x12"), [sym("and"), sym("fl"), 256], [sym("set!"), sym("w"), [sym("or"), sym("w"), 8]]],
                [sym("ret"), sym("w")]
            ]
        ],
        [
            sym("routine"),
            "rt_win_sock_ready",
            [[sym("$x7"), sym("s"), sym("want")]],
            sym("i64"),
            [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("alloca"), 16]]],
                [sym("store"), sym("i64"), sym("p"), 0, sym("s")],
                [sym("store"), sym("i16"), sym("p"), 8, [sym("trunc"), sym("i16"), sym("want")]],
                [sym("store"), sym("i16"), sym("p"), 10, [sym("trunc"), sym("i16"), 0]],
                [
                    sym("$x9"),
                    [
                        sym("rc"),
                        [
                            sym("sext"),
                            sym("i64"),
                            [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "WSAPoll", 0, [sym("ptr->i64"), sym("p")], 1, 0]]
                        ]
                    ],
                    [sym("if"), [sym(">"), sym("rc"), 0], [sym("ret"), 1], [sym("ret"), 0]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_win_sock_flags",
            [[sym("$x7"), sym("s"), sym("fl")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("fl"), 2048], 0],
                [
                    sym("let"),
                    [[sym("argp"), sym("ptr"), [sym("alloca"), 8]]],
                    [sym("store"), sym("i64"), sym("argp"), 0, 1],
                    [sym("call-ext-raw-void"), "ioctlsocket", 0, sym("s"), 2147772030, [sym("ptr->i64"), sym("argp")]]
                ]
            ],
            [sym("ret")]
        ]
    ]

# Provide Winsock connection setup and datagram I/O.
# local
def xa_air_rt_pal_win_socket_io():
    return [
        [
            sym("routine"),
            "rt_pal_socket",
            [[sym("$x7"), sym("domain"), sym("stype"), sym("proto")]],
            sym("i64"),
            [sym("call-void"), "rt_win_wsa_ensure"],
            [
                sym("$x8"),
                [
                    sym("wd"),
                    [sym("if"), [sym("=="), sym("domain"), 10], 23, sym("domain")],
                    sym("s"),
                    [sym("call-ext-raw"), "socket", 0, sym("wd"), [sym("and"), sym("stype"), 15], sym("proto")]
                ],
                [sym("$x14"), [sym("=="), sym("s"), -1], [sym("call"), "rt_win_wsa_neg_errno"]],
                [sym("call-void"), "rt_win_sock_flags", sym("s"), sym("stype")],
                [
                    sym("$x9"),
                    [sym("fd"), [sym("call"), "rt_win_fd_alloc", sym("s"), 2]],
                    [sym("if"), [sym("<"), sym("fd"), 0], [sym("call-ext-raw-void"), "closesocket", 0, sym("s")]],
                    [sym("ret"), sym("fd")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_bind",
            [[sym("$x7"), sym("fd"), sym("addr"), sym("addrlen")]],
            sym("i64"),
            [
                sym("let"),
                [
                    [sym("s"), sym("i64"), [sym("call"), "rt_win_sock_of", sym("fd")]],
                    [sym("tmp"), sym("ptr"), [sym("alloca"), 128]]
                ],
                [sym("$x14"), [sym("=="), sym("s"), -1], -88],
                [
                    sym("$x9"),
                    [
                        sym("rc"),
                        [
                            sym("sext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [
                                    sym("call-ext-raw"),
                                    "bind",
                                    0,
                                    sym("s"),
                                    [sym("call"), "rt_win_sa_in", sym("addr"), sym("addrlen"), [sym("ptr->i64"), sym("tmp")]],
                                    sym("addrlen")
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("rc"), 0],
                        [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_listen",
            [[sym("$x7"), sym("fd"), sym("backlog")]],
            sym("i64"),
            [
                sym("$x9"),
                [sym("s"), [sym("call"), "rt_win_sock_of", sym("fd")]],
                [sym("$x14"), [sym("=="), sym("s"), -1], -88],
                [
                    sym("$x9"),
                    [
                        sym("rc"),
                        [
                            sym("sext"),
                            sym("i64"),
                            [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "listen", 0, sym("s"), sym("backlog")]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("rc"), 0],
                        [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_accept",
            [[sym("$x7"), sym("fd"), sym("addr"), sym("addrlen_ptr"), sym("flags")]],
            sym("i64"),
            [
                sym("$x9"),
                [sym("ls"), [sym("call"), "rt_win_sock_of", sym("fd")]],
                [sym("$x14"), [sym("=="), sym("ls"), -1], -88],
                [
                    sym("$x9"),
                    [sym("s"), [sym("call-ext-raw"), "accept", 0, sym("ls"), sym("addr"), sym("addrlen_ptr")]],
                    [sym("$x14"), [sym("=="), sym("s"), -1], [sym("call"), "rt_win_wsa_neg_errno"]],
                    [sym("call-void"), "rt_win_sa_out", sym("addr")],
                    [sym("call-void"), "rt_win_sock_flags", sym("s"), sym("flags")],
                    [
                        sym("$x9"),
                        [sym("nfd"), [sym("call"), "rt_win_fd_alloc", sym("s"), 2]],
                        [sym("if"), [sym("<"), sym("nfd"), 0], [sym("call-ext-raw-void"), "closesocket", 0, sym("s")]],
                        [sym("ret"), sym("nfd")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_connect",
            [[sym("$x7"), sym("fd"), sym("addr"), sym("addrlen")]],
            sym("i64"),
            [
                sym("let"),
                [
                    [sym("s"), sym("i64"), [sym("call"), "rt_win_sock_of", sym("fd")]],
                    [sym("tmp"), sym("ptr"), [sym("alloca"), 128]]
                ],
                [sym("$x14"), [sym("=="), sym("s"), -1], -88],
                [
                    sym("$x9"),
                    [
                        sym("rc"),
                        [
                            sym("sext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [
                                    sym("call-ext-raw"),
                                    "connect",
                                    0,
                                    sym("s"),
                                    [sym("call"), "rt_win_sa_in", sym("addr"), sym("addrlen"), [sym("ptr->i64"), sym("tmp")]],
                                    sym("addrlen")
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("rc"), 0],
                        [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sendto",
            [[sym("$x7"), sym("fd"), sym("buf"), sym("n"), sym("flags"), sym("addr"), sym("addrlen")]],
            sym("i64"),
            [sym("if"), [sym("<"), sym("n"), 0], [sym("ret"), -22]],
            [
                sym("let"),
                [
                    [sym("s"), sym("i64"), [sym("call"), "rt_win_sock_of", sym("fd")]],
                    [sym("tmp"), sym("ptr"), [sym("alloca"), 128]],
                    [sym("cnt"), sym("i64"), sym("n")]
                ],
                [sym("$x14"), [sym("=="), sym("s"), -1], -88],
                [sym("$x15"), [sym(">"), sym("cnt"), 2147483647], sym("cnt"), 2147483647],
                [
                    sym("$x12"),
                    [sym("and"), sym("flags"), 64],
                    [sym("$x13"), [sym("call"), "rt_win_sock_ready", sym("s"), 16], [sym("ret"), -11]]
                ],
                [
                    sym("$x9"),
                    [
                        sym("rc"),
                        [
                            sym("sext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [
                                    sym("call-ext-raw"),
                                    "sendto",
                                    0,
                                    sym("s"),
                                    sym("buf"),
                                    sym("cnt"),
                                    [sym("call"), "rt_win_msg_flags", sym("flags")],
                                    [sym("call"), "rt_win_sa_in", sym("addr"), sym("addrlen"), [sym("ptr->i64"), sym("tmp")]],
                                    sym("addrlen")
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("rc"), 0],
                        [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
                        [sym("ret"), sym("rc")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_recvfrom",
            [[sym("$x7"), sym("fd"), sym("buf"), sym("n"), sym("flags"), sym("addr"), sym("addrlen_ptr")]],
            sym("i64"),
            [sym("if"), [sym("<"), sym("n"), 0], [sym("ret"), -22]],
            [
                sym("$x9"),
                [sym("s"), [sym("call"), "rt_win_sock_of", sym("fd")], sym("cnt"), sym("n")],
                [sym("$x14"), [sym("=="), sym("s"), -1], -88],
                [sym("$x15"), [sym(">"), sym("cnt"), 2147483647], sym("cnt"), 2147483647],
                [
                    sym("$x12"),
                    [sym("and"), sym("flags"), 64],
                    [sym("$x13"), [sym("call"), "rt_win_sock_ready", sym("s"), 256], [sym("ret"), -11]]
                ],
                [
                    sym("$x9"),
                    [
                        sym("rc"),
                        [
                            sym("sext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [
                                    sym("call-ext-raw"),
                                    "recvfrom",
                                    0,
                                    sym("s"),
                                    sym("buf"),
                                    sym("cnt"),
                                    [sym("call"), "rt_win_msg_flags", sym("flags")],
                                    sym("addr"),
                                    sym("addrlen_ptr")
                                ]
                            ]
                        ]
                    ],
                    [sym("$x14"), [sym("<"), sym("rc"), 0], [sym("call"), "rt_win_wsa_neg_errno"]],
                    [sym("call-void"), "rt_win_sa_out", sym("addr")],
                    [sym("ret"), sym("rc")]
                ]
            ]
        ]
    ]

# Translate socket options and provide option access and shutdown.
# local
def xa_air_rt_pal_win_socket_options():
    return [
        [
            sym("routine"),
            "rt_win_sol_opt",
            [[sym("opt"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("=="), sym("opt"), 2], [sym("ret"), 4]],
            [sym("if"), [sym("=="), sym("opt"), 3], [sym("ret"), 4104]],
            [sym("if"), [sym("=="), sym("opt"), 4], [sym("ret"), 4103]],
            [sym("if"), [sym("=="), sym("opt"), 6], [sym("ret"), 32]],
            [sym("if"), [sym("=="), sym("opt"), 7], [sym("ret"), 4097]],
            [sym("if"), [sym("=="), sym("opt"), 8], [sym("ret"), 4098]],
            [sym("if"), [sym("=="), sym("opt"), 9], [sym("ret"), 8]],
            [sym("if"), [sym("=="), sym("opt"), 13], [sym("ret"), 128]],
            [sym("if"), [sym("=="), sym("opt"), 20], [sym("ret"), 4102]],
            [sym("if"), [sym("=="), sym("opt"), 21], [sym("ret"), 4101]],
            [sym("ret"), -1]
        ],
        [
            sym("routine"),
            "rt_pal_setsockopt",
            [[sym("$x7"), sym("fd"), sym("level"), sym("optname"), sym("optval"), sym("optlen")]],
            sym("i64"),
            [
                sym("let"),
                [
                    [
                        sym("$x2"),
                        sym("s"),
                        [sym("call"), "rt_win_sock_of", sym("fd")],
                        sym("wl"),
                        sym("level"),
                        sym("wo"),
                        sym("optname"),
                        sym("vp"),
                        sym("optval"),
                        sym("vl"),
                        sym("optlen")
                    ],
                    [sym("tmp"), sym("ptr"), [sym("alloca"), 16]]
                ],
                [sym("$x14"), [sym("=="), sym("s"), -1], -88],
                [
                    sym("$x11"),
                    [sym("=="), sym("level"), 1],
                    [sym("$x10"), sym("wl"), 65535, sym("wo"), [sym("call"), "rt_win_sol_opt", sym("optname")]],
                    [sym("if"), [sym("<"), sym("wo"), 0], [sym("ret"), -92]],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("or"), [sym("=="), sym("optname"), 20], [sym("=="), sym("optname"), 21]],
                            [sym(">="), sym("optlen"), 16]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("tv"), sym("ptr"), [sym("i64->ptr"), sym("optval")]],
                                [
                                    sym("ms"),
                                    sym("i64"),
                                    [
                                        sym("$x22"),
                                        [sym("load"), sym("i64"), sym("tv"), 0],
                                        1000,
                                        [sym("sdiv"), [sym("load"), sym("i64"), sym("tv"), 8], 1000]
                                    ]
                                ]
                            ],
                            [
                                sym("$x15"),
                                [sym("and"), [sym("=="), sym("ms"), 0], [sym(">"), [sym("load"), sym("i64"), sym("tv"), 8], 0]],
                                sym("ms"),
                                1
                            ],
                            [sym("store"), sym("i32"), sym("tmp"), 0, [sym("trunc"), sym("i32"), sym("ms")]],
                            [sym("$x10"), sym("vp"), [sym("ptr->i64"), sym("tmp")], sym("vl"), 4]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("optname"), 13], [sym(">="), sym("optlen"), 8]],
                        [
                            sym("let"),
                            [[sym("lp"), sym("ptr"), [sym("i64->ptr"), sym("optval")]]],
                            [
                                sym("store"),
                                sym("i16"),
                                sym("tmp"),
                                0,
                                [sym("trunc"), sym("i16"), [sym("load"), sym("i32"), sym("lp"), 0]]
                            ],
                            [
                                sym("store"),
                                sym("i16"),
                                sym("tmp"),
                                2,
                                [sym("trunc"), sym("i16"), [sym("load"), sym("i32"), sym("lp"), 4]]
                            ],
                            [sym("$x10"), sym("vp"), [sym("ptr->i64"), sym("tmp")], sym("vl"), 4]
                        ]
                    ]
                ],
                [
                    sym("$x15"),
                    [sym("and"), [sym("=="), sym("level"), 41], [sym("=="), sym("optname"), 26]],
                    sym("wo"),
                    27
                ],
                [
                    sym("$x9"),
                    [
                        sym("rc"),
                        [
                            sym("sext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [sym("call-ext-raw"), "setsockopt", 0, sym("s"), sym("wl"), sym("wo"), sym("vp"), sym("vl")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("rc"), 0],
                        [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_getsockopt",
            [[sym("$x7"), sym("fd"), sym("level"), sym("optname"), sym("optval"), sym("optlen_ptr")]],
            sym("i64"),
            [
                sym("$x9"),
                [
                    sym("s"),
                    [sym("call"), "rt_win_sock_of", sym("fd")],
                    sym("wl"),
                    sym("level"),
                    sym("wo"),
                    sym("optname")
                ],
                [sym("$x14"), [sym("=="), sym("s"), -1], -88],
                [
                    sym("$x11"),
                    [sym("=="), sym("level"), 1],
                    [sym("$x10"), sym("wl"), 65535, sym("wo"), [sym("call"), "rt_win_sol_opt", sym("optname")]],
                    [sym("if"), [sym("<"), sym("wo"), 0], [sym("ret"), -92]]
                ],
                [
                    sym("$x15"),
                    [sym("and"), [sym("=="), sym("level"), 41], [sym("=="), sym("optname"), 26]],
                    sym("wo"),
                    27
                ],
                [
                    sym("$x9"),
                    [
                        sym("rc"),
                        [
                            sym("sext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [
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
                    [sym("$x14"), [sym("<"), sym("rc"), 0], [sym("call"), "rt_win_wsa_neg_errno"]],
                    [
                        sym("if"),
                        [sym("and"), [sym("=="), sym("level"), 1], [sym("=="), sym("optname"), 4]],
                        [
                            sym("$x9"),
                            [sym("ev"), [sym("$x29"), [sym("i64->ptr"), sym("optval")], 0]],
                            [
                                sym("store"),
                                sym("i32"),
                                [sym("i64->ptr"), sym("optval")],
                                0,
                                [sym("trunc"), sym("i32"), [sym("call"), "rt_pal_map_os_errno", sym("ev")]]
                            ]
                        ]
                    ],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_getsockname",
            [[sym("$x7"), sym("fd"), sym("addr"), sym("addrlen_ptr")]],
            sym("i64"),
            [
                sym("$x9"),
                [sym("s"), [sym("call"), "rt_win_sock_of", sym("fd")]],
                [sym("$x14"), [sym("=="), sym("s"), -1], -88],
                [
                    sym("$x9"),
                    [
                        sym("rc"),
                        [
                            sym("sext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [sym("call-ext-raw"), "getsockname", 0, sym("s"), sym("addr"), sym("addrlen_ptr")]
                            ]
                        ]
                    ],
                    [sym("$x14"), [sym("<"), sym("rc"), 0], [sym("call"), "rt_win_wsa_neg_errno"]],
                    [sym("call-void"), "rt_win_sa_out", sym("addr")],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_getpeername",
            [[sym("$x7"), sym("fd"), sym("addr"), sym("addrlen_ptr")]],
            sym("i64"),
            [
                sym("$x9"),
                [sym("s"), [sym("call"), "rt_win_sock_of", sym("fd")]],
                [sym("$x14"), [sym("=="), sym("s"), -1], -88],
                [
                    sym("$x9"),
                    [
                        sym("rc"),
                        [
                            sym("sext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [sym("call-ext-raw"), "getpeername", 0, sym("s"), sym("addr"), sym("addrlen_ptr")]
                            ]
                        ]
                    ],
                    [sym("$x14"), [sym("<"), sym("rc"), 0], [sym("call"), "rt_win_wsa_neg_errno"]],
                    [sym("call-void"), "rt_win_sa_out", sym("addr")],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_shutdown",
            [[sym("$x7"), sym("fd"), sym("how")]],
            sym("i64"),
            [
                sym("$x9"),
                [sym("s"), [sym("call"), "rt_win_sock_of", sym("fd")]],
                [sym("$x14"), [sym("=="), sym("s"), -1], -88],
                [
                    sym("$x9"),
                    [
                        sym("rc"),
                        [
                            sym("sext"),
                            sym("i64"),
                            [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "shutdown", 0, sym("s"), sym("how")]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("rc"), 0],
                        [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ]
    ]

# Translate poll event masks and poll Win32 sockets.
# local
def xa_air_rt_pal_win_poll():
    return [
        [
            sym("routine"),
            "rt_win_poll_rev",
            [[sym("w"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [[sym("r"), sym("i64"), 0]],
                [sym("$x12"), [sym("and"), sym("w"), 768], [sym("set!"), sym("r"), [sym("or"), sym("r"), 1]]],
                [sym("$x12"), [sym("and"), sym("w"), 1024], [sym("set!"), sym("r"), [sym("or"), sym("r"), 2]]],
                [sym("$x12"), [sym("and"), sym("w"), 48], [sym("set!"), sym("r"), [sym("or"), sym("r"), 4]]],
                [sym("$x12"), [sym("and"), sym("w"), 1], [sym("set!"), sym("r"), [sym("or"), sym("r"), 8]]],
                [sym("$x12"), [sym("and"), sym("w"), 2], [sym("set!"), sym("r"), [sym("or"), sym("r"), 16]]],
                [sym("$x12"), [sym("and"), sym("w"), 4], [sym("set!"), sym("r"), [sym("or"), sym("r"), 32]]],
                [sym("ret"), sym("r")]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_poll",
            [[sym("$x7"), sym("fds"), sym("nfds"), sym("timeout_ms")]],
            sym("i64"),
            [sym("if"), [sym("or"), [sym("<"), sym("nfds"), 0], [sym(">"), sym("nfds"), 64]], [sym("ret"), -22]],
            [
                sym("let"),
                [
                    [sym("wp"), sym("ptr"), [sym("alloca"), 1024]],
                    [sym("$x2"), sym("i"), 0, sym("nsock"), 0, sym("nready"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("nfds")],
                    [
                        sym("let*"),
                        [
                            [sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("fds"), [sym("*"), sym("i"), 8]]]],
                            [
                                sym("$x2"),
                                sym("fd"),
                                [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), 0]],
                                sym("ev"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("lp"), 4]]
                            ],
                            [
                                sym("wq"),
                                sym("ptr"),
                                [sym("i64->ptr"), [sym("+"), [sym("ptr->i64"), sym("wp")], [sym("*"), sym("i"), 16]]]
                            ]
                        ],
                        [sym("store"), sym("i16"), sym("lp"), 6, [sym("trunc"), sym("i16"), 0]],
                        [sym("store"), sym("i64"), sym("wq"), 0, -1],
                        [sym("store"), sym("i16"), sym("wq"), 8, [sym("trunc"), sym("i16"), 0]],
                        [sym("store"), sym("i16"), sym("wq"), 10, [sym("trunc"), sym("i16"), 0]],
                        [
                            sym("if"),
                            [sym(">="), sym("fd"), 0],
                            [
                                sym("$x9"),
                                [sym("k"), [sym("call"), "rt_win_fd_kind", sym("fd")]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("k"), 2],
                                    [
                                        sym("$x9"),
                                        [sym("wev"), 0],
                                        [sym("$x12"), [sym("and"), sym("ev"), 1], [sym("set!"), sym("wev"), [sym("or"), sym("wev"), 256]]],
                                        [sym("$x12"), [sym("and"), sym("ev"), 4], [sym("set!"), sym("wev"), [sym("or"), sym("wev"), 16]]],
                                        [sym("store"), sym("i64"), sym("wq"), 0, [sym("call"), "rt_win_fd_to_handle", sym("fd")]],
                                        [sym("store"), sym("i16"), sym("wq"), 8, [sym("trunc"), sym("i16"), sym("wev")]],
                                        [sym("$x23"), sym("nsock"), 1]
                                    ],
                                    [
                                        sym("$x13"),
                                        sym("k"),
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i16"), sym("lp"), 6, [sym("trunc"), sym("i16"), 32]],
                                            [sym("$x23"), sym("nready"), 1]
                                        ],
                                        [
                                            sym("$x9"),
                                            [sym("rv"), [sym("and"), sym("ev"), 5]],
                                            [
                                                sym("$x12"),
                                                sym("rv"),
                                                [
                                                    sym("progn"),
                                                    [sym("store"), sym("i16"), sym("lp"), 6, [sym("trunc"), sym("i16"), sym("rv")]],
                                                    [sym("$x23"), sym("nready"), 1]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [
                    sym("$x13"),
                    sym("nsock"),
                    [
                        sym("progn"),
                        [
                            sym("$x13"),
                            sym("nready"),
                            [
                                sym("if"),
                                [sym(">"), sym("timeout_ms"), 0],
                                [sym("call-ext-raw-void"), "Sleep", 0, sym("timeout_ms")],
                                [sym("if"), [sym("<"), sym("timeout_ms"), 0], [sym("call-ext-raw-void"), "Sleep", 0, 4294967295]]
                            ]
                        ],
                        [sym("ret"), sym("nready")]
                    ]
                ],
                [
                    sym("$x9"),
                    [
                        sym("rc"),
                        [
                            sym("sext"),
                            sym("i64"),
                            [
                                sym("trunc"),
                                sym("i32"),
                                [
                                    sym("call-ext-raw"),
                                    "WSAPoll",
                                    0,
                                    [sym("ptr->i64"), sym("wp")],
                                    sym("nfds"),
                                    [sym("if"), [sym(">"), sym("nready"), 0], 0, sym("timeout_ms")]
                                ]
                            ]
                        ]
                    ],
                    [sym("$x14"), [sym("<"), sym("rc"), 0], [sym("call"), "rt_win_wsa_neg_errno"]],
                    [sym("set!"), sym("i"), 0],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("nfds")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("wq"),
                                    sym("ptr"),
                                    [sym("i64->ptr"), [sym("+"), [sym("ptr->i64"), sym("wp")], [sym("*"), sym("i"), 16]]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("load"), sym("i64"), sym("wq"), 0], -1],
                                [
                                    sym("$x9"),
                                    [
                                        sym("lr"),
                                        [
                                            sym("call"),
                                            "rt_win_poll_rev",
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("wq"), 10]]
                                        ]
                                    ],
                                    [
                                        sym("$x12"),
                                        sym("lr"),
                                        [
                                            sym("progn"),
                                            [
                                                sym("store"),
                                                sym("i16"),
                                                [sym("i64->ptr"), [sym("+"), sym("fds"), [sym("*"), sym("i"), 8]]],
                                                6,
                                                [sym("trunc"), sym("i16"), sym("lr")]
                                            ],
                                            [sym("$x23"), sym("nready"), 1]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("ret"), sym("nready")]
                ]
            ]
        ]
    ]

# Bridge the legacy Linux syscall surface or report unsupported calls.
# local
def xa_air_rt_pal_win_compat():
    return [
        [
            sym("routine"),
            "rt_pal_sys_mmap",
            [[sym("$x7"), sym("addr"), sym("sz"), sym("prot"), sym("flags"), sym("fd"), sym("off")]],
            sym("i64"),
            [
                sym("$x14"),
                [sym("!="), [sym("and"), sym("flags"), 32], 0],
                [sym("call"), "rt_pal_mmap_anon", sym("sz")]
            ],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_openat",
            [[sym("$x7"), sym("dirfd"), sym("path"), sym("lfl"), sym("mode")]],
            sym("i64"),
            [
                sym("$x9"),
                [sym("pf"), [sym("and"), sym("lfl"), 3]],
                [sym("$x15"), [sym("!="), [sym("and"), sym("lfl"), 64], 0], sym("pf"), [sym("or"), sym("pf"), 4]],
                [sym("$x15"), [sym("!="), [sym("and"), sym("lfl"), 512], 0], sym("pf"), [sym("or"), sym("pf"), 8]],
                [sym("$x15"), [sym("!="), [sym("and"), sym("lfl"), 1024], 0], sym("pf"), [sym("or"), sym("pf"), 16]],
                [sym("ret"), [sym("call"), "rt_pal_open", sym("path"), sym("pf"), sym("mode")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_getrandom",
            [[sym("$x7"), sym("buf"), sym("n"), sym("flags")]],
            sym("i64"),
            [sym("ret"), [sym("call"), "rt_pal_getrandom", sym("buf"), sym("n")]]
        ],
        [
            sym("routine"),
            "rt_win_ft_sum_ns",
            [[sym("$x7"), sym("kp"), sym("up")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("ret"), [sym("*"), [sym("+"), [sym("$x6"), sym("kp"), 0], [sym("$x6"), sym("up"), 0]], 100]]
        ],
        [
            sym("routine"),
            "rt_pal_sys_clock_gettime",
            [[sym("$x7"), sym("clk"), sym("ts_i")]],
            sym("i64"),
            [
                sym("let"),
                [[sym("ns"), sym("i64"), 0], [sym("fb"), sym("ptr"), [sym("alloca"), 32]]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("clk"), 0], [sym("=="), sym("clk"), 5]],
                    [
                        sym("progn"),
                        [sym("call-ext-raw-void"), "GetSystemTimePreciseAsFileTime", 0, [sym("ptr->i64"), sym("fb")]],
                        [
                            sym("set!"),
                            sym("ns"),
                            [sym("*"), [sym("-"), [sym("load"), sym("i64"), sym("fb"), 0], 116444736000000000], 100]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), sym("clk"), 1],
                            [sym("=="), sym("clk"), 4],
                            [sym("=="), sym("clk"), 6],
                            [sym("=="), sym("clk"), 7]
                        ],
                        [sym("set!"), sym("ns"), [sym("call"), "rt_pal_clock_ns"]],
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("clk"), 2], [sym("=="), sym("clk"), 3]],
                            [
                                sym("$x8"),
                                [
                                    sym("hp"),
                                    [sym("if"), [sym("=="), sym("clk"), 2], -1, -2],
                                    sym("b"),
                                    [sym("ptr->i64"), sym("fb")],
                                    sym("ok"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("clk"), 2],
                                        [
                                            sym("zext"),
                                            sym("i64"),
                                            [
                                                sym("trunc"),
                                                sym("i32"),
                                                [
                                                    sym("call-ext-raw"),
                                                    "GetProcessTimes",
                                                    0,
                                                    sym("hp"),
                                                    sym("b"),
                                                    [sym("+"), sym("b"), 8],
                                                    [sym("+"), sym("b"), 16],
                                                    [sym("+"), sym("b"), 24]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("zext"),
                                            sym("i64"),
                                            [
                                                sym("trunc"),
                                                sym("i32"),
                                                [
                                                    sym("call-ext-raw"),
                                                    "GetThreadTimes",
                                                    0,
                                                    sym("hp"),
                                                    sym("b"),
                                                    [sym("+"), sym("b"), 8],
                                                    [sym("+"), sym("b"), 16],
                                                    [sym("+"), sym("b"), 24]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("$x14"), [sym("=="), sym("ok"), 0], [sym("call"), "rt_pal_neg_errno"]],
                                [
                                    sym("set!"),
                                    sym("ns"),
                                    [sym("call"), "rt_win_ft_sum_ns", [sym("+"), sym("b"), 16], [sym("+"), sym("b"), 24]]
                                ]
                            ],
                            [sym("ret"), -22]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("tsp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]],
                    [
                        sym("$x3"),
                        sym("tsp"),
                        0,
                        [sym("sdiv"), sym("ns"), 1000000000],
                        8,
                        [sym("srem"), sym("ns"), 1000000000]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_nanosleep",
            [[sym("$x7"), sym("req"), sym("rem")]],
            sym("i64"),
            [
                sym("let*"),
                [
                    [sym("rp"), sym("ptr"), [sym("i64->ptr"), sym("req")]],
                    [
                        sym("ns"),
                        sym("i64"),
                        [
                            sym("$x22"),
                            [sym("load"), sym("i64"), sym("rp"), 0],
                            1000000000,
                            [sym("load"), sym("i64"), sym("rp"), 8]
                        ]
                    ]
                ],
                [sym("ret"), [sym("call"), "rt_pal_nanosleep", sym("ns")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_futex",
            [[sym("$x7"), sym("addr"), sym("op"), sym("val"), sym("ts_i"), sym("u2"), sym("v3")]],
            sym("i64"),
            [
                sym("let"),
                [[sym("cmd"), sym("i64"), [sym("and"), sym("op"), 127]]],
                [
                    sym("$x13"),
                    sym("cmd"),
                    [
                        sym("$x9"),
                        [sym("tns"), -1],
                        [
                            sym("$x12"),
                            sym("ts_i"),
                            [
                                sym("let*"),
                                [
                                    [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]],
                                    [
                                        sym("$x2"),
                                        sym("sec"),
                                        [sym("load"), sym("i64"), sym("tp"), 0],
                                        sym("nsec"),
                                        [sym("load"), sym("i64"), sym("tp"), 8]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("<"), sym("sec"), 0],
                                        [sym("<"), sym("nsec"), 0],
                                        [sym(">="), sym("nsec"), 1000000000]
                                    ],
                                    [sym("ret"), -22]
                                ],
                                [
                                    sym("set!"),
                                    sym("tns"),
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym(">"), sym("sec"), 9223372036],
                                            [sym("and"), [sym("=="), sym("sec"), 9223372036], [sym(">"), sym("nsec"), 854775807]]
                                        ],
                                        9223372036854775807,
                                        [sym("+"), [sym("*"), sym("sec"), 1000000000], sym("nsec")]
                                    ]
                                ]
                            ]
                        ],
                        [sym("ret"), [sym("call"), "rt_pal_futex_wait", sym("addr"), sym("val"), sym("tns")]]
                    ]
                ],
                [
                    sym("$x14"),
                    [sym("=="), sym("cmd"), 1],
                    [sym("call"), "rt_pal_futex_wake", sym("addr"), sym("val")]
                ],
                [sym("ret"), -38]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_fcntl",
            [[sym("$x7"), sym("fd"), sym("cmd"), sym("arg")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_accept4",
            [[sym("$x7"), sym("fd"), sym("addr"), sym("addrlen"), sym("flags")]],
            sym("i64"),
            [sym("ret"), [sym("call"), "rt_pal_accept", sym("fd"), sym("addr"), sym("addrlen"), sym("flags")]]
        ],
        [
            sym("routine"),
            "rt_pal_sys_ppoll",
            [[sym("$x7"), sym("fds"), sym("nfds"), sym("ts_i"), sym("sm"), sym("ssz")]],
            sym("i64"),
            [
                sym("$x9"),
                [sym("ms"), -1],
                [
                    sym("$x12"),
                    sym("ts_i"),
                    [
                        sym("let"),
                        [[sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]],
                        [
                            sym("set!"),
                            sym("ms"),
                            [
                                sym("+"),
                                [sym("*"), [sym("load"), sym("i64"), sym("tp"), 0], 1000],
                                [sym("sdiv"), [sym("load"), sym("i64"), sym("tp"), 8], 1000000]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), [sym("call"), "rt_pal_poll", sym("fds"), sym("nfds"), sym("ms")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_pipe2",
            [[sym("$x7"), sym("fds"), sym("flags")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_mkdirat",
            [[sym("$x7"), sym("dirfd"), sym("path"), sym("mode")]],
            sym("i64"),
            [sym("ret"), [sym("call"), "rt_pal_mkdir", sym("path"), sym("mode")]]
        ],
        [
            sym("routine"),
            "rt_pal_sys_unlinkat",
            [[sym("$x7"), sym("dirfd"), sym("path"), sym("flags")]],
            sym("i64"),
            [sym("ret"), [sym("call"), "rt_pal_unlink", sym("path")]]
        ],
        [
            sym("routine"),
            "rt_pal_sys_renameat",
            [[sym("$x7"), sym("d1"), sym("src"), sym("d2"), sym("dst")]],
            sym("i64"),
            [sym("ret"), [sym("call"), "rt_pal_rename", sym("src"), sym("dst")]]
        ],
        [
            sym("routine"),
            "rt_pal_sys_readlinkat",
            [[sym("$x7"), sym("dirfd"), sym("path"), sym("buf"), sym("buflen")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_fchmod",
            [[sym("$x7"), sym("fd"), sym("mode")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_fchmodat",
            [[sym("$x7"), sym("dirfd"), sym("path"), sym("mode"), sym("flags")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_wait4",
            [[sym("$x7"), sym("pid"), sym("st_ptr"), sym("opts"), sym("ru")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_kill",
            [[sym("$x7"), sym("pid"), sym("sig")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_dup3",
            [[sym("$x7"), sym("oldfd"), sym("newfd"), sym("flags")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_ioctl",
            [[sym("$x7"), sym("fd"), sym("req"), sym("arg")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_sigaction",
            [[sym("$x7"), sym("sig"), sym("act"), sym("oldact"), sym("sigsetsize")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_prlimit64",
            [[sym("$x7"), sym("pid"), sym("res"), sym("newlim"), sym("oldlim")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_getrlimit",
            [[sym("$x7"), sym("res"), sym("rlim")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_statx",
            [[sym("$x7"), sym("dirfd"), sym("path"), sym("flags"), sym("mask"), sym("out_buf")]],
            sym("i64"),
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_fstatat",
            [[sym("$x7"), sym("dirfd"), sym("path"), sym("out_buf"), sym("flags")]],
            sym("i64"),
            [sym("ret"), -38]
        ]
    ]

# Initialize library TLS and attach caller threads under the lifecycle lock.
# local
def xa_air_rt_pal_win_init_and_attach():
    return [
        [
            sym("routine"),
            "rt_lib_ensure_init_locked",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [
                    [
                        sym("st"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("st"), 1], [sym("ret"), 0]],
                [sym("if"), [sym("!="), sym("st"), 0], [sym("ret"), -1]]
            ],
            [
                sym("let"),
                [[sym("frc"), sym("i64"), [sym("call"), "rt_pal_futex_table_init"]]],
                [
                    sym("$x11"),
                    [sym("!="), sym("frc"), 0],
                    [
                        sym("call-void"),
                        "rt_lib_set_init_err",
                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2], 16]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -1],
                    [sym("ret"), -1]
                ]
            ],
            [
                sym("let"),
                [[sym("itc"), sym("i64"), [sym("call"), "rt_lib_alloc_tc_raw", 1]]],
                [
                    sym("$x11"),
                    [sym("=="), sym("itc"), 0],
                    [sym("call-void"), "rt_pal_futex_table_destroy"],
                    [
                        sym("call-void"),
                        "rt_lib_set_init_err",
                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2], 16]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -1],
                    [sym("ret"), -1]
                ],
                [
                    sym("let"),
                    [[sym("irc"), sym("i64"), [sym("call"), "rt_lib_run_init_on_tc", sym("itc")]]],
                    [
                        sym("$x12"),
                        sym("irc"),
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [
                                    sym("!="),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("itc"), 65536]], 0]
                                    ],
                                    0
                                ],
                                [sym("call-void"), "rt_lib_set_init_err", [sym("+"), sym("itc"), 65536]],
                                [
                                    sym("call-void"),
                                    "rt_lib_set_init_err",
                                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2], 16]
                                ]
                            ],
                            [sym("call-void"), "rt_lib_tc_free", sym("itc")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("sb"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("sb"), 0],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0, 0],
                                        [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 135168]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_lib_free_perm_slabs"],
                            [sym("call-void"), "rt_pal_futex_table_destroy"],
                            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -1],
                            [sym("ret"), -1]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_lib_tc_free", sym("itc")]
            ],
            [
                sym("$x9"),
                [
                    sym("tidx"),
                    [sym("zext"), sym("i64"), [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "TlsAlloc", 0]]]
                ],
                [
                    sym("$x11"),
                    [sym("=="), sym("tidx"), 4294967295],
                    [
                        sym("let"),
                        [
                            [
                                sym("sb"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("sb"), 0],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0, 0],
                                [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 135168]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_pal_futex_table_destroy"],
                    [sym("call-void"), "rt_lib_free_perm_slabs"],
                    [
                        sym("call-void"),
                        "rt_lib_set_init_err",
                        [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2], 16]
                    ],
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -1],
                    [sym("ret"), -1]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0, sym("tidx")]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0, 1],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_multicore_active"]], 0, 1],
            [
                sym("store"),
                sym("i8"),
                [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_errbuf"]],
                0,
                [sym("trunc"), sym("i8"), 0]
            ],
            [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, 1],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_lib_init",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("call-void"), "rt_lib_lock_acquire"],
            [
                sym("$x9"),
                [sym("rc"), [sym("call"), "rt_lib_ensure_init_locked"]],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("ret"), sym("rc")]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_attach_tc_slow",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("call-void"), "rt_lib_lock_acquire"],
            [
                sym("let"),
                [
                    [
                        sym("st"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0]
                    ]
                ],
                [
                    sym("$x13"),
                    sym("st"),
                    [
                        sym("$x9"),
                        [sym("irc"), [sym("call"), "rt_lib_ensure_init_locked"]],
                        [
                            sym("$x12"),
                            sym("irc"),
                            [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0]]
                        ]
                    ],
                    [
                        sym("$x11"),
                        [sym("!="), sym("st"), 1],
                        [
                            sym("if"),
                            [sym("=="), sym("st"), -2],
                            [
                                sym("call-void"),
                                "rt_lib_set_init_err",
                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_shutdown_msg"]], 2], 16]
                            ]
                        ],
                        [sym("call-void"), "rt_lib_lock_release"],
                        [sym("ret"), 0]
                    ]
                ]
            ],
            [
                sym("$x8"),
                [
                    sym("key"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0],
                    sym("tc0"),
                    [sym("call-ext-raw"), "TlsGetValue", 0, sym("key")]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("tc0"), 0],
                    [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), sym("tc0")]]
                ],
                [
                    sym("let"),
                    [[sym("tc"), sym("i64"), [sym("call"), "rt_lib_alloc_tc_raw", 1]]],
                    [
                        sym("if"),
                        [sym("=="), sym("tc"), 0],
                        [
                            sym("progn"),
                            [
                                sym("call-void"),
                                "rt_lib_set_init_err",
                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_attach_fail"]], 2], 16]
                            ],
                            [sym("call-void"), "rt_lib_lock_release"],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("$x9"),
                        [
                            sym("ok"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "TlsSetValue", 0, sym("key"), sym("tc")]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("ok"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                                [
                                    sym("call-void"),
                                    "rt_lib_set_init_err",
                                    [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_attach_fail"]], 2], 16]
                                ],
                                [sym("call-void"), "rt_lib_lock_release"],
                                [sym("ret"), 0]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]]]],
                        [sym("store"), sym("i64"), sym("cp"), 0, [sym("+"), [sym("load"), sym("i64"), sym("cp"), 0], 1]]
                    ],
                    [sym("call-void"), "rt_lib_lock_release"],
                    [sym("ret"), sym("tc")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_attach_tc",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                    1
                ],
                [
                    sym("$x8"),
                    [
                        sym("key"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0],
                        sym("tc"),
                        [sym("call-ext-raw"), "TlsGetValue", 0, sym("key")]
                    ],
                    [sym("if"), [sym("!="), sym("tc"), 0], [sym("ret"), sym("tc")]]
                ]
            ],
            [sym("tailcall"), "rt_lib_attach_tc_slow"]
        ]
    ]

# Detach threads, tear down library TLS, and report the last error.
# local
def xa_air_rt_pal_win_shutdown_and_error():
    return [
        [
            sym("routine"),
            "rt_lib_thread_detach",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("call-void"), "rt_lib_lock_acquire"],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                    1
                ],
                [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0]]
            ],
            [
                sym("$x8"),
                [
                    sym("key"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0],
                    sym("tc"),
                    [sym("call-ext-raw"), "TlsGetValue", 0, sym("key")]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tc"), 0],
                    [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70040]], 0], 0],
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70072]], 0], 0]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1]]
                ],
                [
                    sym("$x9"),
                    [
                        sym("ok"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "TlsSetValue", 0, sym("key"), 0]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("ok"), 0],
                        [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1]]
                    ]
                ],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("call-void"), "rt_lib_tc_free", sym("tc")],
                [sym("call-void"), "rt_lib_lock_acquire"],
                [
                    sym("let*"),
                    [
                        [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]]],
                        [sym("c"), sym("i64"), [sym("load"), sym("i64"), sym("cp"), 0]]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("c"), 0],
                        [sym("store"), sym("i64"), sym("cp"), 0, [sym("-"), sym("c"), 1]]
                    ]
                ],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_thread_trim",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                    1
                ],
                [sym("ret"), -1]
            ],
            [sym("call-void"), "rt_lib_lock_acquire"],
            [
                sym("$x9"),
                [sym("res"), -1],
                [
                    sym("if"),
                    [
                        sym("=="),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                        1
                    ],
                    [
                        sym("$x9"),
                        [
                            sym("tc"),
                            [
                                sym("call-ext-raw"),
                                "TlsGetValue",
                                0,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                            ]
                        ],
                        [
                            sym("$x15"),
                            [
                                sym("or"),
                                [sym("=="), sym("tc"), 0],
                                [
                                    sym("and"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70040]], 0], 0],
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70072]], 0], 0]
                                ]
                            ],
                            sym("res"),
                            0
                        ]
                    ]
                ],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("ret"), sym("res")]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_shutdown",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("call-void"), "rt_lib_lock_acquire"],
            [
                sym("let"),
                [
                    [
                        sym("st"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("st"), -2],
                    [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("st"), 1],
                    [
                        sym("progn"),
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -2],
                        [sym("call-void"), "rt_lib_lock_release"],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_count"]], 0],
                        0
                    ],
                    [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1]]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -2],
                [
                    sym("let"),
                    [
                        [
                            sym("key"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                        ]
                    ],
                    [sym("call-ext-raw-void"), "TlsFree", 0, sym("key")]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("sb"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("sb"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0, 0],
                            [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 135168]
                        ]
                    ]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0, 0],
                [sym("call-void"), "rt_lib_free_perm_slabs"],
                [sym("call-void"), "rt_ffi_slab_shutdown"],
                [sym("call-void"), "rt_pal_futex_table_destroy"],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_last_error",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                    1
                ],
                [
                    sym("$x8"),
                    [
                        sym("key"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0],
                        sym("tc"),
                        [sym("call-ext-raw"), "TlsGetValue", 0, sym("key")]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("tc"), 0],
                        [
                            sym("ret"),
                            [
                                sym("if"),
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70048]], 0], 0],
                                [sym("+"), sym("tc"), 65536],
                                0
                            ]
                        ]
                    ]
                ]
            ],
            [sym("call-void"), "rt_lib_lock_acquire"],
            [
                sym("$x9"),
                [
                    sym("st"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                    sym("res"),
                    0
                ],
                [
                    sym("$x13"),
                    sym("st"),
                    [sym("set!"), sym("res"), 0],
                    [
                        sym("if"),
                        [sym("!="), sym("st"), 1],
                        [
                            sym("let"),
                            [[sym("eb"), sym("i64"), [sym("sym-addr"), "rt_lib_init_errbuf"]]],
                            [
                                sym("if"),
                                [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("eb")], 0]], 0],
                                [sym("set!"), sym("res"), sym("eb")]
                            ]
                        ],
                        [
                            sym("$x8"),
                            [
                                sym("key"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0],
                                sym("tc"),
                                [sym("call-ext-raw"), "TlsGetValue", 0, sym("key")]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("tc"), 0],
                                [
                                    sym("let"),
                                    [[sym("eb"), sym("i64"), [sym("sym-addr"), "rt_lib_init_errbuf"]]],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("eb")], 0]], 0],
                                        [sym("set!"), sym("res"), sym("eb")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70048]], 0], 0],
                                    [sym("set!"), sym("res"), [sym("+"), sym("tc"), 65536]]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("ret"), sym("res")]
            ]
        ]
    ]

# Return Win32 PAL (routine ...) overrides for x86-64-pc-windows-msvc.
# Raw compacted Windows PAL routine overrides.
# local
def xa_air_rt_pal_win_raw():
    __th_1 = xa_air_rt_pal_win_shutdown_and_error()
    __th_2 = xa_append_fast(xa_air_rt_pal_win_init_and_attach(), __th_1)
    __th_3 = xa_append_fast(xa_air_rt_pal_win_compat(), __th_2)
    __th_4 = xa_append_fast(xa_air_rt_pal_win_poll(), __th_3)
    __th_5 = xa_append_fast(xa_air_rt_pal_win_socket_options(), __th_4)
    __th_6 = xa_append_fast(xa_air_rt_pal_win_socket_io(), __th_5)
    __th_7 = xa_append_fast(xa_air_rt_pal_win_socket_helpers(), __th_6)
    __th_8 = xa_append_fast(xa_air_rt_pal_win_futex(), __th_7)
    __th_9 = xa_append_fast(xa_air_rt_pal_win_process_and_threads(), __th_8)
    __th_10 = xa_append_fast(xa_air_rt_pal_win_paths_and_flags(), __th_9)
    __th_11 = xa_append_fast(xa_air_rt_pal_win_fd_io(), __th_10)
    __th_12 = xa_append_fast(xa_air_rt_pal_win_fd_table(), __th_11)
    return xa_append_fast(xa_air_rt_pal_win_core(), __th_12)

# Public export assembling all Windows PAL routine overrides (eagerly expanded).
def xa_air_rt_pal_win_routines():
    return xa_air_rt_w1n_expand_list(xa_air_rt_pal_win_raw(), None, xa_air_rt_w1n_stmpl(), None)

# Lazy Windows PAL routine overrides keeping compacted bodies unexpanded until reachable.
def xa_air_rt_pal_win_routines_lazy():
    return xa_air_rt_w1n_lazy_list(xa_air_rt_pal_win_raw(), sym("w2p"), None, None)

# Return the deduplicated Win32 symbols the Windows PAL overrides import (every call-ext target): the extra legitimate
# external references of a Windows relocatable object. Scans raw compact forms directly (no $x* shorthand introduces call-ext).
def xa_air_rt_pal_win_import_names():
    return xa_air_rt_pal_ext_names_loop(xa_air_rt_pal_win_raw(), None)

# Pure-OSS OS page-advising & Darwin paired `MADV_FREE_REUSABLE (7)` <-> `MADV_FREE_REUSE (8)` helpers.
def xa_air_rt_pal_darwin_reuse_routines():
    return [
        [
            sym("routine"),
            "rt_pal_madvise_dontneed_inward",
            [[sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("windows"), [sym("ret"), 0]],
                [sym("wasm32"), [sym("ret"), 0]],
                [
                    sym("apple"),
                    [
                        sym("let*"),
                        [
                            [sym("a"), sym("i64"), [sym("and"), [sym("+"), sym("lo"), 65535], -65536]],
                            [sym("b"), sym("i64"), [sym("and"), sym("hi"), -65536]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("u<"), sym("a"), sym("lo")], [sym("u<="), sym("b"), sym("a")]],
                            [sym("ret"), 0]
                        ],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("-"), sym("b"), sym("a")]]],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "madvise", 0, sym("a"), sym("n"), 5]],
                                    0
                                ],
                                [sym("ret"), sym("n")],
                                [sym("ret"), 0]
                            ]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0],
                            0
                        ],
                        [sym("ret"), 0]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("a"), sym("i64"), [sym("and"), [sym("+"), sym("lo"), 65535], -65536]],
                            [sym("b"), sym("i64"), [sym("and"), sym("hi"), -65536]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("u<"), sym("a"), sym("lo")], [sym("u<="), sym("b"), sym("a")]],
                            [sym("ret"), 0]
                        ],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("-"), sym("b"), sym("a")]]],
                            [
                                sym("if"),
                                [sym("=="), [sym("sys"), sym("madvise"), sym("a"), sym("n"), 4], 0],
                                [sym("ret"), sym("n")],
                                [sym("ret"), 0]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_trim_region",
            [
                [sym("tc"), sym("i64")],
                [sym("slot_off"), sym("i64")],
                [sym("lo"), sym("i64")],
                [sym("hi"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("windows"), [sym("ret"), 0]],
                [sym("wasm32"), [sym("ret"), 0]],
                [
                    sym("apple"),
                    [
                        sym("let*"),
                        [
                            [sym("a"), sym("i64"), [sym("and"), [sym("+"), sym("lo"), 65535], -65536]],
                            [sym("b"), sym("i64"), [sym("and"), sym("hi"), -65536]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("u<"), sym("a"), sym("lo")], [sym("u<="), sym("b"), sym("a")]],
                            [sym("ret"), 0]
                        ],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("-"), sym("b"), sym("a")]]],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("slot_off"), 0],
                                    [
                                        sym("=="),
                                        [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "madvise", 0, sym("a"), sym("n"), 7]],
                                        0
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), sym("slot_off")]]],
                                        [sym("prev"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 0]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("or"), [sym("=="), sym("prev"), 0], [sym("u<"), sym("a"), sym("prev")]],
                                        [sym("store"), sym("i64"), sym("sp"), 0, sym("a")]
                                    ],
                                    [sym("ret"), sym("n")]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("trunc"), sym("i32"), [sym("call-ext-raw"), "madvise", 0, sym("a"), sym("n"), 5]],
                                    0
                                ],
                                [sym("ret"), sym("n")],
                                [sym("ret"), 0]
                            ]
                        ]
                    ]
                ],
                [sym("portable"), [sym("tailcall"), "rt_pal_madvise_dontneed_inward", sym("lo"), sym("hi")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_darwin_reuse_slot",
            [
                [sym("tc"), sym("i64")],
                [sym("slot_off"), sym("i64")],
                [sym("base"), sym("i64")],
                [sym("end"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let*"),
                        [
                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), sym("slot_off")]]],
                            [sym("rlo"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 0]]
                        ],
                        [sym("if"), [sym("=="), sym("rlo"), 0], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [[sym("b"), sym("i64"), [sym("and"), sym("end"), -65536]]],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("base"), 0],
                                    [sym("u>="), sym("rlo"), sym("base")],
                                    [sym("u<"), sym("rlo"), sym("b")]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("=="),
                                        [
                                            sym("trunc"),
                                            sym("i32"),
                                            [sym("call-ext-raw"), "madvise", 0, sym("rlo"), [sym("-"), sym("b"), sym("rlo")], 8]
                                        ],
                                        0
                                    ],
                                    [sym("progn"), [sym("store"), sym("i64"), sym("sp"), 0, 0], [sym("ret"), 0]]
                                ]
                            ]
                        ],
                        [sym("ret"), -1]
                    ]
                ],
                [sym("portable"), [sym("ret"), 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_darwin_reuse_nur",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let*"),
                        [
                            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                            [
                                sym("rlo"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73776]], 0]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rlo"), 0], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [
                                [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                                [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), [sym("call"), "rt_pal_darwin_reuse_slot", sym("tc"), 73776, sym("ns"), sym("ne")], 0],
                                [sym("ret"), -1]
                            ],
                            [sym("if"), [sym("=="), [sym("hl-get")], sym("rlo")], [sym("hl-set"), sym("ne")]]
                        ],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_darwin_reuse_old",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73784]], 0], 0],
                            [
                                sym("ret"),
                                [
                                    sym("call"),
                                    "rt_pal_darwin_reuse_slot",
                                    sym("tc"),
                                    73784,
                                    [sym("tc-load"), sym("old-start")],
                                    [sym("tc-load"), sym("old-end")]
                                ]
                            ]
                        ],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_darwin_reuse_all",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]], [sym("err"), sym("i64"), 0]],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73776]], 0], 0],
                            [sym("if"), [sym("!="), [sym("call"), "rt_pal_darwin_reuse_nur"], 0], [sym("set!"), sym("err"), -1]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73784]], 0], 0],
                            [
                                sym("if"),
                                [
                                    sym("!="),
                                    [
                                        sym("call"),
                                        "rt_pal_darwin_reuse_slot",
                                        sym("tc"),
                                        73784,
                                        [sym("tc-load"), sym("old-start")],
                                        [sym("tc-load"), sym("old-end")]
                                    ],
                                    0
                                ],
                                [sym("set!"), sym("err"), -1]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73792]], 0], 0],
                            [
                                sym("if"),
                                [
                                    sym("!="),
                                    [
                                        sym("call"),
                                        "rt_pal_darwin_reuse_slot",
                                        sym("tc"),
                                        73792,
                                        [sym("and"), [sym("tc-load"), sym("old-alt-start")], -2],
                                        [sym("tc-load"), sym("old-alt-end")]
                                    ],
                                    0
                                ],
                                [sym("set!"), sym("err"), -1]
                            ]
                        ],
                        [sym("ret"), sym("err")]
                    ]
                ],
                [sym("portable"), [sym("ret"), 0]]
            ]
        ]
    ]

# Core page-trim, major-GC, and pre-GC planner routines for `--lib` attached-thread trimming.
# local
def xa_air_rt_pal_lib_trim_core_routines():
    return [
        [
            sym("routine"),
            "rt_lib_trim_tc_unused",
            [
                [sym("tc"), sym("i64")],
                [sym("hp"), sym("i64")],
                [sym("old_floor"), sym("i64")],
                [sym("nur_floor"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("=="), sym("tc"), 0], [sym("ret"), 0]],
            [
                sym("let"),
                [
                    [sym("tot"), sym("i64"), 0],
                    [sym("as0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 64]], 0]],
                    [sym("ae"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 72]], 0]],
                    [sym("os"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 40]], 0]],
                    [sym("oe"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 48]], 0]],
                    [sym("ob"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 56]], 0]],
                    [sym("ns"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 16]], 0]],
                    [sym("ne"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 24]], 0]],
                    [
                        sym("adep"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65496]], 0]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("as"), sym("i64"), [sym("and"), sym("as0"), -2]]],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("as"), 0], [sym("u>"), sym("ae"), sym("as")]],
                        [
                            sym("set!"),
                            sym("tot"),
                            [sym("+"), sym("tot"), [sym("call"), "rt_pal_trim_region", sym("tc"), 73792, sym("as"), sym("ae")]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("os"), 0],
                        [sym("u>="), sym("ob"), sym("os")],
                        [sym("u<="), sym("ob"), sym("oe")]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("ofl"), sym("i64"), [sym("+"), sym("os"), sym("old_floor")]],
                            [
                                sym("olo"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("and"), [sym("u>="), sym("ofl"), sym("os")], [sym("u>"), sym("ofl"), sym("ob")]],
                                    sym("ofl"),
                                    sym("ob")
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("u>"), sym("oe"), sym("olo")],
                            [
                                sym("set!"),
                                sym("tot"),
                                [sym("+"), sym("tot"), [sym("call"), "rt_pal_trim_region", sym("tc"), 73784, sym("olo"), sym("oe")]]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("ns"), 0],
                        [sym("u>="), sym("hp"), sym("ns")],
                        [sym("u<="), sym("hp"), sym("ne")]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("nfl"), sym("i64"), [sym("+"), sym("ns"), sym("nur_floor")]],
                            [
                                sym("nlo"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("and"), [sym("u>="), sym("nfl"), sym("ns")], [sym("u>"), sym("nfl"), sym("hp")]],
                                    sym("nfl"),
                                    sym("hp")
                                ]
                            ],
                            [sym("nslot"), sym("i64"), [sym("if"), [sym("=="), sym("adep"), 0], 73776, 0]]
                        ],
                        [
                            sym("if"),
                            [sym("u>"), sym("ne"), sym("nlo")],
                            [
                                sym("set!"),
                                sym("tot"),
                                [
                                    sym("+"),
                                    sym("tot"),
                                    [sym("call"), "rt_pal_trim_region", sym("tc"), sym("nslot"), sym("nlo"), sym("ne")]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("_dr"), sym("i64"), [sym("call"), "rt_w1s_slab_pool_op", 2, 0, 0]]],
                    [sym("ret"), sym("tot")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_trim_gc_body",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("windows"), [sym("ret")]],
                [sym("wasm32"), [sym("ret")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                                [sym("!="), [sym("tc-load"), sym("catch-top")], 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70064]], 0], 0]
                            ],
                            [sym("ret")]
                        ],
                        [sym("tc-store"), sym("is-major"), 1],
                        [sym("call-void"), "rt_gc_run"],
                        [
                            sym("let*"),
                            [
                                [sym("l1"), sym("i64"), [sym("tc-load"), sym("gc-bytes-live")]],
                                [
                                    sym("l2"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69992]], 0]
                                ],
                                [sym("m48"), sym("i64"), 281474976710655]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("tc"), 73800]],
                                0,
                                [
                                    sym("if"),
                                    [sym("u>"), sym("l1"), [sym("-"), sym("m48"), sym("l2")]],
                                    sym("m48"),
                                    [sym("+"), sym("l1"), sym("l2")]
                                ]
                            ],
                            [sym("ret")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_thread_trim_plan",
            [[sym("tc"), sym("i64")], [sym("hp0"), sym("i64")], [sym("ct0"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("windows"), [sym("ret"), 0]],
                [sym("wasm32"), [sym("ret"), 0]],
                [
                    sym("portable"),
                    [
                        sym("let*"),
                        [
                            [
                                sym("ad0"),
                                sym("b1"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65496]], 0], 0]
                            ],
                            [
                                sym("cln0"),
                                sym("b1"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70064]], 0], 0]
                            ],
                            [sym("ns0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 16]], 0]],
                            [sym("ne0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 24]], 0]],
                            [sym("os0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 40]], 0]],
                            [sym("oe0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 48]], 0]],
                            [sym("ob0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 56]], 0]],
                            [
                                sym("u_nur"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("ns0"), 0],
                                        [sym("u>="), sym("hp0"), sym("ns0")],
                                        [sym("u<="), sym("hp0"), sym("ne0")]
                                    ],
                                    [sym("-"), sym("hp0"), sym("ns0")],
                                    0
                                ]
                            ],
                            [
                                sym("u_old"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("os0"), 0],
                                        [sym("u>="), sym("ob0"), sym("os0")],
                                        [sym("u<="), sym("ob0"), sym("oe0")]
                                    ],
                                    [sym("-"), sym("ob0"), sym("os0")],
                                    0
                                ]
                            ],
                            [
                                sym("u_los"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69992]], 0]
                            ],
                            [sym("m48"), sym("i64"), 281474976710655],
                            [
                                sym("u_ten"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("u>"), sym("u_old"), [sym("-"), sym("m48"), sym("u_los")]],
                                    sym("m48"),
                                    [sym("+"), sym("u_old"), sym("u_los")]
                                ]
                            ],
                            [
                                sym("idle_raw"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73800]], 0]
                            ],
                            [sym("root_dirty"), sym("b1"), [sym("<"), sym("idle_raw"), 0]],
                            [sym("idle0"), sym("i64"), [sym("and"), sym("idle_raw"), sym("m48")]],
                            [sym("cd"), sym("i64"), [sym("and"), [sym("shr"), sym("idle_raw"), 48], 255]],
                            [sym("ex"), sym("i64"), [sym("and"), [sym("shr"), sym("idle_raw"), 56], 15]],
                            [
                                sym("idle_live"),
                                sym("i64"),
                                [sym("if"), [sym("u<"), sym("u_ten"), sym("idle0")], sym("u_ten"), sym("idle0")]
                            ],
                            [
                                sym("delta_ten"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("u>"), sym("u_ten"), sym("idle_live")],
                                    [sym("-"), sym("u_ten"), sym("idle_live")],
                                    0
                                ]
                            ],
                            [sym("gc_thr0"), sym("i64"), [sym("shr"), sym("idle_live"), 3]],
                            [
                                sym("gc_thr1"),
                                sym("i64"),
                                [sym("if"), [sym("u>"), sym("gc_thr0"), 4194304], 4194304, sym("gc_thr0")]
                            ],
                            [sym("gc_thr"), sym("i64"), [sym("if"), [sym("u>"), sym("gc_thr1"), 65536], sym("gc_thr1"), 65536]],
                            [
                                sym("need_alloc"),
                                sym("b1"),
                                [sym("or"), [sym("u>"), sym("u_nur"), sym("gc_thr")], [sym("u>"), sym("delta_ten"), sym("gc_thr")]]
                            ],
                            [
                                sym("dirty_due"),
                                sym("b1"),
                                [sym("and"), [sym("not"), sym("need_alloc")], sym("root_dirty"), [sym("u>"), sym("u_ten"), 65536]]
                            ],
                            [sym("need_dirty"), sym("b1"), [sym("and"), sym("dirty_due"), [sym("=="), sym("cd"), 0]]]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), sym("u_ten"), sym("idle0")],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("tc"), 73800]],
                                0,
                                [sym("or"), sym("u_ten"), [sym("and"), sym("idle_raw"), -281474976710656]]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                sym("ad0"),
                                sym("cln0"),
                                [sym("=="), sym("ct0"), 0],
                                sym("dirty_due"),
                                [sym("not"), sym("need_dirty")]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("tc"), 73800]],
                                0,
                                [
                                    sym("or"),
                                    [
                                        sym("or"),
                                        [sym("or"), sym("idle_live"), [sym("shl"), [sym("-"), sym("cd"), 1], 48]],
                                        [sym("shl"), sym("ex"), 56]
                                    ],
                                    -9223372036854775808
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), sym("ad0"), sym("cln0"), [sym("=="), sym("ct0"), 0]],
                            [
                                sym("if"),
                                sym("need_alloc"),
                                [sym("ret"), -1],
                                [sym("if"), sym("need_dirty"), [sym("ret"), sym("u_ten")]]
                            ]
                        ],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ]
    ]

# Pure-OSS C-FFI attached-thread RSS/VMA page trimming (`rt_lib_trim_tc_unused`, `rt_lib_thread_trim`).
def xa_air_rt_pal_lib_trim_routines():
    return append(xa_air_rt_pal_lib_trim_core_routines(), [
        [
            sym("routine"),
            "rt_lib_thread_trim_finish",
            [[sym("tc"), sym("i64")], [sym("old_raw"), sym("i64")], [sym("plan"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("windows"), [sym("ret"), 0]],
                [sym("wasm32"), [sym("ret"), 0]],
                [
                    sym("portable"),
                    [
                        sym("if"),
                        [sym(">"), sym("plan"), 0],
                        [
                            sym("let*"),
                            [
                                [sym("m48"), sym("i64"), 281474976710655],
                                [sym("idle0"), sym("i64"), [sym("and"), sym("old_raw"), sym("m48")]],
                                [sym("ex"), sym("i64"), [sym("and"), [sym("shr"), sym("old_raw"), 56], 15]],
                                [
                                    sym("idle_live"),
                                    sym("i64"),
                                    [sym("if"), [sym("u<"), sym("plan"), sym("idle0")], sym("plan"), sym("idle0")]
                                ],
                                [sym("gc_thr0"), sym("i64"), [sym("shr"), sym("idle_live"), 3]],
                                [
                                    sym("gc_thr1"),
                                    sym("i64"),
                                    [sym("if"), [sym("u>"), sym("gc_thr0"), 4194304], 4194304, sym("gc_thr0")]
                                ],
                                [sym("gc_thr"), sym("i64"), [sym("if"), [sym("u>"), sym("gc_thr1"), 65536], sym("gc_thr1"), 65536]],
                                [
                                    sym("live_a"),
                                    sym("i64"),
                                    [
                                        sym("and"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73800]], 0],
                                        sym("m48")
                                    ]
                                ],
                                [
                                    sym("recl"),
                                    sym("i64"),
                                    [sym("if"), [sym("u>"), sym("plan"), sym("live_a")], [sym("-"), sym("plan"), sym("live_a")], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("u<"), sym("recl"), sym("gc_thr")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("nex"), sym("i64"), [sym("if"), [sym("<"), sym("ex"), 5], [sym("+"), sym("ex"), 1], 5]],
                                        [sym("ncd"), sym("i64"), [sym("-"), [sym("shl"), 1, sym("nex")], 1]]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("tc"), 73800]],
                                        0,
                                        [sym("or"), [sym("or"), sym("live_a"), [sym("shl"), sym("ncd"), 48]], [sym("shl"), sym("nex"), 56]]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("ad0"),
                                sym("b1"),
                                [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65496]], 0], 0]
                            ],
                            [
                                sym("hp"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70016]], 0]
                            ],
                            [
                                sym("advised"),
                                sym("i64"),
                                [sym("call"), "rt_lib_trim_tc_unused", sym("tc"), sym("hp"), 262144, 262144]
                            ],
                            [sym("ns2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 16]], 0]],
                            [sym("ne2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 24]], 0]],
                            [
                                sym("nsz2"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("ns2"), 0], [sym("u>"), sym("ne2"), sym("ns2")]],
                                    [sym("-"), sym("ne2"), sym("ns2")],
                                    0
                                ]
                            ],
                            [
                                sym("mn2"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 144]], 0]
                            ],
                            [
                                sym("mj2"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 152]], 0]
                            ],
                            [sym("nf_loc"), sym("i64"), 8388608]
                        ],
                        [sym("impl"), [sym("apple"), [sym("set!"), sym("nf_loc"), 4194304]]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("ep2"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("u>"), sym("nsz2"), sym("nf_loc")],
                                        [sym("or"), [sym("+"), [sym("+"), sym("mn2"), sym("mj2")], 1], 4611686018427387904],
                                        [sym("+"), sym("mj2"), 1]
                                    ]
                                ]
                            ],
                            [
                                sym("impl"),
                                [
                                    sym("apple"),
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("rlo"),
                                                sym("i64"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73776]], 0]
                                            ],
                                            [
                                                sym("shl"),
                                                sym("i64"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70024]], 0]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("!="), sym("rlo"), 0],
                                                [sym("u>="), sym("rlo"), sym("hp")],
                                                [sym("u<"), sym("rlo"), sym("shl")]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70024]], 0, sym("rlo")]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                sym("ad0"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70136]], 0, sym("ep2")]
                            ],
                            [sym("ret"), sym("advised")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_thread_trim",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), 0]],
                [sym("windows"), [sym("ret"), 0]],
                [sym("wasm32"), [sym("ret"), 0]],
                [
                    sym("portable"),
                    [sym("call-void"), "rt_lib_lock_acquire"],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0],
                            1
                        ],
                        [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1]]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("key"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                            ],
                            [sym("tc"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("tc"), 0],
                            [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70040]], 0], 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70072]], 0], 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65496]], 0], 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70064]], 0], 0],
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70056]], 0], 0]
                            ],
                            [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1]]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("hp0"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70016]], 0]
                                ],
                                [
                                    sym("ct0"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 208]], 0]
                                ]
                            ],
                            [sym("call-void"), "rt_lib_lock_release"],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("old_raw"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73800]], 0]
                                    ],
                                    [
                                        sym("plan"),
                                        sym("i64"),
                                        [sym("call"), "rt_lib_thread_trim_plan", sym("tc"), sym("hp0"), sym("ct0")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("plan"), 0],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("em0"),
                                                sym("i64"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0]
                                            ],
                                            [sym("rc"), sym("i64"), [sym("call"), "rt_lib_run_trim_gc_on_tc", sym("tc")]]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0, sym("em0")],
                                        [sym("if"), [sym("!="), sym("rc"), 0], [sym("ret"), -1]]
                                    ]
                                ],
                                [sym("tailcall"), "rt_lib_thread_trim_finish", sym("tc"), sym("old_raw"), sym("plan")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ])

