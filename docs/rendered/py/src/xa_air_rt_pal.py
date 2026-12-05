# [Alien pure view (python) | 12 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None

# Return the canonical PAL open-flag bit for the named flag (for cross-target translation).
def xa_pal_open_flag_bit(name):
    if al_equal(name, "rdonly"):
        return 0
    elif al_equal(name, "wronly"):
        return 1
    elif al_equal(name, "rdwr"):
        return 2
    elif al_equal(name, "creat"):
        return 4
    elif al_equal(name, "trunc"):
        return 8
    elif al_equal(name, "append"):
        return 16
    elif al_equal(name, "nonblock"):
        return 32
    elif al_equal(name, "cloexec"):
        return 64
    elif al_equal(name, "nofollow"):
        return 128
    elif al_equal(name, "directory"):
        return 256
    else:
        return -1

# Build a list of n zero bytes tail-recursively for static zero-initialized AIR data buffers.
def xa_air_rt_pal_zeros(n, acc):
    if (n <= 0):
        return acc
    else:
        return xa_air_rt_pal_zeros((n - 1), cons(0, acc))

# Tail-recursively flatten a list of routine lists into one list in declaration order.
def xa_air_rt_pal_concat_rev(groups, acc):
    if (groups is None):
        return acc
    else:
        return xa_air_rt_pal_concat_rev(tail(groups), xa_rev_prepend(head(groups), acc))

# Flatten PAL routine groups preserving declaration order.
def xa_air_rt_pal_concat(groups):
    return reverse(xa_air_rt_pal_concat_rev(groups, None))

# Return static AIR data declarations for tracked perm slabs, --lib lifecycle state, Darwin futex table, and FFI errors.
def xa_air_rt_pal_data():
    return [
        [sym("data"), "rt_perm_chunk_head", "raw", 0],
        [sym("data"), "rt_lib_lifecycle_lock", "raw", 0],
        [sym("data"), "rt_lib_init_state", "raw", 0],
        [sym("data"), "rt_lib_tc_count", "raw", 0],
        [sym("data"), "rt_lib_tc_key", "raw", 0],
        [sym("data"), "rt_has_fsgsbase", "raw", 0],
        [sym("data"), "rt_lib_init_errbuf", "bytes", xa_air_rt_pal_zeros(256, None)],
        [sym("data"), "rt_pal_futex_table", "bytes", xa_air_rt_pal_zeros(8192, None)],
        [sym("data"), "rt_d_sym_t", "string", "t"],
        [sym("data"), "rt_d_ffi_generic_err", "string", "Alien runtime error"],
        [sym("data"), "rt_d_ffi_null_ptr", "string", "FFI: null pointer\n"],
        [sym("data"), "rt_d_ffi_int_ovf", "string", "FFI: integer out of range\n"],
        [sym("data"), "rt_d_ffi_cstr_nul", "string", "FFI: string contains interior NUL byte\n"],
        [sym("data"), "rt_d_ffi_cstr_term", "string", "FFI: unterminated C string\n"],
        [sym("data"), "rt_d_ffi_oob", "string", "FFI: length or capacity out of bounds\n"],
        [sym("data"), "rt_d_ffi_ptr_ovf", "string", "FFI: pointer arithmetic overflow\n"],
        [sym("data"), "rt_d_lib_init_fail", "string", "alien_lib_init: initialization failed"],
        [sym("data"), "rt_d_lib_attach_fail", "string", "alien_lib: thread TC attach failed"],
        [sym("data"), "rt_d_lib_shutdown_msg", "string", "alien_lib: library has been shut down"]
    ]

# Return PAL flag translation, 4-class error normalization, and memory management routines.
def xa_air_rt_pal_core_routines():
    return [
        [
            sym("routine"),
            "rt_pal_init_fsgsbase",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("x86-64-linux"),
                    [
                        sym("let"),
                        [[sym("hw2"), sym("i64"), [sym("call-ext-raw"), "getauxval", 0, 26]]],
                        [
                            sym("store-rel"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("sym-addr"), "rt_has_fsgsbase"]],
                            0,
                            [sym("if"), [sym("!="), [sym("and"), sym("hw2"), 2], 0], 1, 0]
                        ],
                        [sym("ret")]
                    ]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_map_open_flags",
            [[sym("pal_flags"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("out"), sym("i64"), [sym("and"), sym("pal_flags"), 3]]],
                [
                    sym("impl"),
                    [
                        sym("apple"),
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 4], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 512]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 8], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 1024]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 16], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 8]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 32], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 4]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 64], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 16777216]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 128], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 256]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 256], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 1048576]]
                        ]
                    ],
                    [
                        sym("aarch64-linux"),
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 4], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 64]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 8], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 512]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 16], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 1024]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 32], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 2048]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 64], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 524288]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 128], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 32768]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 256], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 16384]]
                        ]
                    ],
                    [
                        sym("portable"),
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 4], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 64]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 8], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 512]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 16], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 1024]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 32], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 2048]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 64], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 524288]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 128], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 131072]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("pal_flags"), 256], 0],
                            [sym("set!"), sym("out"), [sym("or"), sym("out"), 65536]]
                        ]
                    ]
                ],
                [sym("ret"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_map_os_errno",
            [[sym("e"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [sym("if"), [sym("=="), sym("e"), 35], [sym("ret"), 11]],
                    [sym("if"), [sym("=="), sym("e"), 63], [sym("ret"), 36]],
                    [sym("if"), [sym("=="), sym("e"), 78], [sym("ret"), 38]],
                    [sym("if"), [sym("=="), sym("e"), 54], [sym("ret"), 104]],
                    [sym("if"), [sym("=="), sym("e"), 60], [sym("ret"), 110]],
                    [sym("if"), [sym("=="), sym("e"), 61], [sym("ret"), 111]],
                    [sym("if"), [sym("=="), sym("e"), 36], [sym("ret"), 115]],
                    [sym("ret"), [sym("if"), [sym("<="), sym("e"), 0], 22, sym("e")]]
                ],
                [sym("portable"), [sym("ret"), [sym("if"), [sym("<="), sym("e"), 0], 22, sym("e")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_neg_errno",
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
                        [[sym("ep"), sym("i64"), [sym("call-ext-raw"), "__error", 0]]],
                        [sym("if"), [sym("=="), sym("ep"), 0], [sym("ret"), -22]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("e"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ep")], 0]]
                                ]
                            ],
                            [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
                        ]
                    ]
                ],
                [sym("portable"), [sym("ret"), -22]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("ep"), sym("i64"), [sym("call-ext-raw"), "__error", 0]]],
                        [sym("if"), [sym("=="), sym("ep"), 0], [sym("ret"), -22]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("e"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("ep")], 0]]
                                ]
                            ],
                            [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("e")]]]
                        ]
                    ]
                ],
                [sym("portable"), [sym("ret"), -22]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("m"), sym("i64"), [sym("call-ext-raw"), "mmap", 0, 0, sym("sz"), 3, 4098, -1, 0]]],
                        [sym("if"), [sym("=="), sym("m"), -1], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), sym("m")]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("sz"), 3, 34, -1, 0]]],
                        [sym("ret"), sym("m")]
                    ]
                ]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("m"), sym("i64"), [sym("call-ext-raw"), "mmap", 0, 0, sym("sz"), 3, 4098, -1, 0]]],
                        [sym("if"), [sym("=="), sym("m"), -1], [sym("tailcall"), "rt_pal_neg_errno_raw"]],
                        [sym("ret"), sym("m")]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("sz"), 3, 34, -1, 0]]],
                        [sym("ret"), sym("m")]
                    ]
                ]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "munmap", 0, sym("addr"), sym("sz")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("munmap"), sym("addr"), sym("sz")]]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "munmap", 0, sym("addr"), sym("sz")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno_raw"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("munmap"), sym("addr"), sym("sz")]]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "mprotect", 0, sym("addr"), sym("sz"), sym("prot")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("mprotect"), sym("addr"), sym("sz"), sym("prot")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_mmap_file_ro",
            [[sym("fd"), sym("i64")], [sym("sz"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("m"), sym("i64"), [sym("call-ext-raw"), "mmap", 0, 0, sym("sz"), 1, 2, sym("fd"), 0]]],
                        [sym("if"), [sym("=="), sym("m"), -1], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), sym("m")]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("mmap"), 0, sym("sz"), 1, 2, sym("fd"), 0]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_jit_wx",
            [[sym("write_p"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("darwin"),
                    [
                        sym("let"),
                        [[sym("prot_on"), sym("i64"), [sym("if"), [sym("!="), sym("write_p"), 0], 0, 1]]],
                        [sym("call-ext-raw-void"), "pthread_jit_write_protect_np", 0, sym("prot_on")]
                    ]
                ],
                [sym("ios"), [sym("ret")]],
                [sym("portable"), [sym("ret")]]
            ]
        ]
    ]

# Return PAL file, filesystem, time, RNG, and process routines.
def xa_air_rt_pal_fs_routines():
    return [
        [
            sym("routine"),
            "rt_pal_open",
            [[sym("path"), sym("i64")], [sym("pal_flags"), sym("i64")], [sym("mode"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("os_fl"), sym("i64"), [sym("call"), "rt_pal_map_open_flags", sym("pal_flags")]]],
                [
                    sym("impl"),
                    [
                        sym("apple"),
                        [
                            sym("let"),
                            [[sym("fd"), sym("i64"), [sym("call-ext-raw"), "open", 2, sym("path"), sym("os_fl"), sym("mode")]]],
                            [sym("if"), [sym("<"), sym("fd"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                            [sym("ret"), sym("fd")]
                        ]
                    ],
                    [
                        sym("portable"),
                        [sym("ret"), [sym("sys"), sym("openat"), -100, sym("path"), sym("os_fl"), sym("mode")]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "close", 0, sym("fd")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("close"), sym("fd")]]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "read", 0, sym("fd"), sym("buf"), sym("n")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), sym("rc")]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("read"), sym("fd"), sym("buf"), sym("n")]]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "write", 0, sym("fd"), sym("buf"), sym("n")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), sym("rc")]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("write"), sym("fd"), sym("buf"), sym("n")]]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let*"),
                        [
                            [sym("sb_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 160]]],
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("!="), sym("nofollow"), 0],
                                    [sym("call-ext-raw"), "lstat", 0, sym("path"), sym("sb_i")],
                                    [sym("call-ext-raw"), "stat", 0, sym("path"), sym("sb_i")]
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [
                            sym("let"),
                            [
                                [sym("sbp"), sym("ptr"), [sym("i64->ptr"), sym("sb_i")]],
                                [sym("out"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                0,
                                [sym("zext"), sym("i32"), [sym("load"), sym("i16"), sym("sbp"), 4]]
                            ],
                            [sym("store"), sym("i32"), sym("out"), 4, [sym("trunc"), sym("i32"), 0]],
                            [sym("store"), sym("i64"), sym("out"), 8, [sym("load"), sym("i64"), sym("sbp"), 96]],
                            [sym("store"), sym("i64"), sym("out"), 16, [sym("load"), sym("i64"), sym("sbp"), 48]],
                            [sym("store"), sym("i64"), sym("out"), 24, [sym("load"), sym("i64"), sym("sbp"), 56]],
                            [sym("ret"), 0]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let*"),
                        [
                            [sym("tmp"), sym("ptr"), [sym("alloca"), 48]],
                            [sym("rc"), sym("i64"), [sym("call"), "rt_w1s_stat_path", sym("path"), sym("nofollow"), sym("tmp")]]
                        ],
                        [sym("if"), [sym("!="), sym("rc"), 0], [sym("ret"), sym("rc")]],
                        [
                            sym("let"),
                            [[sym("out"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]]],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                0,
                                [sym("trunc"), sym("i32"), [sym("load"), sym("i64"), sym("tmp"), 0]]
                            ],
                            [sym("store"), sym("i32"), sym("out"), 4, [sym("trunc"), sym("i32"), 0]],
                            [sym("store"), sym("i64"), sym("out"), 8, [sym("load"), sym("i64"), sym("tmp"), 8]],
                            [sym("store"), sym("i64"), sym("out"), 16, [sym("load"), sym("i64"), sym("tmp"), 16]],
                            [sym("store"), sym("i64"), sym("out"), 24, 0],
                            [sym("ret"), 0]
                        ]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let*"),
                        [
                            [sym("sb_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 160]]],
                            [sym("rc"), sym("i64"), [sym("call-ext-raw"), "fstat", 0, sym("fd"), sym("sb_i")]]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [
                            sym("let"),
                            [
                                [sym("sbp"), sym("ptr"), [sym("i64->ptr"), sym("sb_i")]],
                                [sym("out"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]]
                            ],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                0,
                                [sym("zext"), sym("i32"), [sym("load"), sym("i16"), sym("sbp"), 4]]
                            ],
                            [sym("store"), sym("i32"), sym("out"), 4, [sym("trunc"), sym("i32"), 0]],
                            [sym("store"), sym("i64"), sym("out"), 8, [sym("load"), sym("i64"), sym("sbp"), 96]],
                            [sym("store"), sym("i64"), sym("out"), 16, [sym("load"), sym("i64"), sym("sbp"), 48]],
                            [sym("store"), sym("i64"), sym("out"), 24, [sym("load"), sym("i64"), sym("sbp"), 56]],
                            [sym("ret"), 0]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let*"),
                        [
                            [sym("tmp"), sym("ptr"), [sym("alloca"), 48]],
                            [sym("rc"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("tmp")]]
                        ],
                        [sym("if"), [sym("!="), sym("rc"), 0], [sym("ret"), sym("rc")]],
                        [
                            sym("let"),
                            [[sym("out"), sym("ptr"), [sym("i64->ptr"), sym("out_i")]]],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("out"),
                                0,
                                [sym("trunc"), sym("i32"), [sym("load"), sym("i64"), sym("tmp"), 0]]
                            ],
                            [sym("store"), sym("i32"), sym("out"), 4, [sym("trunc"), sym("i32"), 0]],
                            [sym("store"), sym("i64"), sym("out"), 8, [sym("load"), sym("i64"), sym("tmp"), 8]],
                            [sym("store"), sym("i64"), sym("out"), 16, [sym("load"), sym("i64"), sym("tmp"), 16]],
                            [sym("store"), sym("i64"), sym("out"), 24, 0],
                            [sym("ret"), 0]
                        ]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "mkdir", 0, sym("path"), sym("mode")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("mkdirat"), -100, sym("path"), sym("mode")]]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "unlink", 0, sym("path")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("unlinkat"), -100, sym("path"), 0]]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "rename", 0, sym("src"), sym("dst")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("renameat"), -100, sym("src"), -100, sym("dst")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_readlink",
            [[sym("path"), sym("i64")], [sym("buf"), sym("i64")], [sym("buflen"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [sym("call-ext-raw"), "readlink", 0, sym("path"), sym("buf"), sym("buflen")]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), sym("rc")]
                    ]
                ],
                [
                    sym("portable"),
                    [sym("ret"), [sym("sys"), sym("readlinkat"), -100, sym("path"), sym("buf"), sym("buflen")]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("p"), sym("i64"), [sym("call-ext-raw"), "getcwd", 0, sym("buf"), sym("buflen")]]],
                        [sym("if"), [sym("=="), sym("p"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [
                                    sym("and"),
                                    [sym("<"), sym("n"), sym("buflen")],
                                    [
                                        sym("!="),
                                        [
                                            sym("zext"),
                                            sym("i64"),
                                            [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("buf"), sym("n")]], 0]
                                        ],
                                        0
                                    ]
                                ],
                                [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                            ],
                            [sym("ret"), [sym("+"), sym("n"), 1]]
                        ]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("getcwd"), sym("buf"), sym("buflen")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_chmod",
            [[sym("path"), sym("i64")], [sym("mode"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "chmod", 0, sym("path"), sym("mode")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("fchmodat"), -100, sym("path"), sym("mode"), 0]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_fcntl_nonblock",
            [[sym("fd"), sym("i64")], [sym("on"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("fl"), sym("i64"), [sym("call-ext-raw"), "fcntl", 2, sym("fd"), 3]]],
                        [sym("if"), [sym("<"), sym("fl"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("nfl"),
                                    sym("i64"),
                                    [sym("if"), [sym("!="), sym("on"), 0], [sym("or"), sym("fl"), 4], [sym("and"), sym("fl"), -5]]
                                ],
                                [sym("rc"), sym("i64"), [sym("call-ext-raw"), "fcntl", 2, sym("fd"), 4, sym("nfl")]]
                            ],
                            [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                            [sym("ret"), 0]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("fl"), sym("i64"), [sym("sys"), sym("fcntl"), sym("fd"), 3, 0]]],
                        [sym("if"), [sym("<"), sym("fl"), 0], [sym("ret"), sym("fl")]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("nfl"),
                                    sym("i64"),
                                    [sym("if"), [sym("!="), sym("on"), 0], [sym("or"), sym("fl"), 2048], [sym("and"), sym("fl"), -2049]]
                                ]
                            ],
                            [sym("ret"), [sym("sys"), sym("fcntl"), sym("fd"), 4, sym("nfl")]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_fcntl_cloexec",
            [[sym("fd"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "fcntl", 2, sym("fd"), 2, 1]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("fcntl"), sym("fd"), 2, 1]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_clock_ns",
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
                            [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                            [sym("rc"), sym("i64"), [sym("call-ext-raw"), "clock_gettime", 0, 6, sym("ts_i")]]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [[sym("ts"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]],
                            [
                                sym("ret"),
                                [
                                    sym("+"),
                                    [sym("*"), [sym("load"), sym("i64"), sym("ts"), 0], 1000000000],
                                    [sym("load"), sym("i64"), sym("ts"), 8]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let*"),
                        [
                            [sym("ts"), sym("ptr"), [sym("alloca"), 16]],
                            [sym("_rc"), sym("i64"), [sym("sys"), sym("clock_gettime"), 1, [sym("ptr->i64"), sym("ts")]]]
                        ],
                        [
                            sym("ret"),
                            [
                                sym("+"),
                                [sym("*"), [sym("load"), sym("i64"), sym("ts"), 0], 1000000000],
                                [sym("load"), sym("i64"), sym("ts"), 8]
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
            [sym("if"), [sym("<="), sym("ns"), 0], [sym("ret"), 0]],
            [
                sym("let*"),
                [
                    [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                    [sym("ts"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]
                ],
                [sym("store"), sym("i64"), sym("ts"), 0, [sym("sdiv"), sym("ns"), 1000000000]],
                [sym("store"), sym("i64"), sym("ts"), 8, [sym("srem"), sym("ns"), 1000000000]],
                [
                    sym("impl"),
                    [
                        sym("apple"),
                        [
                            sym("let"),
                            [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "nanosleep", 0, sym("ts_i"), 0]]],
                            [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                            [sym("ret"), 0]
                        ]
                    ],
                    [sym("portable"), [sym("ret"), [sym("sys"), sym("nanosleep"), sym("ts_i"), 0]]]
                ]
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
                sym("impl"),
                [
                    sym("apple"),
                    [sym("call-ext-raw-void"), "arc4random_buf", 0, sym("buf"), sym("n")],
                    [sym("ret"), sym("n")]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("getrandom"), sym("buf"), sym("n"), 0]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_exit",
            [[sym("code"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("apple"), [sym("call-ext-raw-void"), "_exit", 0, sym("code")]],
                [sym("portable"), [sym("sys-void"), sym("exit_group"), sym("code")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_pipe",
            [[sym("fds_ptr"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "pipe", 0, sym("fds_ptr")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rfd"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("fds_ptr")], 0]]
                                ],
                                [
                                    sym("wfd"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("fds_ptr")], 4]]
                                ]
                            ],
                            [sym("call-void"), "rt_pal_fcntl_cloexec", sym("rfd")],
                            [sym("call-void"), "rt_pal_fcntl_cloexec", sym("wfd")],
                            [sym("ret"), 0]
                        ]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("pipe2"), sym("fds_ptr"), 524288]]]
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
                sym("impl"),
                [
                    sym("darwin"),
                    [
                        sym("let"),
                        [[sym("sz_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]],
                        [
                            sym("store"),
                            sym("i32"),
                            [sym("i64->ptr"), sym("sz_i")],
                            0,
                            [sym("trunc"), sym("i32"), sym("buflen")]
                        ],
                        [
                            sym("let"),
                            [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "_NSGetExecutablePath", 0, sym("buf"), sym("sz_i")]]],
                            [sym("if"), [sym("!="), sym("rc"), 0], [sym("ret"), -34]],
                            [
                                sym("let"),
                                [[sym("n"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [
                                        sym("and"),
                                        [sym("<"), sym("n"), sym("buflen")],
                                        [
                                            sym("!="),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("buf"), sym("n")]], 0]
                                            ],
                                            0
                                        ]
                                    ],
                                    [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                                ],
                                [sym("ret"), sym("n")]
                            ]
                        ]
                    ]
                ],
                [sym("ios"), [sym("ret"), -38]],
                [sym("portable"), [sym("ret"), -38]]
            ]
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
            [
                sym("impl"),
                [
                    sym("darwin"),
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("call-ext-raw"),
                                    "posix_spawn",
                                    0,
                                    sym("pid_out"),
                                    sym("path"),
                                    sym("file_actions"),
                                    sym("attrp"),
                                    sym("argv"),
                                    sym("envp")
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("rc"), 0],
                            [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc")]]]
                        ],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("ios"), [sym("ret"), -38]],
                [sym("portable"), [sym("ret"), -38]]
            ]
        ]
    ]

# Return PAL threading, stack bounds, Darwin 64-bucket futex parking table, and socket routines.
def xa_air_rt_pal_sync_net_routines():
    return [
        [
            sym("routine"),
            "rt_pal_thread_spawn",
            [[sym("fn_ptr"), sym("i64")], [sym("arg"), sym("i64")], [sym("out_tid"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [sym("call-ext-raw"), "pthread_create", 0, sym("out_tid"), 0, sym("fn_ptr"), sym("arg")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("rc"), 0],
                            [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc")]]]
                        ],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [sym("call"), "rt_clone_thread", sym("fn_ptr"), sym("arg"), sym("out_tid"), 0]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), sym("rc")]],
                        [sym("ret"), 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_tid",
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
                            [sym("tid_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                            [sym("_rc"), sym("i64"), [sym("call-ext-raw"), "pthread_threadid_np", 0, 0, sym("tid_i")]]
                        ],
                        [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tid_i")], 0]]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("gettid")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_stack_limit",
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
                            [sym("self"), sym("i64"), [sym("call-ext-raw"), "pthread_self", 0]],
                            [sym("top"), sym("i64"), [sym("call-ext-raw"), "pthread_get_stackaddr_np", 0, sym("self")]],
                            [sym("sz"), sym("i64"), [sym("call-ext-raw"), "pthread_get_stacksize_np", 0, sym("self")]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("u>"), sym("top"), sym("sz")], [sym("u>"), sym("sz"), 131072]],
                            [sym("ret"), [sym("+"), [sym("-"), sym("top"), sym("sz")], 65536]]
                        ],
                        [sym("ret"), [sym("-"), [sym("fp-get")], 524288]]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [
                                sym("lim"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_main_stk_limit"]], 0]
                            ]
                        ],
                        [sym("if"), [sym("!="), sym("lim"), 0], [sym("ret"), sym("lim")]],
                        [sym("ret"), [sym("-"), [sym("fp-get")], 6291456]]
                    ]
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
                sym("impl"),
                [
                    sym("static"),
                    [
                        sym("let"),
                        [
                            [
                                sym("lim"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_main_stk_limit"]], 0]
                            ]
                        ],
                        [sym("if"), [sym("!="), sym("lim"), 0], [sym("ret"), sym("lim")]],
                        [sym("ret"), [sym("-"), [sym("fp-get")], 524288]]
                    ]
                ],
                [
                    sym("apple"),
                    [
                        sym("let*"),
                        [
                            [sym("self"), sym("i64"), [sym("call-ext-raw"), "pthread_self", 0]],
                            [sym("top"), sym("i64"), [sym("call-ext-raw"), "pthread_get_stackaddr_np", 0, sym("self")]],
                            [sym("sz"), sym("i64"), [sym("call-ext-raw"), "pthread_get_stacksize_np", 0, sym("self")]]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("u>"), sym("top"), sym("sz")], [sym("u>"), sym("sz"), 131072]],
                            [sym("ret"), [sym("+"), [sym("-"), sym("top"), sym("sz")], 65536]]
                        ],
                        [sym("ret"), [sym("-"), [sym("fp-get")], 524288]]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let*"),
                        [
                            [sym("attr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 64]]],
                            [sym("addr_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                            [sym("sz_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]],
                            [sym("self"), sym("i64"), [sym("call-ext-raw"), "pthread_self", 0]],
                            [sym("rc1"), sym("i64"), [sym("call-ext-raw"), "pthread_getattr_np", 0, sym("self"), sym("attr_i")]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("rc1"), 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("rc2"),
                                        sym("i64"),
                                        [sym("call-ext-raw"), "pthread_attr_getstack", 0, sym("attr_i"), sym("addr_i"), sym("sz_i")]
                                    ]
                                ],
                                [sym("call-ext-raw-void"), "pthread_attr_destroy", 0, sym("attr_i")],
                                [
                                    sym("if"),
                                    [sym("=="), sym("rc2"), 0],
                                    [
                                        sym("let"),
                                        [
                                            [sym("base"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("addr_i")], 0]],
                                            [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sz_i")], 0]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("!="), sym("base"), 0], [sym("u>"), sym("sz"), 131072]],
                                            [sym("ret"), [sym("+"), sym("base"), 65536]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("ret"), [sym("-"), [sym("fp-get")], 524288]]
                    ]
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
            [
                sym("impl"),
                [sym("apple"), [sym("call-ext-raw-void"), "sched_yield", 0]],
                [sym("portable"), [sym("sys-void"), sym("sched_yield")]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("base"), sym("i64"), [sym("sym-addr"), "rt_pal_futex_table"]], [sym("i"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 64],
                            [
                                sym("let*"),
                                [
                                    [sym("b"), sym("i64"), [sym("+"), sym("base"), [sym("shl"), sym("i"), 7]]],
                                    [sym("rc1"), sym("i64"), [sym("call-ext-raw"), "pthread_mutex_init", 0, sym("b"), 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("rc1"), 0],
                                    [
                                        sym("progn"),
                                        [
                                            sym("let"),
                                            [[sym("j"), sym("i64"), [sym("-"), sym("i"), 1]]],
                                            [
                                                sym("while"),
                                                [sym(">="), sym("j"), 0],
                                                [
                                                    sym("let"),
                                                    [[sym("bj"), sym("i64"), [sym("+"), sym("base"), [sym("shl"), sym("j"), 7]]]],
                                                    [sym("call-ext-raw-void"), "pthread_cond_destroy", 0, [sym("+"), sym("bj"), 64]],
                                                    [sym("call-ext-raw-void"), "pthread_mutex_destroy", 0, sym("bj")],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("bj"), 112]], 0, 0]
                                                ],
                                                [sym("set!"), sym("j"), [sym("-"), sym("j"), 1]]
                                            ]
                                        ],
                                        [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc1")]]]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("rc2"), sym("i64"), [sym("call-ext-raw"), "pthread_cond_init", 0, [sym("+"), sym("b"), 64], 0]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("rc2"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-ext-raw-void"), "pthread_mutex_destroy", 0, sym("b")],
                                            [
                                                sym("let"),
                                                [[sym("j"), sym("i64"), [sym("-"), sym("i"), 1]]],
                                                [
                                                    sym("while"),
                                                    [sym(">="), sym("j"), 0],
                                                    [
                                                        sym("let"),
                                                        [[sym("bj"), sym("i64"), [sym("+"), sym("base"), [sym("shl"), sym("j"), 7]]]],
                                                        [sym("call-ext-raw-void"), "pthread_cond_destroy", 0, [sym("+"), sym("bj"), 64]],
                                                        [sym("call-ext-raw-void"), "pthread_mutex_destroy", 0, sym("bj")],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("bj"), 112]], 0, 0]
                                                    ],
                                                    [sym("set!"), sym("j"), [sym("-"), sym("j"), 1]]
                                                ]
                                            ],
                                            [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc2")]]]
                                        ]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("b"), 112]], 0, 1]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), 0]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("base"), sym("i64"), [sym("sym-addr"), "rt_pal_futex_table"]], [sym("i"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 64],
                            [
                                sym("let"),
                                [[sym("b"), sym("i64"), [sym("+"), sym("base"), [sym("shl"), sym("i"), 7]]]],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("b"), 112]], 0], 0],
                                    [
                                        sym("progn"),
                                        [sym("call-ext-raw-void"), "pthread_cond_destroy", 0, [sym("+"), sym("b"), 64]],
                                        [sym("call-ext-raw-void"), "pthread_mutex_destroy", 0, sym("b")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("b"), 112]], 0, 0]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_futex_wait",
            [[sym("addr"), sym("i64")], [sym("expected"), sym("i64")], [sym("timeout_ns"), sym("i64")]],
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
                            [sym("idx"), sym("i64"), [sym("and"), [sym("shr"), sym("addr"), 3], 63]],
                            [
                                sym("b"),
                                sym("i64"),
                                [sym("+"), [sym("sym-addr"), "rt_pal_futex_table"], [sym("shl"), sym("idx"), 7]]
                            ],
                            [sym("rc_lk"), sym("i64"), [sym("call-ext-raw"), "pthread_mutex_lock", 0, sym("b")]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("rc_lk"), 0],
                            [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc_lk")]]]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("cur"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("load-acq"), sym("i32"), [sym("i64->ptr"), sym("addr")], 0]]
                                ],
                                [sym("exp32"), sym("i64"), [sym("sext"), sym("i64"), [sym("trunc"), sym("i32"), sym("expected")]]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("cur"), sym("exp32")],
                                [sym("progn"), [sym("call-ext-raw-void"), "pthread_mutex_unlock", 0, sym("b")], [sym("ret"), -11]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("timeout_ns"), -1],
                            [sym("progn"), [sym("call-ext-raw-void"), "pthread_mutex_unlock", 0, sym("b")], [sym("ret"), -22]]
                        ],
                        [
                            sym("let"),
                            [[sym("rc_w"), sym("i64"), 0]],
                            [
                                sym("if"),
                                [sym("=="), sym("timeout_ns"), -1],
                                [
                                    sym("set!"),
                                    sym("rc_w"),
                                    [sym("call-ext-raw"), "pthread_cond_wait", 0, [sym("+"), sym("b"), 64], sym("b")]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("ts_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 16]]],
                                        [sym("ts"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]]
                                    ],
                                    [sym("store"), sym("i64"), sym("ts"), 0, [sym("sdiv"), sym("timeout_ns"), 1000000000]],
                                    [sym("store"), sym("i64"), sym("ts"), 8, [sym("srem"), sym("timeout_ns"), 1000000000]],
                                    [
                                        sym("set!"),
                                        sym("rc_w"),
                                        [
                                            sym("call-ext-raw"),
                                            "pthread_cond_timedwait_relative_np",
                                            0,
                                            [sym("+"), sym("b"), 64],
                                            sym("b"),
                                            sym("ts_i")
                                        ]
                                    ]
                                ]
                            ],
                            [sym("call-ext-raw-void"), "pthread_mutex_unlock", 0, sym("b")],
                            [sym("if"), [sym("=="), sym("rc_w"), 0], [sym("ret"), 0]],
                            [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc_w")]]]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [sym("if"), [sym("<"), sym("timeout_ns"), -1], [sym("ret"), -22]],
                    [
                        sym("if"),
                        [sym("=="), sym("timeout_ns"), -1],
                        [sym("ret"), [sym("sys"), sym("futex"), sym("addr"), 128, sym("expected"), 0, 0, 0]],
                        [
                            sym("let*"),
                            [[sym("ts"), sym("ptr"), [sym("alloca"), 16]]],
                            [sym("store"), sym("i64"), sym("ts"), 0, [sym("sdiv"), sym("timeout_ns"), 1000000000]],
                            [sym("store"), sym("i64"), sym("ts"), 8, [sym("srem"), sym("timeout_ns"), 1000000000]],
                            [
                                sym("ret"),
                                [sym("sys"), sym("futex"), sym("addr"), 128, sym("expected"), [sym("ptr->i64"), sym("ts")], 0, 0]
                            ]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let*"),
                        [
                            [sym("idx"), sym("i64"), [sym("and"), [sym("shr"), sym("addr"), 3], 63]],
                            [
                                sym("b"),
                                sym("i64"),
                                [sym("+"), [sym("sym-addr"), "rt_pal_futex_table"], [sym("shl"), sym("idx"), 7]]
                            ],
                            [sym("rc_lk"), sym("i64"), [sym("call-ext-raw"), "pthread_mutex_lock", 0, sym("b")]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("rc_lk"), 0],
                            [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc_lk")]]]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc_w"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("count"), 1],
                                        [sym("call-ext-raw"), "pthread_cond_signal", 0, [sym("+"), sym("b"), 64]],
                                        [sym("call-ext-raw"), "pthread_cond_broadcast", 0, [sym("+"), sym("b"), 64]]
                                    ]
                                ]
                            ],
                            [sym("call-ext-raw-void"), "pthread_mutex_unlock", 0, sym("b")],
                            [sym("if"), [sym("=="), sym("rc_w"), 0], [sym("ret"), 0]],
                            [sym("ret"), [sym("-"), 0, [sym("call"), "rt_pal_map_os_errno", sym("rc_w")]]]
                        ]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("futex"), sym("addr"), 129, sym("count"), 0, 0, 0]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sockaddr_to_darwin",
            [[sym("src"), sym("i64")], [sym("slen"), sym("i64")], [sym("dst"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("src"), 0], [sym("<"), sym("slen"), 2], [sym(">"), sym("slen"), 128]],
                [sym("ret"), sym("src")]
            ],
            [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("src")], sym("slen")],
            [
                sym("let"),
                [
                    [
                        sym("b0"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("dst")], 0]]
                    ],
                    [
                        sym("b1"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("dst")], 1]]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), sym("b1"), 0],
                        [sym("or"), [sym("=="), sym("b0"), 1], [sym("=="), sym("b0"), 2]]
                    ],
                    [
                        sym("progn"),
                        [sym("store"), sym("i8"), [sym("i64->ptr"), sym("dst")], 0, [sym("trunc"), sym("i8"), sym("slen")]],
                        [sym("store"), sym("i8"), [sym("i64->ptr"), sym("dst")], 1, [sym("trunc"), sym("i8"), sym("b0")]]
                    ]
                ]
            ],
            [sym("ret"), sym("dst")]
        ],
        [
            sym("routine"),
            "rt_pal_socket",
            [[sym("domain"), sym("i64")], [sym("stype"), sym("i64")], [sym("proto"), sym("i64")]],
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
                            [sym("base_ty"), sym("i64"), [sym("and"), sym("stype"), 255]],
                            [sym("want_nb"), sym("b1"), [sym("!="), [sym("and"), sym("stype"), 2048], 0]],
                            [sym("want_ce"), sym("b1"), [sym("!="), [sym("and"), sym("stype"), 524288], 0]],
                            [
                                sym("fd"),
                                sym("i64"),
                                [sym("call-ext-raw"), "socket", 0, sym("domain"), sym("base_ty"), sym("proto")]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("fd"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [
                            sym("let"),
                            [[sym("one_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 8]]]],
                            [sym("store"), sym("i32"), [sym("i64->ptr"), sym("one_i")], 0, [sym("trunc"), sym("i32"), 1]],
                            [sym("call-ext-raw-void"), "setsockopt", 0, sym("fd"), 65535, 4130, sym("one_i"), 4]
                        ],
                        [sym("if"), sym("want_ce"), [sym("call-void"), "rt_pal_fcntl_cloexec", sym("fd")]],
                        [sym("if"), sym("want_nb"), [sym("call-void"), "rt_pal_fcntl_nonblock", sym("fd"), 1]],
                        [sym("ret"), sym("fd")]
                    ]
                ],
                [
                    sym("portable"),
                    [sym("ret"), [sym("sys"), sym("socket"), sym("domain"), sym("stype"), sym("proto")]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let*"),
                        [
                            [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]],
                            [
                                sym("p"),
                                sym("i64"),
                                [sym("call"), "rt_pal_sockaddr_to_darwin", sym("addr"), sym("addrlen"), sym("sa_i")]
                            ],
                            [sym("rc"), sym("i64"), [sym("call-ext-raw"), "bind", 0, sym("fd"), sym("p"), sym("addrlen")]]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("bind"), sym("fd"), sym("addr"), sym("addrlen")]]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "listen", 0, sym("fd"), sym("backlog")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("listen"), sym("fd"), sym("backlog")]]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [
                                sym("cfd"),
                                sym("i64"),
                                [sym("call-ext-raw"), "accept", 0, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("cfd"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("call-void"), "rt_pal_fcntl_cloexec", sym("cfd")],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("flags"), 2048], 0],
                            [sym("call-void"), "rt_pal_fcntl_nonblock", sym("cfd"), 1]
                        ],
                        [sym("ret"), sym("cfd")]
                    ]
                ],
                [
                    sym("portable"),
                    [sym("ret"), [sym("sys"), sym("accept4"), sym("fd"), sym("addr"), sym("addrlen_ptr"), sym("flags")]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let*"),
                        [
                            [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]],
                            [
                                sym("p"),
                                sym("i64"),
                                [sym("call"), "rt_pal_sockaddr_to_darwin", sym("addr"), sym("addrlen"), sym("sa_i")]
                            ],
                            [sym("rc"), sym("i64"), [sym("call-ext-raw"), "connect", 0, sym("fd"), sym("p"), sym("addrlen")]]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("portable"),
                    [sym("ret"), [sym("sys"), sym("connect"), sym("fd"), sym("addr"), sym("addrlen")]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let*"),
                        [
                            [sym("sa_i"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 128]]],
                            [
                                sym("p"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("!="), sym("addr"), 0],
                                    [sym("call"), "rt_pal_sockaddr_to_darwin", sym("addr"), sym("addrlen"), sym("sa_i")],
                                    0
                                ]
                            ],
                            [sym("dfl"), sym("i64"), [sym("and"), sym("flags"), -16385]],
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
                                    sym("dfl"),
                                    sym("p"),
                                    sym("addrlen")
                                ]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), sym("rc")]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("ret"),
                        [
                            sym("sys"),
                            sym("sendto"),
                            sym("fd"),
                            sym("buf"),
                            sym("n"),
                            sym("flags"),
                            sym("addr"),
                            sym("addrlen")
                        ]
                    ]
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
                sym("impl"),
                [
                    sym("apple"),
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
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), sym("rc")]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("ret"),
                        [
                            sym("sys"),
                            sym("recvfrom"),
                            sym("fd"),
                            sym("buf"),
                            sym("n"),
                            sym("flags"),
                            sym("addr"),
                            sym("addrlen_ptr")
                        ]
                    ]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [sym("dlvl"), sym("i64"), [sym("if"), [sym("=="), sym("level"), 1], 65535, sym("level")]],
                            [sym("dopt"), sym("i64"), sym("optname")]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("level"), 1],
                            [
                                sym("progn"),
                                [sym("if"), [sym("=="), sym("optname"), 2], [sym("set!"), sym("dopt"), 4]],
                                [sym("if"), [sym("=="), sym("optname"), 4], [sym("set!"), sym("dopt"), 4103]],
                                [sym("if"), [sym("=="), sym("optname"), 20], [sym("set!"), sym("dopt"), 4102]],
                                [sym("if"), [sym("=="), sym("optname"), 21], [sym("set!"), sym("dopt"), 4101]]
                            ]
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
                                        sym("dlvl"),
                                        sym("dopt"),
                                        sym("optval"),
                                        sym("optlen")
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                            [sym("ret"), 0]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("ret"),
                        [
                            sym("sys"),
                            sym("setsockopt"),
                            sym("fd"),
                            sym("level"),
                            sym("optname"),
                            sym("optval"),
                            sym("optlen")
                        ]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [sym("dlvl"), sym("i64"), [sym("if"), [sym("=="), sym("level"), 1], 65535, sym("level")]],
                            [sym("dopt"), sym("i64"), sym("optname")]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("level"), 1],
                            [
                                sym("progn"),
                                [sym("if"), [sym("=="), sym("optname"), 2], [sym("set!"), sym("dopt"), 4]],
                                [sym("if"), [sym("=="), sym("optname"), 4], [sym("set!"), sym("dopt"), 4103]],
                                [sym("if"), [sym("=="), sym("optname"), 20], [sym("set!"), sym("dopt"), 4102]],
                                [sym("if"), [sym("=="), sym("optname"), 21], [sym("set!"), sym("dopt"), 4101]]
                            ]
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
                                        sym("dlvl"),
                                        sym("dopt"),
                                        sym("optval"),
                                        sym("optlen_ptr")
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                            [sym("ret"), 0]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("ret"),
                        [
                            sym("sys"),
                            sym("getsockopt"),
                            sym("fd"),
                            sym("level"),
                            sym("optname"),
                            sym("optval"),
                            sym("optlen_ptr")
                        ]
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
                sym("impl"),
                [sym("static"), [sym("ret"), -38]],
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [sym("call-ext-raw"), "getsockname", 0, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [sym("call-ext-raw"), "getsockname", 0, sym("fd"), sym("addr"), sym("addrlen_ptr")]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), -22]],
                        [sym("ret"), 0]
                    ]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "shutdown", 0, sym("fd"), sym("how")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("shutdown"), sym("fd"), sym("how")]]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [sym("call-ext-raw"), "poll", 0, sym("fds"), sym("nfds"), sym("timeout_ms")]
                            ]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), sym("rc")]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("if"),
                        [sym("<"), sym("timeout_ms"), 0],
                        [sym("ret"), [sym("sys"), sym("ppoll"), sym("fds"), sym("nfds"), 0, 0, 8]],
                        [
                            sym("let"),
                            [[sym("ts"), sym("ptr"), [sym("alloca"), 16]]],
                            [sym("store"), sym("i64"), sym("ts"), 0, [sym("sdiv"), sym("timeout_ms"), 1000]],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("ts"),
                                8,
                                [sym("*"), [sym("srem"), sym("timeout_ms"), 1000], 1000000]
                            ],
                            [
                                sym("ret"),
                                [sym("sys"), sym("ppoll"), sym("fds"), sym("nfds"), [sym("ptr->i64"), sym("ts")], 0, 8]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Return Apple syscall compatibility bridges used when legacy Linux (sys ...) forms lower on Darwin/iOS.
def xa_air_rt_pal_compat_routines():
    return [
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("dfl"), sym("i64"), 2]],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("flags"), 32], 0],
                            [sym("set!"), sym("dfl"), [sym("or"), sym("dfl"), 4096]]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("m"),
                                    sym("i64"),
                                    [
                                        sym("call-ext-raw"),
                                        "mmap",
                                        0,
                                        sym("addr"),
                                        sym("sz"),
                                        sym("prot"),
                                        sym("dfl"),
                                        sym("fd"),
                                        sym("off")
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("=="), sym("m"), -1], [sym("tailcall"), "rt_pal_neg_errno"]],
                            [sym("ret"), sym("m")]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("ret"),
                        [sym("sys"), sym("mmap"), sym("addr"), sym("sz"), sym("prot"), sym("flags"), sym("fd"), sym("off")]
                    ]
                ]
            ]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("pfl"), sym("i64"), [sym("and"), sym("lfl"), 3]]],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("lfl"), 64], 0],
                            [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 4]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("lfl"), 512], 0],
                            [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 8]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("lfl"), 1024], 0],
                            [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 16]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("lfl"), 2048], 0],
                            [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 32]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("lfl"), 524288], 0],
                            [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 64]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("lfl"), 131072], 0],
                            [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 128]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("lfl"), 65536], 0],
                            [sym("set!"), sym("pfl"), [sym("or"), sym("pfl"), 256]]
                        ],
                        [sym("tailcall"), "rt_pal_open", sym("path"), sym("pfl"), sym("mode")]
                    ]
                ],
                [
                    sym("portable"),
                    [sym("ret"), [sym("sys"), sym("openat"), sym("dirfd"), sym("path"), sym("lfl"), sym("mode")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_getrandom",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")], [sym("flags"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_pal_getrandom", sym("buf"), sym("n")]
        ],
        [
            sym("routine"),
            "rt_pal_sys_clock_gettime",
            [[sym("clk"), sym("i64")], [sym("ts_i"), sym("i64")]],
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
                            [sym("dclk"), sym("i64"), [sym("if"), [sym("=="), sym("clk"), 1], 6, sym("clk")]],
                            [sym("rc"), sym("i64"), [sym("call-ext-raw"), "clock_gettime", 0, sym("dclk"), sym("ts_i")]]
                        ],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("clock_gettime"), sym("clk"), sym("ts_i")]]]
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
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "nanosleep", 0, sym("req"), sym("rem")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("nanosleep"), sym("req"), sym("rem")]]]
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
                        sym("if"),
                        [sym("=="), sym("ts_i"), 0],
                        [sym("tailcall"), "rt_pal_futex_wait", sym("addr"), sym("val"), -1],
                        [
                            sym("let*"),
                            [
                                [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]],
                                [
                                    sym("ns"),
                                    sym("i64"),
                                    [
                                        sym("+"),
                                        [sym("*"), [sym("load"), sym("i64"), sym("tp"), 0], 1000000000],
                                        [sym("load"), sym("i64"), sym("tp"), 8]
                                    ]
                                ]
                            ],
                            [sym("tailcall"), "rt_pal_futex_wait", sym("addr"), sym("val"), sym("ns")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("cmd"), 1],
                    [sym("tailcall"), "rt_pal_futex_wake", sym("addr"), sym("val")]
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
            [
                sym("impl"),
                [
                    sym("apple"),
                    [sym("if"), [sym("=="), sym("cmd"), 2], [sym("tailcall"), "rt_pal_fcntl_cloexec", sym("fd")]],
                    [
                        sym("if"),
                        [sym("=="), sym("cmd"), 3],
                        [
                            sym("let"),
                            [[sym("fl"), sym("i64"), [sym("call-ext-raw"), "fcntl", 2, sym("fd"), 3]]],
                            [sym("if"), [sym("<"), sym("fl"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                            [sym("ret"), [sym("if"), [sym("!="), [sym("and"), sym("fl"), 4], 0], 2048, 0]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("cmd"), 4],
                        [
                            sym("tailcall"),
                            "rt_pal_fcntl_nonblock",
                            sym("fd"),
                            [sym("if"), [sym("!="), [sym("and"), sym("arg"), 2048], 0], 1, 0]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "fcntl", 2, sym("fd"), sym("cmd"), sym("arg")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), sym("rc")]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("fcntl"), sym("fd"), sym("cmd"), sym("arg")]]]
            ]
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
            [sym("tailcall"), "rt_pal_accept", sym("fd"), sym("addr"), sym("addrlen"), sym("flags")]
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
                sym("if"),
                [sym("=="), sym("ts_i"), 0],
                [sym("tailcall"), "rt_pal_poll", sym("fds"), sym("nfds"), -1],
                [
                    sym("let*"),
                    [
                        [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("ts_i")]],
                        [
                            sym("ms"),
                            sym("i64"),
                            [
                                sym("+"),
                                [sym("*"), [sym("load"), sym("i64"), sym("tp"), 0], 1000],
                                [sym("sdiv"), [sym("load"), sym("i64"), sym("tp"), 8], 1000000]
                            ]
                        ]
                    ],
                    [sym("tailcall"), "rt_pal_poll", sym("fds"), sym("nfds"), sym("ms")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_pipe2",
            [[sym("fds"), sym("i64")], [sym("flags"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_pal_pipe", sym("fds")]
        ],
        [
            sym("routine"),
            "rt_pal_sys_mkdirat",
            [[sym("dirfd"), sym("i64")], [sym("path"), sym("i64")], [sym("mode"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_pal_mkdir", sym("path"), sym("mode")]
        ],
        [
            sym("routine"),
            "rt_pal_sys_unlinkat",
            [[sym("dirfd"), sym("i64")], [sym("path"), sym("i64")], [sym("flags"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_pal_unlink", sym("path")]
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
            [sym("tailcall"), "rt_pal_rename", sym("src"), sym("dst")]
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
            [sym("tailcall"), "rt_pal_readlink", sym("path"), sym("buf"), sym("buflen")]
        ],
        [
            sym("routine"),
            "rt_pal_sys_fchmod",
            [[sym("fd"), sym("i64")], [sym("mode"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "fchmod", 0, sym("fd"), sym("mode")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("fchmod"), sym("fd"), sym("mode")]]]
            ]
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
            [sym("tailcall"), "rt_pal_chmod", sym("path"), sym("mode")]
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
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "waitpid", 0, sym("pid"), sym("st_ptr"), sym("opts")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), sym("rc")]
                    ]
                ],
                [
                    sym("portable"),
                    [sym("ret"), [sym("sys"), sym("wait4"), sym("pid"), sym("st_ptr"), sym("opts"), sym("ru")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_kill",
            [[sym("pid"), sym("i64")], [sym("sig"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "kill", 0, sym("pid"), sym("sig")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("kill"), sym("pid"), sym("sig")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_dup3",
            [[sym("oldfd"), sym("i64")], [sym("newfd"), sym("i64")], [sym("flags"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "dup2", 0, sym("oldfd"), sym("newfd")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), sym("rc")]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("dup3"), sym("oldfd"), sym("newfd"), sym("flags")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_ioctl",
            [[sym("fd"), sym("i64")], [sym("req"), sym("i64")], [sym("arg"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "ioctl", 2, sym("fd"), sym("req"), sym("arg")]]],
                        [sym("if"), [sym("<"), sym("rc"), 0], [sym("tailcall"), "rt_pal_neg_errno"]],
                        [sym("ret"), sym("rc")]
                    ]
                ],
                [sym("portable"), [sym("ret"), [sym("sys"), sym("ioctl"), sym("fd"), sym("req"), sym("arg")]]]
            ]
        ],
        [
            sym("routine"),
            "rt_pal_sys_enosys0",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_enosys2",
            [[sym("a0"), sym("i64")], [sym("a1"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_enosys3",
            [[sym("a0"), sym("i64")], [sym("a1"), sym("i64")], [sym("a2"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_enosys4",
            [[sym("a0"), sym("i64")], [sym("a1"), sym("i64")], [sym("a2"), sym("i64")], [sym("a3"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -38]
        ],
        [
            sym("routine"),
            "rt_pal_sys_enosys5",
            [
                [sym("a0"), sym("i64")],
                [sym("a1"), sym("i64")],
                [sym("a2"), sym("i64")],
                [sym("a3"), sym("i64")],
                [sym("a4"), sym("i64")]
            ],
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
        ]
    ]

# Return FFI value marshaling, cleanup unwind, error buffer, and foreign-memory builtins (§3.2).
def xa_air_rt_pal_ffi_routines():
    return [
        [
            sym("routine"),
            "rt_ffi_trap_msg",
            [[sym("msg"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_fatal_str", sym("msg")]
        ],
        [
            sym("routine"),
            "rt_ffi_i64_to_val",
            [[sym("x"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_i64_to_val", sym("x")]
        ],
        [
            sym("routine"),
            "rt_ffi_u64_to_val",
            [[sym("x"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_u64_to_val", sym("x")]
        ],
        [
            sym("routine"),
            "rt_ffi_val_to_i64",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_val_to_raw_i64", sym("v")]
        ],
        [
            sym("routine"),
            "rt_ffi_val_to_u64",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 0],
                    [
                        sym("let"),
                        [[sym("n"), sym("i64"), [sym("sar"), sym("w"), 3]]],
                        [
                            sym("if"),
                            [sym("<"), sym("n"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_int_ovf"]],
                                [sym("ret"), 0]
                            ]
                        ],
                        [sym("ret"), sym("n")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("tg"), 6],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("obj"), sym("i64"), [sym("-"), sym("w"), 6]],
                        [sym("sign"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]],
                        [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("sign"), 0], [sym("u>"), sym("nl"), 2]],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_int_ovf"]],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("u"), sym("i64"), 0]],
                        [
                            sym("if"),
                            [sym(">"), sym("nl"), 0],
                            [
                                sym("let"),
                                [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("obj"), 24]]]],
                                [sym("set!"), sym("u"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), 0]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("nl"), 2],
                                    [
                                        sym("set!"),
                                        sym("u"),
                                        [
                                            sym("or"),
                                            sym("u"),
                                            [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("lp"), 4]], 32]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("ret"), sym("u")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_val_to_i32",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("x"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("v")]]],
                [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("x"), -2147483648], [sym(">"), sym("x"), 2147483647]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_int_ovf"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("ret"), sym("x")]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_val_to_u32",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("x"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("v")]]],
                [
                    sym("if"),
                    [sym("u>"), sym("x"), 4294967295],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_int_ovf"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("ret"), sym("x")]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_val_to_f64",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("f64")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_f64_unbox", sym("v")]
        ],
        [
            sym("routine"),
            "rt_ffi_val_to_f32",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("f32")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("d"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("v")]]],
                [sym("ret"), [sym("f64->f32"), sym("d")]]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_val_to_bool",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), [sym("val->i64"), sym("v")], 7], [sym("ret"), 0], [sym("ret"), 1]]
        ],
        [
            sym("routine"),
            "rt_ffi_box_f64",
            [[sym("x"), sym("f64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_f64_box", sym("x")]
        ],
        [
            sym("routine"),
            "rt_ffi_bool_to_val",
            [[sym("b"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), sym("b"), 0],
                [sym("ret"), [None]],
                [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]], 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_cstr_to_val",
            [[sym("p"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), sym("p"), 0],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("let"),
                [[sym("n"), sym("i64"), 0], [sym("found"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("n"), 16777216],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [
                                sym("zext"),
                                sym("i64"),
                                [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("n")]], 0]
                            ],
                            0
                        ],
                        [sym("progn"), [sym("set!"), sym("found"), 1], [sym("break")]]
                    ],
                    [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("found"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_cstr_term"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("n")]],
                        [sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("n"), 0],
                        [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("p")], sym("n")]
                    ],
                    [sym("ret"), sym("s")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_val_to_cstr_buf",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("w"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), 0]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("obj"), sym("i64"), [sym("-"), sym("w"), 2]],
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]],
                        [sym("src"), sym("i64"), [sym("+"), sym("obj"), 16]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("u>"), sym("slen"), 268435456],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                            [sym("ret"), 0]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("slen")],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("src"), sym("i")]], 0]
                                ],
                                0
                            ],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_cstr_nul"]],
                                [sym("ret"), 0]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("tot"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), sym("slen"), 17], 4095], -4096]],
                            [sym("m"), sym("i64"), [sym("call"), "rt_pal_mmap_anon", sym("tot")]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]],
                            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0]]
                        ],
                        [
                            sym("let"),
                            [[sym("prev"), sym("i64"), [sym("tc-load"), sym("ffi-cleanup-top")]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 0, sym("prev")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("m")], 8, sym("tot")],
                            [sym("tc-store"), sym("ffi-cleanup-top"), sym("m")]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("slen"), 0],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), sym("m"), 16]],
                                [sym("i64->ptr"), sym("src")],
                                sym("slen")
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), [sym("+"), [sym("+"), sym("m"), 16], sym("slen")]],
                            0,
                            [sym("trunc"), sym("i8"), 0]
                        ],
                        [sym("ret"), [sym("+"), sym("m"), 16]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_cleanup_pop_one",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), [sym("tc-load"), sym("ffi-cleanup-top")]]],
                [
                    sym("if"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("let"),
                        [
                            [sym("prev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                            [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                        ],
                        [sym("tc-store"), sym("ffi-cleanup-top"), sym("prev")],
                        [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("sz")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_cleanup_unwind",
            [[sym("target_top"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), [sym("tc-load"), sym("ffi-cleanup-top")]]],
                [
                    sym("while"),
                    [sym("and"), [sym("!="), sym("cur"), 0], [sym("!="), sym("cur"), sym("target_top")]],
                    [
                        sym("let"),
                        [
                            [sym("prev"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                            [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                        ],
                        [sym("tc-store"), sym("ffi-cleanup-top"), sym("prev")],
                        [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("sz")],
                        [sym("set!"), sym("cur"), sym("prev")]
                    ]
                ],
                [sym("tc-store"), sym("ffi-cleanup-top"), sym("target_top")]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_set_last_err",
            [[sym("msg_ptr"), sym("i64")], [sym("msg_len"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("dst"), sym("i64"), [sym("+"), sym("tc"), 65536]],
                    [
                        sym("n"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("<"), sym("msg_len"), 0],
                            0,
                            [sym("if"), [sym(">"), sym("msg_len"), 4095], 4095, sym("msg_len")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("msg_ptr"), 0], [sym(">"), sym("n"), 0]],
                    [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("msg_ptr")], sym("n")]
                ],
                [
                    sym("store"),
                    sym("i8"),
                    [sym("i64->ptr"), [sym("+"), sym("dst"), sym("n")]],
                    0,
                    [sym("trunc"), sym("i8"), 0]
                ],
                [sym("tc-store"), sym("ffi-last-err"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_set_last_err_val",
            [[sym("v"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 2],
                    [
                        sym("let*"),
                        [
                            [sym("obj"), sym("i64"), [sym("-"), sym("w"), 2]],
                            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]]
                        ],
                        [sym("call-void"), "rt_ffi_set_last_err", [sym("+"), sym("obj"), 16], sym("slen")],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("fb"), sym("i64"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_ffi_generic_err"]], 2]],
                        [sym("fblen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fb")], 8]]
                    ],
                    [sym("call-void"), "rt_ffi_set_last_err", [sym("+"), sym("fb"), 16], sym("fblen")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_ptr_add_raw",
            [[sym("p"), sym("i64")], [sym("off"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), sym("p"), 0],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                    [sym("ret"), 0]
                ]
            ],
            [
                sym("let"),
                [[sym("res"), sym("i64"), [sym("+"), sym("p"), sym("off")]]],
                [
                    sym("if"),
                    [sym("and"), [sym(">="), sym("off"), 0], [sym("u<"), sym("res"), sym("p")]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_ptr_ovf"]],
                        [sym("ret"), 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("<"), sym("off"), 0], [sym("u>"), sym("res"), sym("p")]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_ptr_ovf"]],
                        [sym("ret"), 0]
                    ]
                ],
                [sym("ret"), sym("res")]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_ptr_add",
            [[sym("pv"), sym("val")], [sym("offv"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    [sym("res"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]]
                ],
                [sym("tailcall"), "rt_ffi_u64_to_val", sym("res")]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_read_bytes",
            [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("p"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("n"), 0], [sym("u>"), sym("n"), 268435456]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16, sym("n")], 7], -8]],
                        [sym("raw"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("raw")]]
                    ],
                    [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 248]],
                    [sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                    [
                        sym("if"),
                        [sym(">"), sym("n"), 0],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("pp"), [sym("-"), sym("totb"), 8], 0],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), sym("raw"), 16]],
                                [sym("i64->ptr"), sym("p")],
                                sym("n")
                            ]
                        ]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("raw"), 5]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_write_bytes",
            [[sym("pv"), sym("val")], [sym("capv"), sym("val")], [sym("b"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("cap"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("capv")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("p"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("w"), sym("i64"), [sym("val->i64"), sym("b")]]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("w"), 7], 5],
                        [sym("progn"), [sym("call-void"), "rt_err_not_u8v", sym("w")], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("obj"), sym("i64"), [sym("-"), sym("w"), 5]],
                            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("hdr"), 248], 248],
                            [sym("progn"), [sym("call-void"), "rt_err_not_u8v", sym("w")], [sym("ret"), [None]]]
                        ],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8]]],
                            [
                                sym("if"),
                                [sym("or"), [sym("<"), sym("cap"), 0], [sym("u>"), sym("n"), sym("cap")]],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("n"), 0],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), sym("p")],
                                    [sym("i64->ptr"), [sym("+"), sym("obj"), 16]],
                                    sym("n")
                                ]
                            ],
                            [sym("tailcall"), "rt_ffi_i64_to_val", sym("n")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_read_str",
            [[sym("pv"), sym("val")], [sym("nv"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("nv")]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("p"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_null_ptr"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("<"), sym("n"), 0], [sym("u>"), sym("n"), 268435456]],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("n")]],
                        [sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("n"), 0],
                        [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("p")], sym("n")]
                    ],
                    [sym("ret"), sym("s")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_read_cstr",
            [[sym("pv"), sym("val")], [sym("maxv"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("max_n"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("maxv")]]
                ],
                [sym("if"), [sym("=="), sym("p"), 0], [sym("ret"), [None]]],
                [
                    sym("if"),
                    [sym("<"), sym("max_n"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_oob"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("lim"), sym("i64"), [sym("if"), [sym(">"), sym("max_n"), 16777216], 16777216, sym("max_n")]],
                        [sym("n"), sym("i64"), 0],
                        [sym("found"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("n"), sym("lim")],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("n")]], 0]
                                ],
                                0
                            ],
                            [sym("progn"), [sym("set!"), sym("found"), 1], [sym("break")]]
                        ],
                        [sym("set!"), sym("n"), [sym("+"), sym("n"), 1]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("found"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_ffi_trap_msg", [sym("data"), "rt_d_ffi_cstr_term"]],
                            [sym("ret"), [None]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("s"), sym("val"), [sym("call"), "rt_str_alloc", sym("n")]],
                            [sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("n"), 0],
                            [sym("memcpy"), [sym("i64->ptr"), sym("dst")], [sym("i64->ptr"), sym("p")], sym("n")]
                        ],
                        [sym("ret"), sym("s")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_read_i64",
            [[sym("pv"), sym("val")], [sym("offv"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]],
                    [sym("x"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("addr")], 0]]
                ],
                [sym("tailcall"), "rt_ffi_i64_to_val", sym("x")]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_write_i64",
            [[sym("pv"), sym("val")], [sym("offv"), sym("val")], [sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]],
                    [sym("x"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("v")]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("addr")], 0, sym("x")],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_read_f64",
            [[sym("pv"), sym("val")], [sym("offv"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]],
                    [sym("x"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("addr")], 0]]
                ],
                [sym("tailcall"), "rt_f64_box", sym("x")]
            ]
        ],
        [
            sym("routine"),
            "rt_ffi_write_f64",
            [[sym("pv"), sym("val")], [sym("offv"), sym("val")], [sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("pv")]],
                    [sym("off"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("offv")]],
                    [sym("addr"), sym("i64"), [sym("call"), "rt_ffi_ptr_add_raw", sym("p"), sym("off")]],
                    [sym("x"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("v")]]
                ],
                [sym("store"), sym("f64"), [sym("i64->ptr"), sym("addr")], 0, sym("x")],
                [sym("ret"), [None]]
            ]
        ]
    ]

# Return linearizable --lib lifecycle routines (rt_lib_lifecycle_lock, init, attach, detach, shutdown, last_error).
def xa_air_rt_pal_lib_routines():
    return [
        [
            sym("routine"),
            "rt_lib_abi_version",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("ret"), 1]
        ],
        [
            sym("routine"),
            "rt_lib_lock_acquire",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_lifecycle_lock"]]]],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("let-mv"),
                                [[sym("old"), sym("i64")], [sym("ok"), sym("b1")]],
                                [sym("cas"), sym("i64"), sym("lp"), 0, 0, 1],
                                [sym("if"), sym("ok"), [sym("break")]]
                            ],
                            [sym("spin-hint")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_lock_release",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_lib_lifecycle_lock"]], 0, 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_set_init_err",
            [[sym("src_i"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("dst"), sym("i64"), [sym("sym-addr"), "rt_lib_init_errbuf"]], [sym("i"), sym("i64"), 0]],
                        [
                            sym("if"),
                            [sym("!="), sym("src_i"), 0],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), 255],
                                [
                                    sym("let"),
                                    [
                                        [
                                            sym("b"),
                                            sym("i8"),
                                            [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("src_i"), sym("i")]], 0]
                                        ]
                                    ],
                                    [sym("if"), [sym("=="), [sym("zext"), sym("i64"), sym("b")], 0], [sym("break")]],
                                    [sym("store"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("dst"), sym("i")]], 0, sym("b")],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), [sym("+"), sym("dst"), sym("i")]],
                            0,
                            [sym("trunc"), sym("i8"), 0]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_free_perm_slabs",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [
                                sym("cur"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_chunk_head"]], 0]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("!="), sym("cur"), 0],
                            [
                                sym("let"),
                                [
                                    [sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
                                    [sym("sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8]]
                                ],
                                [sym("call-void"), "rt_pal_munmap_raw", sym("cur"), sym("sz")],
                                [sym("set!"), sym("cur"), sym("nxt")]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_chunk_head"]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_ptr"]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_perm_end"]], 0, 0]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_tc_free",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("=="), sym("tc"), 0], [sym("ret")]],
            [sym("call-void"), "rt_w2p_sbin_release_all_tc", sym("tc"), 1],
            [sym("call-void"), "rt_w1s_fut_weak_release_all", sym("tc"), 1],
            [
                sym("let"),
                [
                    [sym("rb"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 120]], 0]],
                    [
                        sym("rcap"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 136]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("rb"), 0], [sym(">"), sym("rcap"), 0]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("rb"), [sym("shl"), sym("rcap"), 3]]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("os"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 40]], 0]],
                    [sym("oe"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 48]], 0]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("os"), 0], [sym("u>"), sym("oe"), sym("os")]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("os"), [sym("-"), sym("oe"), sym("os")]]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("as"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 64]], 0]],
                    [sym("ae"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 72]], 0]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("as"), 0], [sym("u>"), sym("ae"), sym("as")]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("as"), [sym("-"), sym("ae"), sym("as")]]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("ns"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 16]], 0]],
                    [sym("ne"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 24]], 0]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("ns"), 0], [sym("u>"), sym("ne"), sym("ns")]],
                    [sym("call-void"), "rt_pal_munmap_raw", sym("ns"), [sym("-"), sym("ne"), sym("ns")]]
                ]
            ],
            [sym("call-void"), "rt_pal_munmap_raw", sym("tc"), 131072]
        ],
        [
            sym("routine"),
            "rt_lib_tc_destroy",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret")]],
                [
                    sym("portable"),
                    [sym("if"), [sym("=="), sym("tc"), 0], [sym("ret")]],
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
                    [sym("call-void"), "rt_lib_lock_release"]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_alloc_tc_raw",
            [[sym("non_main"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 131072]]],
                [sym("if"), [sym("or"), [sym("<="), sym("tc"), 0], [sym("u>"), sym("tc"), -4096]], [sym("ret"), 0]],
                [
                    sym("let"),
                    [[sym("nur"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 4194304]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("nur"), 0], [sym("u>"), sym("nur"), -4096]],
                        [sym("progn"), [sym("call-void"), "rt_pal_munmap_raw", sym("tc"), 131072], [sym("ret"), 0]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tc")], 0, sym("tc")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 16]], 0, sym("nur")],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 24]],
                        0,
                        [sym("+"), sym("nur"), 4194304]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 32]], 0, 4194304],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 80]], 0, 4194304],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 272]], 0, sym("non_main")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0, 3],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70016]], 0, sym("nur")],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 70024]],
                        0,
                        [sym("+"), sym("nur"), 4194304]
                    ],
                    [
                        sym("let"),
                        [[sym("slim"), sym("i64"), [sym("call"), "rt_pal_stack_limit_raw"]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 504]], 0, sym("slim")]
                    ],
                    [sym("ret"), sym("tc")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_init_main_tc",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("nur"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 4194304]]],
                [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("nur"), 0], [sym("u>"), sym("nur"), -4096]],
                    [sym("call-void"), "rt_pal_exit", 1]
                ],
                [sym("tc-store"), sym("nursery-start"), sym("nur")],
                [sym("tc-store"), sym("nursery-end"), [sym("+"), sym("nur"), 4194304]],
                [sym("tc-store"), sym("nursery-size"), 4194304],
                [sym("tc-store"), sym("semi-size"), 4194304],
                [sym("tc-store"), sym("ffi-saved-hp"), sym("nur")],
                [sym("tc-store"), sym("ffi-saved-hl"), [sym("+"), sym("nur"), 4194304]],
                [sym("hp-set"), sym("nur")],
                [sym("hl-set"), [sym("+"), sym("nur"), 4194304]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argc"]], 0, sym("argc")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argv"]], 0, sym("argv")],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]],
                    0,
                    -7046029254386353131
                ],
                [
                    sym("let"),
                    [[sym("tab"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 131072]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("tab"), 0], [sym("u>"), sym("tab"), -4096]],
                        [sym("call-void"), "rt_pal_exit", 1]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0, sym("tab")]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]],
                    0,
                    [sym("+"), [sym("sym-addr"), "rt_str_empty"], 2]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("tv"),
                            sym("val"),
                            [
                                sym("call"),
                                "rt_intern_buf",
                                [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_sym_t"]], 2], 16],
                                1
                            ]
                        ]
                    ],
                    [sym("store"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]], 0, sym("tv")]
                ],
                [sym("tc-store"), sym("ffi-saved-hp"), [sym("hp-get")]],
                [sym("tc-store"), sym("ffi-saved-hl"), [sym("hl-get")]]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_init_globals_on_tc",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]],
                0,
                -7046029254386353131
            ],
            [
                sym("let"),
                [[sym("tab"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 131072]]],
                [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("tab"), 0], [sym("u>"), sym("tab"), -4096]],
                    [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0, sym("tab")]
            ],
            [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]],
                0,
                [sym("+"), [sym("sym-addr"), "rt_str_empty"], 2]
            ],
            [
                sym("let"),
                [
                    [
                        sym("tv"),
                        sym("val"),
                        [
                            sym("call"),
                            "rt_intern_buf",
                            [sym("+"), [sym("-"), [sym("val->i64"), [sym("data"), "rt_d_sym_t"]], 2], 16],
                            1
                        ]
                    ]
                ],
                [sym("store"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]], 0, sym("tv")]
            ],
            [sym("call-void"), "xa_init_program"],
            [sym("call-void"), "rt_freeze_const_globals"]
        ],
        [
            sym("routine"),
            "rt_lib_ensure_init_locked",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), -1]],
                [
                    sym("portable"),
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
                    [sym("call-void"), "rt_pal_init_fsgsbase"],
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
                        [
                            [
                                sym("krc"),
                                sym("i64"),
                                [
                                    sym("call-ext-raw"),
                                    "pthread_key_create",
                                    0,
                                    [sym("sym-addr"), "rt_lib_tc_key"],
                                    [sym("sym-addr"), "rt_lib_tc_destroy"]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("krc"), 0],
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
                        ]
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
                ]
            ]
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
                sym("let"),
                [[sym("rc"), sym("i64"), [sym("call"), "rt_lib_ensure_init_locked"]]],
                [sym("call-void"), "rt_lib_lock_release"],
                [sym("ret"), sym("rc")]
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
                sym("impl"),
                [sym("static"), [sym("ret"), 0]],
                [
                    sym("portable"),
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
                                [sym("tc"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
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
                            [sym("tc0"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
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
                                [[sym("src"), sym("i64"), [sym("call-ext-raw"), "pthread_setspecific", 0, sym("key"), sym("tc")]]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("src"), 0],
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
            [
                sym("impl"),
                [sym("static"), [sym("ret"), 0]],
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
                            [sym("tc"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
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
                            [[sym("rc"), sym("i64"), [sym("call-ext-raw"), "pthread_setspecific", 0, sym("key"), 0]]],
                            [
                                sym("if"),
                                [sym("!="), sym("rc"), 0],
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
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_lib_shutdown",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [sym("static"), [sym("ret"), 0]],
                [
                    sym("portable"),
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
                            [sym("call-ext-raw-void"), "pthread_key_delete", 0, sym("key")]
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
                ]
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
                sym("impl"),
                [sym("static"), [sym("ret"), 0]],
                [
                    sym("portable"),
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
                                        [sym("tc"), sym("i64"), [sym("call-ext-raw"), "pthread_getspecific", 0, sym("key")]]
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
        ]
    ]

# Return the complete list of Alien-S v2 PAL, FFI, and --lib lifecycle runtime routines.
def xa_air_rt_pal_routines():
    return xa_air_rt_pal_concat([
        xa_air_rt_pal_core_routines(),
        xa_air_rt_pal_fs_routines(),
        xa_air_rt_pal_sync_net_routines(),
        xa_air_rt_pal_compat_routines(),
        xa_air_rt_pal_ffi_routines(),
        xa_air_rt_pal_lib_routines()
    ])

