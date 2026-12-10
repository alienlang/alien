# [Alien pure view (python) | 61 fns, 0 structs | 0 effectful]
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

# Returns static data forms: fd/adler error messages, 4 KiB CRC32C table, 1 KiB wasm32 IEEE CRC-32 table,
# 8 KiB native slicing-by-8 IEEE CRC-32 table, and the lazy media HW capability flag word.
def xa_air_rt_w1f_data():
    return [
        [sym("data"), "rt_d_w1f_bad_u8v", "string", "fd-*: expected u8-vec"],
        [
            sym("data"),
            "rt_d_w1f_bad_adler_state",
            "string",
            "adler32-*: non-canonical state (expected a, b in 0..65520)"
        ],
        [sym("data"), "rt_d_w1f_bad_adler_len", "string", "adler32-combine: len2 must be non-negative"],
        [sym("data"), "rt_d_w1f_media_hw_flags", "raw", [0, 0, 0, 0, 0, 0, 0, 0]],
        [sym("data"), "rt_d_w1f_crc32c_tab", "raw", xa_air_rt_w1f_crc_table_bytes()],
        [sym("data"), "rt_d_w1f_crc32_ieee_t0", "raw", xa_air_rt_w1f_crc_ieee_t0_bytes()],
        [sym("data"), "rt_d_w1f_crc32_ieee_s8", "raw", xa_air_rt_w1f_crc_ieee_s8_bytes()]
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

# Fold 8 reflected IEEE 802.3 CRC-32 (polynomial 0xEDB88320) shift steps into c, for build-time tables.
def xa_air_rt_w1f_crc_ieee_steps(c, k):
    if (k >= 8):
        return c
    else:
        return xa_air_rt_w1f_crc_ieee_steps((((c >> 1) ^ 3988292384) if al_num_eq((c & 1), 1) else (c >> 1)), al_wrap((k + 1)))

# Build the 256-entry base IEEE CRC-32 table T0 (byte -> CRC) as a list, accumulating in reverse.
def xa_air_rt_w1f_crc_ieee_t0(i, acc):
    if (i >= 256):
        return reverse(acc)
    else:
        return xa_air_rt_w1f_crc_ieee_t0(al_wrap((i + 1)), cons(xa_air_rt_w1f_crc_ieee_steps(i, 0), acc))

# Return the compact 1 KiB IEEE CRC-32 table T0 (256 LE u32s) for wasm32 so web/WASI bundles stay lean.
def xa_air_rt_w1f_crc_ieee_t0_bytes():
    return reverse(xa_air_rt_w1f_crc_le_bytes(xa_air_rt_w1f_crc_ieee_t0(0, None), None))

# Return the 8 KiB slicing-by-8 IEEE CRC-32 table (T0..T7, 256 LE u32 each) for the native portable fallback.
def xa_air_rt_w1f_crc_ieee_s8_bytes():
    t0 = xa_air_rt_w1f_crc_ieee_t0(0, None)
    t0v = vec(*t0)
    t1 = xa_air_rt_w1f_crc_next(t0, t0v, None)
    t2 = xa_air_rt_w1f_crc_next(t1, t0v, None)
    t3 = xa_air_rt_w1f_crc_next(t2, t0v, None)
    t4 = xa_air_rt_w1f_crc_next(t3, t0v, None)
    t5 = xa_air_rt_w1f_crc_next(t4, t0v, None)
    t6 = xa_air_rt_w1f_crc_next(t5, t0v, None)
    t7 = xa_air_rt_w1f_crc_next(t6, t0v, None)
    __th_1 = None
    __th_2 = xa_air_rt_w1f_crc_le_bytes(t0, __th_1)
    __th_3 = xa_air_rt_w1f_crc_le_bytes(t1, __th_2)
    __th_4 = xa_air_rt_w1f_crc_le_bytes(t2, __th_3)
    __th_5 = xa_air_rt_w1f_crc_le_bytes(t3, __th_4)
    __th_6 = xa_air_rt_w1f_crc_le_bytes(t4, __th_5)
    __th_7 = xa_air_rt_w1f_crc_le_bytes(t5, __th_6)
    __th_8 = xa_air_rt_w1f_crc_le_bytes(t6, __th_7)
    __th_9 = xa_air_rt_w1f_crc_le_bytes(t7, __th_8)
    return reverse(__th_9)

# Hardware leaf stubs for IEEE CRC-32 and Adler-32: replaced by hand-assembled PCLMULQDQ / AVX2 / SSSE3 leaves on
# x86-64 SysV (`x64-hw-leaf`) and PMULL / NEON leaves on AArch64 (`a64-media-hw`); portable stubs elsewhere.
def xa_air_rt_w1f_media_hw_probe_routine():
    return [
        sym("routine"),
        "rt_media_hw_probe",
        [[sym("envp"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
        [sym("ret"), 1]
    ]

# Hardware IEEE CRC-32 leaf stub (len >= 64, len % 16 == 0): PCLMULQDQ on x86-64 SysV, PMULL on AArch64.
def xa_air_rt_w1f_crc32_ieee_hw_routine():
    return [
        sym("routine"),
        "rt_crc32_ieee_hw",
        [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
        [sym("ret"), 0]
    ]

# Hardware Adler-32 leaf stub (len % 32 == 0 for AVX2 mode 2; len % 16 == 0 for SSSE3/NEON mode 1).
def xa_air_rt_w1f_adler32_hw_routine():
    return [
        sym("routine"),
        "rt_adler32_hw",
        [
            [sym("state"), sym("i64")],
            [sym("base"), sym("i64")],
            [sym("len"), sym("i64")],
            [sym("mode"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("noinline"), sym("x64-hw-leaf"), sym("a64-media-hw")],
        [sym("ret"), 0]
    ]

# Lazy cached media checksum hardware feature flags: bit 0 = probed, bit 1 = PCLMULQDQ/PMULL IEEE CRC-32,
# bit 2 = AVX2/NEON Adler-32, bit 3 = SSSE3 Adler-32. Honors ALIEN_NO_HW_MEDIA=1.
def xa_air_rt_w1f_media_hw_flags_routine():
    return [
        sym("routine"),
        "rt_w1f_media_hw_flags",
        None,
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("impl"),
            [sym("wasm32"), [sym("ret"), 1]],
            [sym("windows"), [sym("ret"), 1]],
            [sym("apple"), [sym("ret"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 7, 1]]],
            [
                sym("portable"),
                [
                    sym("let*"),
                    [
                        [
                            sym("p"),
                            sym("ptr"),
                            [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_w1f_media_hw_flags"]]]
                        ],
                        [sym("f"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 0]]
                    ],
                    [sym("if"), [sym("!="), sym("f"), 0], [sym("ret"), sym("f")]],
                    [
                        sym("let"),
                        [
                            [
                                sym("v"),
                                sym("i64"),
                                [
                                    sym("call"),
                                    "rt_media_hw_probe",
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0]
                                ]
                            ]
                        ],
                        [sym("store"), sym("i64"), sym("p"), 0, sym("v")],
                        [sym("ret"), sym("v")]
                    ]
                ]
            ]
        ]
    ]

# Portable IEEE 802.3 CRC-32 over raw bytes: compact 1 KiB T0 table on wasm32 (4-byte unrolled Sarwate loop),
# 8 KiB slicing-by-8 table on native targets, followed by a byte tail loop.
def xa_air_rt_w1f_crc32_ieee_sw_routine():
    return [
        sym("routine"),
        "rt_crc32_ieee_sw",
        [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("impl"),
            [
                sym("wasm32"),
                [
                    sym("let*"),
                    [
                        [sym("crc"), sym("i64"), [sym("xor"), [sym("and"), sym("seed"), 4294967295], 4294967295]],
                        [sym("tab"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1f_crc32_ieee_t0"]]],
                        [sym("p"), sym("i64"), sym("base")],
                        [sym("end"), sym("i64"), [sym("+"), sym("base"), sym("len")]],
                        [sym("lim4"), sym("i64"), [sym("-"), sym("end"), 3]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("p"), sym("lim4")],
                        [
                            sym("set!"),
                            sym("crc"),
                            [
                                sym("xor"),
                                sym("crc"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0]]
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
                                        [sym("shl"), [sym("and"), sym("crc"), 255], 2]
                                    ]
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
                                        [sym("shl"), [sym("and"), sym("crc"), 255], 2]
                                    ]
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
                                        [sym("shl"), [sym("and"), sym("crc"), 255], 2]
                                    ]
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
                                        [sym("shl"), [sym("and"), sym("crc"), 255], 2]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("p"), [sym("+"), sym("p"), 4]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("p"), sym("end")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("b"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0]]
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
                            [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]]
                        ]
                    ],
                    [sym("ret"), [sym("xor"), [sym("and"), sym("crc"), 4294967295], 4294967295]]
                ]
            ],
            [
                sym("portable"),
                [
                    sym("let*"),
                    [
                        [sym("crc"), sym("i64"), [sym("xor"), [sym("and"), sym("seed"), 4294967295], 4294967295]],
                        [sym("tbase"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_w1f_crc32_ieee_s8"]]],
                        [sym("p"), sym("i64"), sym("base")],
                        [sym("end"), sym("i64"), [sym("+"), sym("base"), sym("len")]],
                        [sym("lim8"), sym("i64"), [sym("-"), sym("end"), 7]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("p"), sym("lim8")],
                        [
                            sym("let*"),
                            [
                                [sym("w"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0]],
                                [sym("lo"), sym("i64"), [sym("xor"), sym("crc"), [sym("and"), sym("w"), 4294967295]]],
                                [sym("hi"), sym("i64"), [sym("shr"), sym("w"), 32]],
                                [
                                    sym("c7"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), sym("lo"), 255], 2]]],
                                            7168
                                        ]
                                    ]
                                ],
                                [
                                    sym("c6"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [
                                                sym("i64->ptr"),
                                                [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), [sym("shr"), sym("lo"), 8], 255], 2]]
                                            ],
                                            6144
                                        ]
                                    ]
                                ],
                                [
                                    sym("c5"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [
                                                sym("i64->ptr"),
                                                [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), [sym("shr"), sym("lo"), 16], 255], 2]]
                                            ],
                                            5120
                                        ]
                                    ]
                                ],
                                [
                                    sym("c4"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [
                                                sym("i64->ptr"),
                                                [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), [sym("shr"), sym("lo"), 24], 255], 2]]
                                            ],
                                            4096
                                        ]
                                    ]
                                ],
                                [
                                    sym("c3"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), sym("hi"), 255], 2]]],
                                            3072
                                        ]
                                    ]
                                ],
                                [
                                    sym("c2"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [
                                                sym("i64->ptr"),
                                                [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), [sym("shr"), sym("hi"), 8], 255], 2]]
                                            ],
                                            2048
                                        ]
                                    ]
                                ],
                                [
                                    sym("c1"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [
                                                sym("i64->ptr"),
                                                [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), [sym("shr"), sym("hi"), 16], 255], 2]]
                                            ],
                                            1024
                                        ]
                                    ]
                                ],
                                [
                                    sym("c0"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [
                                                sym("i64->ptr"),
                                                [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), [sym("shr"), sym("hi"), 24], 255], 2]]
                                            ],
                                            0
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("crc"),
                                [
                                    sym("xor"),
                                    [sym("xor"), [sym("xor"), sym("c7"), sym("c6")], [sym("xor"), sym("c5"), sym("c4")]],
                                    [sym("xor"), [sym("xor"), sym("c3"), sym("c2")], [sym("xor"), sym("c1"), sym("c0")]]
                                ]
                            ],
                            [sym("set!"), sym("p"), [sym("+"), sym("p"), 8]]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("p"), sym("end")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("b"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0]]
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
                                            [
                                                sym("i64->ptr"),
                                                [sym("+"), sym("tbase"), [sym("shl"), [sym("and"), [sym("xor"), sym("crc"), sym("b")], 255], 2]]
                                            ],
                                            0
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]]
                        ]
                    ],
                    [sym("ret"), [sym("xor"), [sym("and"), sym("crc"), 4294967295], 4294967295]]
                ]
            ]
        ]
    ]

# IEEE CRC-32 dispatcher over raw bytes: hardware PCLMULQDQ / PMULL leaf for >= 64 B spans (processing a
# multiple of 16 bytes) plus portable tail, or portable slicing-by-8 / wasm32 table directly.
def xa_air_rt_w1f_crc32_ieee_raw_routine():
    return [
        sym("routine"),
        "rt_crc32_ieee_raw",
        [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("impl"),
            [sym("wasm32"), [sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]],
            [sym("windows"), [sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]],
            [
                sym("portable"),
                [
                    sym("if"),
                    [sym("<"), sym("len"), 64],
                    [sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]
                ],
                [
                    sym("let"),
                    [[sym("f"), sym("i64"), [sym("call"), "rt_w1f_media_hw_flags"]]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("f"), 2], 0],
                        [
                            sym("let*"),
                            [
                                [sym("n16"), sym("i64"), [sym("and"), sym("len"), -16]],
                                [
                                    sym("crc"),
                                    sym("i64"),
                                    [sym("call"), "rt_crc32_ieee_hw", [sym("and"), sym("seed"), 4294967295], sym("base"), sym("n16")]
                                ],
                                [sym("rem"), sym("i64"), [sym("-"), sym("len"), sym("n16")]]
                            ],
                            [sym("if"), [sym("=="), sym("rem"), 0], [sym("ret"), sym("crc")]],
                            [sym("tailcall"), "rt_crc32_ieee_sw", sym("crc"), [sym("+"), sym("base"), sym("n16")], sym("rem")]
                        ]
                    ],
                    [sym("tailcall"), "rt_crc32_ieee_sw", sym("seed"), sym("base"), sym("len")]
                ]
            ]
        ]
    ]

# Pure IEEE 802.3 CRC-32 builtin for u8-vec: (crc32-ieee-u8-vec seed buf off len) -> i64.
def xa_air_rt_w1f_crc32_ieee_u8_vec_routine():
    return [
        sym("routine"),
        "rt_b_crc32_ieee_u8_vec",
        [
            [sym("seed_v"), sym("val")],
            [sym("buf_v"), sym("val")],
            [sym("off_v"), sym("val")],
            [sym("len_v"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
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
                        sym("if"),
                        [sym("=="), sym("blen"), 0],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("seed"), 4294967295], 3]]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("blen"), 6]]]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("base"),
                                sym("i64"),
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("buf_v")], 5], 16, sym("off")]
                            ],
                            [sym("crc"), sym("i64"), [sym("call"), "rt_crc32_ieee_raw", sym("seed"), sym("base"), sym("blen")]]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("crc"), 3]]]
                    ]
                ]
            ]
        ]
    ]

# Pure IEEE 802.3 CRC-32 builtin for str: (crc32-ieee-str seed s off len) -> i64.
def xa_air_rt_w1f_crc32_ieee_str_routine():
    return [
        sym("routine"),
        "rt_b_crc32_ieee_str",
        [
            [sym("seed_v"), sym("val")],
            [sym("s_v"), sym("val")],
            [sym("off_v"), sym("val")],
            [sym("len_v"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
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
                    sym("if"),
                    [sym("=="), sym("blen"), 0],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("seed"), 4294967295], 3]]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("blen"), 6]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("base"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s_v")], 2], 16, sym("off")]],
                        [sym("crc"), sym("i64"), [sym("call"), "rt_crc32_ieee_raw", sym("seed"), sym("base"), sym("blen")]]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("crc"), 3]]]
                ]
            ]
        ]
    ]

# Portable RFC 1950 Adler-32 over raw bytes with NMAX=5552 deferred modulo and 16-byte unrolled inner loop.
def xa_air_rt_w1f_adler32_sw_routine():
    return [
        sym("routine"),
        "rt_adler32_sw",
        [[sym("state"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [
                [sym("a"), sym("i64"), [sym("and"), sym("state"), 65535]],
                [sym("b"), sym("i64"), [sym("shr"), sym("state"), 16]],
                [sym("p"), sym("i64"), sym("base")],
                [sym("rem"), sym("i64"), sym("len")]
            ],
            [
                sym("while"),
                [sym(">"), sym("rem"), 0],
                [
                    sym("let"),
                    [[sym("k"), sym("i64"), [sym("if"), [sym("<"), sym("rem"), 5552], sym("rem"), 5552]]],
                    [sym("set!"), sym("rem"), [sym("-"), sym("rem"), sym("k")]],
                    [
                        sym("while"),
                        [sym(">="), sym("k"), 16],
                        [
                            sym("let"),
                            [[sym("q"), sym("ptr"), [sym("i64->ptr"), sym("p")]]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 0]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 1]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 2]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 3]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 4]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 5]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 6]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 7]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 8]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 9]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 10]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 11]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 12]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 13]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 14]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                            [
                                sym("set!"),
                                sym("a"),
                                [sym("+"), sym("a"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("q"), 15]]]
                            ],
                            [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]]
                        ],
                        [sym("set!"), sym("p"), [sym("+"), sym("p"), 16]],
                        [sym("set!"), sym("k"), [sym("-"), sym("k"), 16]]
                    ],
                    [
                        sym("while"),
                        [sym(">"), sym("k"), 0],
                        [
                            sym("set!"),
                            sym("a"),
                            [
                                sym("+"),
                                sym("a"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p")], 0]]
                            ]
                        ],
                        [sym("set!"), sym("b"), [sym("+"), sym("b"), sym("a")]],
                        [sym("set!"), sym("p"), [sym("+"), sym("p"), 1]],
                        [sym("set!"), sym("k"), [sym("-"), sym("k"), 1]]
                    ],
                    [sym("set!"), sym("a"), [sym("urem"), sym("a"), 65521]],
                    [sym("set!"), sym("b"), [sym("urem"), sym("b"), 65521]]
                ]
            ],
            [sym("ret"), [sym("or"), [sym("shl"), sym("b"), 16], sym("a")]]
        ]
    ]

# Adler-32 dispatcher over raw bytes: AVX2 32B/iter or SSSE3 16B/iter on x86-64 SysV, NEON 16B/iter on AArch64,
# and portable 16-unrolled NMAX=5552 loop for tails and other targets.
def xa_air_rt_w1f_adler32_raw_routine():
    return [
        sym("routine"),
        "rt_adler32_raw",
        [[sym("state"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("impl"),
            [sym("wasm32"), [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]],
            [sym("windows"), [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]],
            [
                sym("aarch64"),
                [
                    sym("if"),
                    [sym("<"), sym("len"), 16],
                    [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
                ],
                [
                    sym("let"),
                    [[sym("f"), sym("i64"), [sym("call"), "rt_w1f_media_hw_flags"]]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("f"), 4], 0],
                        [
                            sym("let*"),
                            [
                                [sym("n16"), sym("i64"), [sym("and"), sym("len"), -16]],
                                [sym("st"), sym("i64"), [sym("call"), "rt_adler32_hw", sym("state"), sym("base"), sym("n16"), 1]],
                                [sym("rem"), sym("i64"), [sym("-"), sym("len"), sym("n16")]]
                            ],
                            [sym("if"), [sym("=="), sym("rem"), 0], [sym("ret"), sym("st")]],
                            [sym("tailcall"), "rt_adler32_sw", sym("st"), [sym("+"), sym("base"), sym("n16")], sym("rem")]
                        ]
                    ],
                    [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
                ]
            ],
            [
                sym("portable"),
                [
                    sym("if"),
                    [sym("<"), sym("len"), 16],
                    [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
                ],
                [
                    sym("let"),
                    [[sym("f"), sym("i64"), [sym("call"), "rt_w1f_media_hw_flags"]]],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), [sym("and"), sym("f"), 4], 0], [sym(">="), sym("len"), 32]],
                        [
                            sym("let*"),
                            [
                                [sym("n32"), sym("i64"), [sym("and"), sym("len"), -32]],
                                [sym("st"), sym("i64"), [sym("call"), "rt_adler32_hw", sym("state"), sym("base"), sym("n32"), 2]],
                                [sym("rem"), sym("i64"), [sym("-"), sym("len"), sym("n32")]]
                            ],
                            [sym("if"), [sym("=="), sym("rem"), 0], [sym("ret"), sym("st")]],
                            [sym("tailcall"), "rt_adler32_sw", sym("st"), [sym("+"), sym("base"), sym("n32")], sym("rem")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("f"), 8], 0],
                        [
                            sym("let*"),
                            [
                                [sym("n16"), sym("i64"), [sym("and"), sym("len"), -16]],
                                [sym("st"), sym("i64"), [sym("call"), "rt_adler32_hw", sym("state"), sym("base"), sym("n16"), 1]],
                                [sym("rem"), sym("i64"), [sym("-"), sym("len"), sym("n16")]]
                            ],
                            [sym("if"), [sym("=="), sym("rem"), 0], [sym("ret"), sym("st")]],
                            [sym("tailcall"), "rt_adler32_sw", sym("st"), [sym("+"), sym("base"), sym("n16")], sym("rem")]
                        ]
                    ],
                    [sym("tailcall"), "rt_adler32_sw", sym("state"), sym("base"), sym("len")]
                ]
            ]
        ]
    ]

# Pure RFC 1950 Adler-32 update builtin for str and u8-vec slices: (adler32-update adler s off len) -> i64.
# Validates canonical state (a, b in 0..65520, no stray high bits) and bounds even when len == 0.
def xa_air_rt_w1f_adler32_update_routine():
    return [
        sym("routine"),
        "rt_b_adler32_update",
        [
            [sym("adler_v"), sym("val")],
            [sym("s_v"), sym("val")],
            [sym("off_v"), sym("val")],
            [sym("len_v"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("sw"), sym("i64"), [sym("val->i64"), sym("s_v")]],
                [sym("tg"), sym("i64"), [sym("and"), sym("sw"), 7]],
                [sym("slen"), sym("i64"), 0],
                [sym("poff"), sym("i64"), 14]
            ],
            [
                sym("if"),
                [sym("=="), sym("tg"), 2],
                [
                    sym("set!"),
                    sym("slen"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("sw"), 2]], 8]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), sym("tg"), 5],
                        [
                            sym("=="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("sw"), 5]], 0], 248],
                            248
                        ]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("set!"),
                            sym("slen"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("sw"), 5]], 8]
                        ],
                        [sym("set!"), sym("poff"), 11]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_type"], [sym("ret"), [None]]]
                ]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("adler_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7], 0],
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("len_v")], 7], 0]
                ],
                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
            ],
            [
                sym("let*"),
                [
                    [sym("state"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("adler_v")], 3]],
                    [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3]],
                    [sym("blen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len_v")], 3]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u>"), sym("state"), 4294967295],
                        [sym(">="), [sym("and"), sym("state"), 65535], 65521],
                        [sym(">="), [sym("shr"), sym("state"), 16], 65521]
                    ],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_adler_state"]],
                        [sym("ret"), [None]]
                    ]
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
                [sym("if"), [sym("=="), sym("blen"), 0], [sym("ret"), sym("adler_v")]],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("blen"), 6]]]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("base"),
                            sym("i64"),
                            [sym("+"), [sym("+"), [sym("val->i64"), sym("s_v")], sym("poff")], sym("off")]
                        ],
                        [sym("res"), sym("i64"), [sym("call"), "rt_adler32_raw", sym("state"), sym("base"), sym("blen")]]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("res"), 3]]]
                ]
            ]
        ]
    ]

# Pure RFC 1950 Adler-32 combine builtin: (adler32-combine adler1 adler2 len2) -> i64.
# Requires canonical adler1/adler2 (a, b in 0..65520) and non-negative fixnum len2 (no 0xffffffff sentinel).
def xa_air_rt_w1f_adler32_combine_routine():
    return [
        sym("routine"),
        "rt_b_adler32_combine",
        [[sym("a1_v"), sym("val")], [sym("a2_v"), sym("val")], [sym("len2_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("a1_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("a2_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("len2_v")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let*"),
            [
                [sym("s1"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("a1_v")], 3]],
                [sym("s2"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("a2_v")], 3]],
                [sym("len2"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len2_v")], 3]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("u>"), sym("s1"), 4294967295],
                    [sym(">="), [sym("and"), sym("s1"), 65535], 65521],
                    [sym(">="), [sym("shr"), sym("s1"), 16], 65521],
                    [sym("u>"), sym("s2"), 4294967295],
                    [sym(">="), [sym("and"), sym("s2"), 65535], 65521],
                    [sym(">="), [sym("shr"), sym("s2"), 16], 65521]
                ],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_adler_state"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("if"),
                [sym("<"), sym("len2"), 0],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1f_bad_adler_len"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("rem"), sym("i64"), [sym("urem"), sym("len2"), 65521]],
                    [sym("a1"), sym("i64"), [sym("and"), sym("s1"), 65535]],
                    [sym("sum2"), sym("i64"), [sym("urem"), [sym("*"), sym("rem"), sym("a1")], 65521]],
                    [sym("sum1"), sym("i64"), [sym("+"), [sym("+"), sym("a1"), [sym("and"), sym("s2"), 65535]], 65520]]
                ],
                [
                    sym("set!"),
                    sym("sum2"),
                    [
                        sym("-"),
                        [
                            sym("+"),
                            [sym("+"), [sym("+"), sym("sum2"), [sym("shr"), sym("s1"), 16]], [sym("shr"), sym("s2"), 16]],
                            65521
                        ],
                        sym("rem")
                    ]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("sum1"), 131042],
                    [sym("set!"), sym("sum1"), [sym("-"), sym("sum1"), 131042]]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("sum1"), 65521],
                    [sym("set!"), sym("sum1"), [sym("-"), sym("sum1"), 65521]]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("sum2"), 131042],
                    [sym("set!"), sym("sum2"), [sym("-"), sym("sum2"), 131042]]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("sum2"), 65521],
                    [sym("set!"), sym("sum2"), [sym("-"), sym("sum2"), 65521]]
                ],
                [
                    sym("ret"),
                    [sym("fix-word"), [sym("shl"), [sym("or"), [sym("shl"), sym("sum2"), 16], sym("sum1")], 3]]
                ]
            ]
        ]
    ]

# Pure little-endian unsigned 16-bit load from a u8-vec: (u8-vec-u16-at v off) -> i64.
def xa_air_rt_w1f_u8_vec_u16_at_routine():
    return [
        sym("routine"),
        "rt_b_u8_vec_u16_at",
        [[sym("v"), sym("val")], [sym("off"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("w"), 7], 5],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 248],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
            ],
            [
                sym("let"),
                [[sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("let"),
                    [
                        [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("u>"), sym("o"), sym("n")], [sym("u>"), 2, [sym("-"), sym("n"), sym("o")]]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("fix-word"),
                            [
                                sym("shl"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("o")]], 11]
                                ],
                                3
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Pure little-endian unsigned 32-bit load from a u8-vec: (u8-vec-u32-at v off) -> i64.
def xa_air_rt_w1f_u8_vec_u32_at_routine():
    return [
        sym("routine"),
        "rt_b_u8_vec_u32_at",
        [[sym("v"), sym("val")], [sym("off"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("w"), 7], 5],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 248],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
            ],
            [
                sym("let"),
                [[sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("let"),
                    [
                        [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("u>"), sym("o"), sym("n")], [sym("u>"), 4, [sym("-"), sym("n"), sym("o")]]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("fix-word"),
                            [
                                sym("shl"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("o")]], 11]
                                ],
                                3
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Pure little-endian unsigned 56-bit load from a u8-vec: exact 4+2+1 composition so byte off+7 is never read.
def xa_air_rt_w1f_u8_vec_u56_at_routine():
    return [
        sym("routine"),
        "rt_b_u8_vec_u56_at",
        [[sym("v"), sym("val")], [sym("off"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("w"), 7], 5],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 248],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
            ],
            [
                sym("let"),
                [[sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("let"),
                    [
                        [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("u>"), sym("o"), sym("n")], [sym("u>"), 7, [sym("-"), sym("n"), sym("o")]]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("w"), sym("o")]]],
                            [sym("lo"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("p"), 11]]],
                            [sym("mid"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("p"), 15]]],
                            [sym("hi"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("p"), 17]]]
                        ],
                        [
                            sym("ret"),
                            [
                                sym("fix-word"),
                                [
                                    sym("shl"),
                                    [sym("or"), [sym("or"), sym("lo"), [sym("shl"), sym("mid"), 32]], [sym("shl"), sym("hi"), 48]],
                                    3
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Checked little-endian word store (width 2, 4, or 7) into a u8-vec; validates receiver, bounds, and fixnum val
# before any copy or write. Width 7 uses exact 4+2+1 stores so byte off+7 is never touched.
def xa_air_rt_w1f_u8_set_word_routine():
    return [
        sym("routine"),
        "rt_w1f_u8_set_word",
        [
            [sym("v"), sym("val")],
            [sym("off"), sym("val")],
            [sym("val_v"), sym("val")],
            [sym("width"), sym("i64")],
            [sym("affine"), sym("i64")]
        ],
        sym("->"),
        [sym("val")],
        [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("w"), 7], 5],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 248],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("w")]
            ],
            [
                sym("let"),
                [[sym("wo"), sym("i64"), [sym("val->i64"), sym("off")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("let"),
                    [
                        [sym("o"), sym("i64"), [sym("sar"), sym("wo"), 3]],
                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>"), sym("o"), sym("n")],
                            [sym("u>"), sym("width"), [sym("-"), sym("n"), sym("o")]]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("let"),
                        [[sym("wv"), sym("i64"), [sym("val->i64"), sym("val_v")]]],
                        [sym("if"), [sym("!="), [sym("and"), sym("wv"), 7], 0], [sym("tailcall"), "rt_w1d_err_not_num_val"]],
                        [
                            sym("let"),
                            [
                                [sym("raw"), sym("i64"), [sym("sar"), sym("wv"), 3]],
                                [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                                [sym("obj"), sym("i64"), 0]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("affine"), 0],
                                    [sym("!="), sym("sb"), 2],
                                    [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), [sym("val->i64"), sym("v")], 5]], 1]
                                ],
                                [sym("set!"), sym("obj"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                                [
                                    sym("let"),
                                    [[sym("total"), sym("i64"), [sym("and"), [sym("+"), sym("n"), 23], -8]]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("sb"), 2],
                                        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("total"), 6]]]
                                    ],
                                    [sym("set!"), sym("obj"), [sym("call"), "rt_alloc", sym("total")]],
                                    [
                                        sym("let"),
                                        [[sym("src"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]]],
                                        [
                                            sym("memcpy"),
                                            [sym("i64->ptr"), [sym("+"), sym("obj"), 8]],
                                            [sym("i64->ptr"), [sym("+"), sym("src"), 8]],
                                            [sym("-"), sym("total"), 8]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("obj")],
                                            0,
                                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("src")], 0], -5]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("+"), sym("obj"), 16], sym("o")]]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("width"), 2],
                                    [sym("store"), sym("i16"), sym("dp"), 0, [sym("trunc"), sym("i16"), sym("raw")]],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("width"), 4],
                                        [sym("store"), sym("i32"), sym("dp"), 0, [sym("trunc"), sym("i32"), sym("raw")]],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i32"), sym("dp"), 0, [sym("trunc"), sym("i32"), sym("raw")]],
                                            [sym("store"), sym("i16"), sym("dp"), 4, [sym("trunc"), sym("i16"), [sym("shr"), sym("raw"), 32]]],
                                            [sym("store"), sym("i8"), sym("dp"), 6, [sym("trunc"), sym("i8"), [sym("shr"), sym("raw"), 48]]]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("obj"), 5]]]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Shared copy-first entry for (u8-vec-set-u16 v off val).
def xa_air_rt_w1f_u8_vec_set_u16_routine():
    return [
        sym("routine"),
        "rt_b_u8_vec_set_u16",
        [[sym("v"), sym("val")], [sym("off"), sym("val")], [sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [sym("tailcall"), "rt_w1f_u8_set_word", sym("v"), sym("off"), sym("x"), 2, 0]
    ]

# Affine in-place FBIP entry for (u8-vec-set-u16 v off val).
def xa_air_rt_w1f_fbip_u8_vec_set_u16_routine():
    return [
        sym("routine"),
        "rt_fbip_u8_vec_set_u16",
        [[sym("v"), sym("val")], [sym("off"), sym("val")], [sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [sym("tailcall"), "rt_w1f_u8_set_word", sym("v"), sym("off"), sym("x"), 2, 1]
    ]

# Shared copy-first entry for (u8-vec-set-u32 v off val).
def xa_air_rt_w1f_u8_vec_set_u32_routine():
    return [
        sym("routine"),
        "rt_b_u8_vec_set_u32",
        [[sym("v"), sym("val")], [sym("off"), sym("val")], [sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [sym("tailcall"), "rt_w1f_u8_set_word", sym("v"), sym("off"), sym("x"), 4, 0]
    ]

# Affine in-place FBIP entry for (u8-vec-set-u32 v off val).
def xa_air_rt_w1f_fbip_u8_vec_set_u32_routine():
    return [
        sym("routine"),
        "rt_fbip_u8_vec_set_u32",
        [[sym("v"), sym("val")], [sym("off"), sym("val")], [sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [sym("tailcall"), "rt_w1f_u8_set_word", sym("v"), sym("off"), sym("x"), 4, 1]
    ]

# Shared copy-first entry for (u8-vec-set-u56 v off val).
def xa_air_rt_w1f_u8_vec_set_u56_routine():
    return [
        sym("routine"),
        "rt_b_u8_vec_set_u56",
        [[sym("v"), sym("val")], [sym("off"), sym("val")], [sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [sym("tailcall"), "rt_w1f_u8_set_word", sym("v"), sym("off"), sym("x"), 7, 0]
    ]

# Affine in-place FBIP entry for (u8-vec-set-u56 v off val).
def xa_air_rt_w1f_fbip_u8_vec_set_u56_routine():
    return [
        sym("routine"),
        "rt_fbip_u8_vec_set_u56",
        [[sym("v"), sym("val")], [sym("off"), sym("val")], [sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [sym("tailcall"), "rt_w1f_u8_set_word", sym("v"), sym("off"), sym("x"), 7, 1]
    ]

# Fast 128-byte-unrolled AVX2 non-overlapping byte copy for `u8-vec-copy` when `cnt >= 128` on AVX2 x86-64 hosts.
def xa_air_rt_w1f_u8_copy_avx_routine():
    return [
        sym("routine"),
        "rt_w1f_u8_copy_avx",
        [[sym("d"), sym("i64")], [sym("s"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard"), sym("noinline")],
        [
            sym("impl"),
            [
                sym("x86-64"),
                [
                    sym("let"),
                    [
                        [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("d")]],
                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("s")]],
                        [sym("rem"), sym("i64"), sym("n")]
                    ],
                    [
                        sym("while"),
                        [sym("u>="), sym("rem"), 128],
                        [
                            sym("let"),
                            [
                                [sym("v0"), [sym("vec"), sym("i32"), 8], [sym("vload"), [sym("vec"), sym("i32"), 8], sym("sp"), 0]],
                                [sym("v1"), [sym("vec"), sym("i32"), 8], [sym("vload"), [sym("vec"), sym("i32"), 8], sym("sp"), 32]],
                                [sym("v2"), [sym("vec"), sym("i32"), 8], [sym("vload"), [sym("vec"), sym("i32"), 8], sym("sp"), 64]],
                                [sym("v3"), [sym("vec"), sym("i32"), 8], [sym("vload"), [sym("vec"), sym("i32"), 8], sym("sp"), 96]]
                            ],
                            [sym("vstore"), [sym("vec"), sym("i32"), 8], sym("dp"), 0, sym("v0")],
                            [sym("vstore"), [sym("vec"), sym("i32"), 8], sym("dp"), 32, sym("v1")],
                            [sym("vstore"), [sym("vec"), sym("i32"), 8], sym("dp"), 64, sym("v2")],
                            [sym("vstore"), [sym("vec"), sym("i32"), 8], sym("dp"), 96, sym("v3")]
                        ],
                        [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 128]],
                        [sym("set!"), sym("sp"), [sym("ptr+"), sym("sp"), 128]],
                        [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 128]]
                    ],
                    [sym("vzeroupper")],
                    [sym("if"), [sym(">"), sym("rem"), 0], [sym("memcpy"), sym("dp"), sym("sp"), sym("rem")]]
                ]
            ],
            [
                sym("portable"),
                [sym("memcpy"), [sym("i64->ptr"), sym("d")], [sym("i64->ptr"), sym("s")], sym("n")]
            ]
        ]
    ]

# Checked overlap-safe memmove copy between u8-vecs: (u8-vec-copy dst dst-off src src-off count) -> u8-vec.
# Empty span or self-identity offset returns dst; affine writable dst updates in place via rt_w1d_u8_move/memcpy.
def xa_air_rt_w1f_u8_copy_routine():
    return [
        sym("routine"),
        "rt_w1f_u8_copy",
        [
            [sym("dst"), sym("val")],
            [sym("doff_v"), sym("val")],
            [sym("src"), sym("val")],
            [sym("soff_v"), sym("val")],
            [sym("cnt_v"), sym("val")],
            [sym("affine"), sym("i64")]
        ],
        sym("->"),
        [sym("val")],
        [
            sym("let"),
            [
                [sym("dw"), sym("i64"), [sym("val->i64"), sym("dst")]],
                [sym("sw"), sym("i64"), [sym("val->i64"), sym("src")]]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("dw"), 7], 5],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], -5], 248], 248],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("sw"), 7], 5],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("sw")]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sw")], -5], 248], 248],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("sw")]
            ],
            [
                sym("if"),
                [
                    sym("!="),
                    [
                        sym("and"),
                        [
                            sym("or"),
                            [sym("val->i64"), sym("doff_v")],
                            [sym("or"), [sym("val->i64"), sym("soff_v")], [sym("val->i64"), sym("cnt_v")]]
                        ],
                        7
                    ],
                    0
                ],
                [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [
                sym("let"),
                [
                    [sym("doff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("doff_v")], 3]],
                    [sym("soff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("soff_v")], 3]],
                    [sym("cnt"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3]],
                    [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], 3]],
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sw")], 3]],
                    [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u>"), sym("doff"), sym("dlen")],
                        [sym("u>"), sym("soff"), sym("slen")],
                        [sym("u>"), sym("cnt"), [sym("-"), sym("dlen"), sym("doff")]],
                        [sym("u>"), sym("cnt"), [sym("-"), sym("slen"), sym("soff")]]
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), sym("dst")]],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("dw"), sym("sw")], [sym("=="), sym("doff"), sym("soff")]],
                    [sym("ret"), sym("dst")]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("affine"), 0],
                        [sym("!="), sym("sb"), 2],
                        [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), [sym("val->i64"), sym("dst")], 5]], 1]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("dp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("dst")], 11], sym("doff")]],
                            [sym("sp"), sym("i64"), [sym("+"), [sym("+"), [sym("val->i64"), sym("src")], 11], sym("soff")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("val->i64"), sym("dst")], [sym("val->i64"), sym("src")]],
                            [sym("call-void"), "rt_w1d_u8_move", sym("dp"), sym("sp"), sym("cnt")],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("u>="), sym("cnt"), 128],
                                    [
                                        sym("!="),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                        0
                                    ]
                                ],
                                [sym("call-void"), "rt_w1f_u8_copy_avx", sym("dp"), sym("sp"), sym("cnt")],
                                [sym("memcpy"), [sym("i64->ptr"), sym("dp")], [sym("i64->ptr"), sym("sp")], sym("cnt")]
                            ]
                        ],
                        [sym("ret"), sym("dst")]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("total"), sym("i64"), [sym("and"), [sym("+"), sym("dlen"), 23], -8]]],
                    [
                        sym("if"),
                        [sym("=="), sym("sb"), 2],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("+"), [sym("shr"), sym("total"), 6], [sym("shr"), sym("cnt"), 6]]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("obj"), sym("i64"), [sym("call"), "rt_alloc", sym("total")]],
                            [sym("dsrc"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dst")], 5]]
                        ],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), sym("obj"), 8]],
                            [sym("i64->ptr"), [sym("+"), sym("dsrc"), 8]],
                            [sym("-"), sym("total"), 8]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("obj")],
                            0,
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dsrc")], 0], -5]
                        ],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), [sym("+"), sym("obj"), 16], sym("doff")]],
                            [sym("i64->ptr"), [sym("+"), [sym("+"), [sym("val->i64"), sym("src")], 11], sym("soff")]],
                            sym("cnt")
                        ],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("obj"), 5]]]
                    ]
                ]
            ]
        ]
    ]

# Shared copy-first entry for (u8-vec-copy dst dst-off src src-off count).
def xa_air_rt_w1f_u8_vec_copy_routine():
    return [
        sym("routine"),
        "rt_b_u8_vec_copy",
        [
            [sym("dst"), sym("val")],
            [sym("doff"), sym("val")],
            [sym("src"), sym("val")],
            [sym("soff"), sym("val")],
            [sym("cnt"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [sym("tailcall"), "rt_w1f_u8_copy", sym("dst"), sym("doff"), sym("src"), sym("soff"), sym("cnt"), 0]
    ]

# Affine in-place FBIP entry for (u8-vec-copy dst dst-off src src-off count).
def xa_air_rt_w1f_fbip_u8_vec_copy_routine():
    return [
        sym("routine"),
        "rt_fbip_u8_vec_copy",
        [
            [sym("dst"), sym("val")],
            [sym("doff"), sym("val")],
            [sym("src"), sym("val")],
            [sym("soff"), sym("val")],
            [sym("cnt"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [sym("tailcall"), "rt_w1f_u8_copy", sym("dst"), sym("doff"), sym("src"), sym("soff"), sym("cnt"), 1]
    ]

# Checked byte-span fill on a u8-vec: (u8-vec-fill dst off count byte) -> u8-vec.
# Validates receiver, bounds, and fixnum byte before empty-span return, copy, or memset.
def xa_air_rt_w1f_u8_fill_routine():
    return [
        sym("routine"),
        "rt_w1f_u8_fill",
        [
            [sym("dst"), sym("val")],
            [sym("off_v"), sym("val")],
            [sym("cnt_v"), sym("val")],
            [sym("byte_v"), sym("val")],
            [sym("affine"), sym("i64")]
        ],
        sym("->"),
        [sym("val")],
        [
            sym("let"),
            [[sym("dw"), sym("i64"), [sym("val->i64"), sym("dst")]]],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("dw"), 7], 5],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], -5], 248], 248],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("dw")]
            ],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("and"), [sym("or"), [sym("val->i64"), sym("off_v")], [sym("val->i64"), sym("cnt_v")]], 7],
                    0
                ],
                [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [
                sym("let"),
                [
                    [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3]],
                    [sym("cnt"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3]],
                    [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dw")], 3]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u>"), sym("off"), sym("dlen")],
                        [sym("u>"), sym("cnt"), [sym("-"), sym("dlen"), sym("off")]]
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("byte_v")], 7], 0],
                    [sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), sym("dst")]],
                [
                    sym("let"),
                    [
                        [sym("bv"), sym("i8"), [sym("trunc"), sym("i8"), [sym("sar"), [sym("val->i64"), sym("byte_v")], 3]]],
                        [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
                        [sym("obj"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("affine"), 0],
                            [sym("!="), sym("sb"), 2],
                            [sym("=="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), [sym("val->i64"), sym("dst")], 5]], 1]
                        ],
                        [sym("set!"), sym("obj"), [sym("-"), [sym("val->i64"), sym("dst")], 5]],
                        [
                            sym("let"),
                            [[sym("total"), sym("i64"), [sym("and"), [sym("+"), sym("dlen"), 23], -8]]],
                            [
                                sym("if"),
                                [sym("=="), sym("sb"), 2],
                                [
                                    sym("call-void"),
                                    "rt_w1d_sb_charge",
                                    [sym("+"), 1, [sym("+"), [sym("shr"), sym("total"), 6], [sym("shr"), sym("cnt"), 6]]]
                                ]
                            ],
                            [sym("set!"), sym("obj"), [sym("call"), "rt_alloc", sym("total")]],
                            [
                                sym("let"),
                                [[sym("dsrc"), sym("i64"), [sym("-"), [sym("val->i64"), sym("dst")], 5]]],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), sym("obj"), 8]],
                                    [sym("i64->ptr"), [sym("+"), sym("dsrc"), 8]],
                                    [sym("-"), sym("total"), 8]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), sym("obj")],
                                    0,
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dsrc")], 0], -5]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("memset"),
                        [sym("i64->ptr"), [sym("+"), [sym("+"), sym("obj"), 16], sym("off")]],
                        sym("bv"),
                        sym("cnt")
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("obj"), 5]]]
                ]
            ]
        ]
    ]

# Shared copy-first entry for (u8-vec-fill dst off count byte).
def xa_air_rt_w1f_u8_vec_fill_routine():
    return [
        sym("routine"),
        "rt_b_u8_vec_fill",
        [
            [sym("dst"), sym("val")],
            [sym("off"), sym("val")],
            [sym("cnt"), sym("val")],
            [sym("b"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [sym("tailcall"), "rt_w1f_u8_fill", sym("dst"), sym("off"), sym("cnt"), sym("b"), 0]
    ]

# Affine in-place FBIP entry for (u8-vec-fill dst off count byte).
def xa_air_rt_w1f_fbip_u8_vec_fill_routine():
    return [
        sym("routine"),
        "rt_fbip_u8_vec_fill",
        [
            [sym("dst"), sym("val")],
            [sym("off"), sym("val")],
            [sym("cnt"), sym("val")],
            [sym("b"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [sym("tailcall"), "rt_w1f_u8_fill", sym("dst"), sym("off"), sym("cnt"), sym("b"), 1]
    ]

# Checked byte-range equality between two u8-vecs: (u8-vec-eq-range a a-off b b-off count) -> bool.
# Validates both u8-vec receivers and unsigned bounds, charges Tier-1 sandbox fuel, and tailcalls the SIMD comparator.
def xa_air_rt_w1f_u8_vec_eq_range_routine():
    return [
        sym("routine"),
        "rt_b_u8_vec_eq_range",
        [
            [sym("a"), sym("val")],
            [sym("aoff_v"), sym("val")],
            [sym("b"), sym("val")],
            [sym("boff_v"), sym("val")],
            [sym("cnt_v"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [
            sym("let"),
            [
                [sym("aw"), sym("i64"), [sym("val->i64"), sym("a")]],
                [sym("bw"), sym("i64"), [sym("val->i64"), sym("b")]]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("aw"), 7], 5],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("aw")]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("aw")], -5], 248], 248],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("aw")]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("bw"), 7], 5],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("bw")]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bw")], -5], 248], 248],
                [sym("tailcall"), "rt_w1d_err_not_u8v_val", sym("bw")]
            ],
            [
                sym("if"),
                [
                    sym("!="),
                    [
                        sym("and"),
                        [
                            sym("or"),
                            [sym("val->i64"), sym("aoff_v")],
                            [sym("or"), [sym("val->i64"), sym("boff_v")], [sym("val->i64"), sym("cnt_v")]]
                        ],
                        7
                    ],
                    0
                ],
                [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [
                sym("let"),
                [
                    [sym("aoff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("aoff_v")], 3]],
                    [sym("boff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("boff_v")], 3]],
                    [sym("cnt"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3]],
                    [sym("alen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("aw")], 3]],
                    [sym("blen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bw")], 3]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u>"), sym("aoff"), sym("alen")],
                        [sym("u>"), sym("boff"), sym("blen")],
                        [sym("u>"), sym("cnt"), [sym("-"), sym("alen"), sym("aoff")]],
                        [sym("u>"), sym("cnt"), [sym("-"), sym("blen"), sym("boff")]]
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("cnt"), 6]]]
                ],
                [sym("if"), [sym("=="), sym("cnt"), 0], [sym("ret"), [sym("true")]]],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("aw"), sym("bw")], [sym("=="), sym("aoff"), sym("boff")]],
                    [sym("ret"), [sym("true")]]
                ],
                [
                    sym("tailcall"),
                    "rt_w1d_eq_bytes_val",
                    [sym("+"), [sym("+"), sym("aw"), 11], sym("aoff")],
                    sym("cnt"),
                    [sym("+"), [sym("+"), sym("bw"), 11], sym("boff")],
                    sym("cnt")
                ]
            ]
        ]
    ]

# Assembles all fd I/O, CRC32C, IEEE CRC-32, Adler-32, and u8-vec word/copy/fill routines into one flat list.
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
        xa_air_rt_w1f_crc32c_str_routine(),
        xa_air_rt_w1f_media_hw_probe_routine(),
        xa_air_rt_w1f_crc32_ieee_hw_routine(),
        xa_air_rt_w1f_adler32_hw_routine(),
        xa_air_rt_w1f_media_hw_flags_routine(),
        xa_air_rt_w1f_crc32_ieee_sw_routine(),
        xa_air_rt_w1f_crc32_ieee_raw_routine(),
        xa_air_rt_w1f_crc32_ieee_u8_vec_routine(),
        xa_air_rt_w1f_crc32_ieee_str_routine(),
        xa_air_rt_w1f_adler32_sw_routine(),
        xa_air_rt_w1f_adler32_raw_routine(),
        xa_air_rt_w1f_adler32_update_routine(),
        xa_air_rt_w1f_adler32_combine_routine(),
        xa_air_rt_w1f_u8_vec_u16_at_routine(),
        xa_air_rt_w1f_u8_vec_u32_at_routine(),
        xa_air_rt_w1f_u8_vec_u56_at_routine(),
        xa_air_rt_w1f_u8_set_word_routine(),
        xa_air_rt_w1f_u8_vec_set_u16_routine(),
        xa_air_rt_w1f_fbip_u8_vec_set_u16_routine(),
        xa_air_rt_w1f_u8_vec_set_u32_routine(),
        xa_air_rt_w1f_fbip_u8_vec_set_u32_routine(),
        xa_air_rt_w1f_u8_vec_set_u56_routine(),
        xa_air_rt_w1f_fbip_u8_vec_set_u56_routine(),
        xa_air_rt_w1f_u8_copy_avx_routine(),
        xa_air_rt_w1f_u8_copy_routine(),
        xa_air_rt_w1f_u8_vec_copy_routine(),
        xa_air_rt_w1f_fbip_u8_vec_copy_routine(),
        xa_air_rt_w1f_u8_fill_routine(),
        xa_air_rt_w1f_u8_vec_fill_routine(),
        xa_air_rt_w1f_fbip_u8_vec_fill_routine(),
        xa_air_rt_w1f_u8_vec_eq_range_routine()
    ]

