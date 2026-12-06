# [Alien pure view (python) | 27 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Returns static data forms: the fd I/O error message and the 4 KiB CRC32C slicing table.
def xa_air_rt_w1f_data():
    return [
        [sym("data"), "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"],
        [sym("data"), "rt_d_w1f_crc32c_tab", "raw", xa_air_rt_w1f_crc_table_bytes()]
    ]

# Translate portable Alien open-flags bitmask to Linux kernel flags, always OR-ing O_CLOEXEC.
# Portable: 0=RDONLY 1=WRONLY 2=RDWR 4=CREAT 8=EXCL 16=TRUNC 32=APPEND 64=NOFOLLOW.
def xa_air_rt_w1f_open_flags_routine():
    return [
        sym("routine"),
        "rt_w1f_flags",
        [[sym("af"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [[sym("mode"), sym("i64"), [sym("and"), sym("af"), 3]], [sym("kf"), sym("i64"), sym("mode")]],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("af"), 4], 0],
                [sym("set!"), sym("kf"), [sym("or"), sym("kf"), 64]]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("af"), 8], 0],
                [sym("set!"), sym("kf"), [sym("or"), sym("kf"), 128]]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("af"), 16], 0],
                [sym("set!"), sym("kf"), [sym("or"), sym("kf"), 512]]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("af"), 32], 0],
                [sym("set!"), sym("kf"), [sym("or"), sym("kf"), 1024]]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("af"), 64], 0],
                [
                    sym("set!"),
                    sym("kf"),
                    [sym("or"), sym("kf"), [sym("if"), [sym("=="), [sym("arch-id")], 0], 131072, 32768]]
                ]
            ],
            [sym("ret"), [sym("or"), sym("kf"), [sym("if"), [sym("=="), [sym("arch-id")], 0], 524288, 524288]]]
        ]
    ]

# Returns the fd-open builtin routine: opens a file by path with portable flags, returns fd or -errno.
def xa_air_rt_w1f_fd_open_routine():
    return [
        sym("routine"),
        "rt_b_fd_open",
        [[sym("path"), sym("val")], [sym("flags"), sym("val")], [sym("mode"), sym("val")]],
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
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("flags")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("mode")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
        [
            sym("let*"),
            [
                [sym("af"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("flags")], 3]],
                [sym("am"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("mode")], 3]],
                [sym("kf"), sym("i64"), [sym("call"), "rt_w1f_flags", sym("af")]],
                [sym("cpath"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16]],
                [sym("rc"), sym("i64"), -4]
            ],
            [
                sym("while"),
                [sym("=="), sym("rc"), -4],
                [sym("set!"), sym("rc"), [sym("sys"), sym("openat"), -100, sym("cpath"), sym("kf"), sym("am")]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
        ]
    ]

# Returns fd-close routine: closes an open fd, returns 0 or -errno.
def xa_air_rt_w1f_fd_close_routine():
    return [
        sym("routine"),
        "rt_b_fd_close",
        [[sym("fd_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 4],
        [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let"),
            [[sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]]],
            [
                sym("if"),
                [sym("u>"), sym("fd"), 2147483647],
                [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
            ],
            [
                sym("let"),
                [[sym("rc"), sym("i64"), [sym("sys"), sym("close"), sym("fd")]]],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
            ]
        ]
    ]

# Returns fd-size routine: fstat on open fd to get st_size, returns size or -errno.
def xa_air_rt_w1f_fd_size_routine():
    return [
        sym("routine"),
        "rt_b_fd_size",
        [[sym("fd_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 2],
        [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let"),
            [[sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]]],
            [
                sym("if"),
                [sym("u>"), sym("fd"), 2147483647],
                [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
            ],
            [
                sym("let*"),
                [
                    [sym("st"), sym("ptr"), [sym("alloca"), 48]],
                    [sym("rc"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]]
                ],
                [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]],
                [
                    sym("let"),
                    [[sym("fsize"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8]]],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("fsize"), 3]]]
                ]
            ]
        ]
    ]

# Returns fd-pread routine: positional read of up to len bytes, returns string.
def xa_air_rt_w1f_fd_pread_routine():
    return [
        sym("routine"),
        "rt_b_fd_pread",
        [[sym("fd_v"), sym("val")], [sym("len_v"), sym("val")], [sym("off_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 2],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let*"),
            [
                [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]],
                [sym("rlen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len_v")], 3]],
                [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3]]
            ],
            [
                sym("if"),
                [sym("or"), [sym("<"), sym("off"), 0], [sym("u>"), sym("fd"), 2147483647]],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [sym("<"), sym("rlen"), 0],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
            ],
            [sym("if"), [sym("=="), sym("rlen"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
            [
                sym("if"),
                [sym("u>"), sym("rlen"), 67108864],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("rlen")]],
                    [sym("buf"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                    [sym("done"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("done"), sym("rlen")],
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sys"),
                                    sym("pread64"),
                                    sym("fd"),
                                    [sym("+"), sym("buf"), sym("done")],
                                    [sym("-"), sym("rlen"), sym("done")],
                                    [sym("+"), sym("off"), sym("done")]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                        [
                            sym("if"),
                            [sym("<"), sym("rc"), 0],
                            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                        [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rc")]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("oo")], 8, sym("done")],
                    [
                        sym("store"),
                        sym("i8"),
                        [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                        sym("done"),
                        [sym("trunc"), sym("i8"), 0]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ]
    ]

# Returns fd-pwrite routine: positional write of string data, returns bytes written or -errno.
def xa_air_rt_w1f_fd_pwrite_routine():
    return [
        sym("routine"),
        "rt_b_fd_pwrite",
        [[sym("fd_v"), sym("val")], [sym("data_v"), sym("val")], [sym("off_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 4],
        [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("data_v")], 7], 2],
            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
        ],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let*"),
            [
                [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]],
                [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3]],
                [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("data_v")], 2]],
                [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8]],
                [sym("buf"), sym("i64"), [sym("+"), sym("co"), 16]],
                [sym("done"), sym("i64"), 0]
            ],
            [
                sym("if"),
                [sym("u>"), sym("fd"), 2147483647],
                [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
            ],
            [
                sym("while"),
                [sym("<"), sym("done"), sym("slen")],
                [
                    sym("let"),
                    [
                        [
                            sym("rc"),
                            sym("i64"),
                            [
                                sym("sys"),
                                sym("pwrite64"),
                                sym("fd"),
                                [sym("+"), sym("buf"), sym("done")],
                                [sym("-"), sym("slen"), sym("done")],
                                [sym("+"), sym("off"), sym("done")]
                            ]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                    [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]],
                    [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                    [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rc")]]
                ]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("done"), 3]]]
        ]
    ]

# Returns fd-write-append routine: appends data via write(2) on O_APPEND fd, returns bytes or -errno.
def xa_air_rt_w1f_fd_write_append_routine():
    return [
        sym("routine"),
        "rt_b_fd_write_append",
        [[sym("fd_v"), sym("val")], [sym("data_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 4],
        [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("data_v")], 7], 2],
            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
        ],
        [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let*"),
            [
                [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]],
                [sym("co"), sym("i64"), [sym("-"), [sym("val->i64"), sym("data_v")], 2]],
                [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("co")], 8]],
                [sym("buf"), sym("i64"), [sym("+"), sym("co"), 16]],
                [sym("done"), sym("i64"), 0]
            ],
            [
                sym("if"),
                [sym("u>"), sym("fd"), 2147483647],
                [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
            ],
            [
                sym("while"),
                [sym("<"), sym("done"), sym("slen")],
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
                                [sym("+"), sym("buf"), sym("done")],
                                [sym("-"), sym("slen"), sym("done")]
                            ]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                    [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]],
                    [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                    [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rc")]]
                ]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("done"), 3]]]
        ]
    ]

# Returns fd-pread-u8 routine: positional read into a fresh u8-vec.
def xa_air_rt_w1f_fd_pread_u8_routine():
    return [
        sym("routine"),
        "rt_b_fd_pread_u8",
        [[sym("fd_v"), sym("val")], [sym("len_v"), sym("val")], [sym("off_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 2],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let*"),
            [
                [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]],
                [sym("rlen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len_v")], 3]],
                [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("<"), sym("off"), 0],
                    [sym("<"), sym("rlen"), 0],
                    [sym("u>"), sym("fd"), 2147483647]
                ],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [sym("=="), sym("rlen"), 0],
                [sym("ret"), [sym("call"), "rt_b_u8_vec_make", [sym("fix-word"), 0], [sym("fix-word"), 0]]]
            ],
            [
                sym("if"),
                [sym("u>"), sym("rlen"), 67108864],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("u8v"),
                        sym("val"),
                        [
                            sym("call"),
                            "rt_b_u8_vec_make",
                            [sym("fix-word"), [sym("shl"), sym("rlen"), 3]],
                            [sym("fix-word"), 0]
                        ]
                    ],
                    [sym("base"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("u8v")], 5], 16]],
                    [sym("done"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("done"), sym("rlen")],
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("sys"),
                                    sym("pread64"),
                                    sym("fd"),
                                    [sym("+"), sym("base"), sym("done")],
                                    [sym("-"), sym("rlen"), sym("done")],
                                    [sym("+"), sym("off"), sym("done")]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                        [
                            sym("if"),
                            [sym("<"), sym("rc"), 0],
                            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                        ],
                        [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                        [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rc")]]
                    ]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("u8v")], 5]],
                    8,
                    sym("done")
                ],
                [sym("ret"), sym("u8v")]
            ]
        ]
    ]

# Returns fd-pwrite-u8 routine: writes len bytes from u8-vec at buf-off to file at file-off.
def xa_air_rt_w1f_fd_pwrite_u8_routine():
    return [
        sym("routine"),
        "rt_b_fd_pwrite_u8",
        [
            [sym("fd_v"), sym("val")],
            [sym("buf_v"), sym("val")],
            [sym("boff_v"), sym("val")],
            [sym("blen_v"), sym("val")],
            [sym("foff_v"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 4],
        [
            sym("let"),
            [[sym("bw"), sym("i64"), [sym("val->i64"), sym("buf_v")]]],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("bw"), 7], 5],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_u8v"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("boff_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("blen_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("foff_v")], 7], 0]
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let"),
                [[sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("bw"), 5]]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("vp"), 0], 248], 248],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_u8v"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("vlen"), sym("i64"), [sym("load"), sym("i64"), sym("vp"), 8]],
                        [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]],
                        [sym("boff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("boff_v")], 3]],
                        [sym("blen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("blen_v")], 3]],
                        [sym("foff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("foff_v")], 3]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("boff"), 0],
                            [sym("<"), sym("blen"), 0],
                            [sym("u>"), [sym("+"), sym("boff"), sym("blen")], sym("vlen")]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("if"),
                        [sym("u>"), sym("fd"), 2147483647],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("base"), sym("i64"), [sym("+"), [sym("-"), sym("bw"), 5], 16, sym("boff")]],
                            [sym("done"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("done"), sym("blen")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("rc"),
                                        sym("i64"),
                                        [
                                            sym("sys"),
                                            sym("pwrite64"),
                                            sym("fd"),
                                            [sym("+"), sym("base"), sym("done")],
                                            [sym("-"), sym("blen"), sym("done")],
                                            [sym("+"), sym("foff"), sym("done")]
                                        ]
                                    ]
                                ],
                                [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]],
                                [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                                [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rc")]]
                            ]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("done"), 3]]]
                    ]
                ]
            ]
        ]
    ]

# Returns fd-fdatasync routine: fdatasync syscall with EINTR retry, returns 0 or -errno.
def xa_air_rt_w1f_fd_fdatasync_routine():
    return [
        sym("routine"),
        "rt_b_fd_fdatasync",
        [[sym("fd_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 4],
        [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let*"),
            [
                [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]],
                [sym("rc"), sym("i64"), -4]
            ],
            [
                sym("if"),
                [sym("u>"), sym("fd"), 2147483647],
                [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
            ],
            [
                sym("while"),
                [sym("=="), sym("rc"), -4],
                [sym("set!"), sym("rc"), [sym("sys"), sym("fdatasync"), sym("fd")]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
        ]
    ]

# Returns fd-ftruncate routine: ftruncate syscall, returns 0 or -errno.
def xa_air_rt_w1f_fd_ftruncate_routine():
    return [
        sym("routine"),
        "rt_b_fd_ftruncate",
        [[sym("fd_v"), sym("val")], [sym("sz_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 4],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("sz_v")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let*"),
            [
                [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]],
                [sym("sz"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("sz_v")], 3]],
                [sym("rc"), sym("i64"), -4]
            ],
            [
                sym("if"),
                [sym("u>"), sym("fd"), 2147483647],
                [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
            ],
            [
                sym("while"),
                [sym("=="), sym("rc"), -4],
                [sym("set!"), sym("rc"), [sym("sys"), sym("ftruncate"), sym("fd"), sym("sz")]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
        ]
    ]

# Shared fd-fallocate body: Linux fallocate(fd, mode, off, len) with EINTR retry, returning 0 or -errno (-EBADF for
# an fd outside 0..2^31-1, -EINVAL for off < 0 or len <= 0, -ENOSYS on the Apple/Windows PAL).
def xa_air_rt_w1f_fallocate_routine():
    return [
        sym("routine"),
        "rt_w1f_fallocate",
        [
            [sym("fd_v"), sym("val")],
            [sym("off_v"), sym("val")],
            [sym("len_v"), sym("val")],
            [sym("mode"), sym("i64")]
        ],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 4],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let*"),
            [
                [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]],
                [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3]],
                [sym("n"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len_v")], 3]],
                [sym("rc"), sym("i64"), -4]
            ],
            [
                sym("if"),
                [sym("u>"), sym("fd"), 2147483647],
                [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
            ],
            [
                sym("if"),
                [sym("or"), [sym("<"), sym("off"), 0], [sym("<="), sym("n"), 0]],
                [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]
            ],
            [
                sym("while"),
                [sym("=="), sym("rc"), -4],
                [
                    sym("set!"),
                    sym("rc"),
                    [sym("sys"), sym("fallocate"), sym("fd"), sym("mode"), sym("off"), sym("n")]
                ]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
        ]
    ]

# Returns fd-fallocate routine: mode 0 reserves the range and zero-extends the file size past it.
def xa_air_rt_w1f_fd_fallocate_routine():
    return [
        sym("routine"),
        "rt_b_fd_fallocate",
        [[sym("fd_v"), sym("val")], [sym("off_v"), sym("val")], [sym("len_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("tailcall"), "rt_w1f_fallocate", sym("fd_v"), sym("off_v"), sym("len_v"), 0]
    ]

# Returns fd-fallocate-keep-size routine: FALLOC_FL_KEEP_SIZE (1) reserves blocks without moving EOF.
def xa_air_rt_w1f_fd_fallocate_keep_routine():
    return [
        sym("routine"),
        "rt_b_fd_fallocate_keep_size",
        [[sym("fd_v"), sym("val")], [sym("off_v"), sym("val")], [sym("len_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("tailcall"), "rt_w1f_fallocate", sym("fd_v"), sym("off_v"), sym("len_v"), 1]
    ]

# Returns fd-fsync-dir routine: opens dir O_RDONLY|O_DIRECTORY|O_CLOEXEC, fsync, close.
def xa_air_rt_w1f_fd_fsync_dir_routine():
    return [
        sym("routine"),
        "rt_b_fd_fsync_dir",
        [[sym("path"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 4],
        [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("path")], 7], 2],
            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
        ],
        [sym("call-void"), "rt_w1s_str_check_no_nul", sym("path")],
        [
            sym("let*"),
            [
                [sym("cpath"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("path")], 2], 16]],
                [sym("oflags"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 0], 589824, 540672]],
                [sym("fd"), sym("i64"), -4]
            ],
            [
                sym("while"),
                [sym("=="), sym("fd"), -4],
                [sym("set!"), sym("fd"), [sym("sys"), sym("openat"), -100, sym("cpath"), sym("oflags"), 0]]
            ],
            [sym("if"), [sym("<"), sym("fd"), 0], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("fd"), 3]]]],
            [
                sym("let"),
                [[sym("rc"), sym("i64"), -4]],
                [
                    sym("while"),
                    [sym("=="), sym("rc"), -4],
                    [sym("set!"), sym("rc"), [sym("sys"), sym("fsync"), sym("fd")]]
                ],
                [sym("sys-void"), sym("close"), sym("fd")],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
            ]
        ]
    ]

# Returns fd-flock routine: flock syscall with portable op mapping, EINTR retry, returns 0 or -errno.
# Portable ops: 1=LOCK_SH 2=LOCK_EX 4=LOCK_NB 8=LOCK_UN.
def xa_air_rt_w1f_fd_flock_routine():
    return [
        sym("routine"),
        "rt_b_fd_flock",
        [[sym("fd_v"), sym("val")], [sym("op_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 4],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("op_v")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let*"),
            [
                [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]],
                [sym("op"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("op_v")], 3]]
            ],
            [
                sym("if"),
                [sym("u>"), sym("fd"), 2147483647],
                [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
            ],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("op"), 0], [sym("!="), [sym("and"), sym("op"), -16], 0]],
                [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]
            ],
            [
                sym("let*"),
                [[sym("kop"), sym("i64"), 0]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("op"), 1], 0],
                    [sym("set!"), sym("kop"), [sym("or"), sym("kop"), 1]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("op"), 2], 0],
                    [sym("set!"), sym("kop"), [sym("or"), sym("kop"), 2]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("op"), 4], 0],
                    [sym("set!"), sym("kop"), [sym("or"), sym("kop"), 4]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("op"), 8], 0],
                    [sym("set!"), sym("kop"), [sym("or"), sym("kop"), 8]]
                ],
                [
                    sym("let"),
                    [[sym("rc"), sym("i64"), -4]],
                    [
                        sym("while"),
                        [sym("=="), sym("rc"), -4],
                        [sym("set!"), sym("rc"), [sym("sys"), sym("flock"), sym("fd"), sym("kop")]]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
                ]
            ]
        ]
    ]

# Fold 8 reflected CRC32C (polynomial 0x82F63B78) shift steps into c, for the build-time slicing table.
def xa_air_rt_w1f_crc_steps(c, k):
    if (k >= 8):
        return c
    else:
        return xa_air_rt_w1f_crc_steps((((c >> 1) ^ 2197175160) if al_num_eq((c & 1), 1) else (c >> 1)), al_wrap((k + 1)))

# Build the 256-entry base CRC32C table T0 (byte -> CRC) as a list, accumulating in reverse.
def xa_air_rt_w1f_crc_t0(i, acc):
    if (i >= 256):
        return reverse(acc)
    else:
        return xa_air_rt_w1f_crc_t0(al_wrap((i + 1)), cons(xa_air_rt_w1f_crc_steps(i, 0), acc))

# Derive the next slicing table Tk[i] = (Tk-1[i] >> 8) ^ T0[Tk-1[i] & 255] from the previous table list.
def xa_air_rt_w1f_crc_next(prev, t0v, acc):
    if (prev is None):
        return reverse(acc)
    else:
        x = head(prev)
        return xa_air_rt_w1f_crc_next(tail(prev), t0v, cons(((x >> 8) ^ al_at(t0v, (x & 255))), acc))

# Append the little-endian bytes of each u32 in ws onto acc (reversed), for the raw slicing-table data.
def xa_air_rt_w1f_crc_le_bytes(ws, acc):
    if (ws is None):
        return acc
    else:
        w = head(ws)
        return xa_air_rt_w1f_crc_le_bytes(tail(ws), cons(((w >> 24) & 255), cons(((w >> 16) & 255), cons(((w >> 8) & 255), cons((w & 255), acc)))))

# Return the 4 KiB slicing-by-4 CRC32C table (T0..T3, 256 LE u32 each) as a raw byte list for the portable loop.
def xa_air_rt_w1f_crc_table_bytes():
    t0 = xa_air_rt_w1f_crc_t0(0, None)
    t0v = vec(*t0)
    t1 = xa_air_rt_w1f_crc_next(t0, t0v, None)
    t2 = xa_air_rt_w1f_crc_next(t1, t0v, None)
    t3 = xa_air_rt_w1f_crc_next(t2, t0v, None)
    return reverse(xa_air_rt_w1f_crc_le_bytes(t3, xa_air_rt_w1f_crc_le_bytes(t2, xa_air_rt_w1f_crc_le_bytes(t1, xa_air_rt_w1f_crc_le_bytes(t0, None)))))

# Portable CRC32C over raw bytes, chaining a finished CRC like dbt/crc32c-update: slicing-by-4 over the
# `rt_d_w1f_crc32c_tab` table, then a byte loop. The fallback on AArch64 and on x86-64 without SSE4.2.
def xa_air_rt_w1f_crc32c_sw_routine():
    return [
        sym("routine"),
        "rt_crc32c_sw",
        [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("crc"), sym("i64"), [sym("xor"), [sym("and"), sym("seed"), 4294967295], 4294967295]],
                [sym("tab"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1f_crc32c_tab"]]],
                [sym("pos"), sym("i64"), 0]
            ],
            [
                sym("while"),
                [sym("<="), [sym("+"), sym("pos"), 4], sym("len")],
                [
                    sym("let"),
                    [
                        [
                            sym("x"),
                            sym("i64"),
                            [
                                sym("xor"),
                                sym("crc"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("pos")]], 0]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("crc"),
                        [
                            sym("xor"),
                            [
                                sym("xor"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i32"),
                                        [sym("i64->ptr"), [sym("+"), sym("tab"), 3072]],
                                        [sym("shl"), [sym("and"), sym("x"), 255], 2]
                                    ]
                                ],
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i32"),
                                        [sym("i64->ptr"), [sym("+"), sym("tab"), 2048]],
                                        [sym("shl"), [sym("and"), [sym("shr"), sym("x"), 8], 255], 2]
                                    ]
                                ]
                            ],
                            [
                                sym("xor"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i32"),
                                        [sym("i64->ptr"), [sym("+"), sym("tab"), 1024]],
                                        [sym("shl"), [sym("and"), [sym("shr"), sym("x"), 16], 255], 2]
                                    ]
                                ],
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i32"),
                                        [sym("i64->ptr"), sym("tab")],
                                        [sym("shl"), [sym("and"), [sym("shr"), sym("x"), 24], 255], 2]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 4]]
                ]
            ],
            [
                sym("while"),
                [sym("<"), sym("pos"), sym("len")],
                [
                    sym("let"),
                    [
                        [
                            sym("b"),
                            sym("i64"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("pos")]], 0]
                            ]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("crc"),
                        [
                            sym("xor"),
                            [sym("shr"), sym("crc"), 8],
                            [
                                sym("zext"),
                                sym("i64"),
                                [
                                    sym("load"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("tab")],
                                    [sym("shl"), [sym("and"), [sym("xor"), sym("crc"), sym("b")], 255], 2]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                ]
            ],
            [sym("ret"), [sym("xor"), [sym("and"), sym("crc"), 4294967295], 4294967295]]
        ]
    ]

# CRC32C dispatcher over raw bytes: the SSE4.2 `rt_crc32c_hw` leaf when `rt_has_sse42` is 1, else the portable
# `rt_crc32c_sw` loop (bit-identical, neither allocates). A flag still 0 (no static-ELF startup probe) is settled
# first by the leaf's probe mode; the AArch64 stub returns its first argument, 0, so it keeps the portable loop.
def xa_air_rt_w1f_crc32c_raw_routine():
    return [
        sym("routine"),
        "rt_crc32c_raw",
        [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [
                [
                    sym("f"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sse42"]], 0]
                ]
            ],
            [
                sym("if"),
                [sym("=="), sym("f"), 0],
                [sym("set!"), sym("f"), [sym("call"), "rt_crc32c_hw", 0, 0, -1]]
            ],
            [
                sym("if"),
                [sym("=="), sym("f"), 1],
                [sym("tailcall"), "rt_crc32c_hw", [sym("and"), sym("seed"), 4294967295], sym("base"), sym("len")]
            ],
            [sym("tailcall"), "rt_crc32c_sw", sym("seed"), sym("base"), sym("len")]
        ]
    ]

# Pure CRC32C builtin for u8-vec: (crc32c-u8-vec seed buf off len) -> i64.
def xa_air_rt_w1f_crc32c_u8_vec_routine():
    return [
        sym("routine"),
        "rt_b_crc32c_u8_vec",
        [
            [sym("seed_v"), sym("val")],
            [sym("buf_v"), sym("val")],
            [sym("off_v"), sym("val")],
            [sym("len_v"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [
            sym("let"),
            [[sym("bw"), sym("i64"), [sym("val->i64"), sym("buf_v")]]],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("bw"), 7], 5],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_u8v"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("seed_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7], 0]
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let"),
                [[sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("bw"), 5]]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("vp"), 0], 248], 248],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_u8v"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("vlen"), sym("i64"), [sym("load"), sym("i64"), sym("vp"), 8]],
                        [sym("seed"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("seed_v")], 3]],
                        [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3]],
                        [sym("blen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len_v")], 3]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("off"), 0],
                            [sym("<"), sym("blen"), 0],
                            [sym("u>"), [sym("+"), sym("off"), sym("blen")], sym("vlen")]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let"),
                        [[sym("base"), sym("i64"), [sym("+"), [sym("-"), sym("bw"), 5], 16, sym("off")]]],
                        [
                            sym("if"),
                            [sym("=="), sym("blen"), 0],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("seed"), 4294967295], 3]]]
                        ],
                        [
                            sym("let"),
                            [[sym("crc"), sym("i64"), [sym("call"), "rt_crc32c_raw", sym("seed"), sym("base"), sym("blen")]]],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("crc"), 3]]]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Pure CRC32C builtin for str: (crc32c-str seed s off len) -> i64.
def xa_air_rt_w1f_crc32c_str_routine():
    return [
        sym("routine"),
        "rt_b_crc32c_str",
        [
            [sym("seed_v"), sym("val")],
            [sym("s_v"), sym("val")],
            [sym("off_v"), sym("val")],
            [sym("len_v"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [
            sym("let"),
            [[sym("sw"), sym("i64"), [sym("val->i64"), sym("s_v")]]],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("sw"), 7], 2],
                [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("seed_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7], 0]
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("sw"), 2]]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("sp"), 8]],
                    [sym("seed"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("seed_v")], 3]],
                    [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3]],
                    [sym("blen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len_v")], 3]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("<"), sym("off"), 0],
                        [sym("<"), sym("blen"), 0],
                        [sym("u>"), [sym("+"), sym("off"), sym("blen")], sym("slen")]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("base"), sym("i64"), [sym("+"), [sym("-"), sym("sw"), 2], 16, sym("off")]]],
                    [
                        sym("if"),
                        [sym("=="), sym("blen"), 0],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("seed"), 4294967295], 3]]]
                    ],
                    [
                        sym("let"),
                        [[sym("crc"), sym("i64"), [sym("call"), "rt_crc32c_raw", sym("seed"), sym("base"), sym("blen")]]],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("crc"), 3]]]
                    ]
                ]
            ]
        ]
    ]

# Assembles all fd I/O and CRC32C routines into one flat list for the runtime linker.
def xa_air_rt_w1f_routines():
    return [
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
        xa_air_rt_w1f_fd_flock_routine(),
        xa_air_rt_w1f_fallocate_routine(),
        xa_air_rt_w1f_fd_fallocate_routine(),
        xa_air_rt_w1f_fd_fallocate_keep_routine(),
        xa_air_rt_w1f_crc32c_sw_routine(),
        xa_air_rt_w1f_crc32c_raw_routine(),
        xa_air_rt_w1f_crc32c_u8_vec_routine(),
        xa_air_rt_w1f_crc32c_str_routine()
    ]

