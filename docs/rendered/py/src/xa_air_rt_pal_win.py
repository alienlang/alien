# [Alien pure view (python) | 2 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Return static (data ...) forms for the Win32 PAL (all Win32 PAL state lives inside rt_pal_futex_table[0..1559]).
def xa_air_rt_pal_win_data():
    return None

# Return Win32 PAL (routine ...) overrides for x86-64-pc-windows-msvc.
def xa_air_rt_pal_win_routines():
    return [
        [
            sym("routine"),
            "rt_pal_init_fsgsbase",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("ret")]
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
            [sym("if"), [sym("=="), sym("e"), 145], [sym("ret"), 39]],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("e"), 258], [sym("=="), sym("e"), 1460], [sym("=="), sym("e"), 10060]],
                [sym("ret"), 110]
            ],
            [sym("if"), [sym("=="), sym("e"), 10035], [sym("ret"), 11]],
            [sym("if"), [sym("=="), sym("e"), 10036], [sym("ret"), 115]],
            [sym("if"), [sym("=="), sym("e"), 10048], [sym("ret"), 98]],
            [sym("if"), [sym("=="), sym("e"), 10054], [sym("ret"), 104]],
            [sym("if"), [sym("=="), sym("e"), 10061], [sym("ret"), 111]],
            [sym("ret"), 5]
        ],
        [
            sym("routine"),
            "rt_pal_neg_errno",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("e"), sym("i64"), [sym("call-ext-raw"), "GetLastError", 0]]],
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
                sym("let"),
                [[sym("e"), sym("i64"), [sym("call-ext-raw"), "GetLastError", 0]]],
                [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_mmap_anon",
            [[sym("sz"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("p"), sym("i64"), [sym("call-ext-raw"), "VirtualAlloc", 0, 0, sym("sz"), 12288, 4]]],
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
                sym("let"),
                [[sym("p"), sym("i64"), [sym("call-ext-raw"), "VirtualAlloc", 0, 0, sym("sz"), 12288, 4]]],
                [sym("if"), [sym("=="), sym("p"), 0], [sym("ret"), -12], [sym("ret"), sym("p")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_munmap",
            [[sym("addr"), sym("i64")], [sym("sz"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "VirtualFree", 0, sym("addr"), 0, 32768]]],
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
            [[sym("addr"), sym("i64")], [sym("sz"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "VirtualFree", 0, sym("addr"), 0, 32768]]],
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
            "rt_pal_mprotect",
            [[sym("addr"), sym("i64")], [sym("sz"), sym("i64")], [sym("prot"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("wp"), sym("i64"), 1], [sym("oldp"), sym("ptr"), [sym("alloca"), 8]]],
                [sym("if"), [sym("=="), sym("prot"), 1], [sym("set!"), sym("wp"), 2]],
                [sym("if"), [sym("=="), sym("prot"), 3], [sym("set!"), sym("wp"), 4]],
                [sym("if"), [sym("=="), sym("prot"), 5], [sym("set!"), sym("wp"), 32]],
                [sym("if"), [sym("=="), sym("prot"), 7], [sym("set!"), sym("wp"), 64]],
                [
                    sym("let"),
                    [
                        [
                            sym("ok"),
                            sym("i64"),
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
            [[sym("fd"), sym("i64")], [sym("sz"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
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
        ],
        [
            sym("routine"),
            "rt_win_fd_to_handle",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("=="), sym("fd"), 0], [sym("ret"), [sym("call-ext-raw"), "GetStdHandle", 0, -10]]],
            [sym("if"), [sym("=="), sym("fd"), 1], [sym("ret"), [sym("call-ext-raw"), "GetStdHandle", 0, -11]]],
            [sym("if"), [sym("=="), sym("fd"), 2], [sym("ret"), [sym("call-ext-raw"), "GetStdHandle", 0, -12]]],
            [sym("ret"), sym("fd")]
        ],
        [
            sym("routine"),
            "rt_pal_open",
            [[sym("path"), sym("i64")], [sym("pal_flags"), sym("i64")], [sym("mode"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("amode"), sym("i64"), [sym("and"), sym("pal_flags"), 3]],
                    [sym("access"), sym("i64"), 2147483648],
                    [sym("disp"), sym("i64"), 3]
                ],
                [sym("if"), [sym("=="), sym("amode"), 1], [sym("set!"), sym("access"), 1073741824]],
                [sym("if"), [sym("=="), sym("amode"), 2], [sym("set!"), sym("access"), 3221225472]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("pal_flags"), 16], 0],
                    [sym("set!"), sym("access"), [sym("or"), sym("access"), 4]]
                ],
                [
                    sym("let"),
                    [
                        [sym("creat"), sym("i64"), [sym("and"), sym("pal_flags"), 4]],
                        [sym("trunc_f"), sym("i64"), [sym("and"), sym("pal_flags"), 8]]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("creat"), 0], [sym("!="), sym("trunc_f"), 0]],
                        [sym("set!"), sym("disp"), 2],
                        [
                            sym("if"),
                            [sym("!="), sym("creat"), 0],
                            [sym("set!"), sym("disp"), 4],
                            [sym("if"), [sym("!="), sym("trunc_f"), 0], [sym("set!"), sym("disp"), 5]]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("h"),
                            sym("i64"),
                            [sym("call-ext-raw"), "CreateFileA", 0, sym("path"), sym("access"), 7, 0, sym("disp"), 128, 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("h"), -1],
                        [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
                        [sym("ret"), sym("h")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_close",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "CloseHandle", 0, sym("fd")]]],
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
            "rt_pal_read",
            [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("h"), sym("i64"), [sym("call"), "rt_win_fd_to_handle", sym("fd")]],
                    [sym("nr"), sym("ptr"), [sym("alloca"), 8]],
                    [sym("cnt"), sym("i64"), sym("n")]
                ],
                [sym("if"), [sym(">"), sym("cnt"), 2147483647], [sym("set!"), sym("cnt"), 2147483647]],
                [sym("store"), sym("i64"), sym("nr"), 0, 0],
                [
                    sym("let"),
                    [
                        [
                            sym("ok"),
                            sym("i64"),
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
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("ok"), 0],
                        [
                            sym("let"),
                            [[sym("e"), sym("i64"), [sym("call-ext-raw"), "GetLastError", 0]]],
                            [sym("if"), [sym("=="), sym("e"), 109], [sym("ret"), 0]],
                            [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
                        ]
                    ],
                    [sym("ret"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("nr"), 0]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_write",
            [[sym("fd"), sym("i64")], [sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("h"), sym("i64"), [sym("call"), "rt_win_fd_to_handle", sym("fd")]],
                    [sym("nw"), sym("ptr"), [sym("alloca"), 8]],
                    [sym("cnt"), sym("i64"), sym("n")]
                ],
                [sym("if"), [sym(">"), sym("cnt"), 2147483647], [sym("set!"), sym("cnt"), 2147483647]],
                [sym("store"), sym("i64"), sym("nw"), 0, 0],
                [
                    sym("let"),
                    [
                        [
                            sym("ok"),
                            sym("i64"),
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
                    ],
                    [sym("if"), [sym("=="), sym("ok"), 0], [sym("ret"), [sym("call"), "rt_pal_neg_errno"]]],
                    [sym("ret"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("nw"), 0]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_stat",
            [[sym("path"), sym("i64")], [sym("nofollow"), sym("i64")], [sym("out_i"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("fad"), sym("ptr"), [sym("alloca"), 40]]],
                [
                    sym("let"),
                    [
                        [
                            sym("ok"),
                            sym("i64"),
                            [sym("call-ext-raw"), "GetFileAttributesExA", 0, sym("path"), 0, [sym("ptr->i64"), sym("fad")]]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("ok"), 0], [sym("ret"), [sym("call"), "rt_pal_neg_errno"]]],
                    [
                        sym("let*"),
                        [
                            [sym("attrs"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("fad"), 0]]],
                            [sym("sz_hi"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("fad"), 28]]],
                            [sym("sz_lo"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("fad"), 32]]],
                            [sym("sz"), sym("i64"), [sym("or"), [sym("shl"), sym("sz_hi"), 32], sym("sz_lo")]],
                            [sym("ft_lo"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("fad"), 20]]],
                            [sym("ft_hi"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("fad"), 24]]],
                            [sym("ft"), sym("i64"), [sym("or"), [sym("shl"), sym("ft_hi"), 32], sym("ft_lo")]],
                            [sym("unix_100ns"), sym("i64"), [sym("-"), sym("ft"), 116444736000000000]],
                            [sym("mtime_ns"), sym("i64"), [sym("*"), sym("unix_100ns"), 100]],
                            [sym("mode"), sym("i64"), [sym("if"), [sym("!="), [sym("and"), sym("attrs"), 16], 0], 16877, 33188]],
                            [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]]
                        ],
                        [sym("store"), sym("i64"), sym("op"), 0, sym("sz")],
                        [sym("store"), sym("i64"), sym("op"), 8, sym("mode")],
                        [sym("store"), sym("i64"), sym("op"), 16, sym("mtime_ns")],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_fstat",
            [[sym("fd"), sym("i64")], [sym("out_i"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("h"), sym("i64"), [sym("call"), "rt_win_fd_to_handle", sym("fd")]],
                    [sym("szp"), sym("ptr"), [sym("alloca"), 8]]
                ],
                [sym("store"), sym("i64"), sym("szp"), 0, 0],
                [
                    sym("let"),
                    [
                        [
                            sym("ok"),
                            sym("i64"),
                            [sym("call-ext-raw"), "GetFileSizeEx", 0, sym("h"), [sym("ptr->i64"), sym("szp")]]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("ok"), 0], [sym("ret"), [sym("call"), "rt_pal_neg_errno"]]],
                    [
                        sym("let"),
                        [[sym("op"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]]],
                        [sym("store"), sym("i64"), sym("op"), 0, [sym("load"), sym("i64"), sym("szp"), 0]],
                        [sym("store"), sym("i64"), sym("op"), 8, 33188],
                        [sym("store"), sym("i64"), sym("op"), 16, 0],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_mkdir",
            [[sym("path"), sym("i64")], [sym("mode"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "CreateDirectoryA", 0, sym("path"), 0]]],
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
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "DeleteFileA", 0, sym("path")]]],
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
            [[sym("src"), sym("i64")], [sym("dst"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "MoveFileExA", 0, sym("src"), sym("dst"), 1]]],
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
            [[sym("buf"), sym("i64")], [sym("buflen"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("n"), sym("i64"), [sym("call-ext-raw"), "GetCurrentDirectoryA", 0, sym("buflen"), sym("buf")]]],
                [
                    sym("if"),
                    [sym("=="), sym("n"), 0],
                    [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
                    [sym("ret"), [sym("+"), sym("n"), 1]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_self_exe",
            [[sym("buf"), sym("i64")], [sym("buflen"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("n"), sym("i64"), [sym("call-ext-raw"), "GetModuleFileNameA", 0, 0, sym("buf"), sym("buflen")]]],
                [
                    sym("if"),
                    [sym("=="), sym("n"), 0],
                    [sym("ret"), [sym("call"), "rt_pal_neg_errno"]],
                    [sym("ret"), sym("n")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_readlink",
            [[sym("path"), sym("i64")], [sym("buf"), sym("i64")], [sym("buflen"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_chmod",
            [[sym("path"), sym("i64")], [sym("mode"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_fcntl_nonblock",
            [[sym("fd"), sym("i64")], [sym("on"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_fcntl_cloexec",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_pal_pipe",
            [[sym("fds_ptr"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_posix_spawn",
            [
                [sym("pid_out"), sym("i64")],
                [sym("path"), sym("i64")],
                [sym("file_actions"), sym("i64")],
                [sym("attrp"), sym("i64")],
                [sym("argv"), sym("i64")],
                [sym("envp"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_clock_ns",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("fp"),
                        sym("ptr"),
                        [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_pal_futex_table"], 1032]]
                    ],
                    [sym("freq"), sym("i64"), [sym("load"), sym("i64"), sym("fp"), 0]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("freq"), 0],
                    [
                        sym("let"),
                        [[sym("fbuf"), sym("ptr"), [sym("alloca"), 8]]],
                        [sym("call-ext-raw-void"), "QueryPerformanceFrequency", 0, [sym("ptr->i64"), sym("fbuf")]],
                        [sym("set!"), sym("freq"), [sym("load"), sym("i64"), sym("fbuf"), 0]],
                        [sym("if"), [sym("<="), sym("freq"), 0], [sym("set!"), sym("freq"), 10000000]],
                        [sym("store"), sym("i64"), sym("fp"), 0, sym("freq")]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("cbuf"), sym("ptr"), [sym("alloca"), 8]]],
                    [sym("call-ext-raw-void"), "QueryPerformanceCounter", 0, [sym("ptr->i64"), sym("cbuf")]],
                    [
                        sym("let*"),
                        [
                            [sym("cnt"), sym("i64"), [sym("load"), sym("i64"), sym("cbuf"), 0]],
                            [sym("sec"), sym("i64"), [sym("sdiv"), sym("cnt"), sym("freq")]],
                            [sym("rem"), sym("i64"), [sym("srem"), sym("cnt"), sym("freq")]]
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
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ms"), sym("i64"), 0]],
                [
                    sym("if"),
                    [sym(">"), sym("ns"), 0],
                    [
                        sym("progn"),
                        [sym("set!"), sym("ms"), [sym("sdiv"), sym("ns"), 1000000]],
                        [sym("if"), [sym("=="), sym("ms"), 0], [sym("set!"), sym("ms"), 1]]
                    ]
                ],
                [sym("call-ext-raw-void"), "Sleep", 0, sym("ms")],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_getrandom",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("st"), sym("i64"), [sym("call-ext-raw"), "BCryptGenRandom", 0, 0, sym("buf"), sym("n"), 2]]],
                [sym("if"), [sym("=="), sym("st"), 0], [sym("ret"), sym("n")], [sym("ret"), -5]]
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
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), [sym("call-ext-raw"), "GetCurrentThreadId", 0]]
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
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("lo"), sym("ptr"), [sym("alloca"), 8]], [sym("hi"), sym("ptr"), [sym("alloca"), 8]]],
                [sym("store"), sym("i64"), sym("lo"), 0, 0],
                [
                    sym("call-ext-raw-void"),
                    "GetCurrentThreadStackLimits",
                    0,
                    [sym("ptr->i64"), sym("lo")],
                    [sym("ptr->i64"), sym("hi")]
                ],
                [
                    sym("let"),
                    [[sym("v"), sym("i64"), [sym("load"), sym("i64"), sym("lo"), 0]]],
                    [sym("if"), [sym("=="), sym("v"), 0], [sym("ret"), 0], [sym("ret"), [sym("+"), sym("v"), 65536]]]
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
                [[sym("lo"), sym("ptr"), [sym("alloca"), 8]], [sym("hi"), sym("ptr"), [sym("alloca"), 8]]],
                [sym("store"), sym("i64"), sym("lo"), 0, 0],
                [
                    sym("call-ext-raw-void"),
                    "GetCurrentThreadStackLimits",
                    0,
                    [sym("ptr->i64"), sym("lo")],
                    [sym("ptr->i64"), sym("hi")]
                ],
                [
                    sym("let"),
                    [[sym("v"), sym("i64"), [sym("load"), sym("i64"), sym("lo"), 0]]],
                    [sym("if"), [sym("=="), sym("v"), 0], [sym("ret"), 0], [sym("ret"), [sym("+"), sym("v"), 65536]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_thread_spawn",
            [[sym("fn_ptr"), sym("i64")], [sym("arg"), sym("i64")], [sym("out_tid"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tid_buf"), sym("ptr"), [sym("alloca"), 8]]],
                [sym("store"), sym("i64"), sym("tid_buf"), 0, 0],
                [
                    sym("let"),
                    [
                        [
                            sym("h"),
                            sym("i64"),
                            [
                                sym("call-ext-raw"),
                                "CreateThread",
                                0,
                                0,
                                8388608,
                                sym("fn_ptr"),
                                sym("arg"),
                                0,
                                [sym("ptr->i64"), sym("tid_buf")]
                            ]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("h"), 0], [sym("ret"), [sym("call"), "rt_pal_neg_errno"]]],
                    [
                        sym("if"),
                        [sym("!="), sym("out_tid"), 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("out_tid")], 0, sym("h")]
                    ],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_futex_table_init",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let*"),
                [
                    [sym("tbl"), sym("i64"), [sym("sym-addr"), "rt_pal_futex_table"]],
                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tbl"), 1024]]]
                ],
                [sym("if"), [sym("!="), [sym("load-acq"), sym("i64"), sym("dp"), 0], 0], [sym("ret"), 0]],
                [
                    sym("let"),
                    [
                        [sym("srw_base"), sym("i64"), sym("tbl")],
                        [sym("cv_base"), sym("i64"), [sym("+"), sym("tbl"), 512]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), 64],
                        [
                            sym("call-ext-raw-void"),
                            "InitializeSRWLock",
                            0,
                            [sym("+"), sym("srw_base"), [sym("*"), sym("i"), 8]]
                        ],
                        [
                            sym("call-ext-raw-void"),
                            "InitializeConditionVariable",
                            0,
                            [sym("+"), sym("cv_base"), [sym("*"), sym("i"), 8]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("store-rel"), sym("i64"), sym("dp"), 0, 1],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_futex_table_destroy",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("store-rel"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), [sym("sym-addr"), "rt_pal_futex_table"], 1024]],
                0,
                0
            ],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_pal_futex_wait",
            [[sym("addr"), sym("i64")], [sym("expected"), sym("i64")], [sym("timeout_ns"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tbl"), sym("i64"), [sym("sym-addr"), "rt_pal_futex_table"]]],
                [
                    sym("if"),
                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tbl"), 1024]], 0], 0],
                    [sym("call-void"), "rt_pal_futex_table_init"]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("b"),
                            sym("i64"),
                            [sym("and"), [sym("xor"), [sym("shr"), sym("addr"), 3], [sym("shr"), sym("addr"), 11]], 63]
                        ],
                        [sym("srw"), sym("i64"), [sym("+"), sym("tbl"), [sym("*"), sym("b"), 8]]],
                        [sym("cv"), sym("i64"), [sym("+"), [sym("+"), sym("tbl"), 512], [sym("*"), sym("b"), 8]]]
                    ],
                    [sym("call-ext-raw-void"), "AcquireSRWLockExclusive", 0, sym("srw")],
                    [
                        sym("let"),
                        [
                            [
                                sym("cur"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("addr")], 0]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("cur"), [sym("and"), sym("expected"), 4294967295]],
                            [
                                sym("progn"),
                                [sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0, sym("srw")],
                                [sym("ret"), -11]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("tms"), sym("i64"), 4294967295]],
                        [
                            sym("if"),
                            [sym(">"), sym("timeout_ns"), 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("tms"), [sym("sdiv"), sym("timeout_ns"), 1000000]],
                                [sym("if"), [sym("=="), sym("tms"), 0], [sym("set!"), sym("tms"), 1]]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("ok"),
                                    sym("i64"),
                                    [sym("call-ext-raw"), "SleepConditionVariableSRW", 0, sym("cv"), sym("srw"), sym("tms"), 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("ok"), 0],
                                [
                                    sym("let"),
                                    [[sym("e"), sym("i64"), [sym("call-ext-raw"), "GetLastError", 0]]],
                                    [sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0, sym("srw")],
                                    [sym("if"), [sym("=="), sym("e"), 1460], [sym("ret"), -110]],
                                    [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
                                ]
                            ],
                            [sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0, sym("srw")],
                            [sym("ret"), 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_futex_wake",
            [[sym("addr"), sym("i64")], [sym("count"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tbl"), sym("i64"), [sym("sym-addr"), "rt_pal_futex_table"]]],
                [
                    sym("if"),
                    [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tbl"), 1024]], 0], 0],
                    [sym("call-void"), "rt_pal_futex_table_init"]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("b"),
                            sym("i64"),
                            [sym("and"), [sym("xor"), [sym("shr"), sym("addr"), 3], [sym("shr"), sym("addr"), 11]], 63]
                        ],
                        [sym("srw"), sym("i64"), [sym("+"), sym("tbl"), [sym("*"), sym("b"), 8]]],
                        [sym("cv"), sym("i64"), [sym("+"), [sym("+"), sym("tbl"), 512], [sym("*"), sym("b"), 8]]]
                    ],
                    [sym("call-ext-raw-void"), "AcquireSRWLockExclusive", 0, sym("srw")],
                    [
                        sym("if"),
                        [sym("=="), sym("count"), 1],
                        [sym("call-ext-raw-void"), "WakeConditionVariable", 0, sym("cv")],
                        [sym("call-ext-raw-void"), "WakeAllConditionVariable", 0, sym("cv")]
                    ],
                    [sym("call-ext-raw-void"), "ReleaseSRWLockExclusive", 0, sym("srw")],
                    [sym("ret"), sym("count")]
                ]
            ]
        ],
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
                        sym("progn"),
                        [sym("call-ext-raw-void"), "WSAStartup", 0, 514, [sym("+"), sym("tbl"), 1048]],
                        [sym("store-rel"), sym("i64"), sym("sp"), 0, 1]
                    ]
                ]
            ],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_win_wsa_neg_errno",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("e"), sym("i64"), [sym("call-ext-raw"), "WSAGetLastError", 0]]],
                [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_socket",
            [[sym("domain"), sym("i64")], [sym("stype"), sym("i64")], [sym("proto"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_win_wsa_ensure"],
            [
                sym("let"),
                [
                    [
                        sym("s"),
                        sym("i64"),
                        [sym("call-ext-raw"), "socket", 0, sym("domain"), [sym("and"), sym("stype"), 15], sym("proto")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("s"), -1],
                    [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
                    [sym("ret"), sym("s")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_bind",
            [[sym("fd"), sym("i64")], [sym("addr"), sym("i64")], [sym("addrlen"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "bind", 0, sym("fd"), sym("addr"), sym("addrlen")]]],
                [
                    sym("if"),
                    [sym("<"), sym("rc"), 0],
                    [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_listen",
            [[sym("fd"), sym("i64")], [sym("backlog"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "listen", 0, sym("fd"), sym("backlog")]]],
                [
                    sym("if"),
                    [sym("<"), sym("rc"), 0],
                    [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_accept",
            [
                [sym("fd"), sym("i64")],
                [sym("addr"), sym("i64")],
                [sym("addrlen_ptr"), sym("i64")],
                [sym("flags"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("s"),
                        sym("i64"),
                        [sym("call-ext-raw"), "accept", 0, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("s"), -1],
                    [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
                    [sym("ret"), sym("s")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_connect",
            [[sym("fd"), sym("i64")], [sym("addr"), sym("i64")], [sym("addrlen"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "connect", 0, sym("fd"), sym("addr"), sym("addrlen")]]],
                [
                    sym("if"),
                    [sym("<"), sym("rc"), 0],
                    [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sendto",
            [
                [sym("fd"), sym("i64")],
                [sym("buf"), sym("i64")],
                [sym("n"), sym("i64")],
                [sym("flags"), sym("i64")],
                [sym("addr"), sym("i64")],
                [sym("addrlen"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("rc"),
                        sym("i64"),
                        [
                            sym("call-ext-raw"),
                            "sendto",
                            0,
                            sym("fd"),
                            sym("buf"),
                            sym("n"),
                            sym("flags"),
                            sym("addr"),
                            sym("addrlen")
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
        ],
        [
            sym("routine"),
            "rt_pal_recvfrom",
            [
                [sym("fd"), sym("i64")],
                [sym("buf"), sym("i64")],
                [sym("n"), sym("i64")],
                [sym("flags"), sym("i64")],
                [sym("addr"), sym("i64")],
                [sym("addrlen_ptr"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("rc"),
                        sym("i64"),
                        [
                            sym("call-ext-raw"),
                            "recvfrom",
                            0,
                            sym("fd"),
                            sym("buf"),
                            sym("n"),
                            sym("flags"),
                            sym("addr"),
                            sym("addrlen_ptr")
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
        ],
        [
            sym("routine"),
            "rt_pal_setsockopt",
            [
                [sym("fd"), sym("i64")],
                [sym("level"), sym("i64")],
                [sym("optname"), sym("i64")],
                [sym("optval"), sym("i64")],
                [sym("optlen"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wl"), sym("i64"), [sym("if"), [sym("=="), sym("level"), 1], 65535, sym("level")]],
                    [sym("wo"), sym("i64"), sym("optname")]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("level"), 1], [sym("=="), sym("optname"), 2]],
                    [sym("set!"), sym("wo"), 4]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("rc"),
                            sym("i64"),
                            [
                                sym("call-ext-raw"),
                                "setsockopt",
                                0,
                                sym("fd"),
                                sym("wl"),
                                sym("wo"),
                                sym("optval"),
                                sym("optlen")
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
            [
                [sym("fd"), sym("i64")],
                [sym("level"), sym("i64")],
                [sym("optname"), sym("i64")],
                [sym("optval"), sym("i64")],
                [sym("optlen_ptr"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("wl"), sym("i64"), [sym("if"), [sym("=="), sym("level"), 1], 65535, sym("level")]],
                    [sym("wo"), sym("i64"), sym("optname")]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("level"), 1], [sym("=="), sym("optname"), 4]],
                    [sym("set!"), sym("wo"), 4103]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("rc"),
                            sym("i64"),
                            [
                                sym("call-ext-raw"),
                                "getsockopt",
                                0,
                                sym("fd"),
                                sym("wl"),
                                sym("wo"),
                                sym("optval"),
                                sym("optlen_ptr")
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
            "rt_pal_getsockname",
            [[sym("fd"), sym("i64")], [sym("addr"), sym("i64")], [sym("addrlen_ptr"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("rc"),
                        sym("i64"),
                        [sym("call-ext-raw"), "getsockname", 0, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("rc"), 0],
                    [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_shutdown",
            [[sym("fd"), sym("i64")], [sym("how"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "shutdown", 0, sym("fd"), sym("how")]]],
                [
                    sym("if"),
                    [sym("<"), sym("rc"), 0],
                    [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_poll",
            [[sym("fds"), sym("i64")], [sym("nfds"), sym("i64")], [sym("timeout_ms"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("rc"),
                        sym("i64"),
                        [sym("call-ext-raw"), "WSAPoll", 0, sym("fds"), sym("nfds"), sym("timeout_ms")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("rc"), 0],
                    [sym("ret"), [sym("call"), "rt_win_wsa_neg_errno"]],
                    [sym("ret"), sym("rc")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_mmap",
            [
                [sym("addr"), sym("i64")],
                [sym("sz"), sym("i64")],
                [sym("prot"), sym("i64")],
                [sym("flags"), sym("i64")],
                [sym("fd"), sym("i64")],
                [sym("off"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("flags"), 32], 0],
                [sym("ret"), [sym("call"), "rt_pal_mmap_anon", sym("sz")]]
            ],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_openat",
            [
                [sym("dirfd"), sym("i64")],
                [sym("path"), sym("i64")],
                [sym("lfl"), sym("i64")],
                [sym("mode"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("pf"), sym("i64"), [sym("and"), sym("lfl"), 3]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("lfl"), 64], 0],
                    [sym("set!"), sym("pf"), [sym("or"), sym("pf"), 4]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("lfl"), 512], 0],
                    [sym("set!"), sym("pf"), [sym("or"), sym("pf"), 8]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("lfl"), 1024], 0],
                    [sym("set!"), sym("pf"), [sym("or"), sym("pf"), 16]]
                ],
                [sym("ret"), [sym("call"), "rt_pal_open", sym("path"), sym("pf"), sym("mode")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_getrandom",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")], [sym("flags"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), [sym("call"), "rt_pal_getrandom", sym("buf"), sym("n")]]
        ],
        [
            sym("routine"),
            "rt_pal_sys_clock_gettime",
            [[sym("clk"), sym("i64")], [sym("ts_i"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ns"), sym("i64"), 0]],
                [
                    sym("if"),
                    [sym("=="), sym("clk"), 0],
                    [
                        sym("let"),
                        [[sym("ftbuf"), sym("ptr"), [sym("alloca"), 8]]],
                        [sym("call-ext-raw-void"), "GetSystemTimePreciseAsFileTime", 0, [sym("ptr->i64"), sym("ftbuf")]],
                        [
                            sym("set!"),
                            sym("ns"),
                            [sym("*"), [sym("-"), [sym("load"), sym("i64"), sym("ftbuf"), 0], 116444736000000000], 100]
                        ]
                    ],
                    [sym("set!"), sym("ns"), [sym("call"), "rt_pal_clock_ns"]]
                ],
                [
                    sym("let"),
                    [[sym("tsp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]],
                    [sym("store"), sym("i64"), sym("tsp"), 0, [sym("sdiv"), sym("ns"), 1000000000]],
                    [sym("store"), sym("i64"), sym("tsp"), 8, [sym("srem"), sym("ns"), 1000000000]]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_nanosleep",
            [[sym("req"), sym("i64")], [sym("rem"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("rp"), sym("ptr"), [sym("i64->ptr"), sym("req")]],
                    [
                        sym("ns"),
                        sym("i64"),
                        [
                            sym("+"),
                            [sym("*"), [sym("load"), sym("i64"), sym("rp"), 0], 1000000000],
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
            [
                [sym("addr"), sym("i64")],
                [sym("op"), sym("i64")],
                [sym("val"), sym("i64")],
                [sym("ts_i"), sym("i64")],
                [sym("u2"), sym("i64")],
                [sym("v3"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cmd"), sym("i64"), [sym("and"), sym("op"), 127]]],
                [
                    sym("if"),
                    [sym("=="), sym("cmd"), 0],
                    [
                        sym("let"),
                        [[sym("tns"), sym("i64"), 0]],
                        [
                            sym("if"),
                            [sym("!="), sym("ts_i"), 0],
                            [
                                sym("let"),
                                [[sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]],
                                [
                                    sym("set!"),
                                    sym("tns"),
                                    [
                                        sym("+"),
                                        [sym("*"), [sym("load"), sym("i64"), sym("tp"), 0], 1000000000],
                                        [sym("load"), sym("i64"), sym("tp"), 8]
                                    ]
                                ]
                            ]
                        ],
                        [sym("ret"), [sym("call"), "rt_pal_futex_wait", sym("addr"), sym("val"), sym("tns")]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("cmd"), 1],
                    [sym("ret"), [sym("call"), "rt_pal_futex_wake", sym("addr"), sym("val")]]
                ],
                [sym("ret"), -38]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_fcntl",
            [[sym("fd"), sym("i64")], [sym("cmd"), sym("i64")], [sym("arg"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_accept4",
            [
                [sym("fd"), sym("i64")],
                [sym("addr"), sym("i64")],
                [sym("addrlen"), sym("i64")],
                [sym("flags"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), [sym("call"), "rt_pal_accept", sym("fd"), sym("addr"), sym("addrlen"), sym("flags")]]
        ],
        [
            sym("routine"),
            "rt_pal_sys_ppoll",
            [
                [sym("fds"), sym("i64")],
                [sym("nfds"), sym("i64")],
                [sym("ts_i"), sym("i64")],
                [sym("sm"), sym("i64")],
                [sym("ssz"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ms"), sym("i64"), -1]],
                [
                    sym("if"),
                    [sym("!="), sym("ts_i"), 0],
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
            [[sym("fds"), sym("i64")], [sym("flags"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_mkdirat",
            [[sym("dirfd"), sym("i64")], [sym("path"), sym("i64")], [sym("mode"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), [sym("call"), "rt_pal_mkdir", sym("path"), sym("mode")]]
        ],
        [
            sym("routine"),
            "rt_pal_sys_unlinkat",
            [[sym("dirfd"), sym("i64")], [sym("path"), sym("i64")], [sym("flags"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), [sym("call"), "rt_pal_unlink", sym("path")]]
        ],
        [
            sym("routine"),
            "rt_pal_sys_renameat",
            [
                [sym("d1"), sym("i64")],
                [sym("src"), sym("i64")],
                [sym("d2"), sym("i64")],
                [sym("dst"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), [sym("call"), "rt_pal_rename", sym("src"), sym("dst")]]
        ],
        [
            sym("routine"),
            "rt_pal_sys_readlinkat",
            [
                [sym("dirfd"), sym("i64")],
                [sym("path"), sym("i64")],
                [sym("buf"), sym("i64")],
                [sym("buflen"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_fchmod",
            [[sym("fd"), sym("i64")], [sym("mode"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_fchmodat",
            [
                [sym("dirfd"), sym("i64")],
                [sym("path"), sym("i64")],
                [sym("mode"), sym("i64")],
                [sym("flags"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_wait4",
            [
                [sym("pid"), sym("i64")],
                [sym("st_ptr"), sym("i64")],
                [sym("opts"), sym("i64")],
                [sym("ru"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_kill",
            [[sym("pid"), sym("i64")], [sym("sig"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_dup3",
            [[sym("oldfd"), sym("i64")], [sym("newfd"), sym("i64")], [sym("flags"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_ioctl",
            [[sym("fd"), sym("i64")], [sym("req"), sym("i64")], [sym("arg"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_sigaction",
            [
                [sym("sig"), sym("i64")],
                [sym("act"), sym("i64")],
                [sym("oldact"), sym("i64")],
                [sym("sigsetsize"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_prlimit64",
            [
                [sym("pid"), sym("i64")],
                [sym("res"), sym("i64")],
                [sym("newlim"), sym("i64")],
                [sym("oldlim"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_getrlimit",
            [[sym("res"), sym("i64")], [sym("rlim"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_statx",
            [
                [sym("dirfd"), sym("i64")],
                [sym("path"), sym("i64")],
                [sym("flags"), sym("i64")],
                [sym("mask"), sym("i64")],
                [sym("out_buf"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_fstatat",
            [
                [sym("dirfd"), sym("i64")],
                [sym("path"), sym("i64")],
                [sym("out_buf"), sym("i64")],
                [sym("flags"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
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
                    sym("if"),
                    [sym("!="), sym("frc"), 0],
                    [
                        sym("progn"),
                        [
                            sym("call-void"),
                            "rt_lib_set_init_err",
                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_lib_init_fail"]], 2], 16]
                        ],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0, -1],
                        [sym("ret"), -1]
                    ]
                ]
            ],
            [
                sym("let"),
                [[sym("itc"), sym("i64"), [sym("call"), "rt_lib_alloc_tc_raw", 1]]],
                [
                    sym("if"),
                    [sym("=="), sym("itc"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_pal_futex_table_destroy"],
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
                    [[sym("irc"), sym("i64"), [sym("call"), "rt_lib_run_init_on_tc", sym("itc")]]],
                    [
                        sym("if"),
                        [sym("!="), sym("irc"), 0],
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
                                        [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 131072]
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
                sym("let"),
                [[sym("tidx"), sym("i64"), [sym("call-ext-raw"), "TlsAlloc", 0]]],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("tidx"), 4294967295], 4294967295],
                    [
                        sym("progn"),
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
                                    [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 131072]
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
                    ]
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
                    sym("let*"),
                    [
                        [
                            sym("key"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                        ],
                        [sym("tc"), sym("i64"), [sym("call-ext-raw"), "TlsGetValue", 0, sym("key")]]
                    ],
                    [sym("if"), [sym("!="), sym("tc"), 0], [sym("ret"), sym("tc")]]
                ]
            ],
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
                    [sym("=="), sym("st"), 0],
                    [
                        sym("let"),
                        [[sym("irc"), sym("i64"), [sym("call"), "rt_lib_ensure_init_locked"]]],
                        [
                            sym("if"),
                            [sym("!="), sym("irc"), 0],
                            [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("st"), 1],
                        [
                            sym("progn"),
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
                ]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("key"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                    ],
                    [sym("tc0"), sym("i64"), [sym("call-ext-raw"), "TlsGetValue", 0, sym("key")]]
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
                        sym("let"),
                        [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "TlsSetValue", 0, sym("key"), sym("tc")]]],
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
                sym("let*"),
                [
                    [
                        sym("key"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                    ],
                    [sym("tc"), sym("i64"), [sym("call-ext-raw"), "TlsGetValue", 0, sym("key")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tc"), 0],
                    [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), 0]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70040]], 0], 0],
                    [sym("progn"), [sym("call-void"), "rt_lib_lock_release"], [sym("ret"), -1]]
                ],
                [
                    sym("let"),
                    [[sym("ok"), sym("i64"), [sym("call-ext-raw"), "TlsSetValue", 0, sym("key"), 0]]],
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
                            [sym("call-void"), "rt_pal_munmap_raw", sym("sb"), 131072]
                        ]
                    ]
                ],
                [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_const_frozen"]], 0, 0],
                [sym("call-void"), "rt_lib_free_perm_slabs"],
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
            [sym("call-void"), "rt_lib_lock_acquire"],
            [
                sym("let"),
                [
                    [
                        sym("st"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_init_state"]], 0]
                    ],
                    [sym("res"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("st"), 0],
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
                            sym("let*"),
                            [
                                [
                                    sym("key"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_tc_key"]], 0]
                                ],
                                [sym("tc"), sym("i64"), [sym("call-ext-raw"), "TlsGetValue", 0, sym("key")]]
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

