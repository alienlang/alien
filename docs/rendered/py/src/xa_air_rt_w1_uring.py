# [Alien pure view (python) | 37 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Returns static data forms for uring/mmap error strings.
# The 8208-byte (16B-aligned for .bss) spinlock-protected slot table (rt_mmap_tab) is emitted in xa_comp_mod/xa_be_a64_prog_a.
def xa_air_rt_w1u_data():
    return [
        [sym("data"), "rt_d_w1u_bad_vec", "string", "uring: expected vec"],
        [sym("data"), "rt_d_w1u_bad_strv", "string", "uring: expected vec of strings"],
        [sym("data"), "rt_d_w1u_max_batch", "string", "uring: batch exceeds 1024 entries"]
    ]

# Acquire the mmap slot-table spinlock (matches rt_w1s_ux_lock pattern).
def xa_air_rt_w1u_lock_routine():
    return [
        sym("routine"),
        "rt_w1u_lock",
        None,
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_mmap_tab"]]]],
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

# Release the mmap slot-table spinlock.
def xa_air_rt_w1u_unlock_routine():
    return [
        sym("routine"),
        "rt_w1u_unlock",
        None,
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_mmap_tab"]], 0, 0]
    ]

# Slot base address: rt_mmap_tab + 8 + slot_idx * 32.
def xa_air_rt_w1u_slot_addr_routine():
    return [
        sym("routine"),
        "rt_w1u_slot_addr",
        [[sym("idx"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("ret"),
            [sym("+"), [sym("+"), [sym("sym-addr"), "rt_mmap_tab"], 8], [sym("shl"), sym("idx"), 5]]
        ]
    ]

# fd-mmap-ro: fstat-guarded read-only mmap into opaque handle (gen<<8|slot_idx).
def xa_air_rt_w1u_fd_mmap_ro_routine():
    return [
        sym("routine"),
        "rt_b_fd_mmap_ro",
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
                [sym("mlen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("len_v")], 3]],
                [sym("moff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3]]
            ],
            [
                sym("if"),
                [sym("u>"), sym("fd"), 2147483647],
                [sym("ret"), [sym("fix-word"), [sym("shl"), -9, 3]]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("<="), sym("mlen"), 0],
                    [sym("<"), sym("moff"), 0],
                    [sym("!="), [sym("and"), sym("moff"), 4095], 0]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]
            ],
            [
                sym("let"),
                [[sym("st"), sym("ptr"), [sym("alloca"), 48]]],
                [
                    sym("let"),
                    [[sym("src"), sym("i64"), [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")]]],
                    [sym("if"), [sym("!="), sym("src"), 0], [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]],
                    [
                        sym("let*"),
                        [
                            [sym("st_mode"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0]],
                            [sym("st_size"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("!="), [sym("and"), sym("st_mode"), 61440], 32768],
                                [sym("<="), sym("st_size"), 0],
                                [sym("u>"), sym("moff"), sym("st_size")],
                                [sym("u>"), sym("mlen"), [sym("-"), sym("st_size"), sym("moff")]]
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]
                        ],
                        [sym("call-void"), "rt_w1u_lock"],
                        [
                            sym("let*"),
                            [[sym("slot_idx"), sym("i64"), -1], [sym("si"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("<"), sym("si"), 256],
                                [
                                    sym("let"),
                                    [[sym("sa"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("si")]]],
                                    [
                                        sym("if"),
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 0], 0],
                                        [sym("progn"), [sym("set!"), sym("slot_idx"), sym("si")], [sym("break")]]
                                    ]
                                ],
                                [sym("set!"), sym("si"), [sym("+"), sym("si"), 1]]
                            ],
                            [
                                sym("if"),
                                [sym("<"), sym("slot_idx"), 0],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_w1u_unlock"],
                                    [sym("ret"), [sym("fix-word"), [sym("shl"), -24, 3]]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("sa"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("slot_idx")]]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 0, 1],
                                [
                                    sym("let"),
                                    [[sym("gen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16]]],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("gen"), 1],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16, 1]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("gen2"), sym("i64"), [sym("if"), [sym("<"), sym("gen"), 1], 1, sym("gen")]]],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24, 0],
                                        [sym("call-void"), "rt_w1u_unlock"],
                                        [
                                            sym("let"),
                                            [[sym("addr"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("mlen"), 1, 2, sym("fd"), sym("moff")]]],
                                            [
                                                sym("if"),
                                                [sym("<"), sym("addr"), 0],
                                                [
                                                    sym("progn"),
                                                    [sym("call-void"), "rt_w1u_lock"],
                                                    [
                                                        sym("let"),
                                                        [[sym("sa2"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("slot_idx")]]],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 0, 0]
                                                    ],
                                                    [sym("call-void"), "rt_w1u_unlock"],
                                                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("addr"), 3]]]
                                                ],
                                                [
                                                    sym("progn"),
                                                    [sym("sys-void"), sym("madvise"), sym("addr"), sym("mlen"), 3],
                                                    [sym("call-void"), "rt_w1u_lock"],
                                                    [
                                                        sym("let"),
                                                        [[sym("sa3"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("slot_idx")]]],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa3")], 0, sym("addr")],
                                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa3")], 8, sym("mlen")]
                                                    ],
                                                    [sym("call-void"), "rt_w1u_unlock"],
                                                    [
                                                        sym("ret"),
                                                        [sym("fix-word"), [sym("shl"), [sym("or"), [sym("shl"), sym("gen2"), 8], sym("slot_idx")], 3]]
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
        ]
    ]

# Decode and validate opaque mmap handle under lock. Returns base addr (0 if unmapped/reserved/stale).
def xa_air_rt_w1u_handle_decode_routine():
    return [
        sym("routine"),
        "rt_w1u_handle_decode",
        [[sym("handle"), sym("i64")], [sym("out"), sym("ptr")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("slot_idx"), sym("i64"), [sym("and"), sym("handle"), 255]],
                [sym("handle_gen"), sym("i64"), [sym("shr"), sym("handle"), 8]]
            ],
            [sym("if"), [sym("u>="), sym("slot_idx"), 256], [sym("ret"), 0]],
            [
                sym("let"),
                [[sym("sa"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("slot_idx")]]],
                [
                    sym("let*"),
                    [
                        [sym("base"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 0]],
                        [sym("mlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 8]],
                        [sym("gen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("u<="), sym("base"), 1], [sym("!="), sym("gen"), sym("handle_gen")]],
                        [sym("ret"), 0]
                    ],
                    [sym("store"), sym("i64"), sym("out"), 0, sym("mlen")],
                    [sym("ret"), sym("base")]
                ]
            ]
        ]
    ]

# fd-munmap: validate handle, require active_readers == 0, clear slot, bump gen, munmap.
def xa_air_rt_w1u_fd_munmap_routine():
    return [
        sym("routine"),
        "rt_b_fd_munmap",
        [[sym("handle_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 2],
        [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("handle_v")], 7], 0],
            [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]
        ],
        [
            sym("let"),
            [[sym("handle"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("handle_v")], 3]]],
            [sym("if"), [sym("<="), sym("handle"), 0], [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]],
            [sym("call-void"), "rt_w1u_lock"],
            [
                sym("let"),
                [[sym("info"), sym("ptr"), [sym("alloca"), 8]]],
                [
                    sym("let"),
                    [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_handle_decode", sym("handle"), sym("info")]]],
                    [
                        sym("if"),
                        [sym("=="), sym("base"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1u_unlock"],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("slot_idx"), sym("i64"), [sym("and"), sym("handle"), 255]],
                            [sym("sa"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("slot_idx")]],
                            [sym("readers"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("readers"), 0],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1u_unlock"],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), -16, 3]]]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("mlen"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0]],
                                [sym("old_gen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16]]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 0, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 8, 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16, [sym("+"), sym("old_gen"), 1]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24, 0],
                            [sym("call-void"), "rt_w1u_unlock"],
                            [
                                sym("let"),
                                [[sym("rc"), sym("i64"), [sym("sys"), sym("munmap"), sym("base"), sym("mlen")]]],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# fd-mmap-len: returns mapped byte length of handle or -EINVAL.
def xa_air_rt_w1u_fd_mmap_len_routine():
    return [
        sym("routine"),
        "rt_b_fd_mmap_len",
        [[sym("handle_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 2],
        [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("handle_v")], 7], 0],
            [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]
        ],
        [
            sym("let"),
            [[sym("handle"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("handle_v")], 3]]],
            [sym("if"), [sym("<="), sym("handle"), 0], [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]],
            [sym("call-void"), "rt_w1u_lock"],
            [
                sym("let"),
                [[sym("info"), sym("ptr"), [sym("alloca"), 8]]],
                [
                    sym("let"),
                    [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_handle_decode", sym("handle"), sym("info")]]],
                    [
                        sym("if"),
                        [sym("=="), sym("base"), 0],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1u_unlock"],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("mlen"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0]]],
                        [sym("call-void"), "rt_w1u_unlock"],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("mlen"), 3]]]
                    ]
                ]
            ]
        ]
    ]

# Internal: peek handle validity and bounds without holding active_readers (prevents leak across GC alloc).
def xa_air_rt_w1u_check_range_routine():
    return [
        sym("routine"),
        "rt_w1u_check_range",
        [[sym("handle"), sym("i64")], [sym("off"), sym("i64")], [sym("nbytes"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [sym("call-void"), "rt_w1u_lock"],
        [
            sym("let"),
            [[sym("info"), sym("ptr"), [sym("alloca"), 8]]],
            [
                sym("let"),
                [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_handle_decode", sym("handle"), sym("info")]]],
                [
                    sym("if"),
                    [sym("=="), sym("base"), 0],
                    [sym("progn"), [sym("call-void"), "rt_w1u_unlock"], [sym("ret"), 0]]
                ],
                [
                    sym("let"),
                    [[sym("mlen"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0]]],
                    [sym("call-void"), "rt_w1u_unlock"],
                    [
                        sym("ret"),
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("u>"), sym("off"), sym("mlen")],
                                [sym("u>"), sym("nbytes"), [sym("-"), sym("mlen"), sym("off")]]
                            ],
                            0,
                            1
                        ]
                    ]
                ]
            ]
        ]
    ]

# Internal: acquire reader refcount under lock, returning base (0 on failure). Writes mlen to out[0].
def xa_air_rt_w1u_acquire_reader_routine():
    return [
        sym("routine"),
        "rt_w1u_acquire_reader",
        [[sym("handle"), sym("i64")], [sym("out"), sym("ptr")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [sym("call-void"), "rt_w1u_lock"],
        [
            sym("let"),
            [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_handle_decode", sym("handle"), sym("out")]]],
            [
                sym("if"),
                [sym("=="), sym("base"), 0],
                [sym("progn"), [sym("call-void"), "rt_w1u_unlock"], [sym("ret"), 0]]
            ],
            [
                sym("let*"),
                [
                    [sym("slot_idx"), sym("i64"), [sym("and"), sym("handle"), 255]],
                    [sym("sa"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("slot_idx")]],
                    [sym("readers"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24, [sym("+"), sym("readers"), 1]],
                [sym("call-void"), "rt_w1u_unlock"],
                [sym("ret"), sym("base")]
            ]
        ]
    ]

# Internal: release reader refcount under lock.
def xa_air_rt_w1u_release_reader_routine():
    return [
        sym("routine"),
        "rt_w1u_release_reader",
        [[sym("handle"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("slot_idx"), sym("i64"), [sym("and"), sym("handle"), 255]],
                [sym("sa"), sym("i64"), [sym("call"), "rt_w1u_slot_addr", sym("slot_idx")]]
            ],
            [sym("call-void"), "rt_w1u_lock"],
            [
                sym("let"),
                [[sym("readers"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24]]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24, [sym("-"), sym("readers"), 1]]
            ],
            [sym("call-void"), "rt_w1u_unlock"]
        ]
    ]

# fd-mmap-read-u8: bounds-checked copy from mapped region into fresh u8-vec (allocates before acquiring reader).
def xa_air_rt_w1u_fd_mmap_read_u8_routine():
    return [
        sym("routine"),
        "rt_b_fd_mmap_read_u8",
        [[sym("handle_v"), sym("val")], [sym("off_v"), sym("val")], [sym("rlen_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 2],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("handle_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("off_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("rlen_v")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let*"),
            [
                [sym("handle"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("handle_v")], 3]],
                [sym("off"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3]],
                [sym("rlen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("rlen_v")], 3]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("<="), sym("handle"), 0],
                    [sym("<"), sym("off"), 0],
                    [sym("<"), sym("rlen"), 0],
                    [sym("u>"), sym("rlen"), 67108864]
                ],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
            ],
            [
                sym("if"),
                [sym("=="), [sym("call"), "rt_w1u_check_range", sym("handle"), sym("off"), sym("rlen")], 0],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
            ],
            [
                sym("let"),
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
                    ]
                ],
                [sym("if"), [sym("=="), sym("rlen"), 0], [sym("ret"), sym("u8v")]],
                [
                    sym("let"),
                    [[sym("info"), sym("ptr"), [sym("alloca"), 8]]],
                    [
                        sym("let"),
                        [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_acquire_reader", sym("handle"), sym("info")]]],
                        [
                            sym("if"),
                            [sym("=="), sym("base"), 0],
                            [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                        ],
                        [
                            sym("let"),
                            [[sym("mlen"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0]]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("u>"), sym("off"), sym("mlen")],
                                    [sym("u>"), sym("rlen"), [sym("-"), sym("mlen"), sym("off")]]
                                ],
                                [
                                    sym("progn"),
                                    [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                                    [sym("call-void"), "rt_w1s_io_err"],
                                    [sym("ret"), [None]]
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("u8v")], 5], 16]]],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), sym("dst")],
                                    [sym("i64->ptr"), [sym("+"), sym("base"), sym("off")]],
                                    sym("rlen")
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("u8v")], 5]],
                                    8,
                                    sym("rlen")
                                ],
                                [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                                [sym("ret"), sym("u8v")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# fd-mmap-read-i64: bounds-checked 8-byte LE i64 load returning full 64-bit value via rt_i64_to_val.
def xa_air_rt_w1u_fd_mmap_read_i64_routine():
    return [
        sym("routine"),
        "rt_b_fd_mmap_read_i64",
        [[sym("handle_v"), sym("val")], [sym("boff_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 2],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("handle_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("boff_v")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let*"),
            [
                [sym("handle"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("handle_v")], 3]],
                [sym("boff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("boff_v")], 3]]
            ],
            [
                sym("if"),
                [sym("or"), [sym("<="), sym("handle"), 0], [sym("<"), sym("boff"), 0]],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
            ],
            [
                sym("let"),
                [[sym("info"), sym("ptr"), [sym("alloca"), 8]]],
                [
                    sym("let"),
                    [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_acquire_reader", sym("handle"), sym("info")]]],
                    [
                        sym("if"),
                        [sym("=="), sym("base"), 0],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let"),
                        [[sym("mlen"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0]]],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("u>"), sym("boff"), sym("mlen")],
                                [sym("u>"), 8, [sym("-"), sym("mlen"), sym("boff")]]
                            ],
                            [
                                sym("progn"),
                                [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                                [sym("call-void"), "rt_w1s_io_err"],
                                [sym("ret"), [None]]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("v"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("base"), sym("boff")]], 0]
                                ]
                            ],
                            [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                            [sym("ret"), [sym("call"), "rt_i64_to_val", sym("v")]]
                        ]
                    ]
                ]
            ]
        ]
    ]

# fd-mmap-read-i64-vec: bulk copy count i64s from mapped region into fresh i64-vec.
def xa_air_rt_w1u_fd_mmap_read_i64_vec_routine():
    return [
        sym("routine"),
        "rt_b_fd_mmap_read_i64_vec",
        [[sym("handle_v"), sym("val")], [sym("boff_v"), sym("val")], [sym("count_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 2],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("handle_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("boff_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("count_v")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let*"),
            [
                [sym("handle"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("handle_v")], 3]],
                [sym("boff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("boff_v")], 3]],
                [sym("count"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("count_v")], 3]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("<="), sym("handle"), 0],
                    [sym("<"), sym("boff"), 0],
                    [sym("<"), sym("count"), 0],
                    [sym("u>"), sym("count"), 8388608]
                ],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
            ],
            [
                sym("let"),
                [[sym("nbytes"), sym("i64"), [sym("shl"), sym("count"), 3]]],
                [
                    sym("if"),
                    [sym("=="), [sym("call"), "rt_w1u_check_range", sym("handle"), sym("boff"), sym("nbytes")], 0],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("iv"),
                            sym("val"),
                            [
                                sym("call"),
                                "rt_b_i64_vec_make",
                                [sym("fix-word"), [sym("shl"), sym("count"), 3]],
                                [sym("fix-word"), 0]
                            ]
                        ]
                    ],
                    [sym("if"), [sym("=="), sym("nbytes"), 0], [sym("ret"), sym("iv")]],
                    [
                        sym("let"),
                        [[sym("info"), sym("ptr"), [sym("alloca"), 8]]],
                        [
                            sym("let"),
                            [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_acquire_reader", sym("handle"), sym("info")]]],
                            [
                                sym("if"),
                                [sym("=="), sym("base"), 0],
                                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                            ],
                            [
                                sym("let"),
                                [[sym("mlen"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0]]],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("u>"), sym("boff"), sym("mlen")],
                                        [sym("u>"), sym("nbytes"), [sym("-"), sym("mlen"), sym("boff")]]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                                        [sym("call-void"), "rt_w1s_io_err"],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("iv")], 5], 16]],
                                    [sym("i64->ptr"), [sym("+"), sym("base"), sym("boff")]],
                                    sym("nbytes")
                                ],
                                [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                                [sym("ret"), sym("iv")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# fd-mmap-read-f64-vec: bulk copy count IEEE-754 f64s from mapped region into fresh f64-vec (subtag 56).
def xa_air_rt_w1u_fd_mmap_read_f64_vec_routine():
    return [
        sym("routine"),
        "rt_b_fd_mmap_read_f64_vec",
        [[sym("handle_v"), sym("val")], [sym("boff_v"), sym("val")], [sym("count_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 2],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("handle_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("boff_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("count_v")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let*"),
            [
                [sym("handle"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("handle_v")], 3]],
                [sym("boff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("boff_v")], 3]],
                [sym("count"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("count_v")], 3]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("<="), sym("handle"), 0],
                    [sym("<"), sym("boff"), 0],
                    [sym("<"), sym("count"), 0],
                    [sym("u>"), sym("count"), 8388608]
                ],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
            ],
            [
                sym("let"),
                [[sym("nbytes"), sym("i64"), [sym("shl"), sym("count"), 3]]],
                [
                    sym("if"),
                    [sym("=="), [sym("call"), "rt_w1u_check_range", sym("handle"), sym("boff"), sym("nbytes")], 0],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("totb"), sym("i64"), [sym("+"), 16, sym("nbytes")]],
                        [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                    ],
                    [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 56]],
                    [sym("store"), sym("i64"), sym("pp"), 8, sym("count")],
                    [
                        sym("let"),
                        [[sym("fv"), sym("val"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]],
                        [sym("if"), [sym("=="), sym("nbytes"), 0], [sym("ret"), sym("fv")]],
                        [
                            sym("let"),
                            [[sym("info"), sym("ptr"), [sym("alloca"), 8]]],
                            [
                                sym("let"),
                                [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_acquire_reader", sym("handle"), sym("info")]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("base"), 0],
                                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("mlen"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0]]],
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("u>"), sym("boff"), sym("mlen")],
                                            [sym("u>"), sym("nbytes"), [sym("-"), sym("mlen"), sym("boff")]]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                                            [sym("call-void"), "rt_w1s_io_err"],
                                            [sym("ret"), [None]]
                                        ]
                                    ],
                                    [
                                        sym("memcpy"),
                                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("fv")], 5], 16]],
                                        [sym("i64->ptr"), [sym("+"), sym("base"), sym("boff")]],
                                        sym("nbytes")
                                    ],
                                    [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                                    [sym("ret"), sym("fv")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Shared 4-byte-element bulk mmap reader into fresh i32-vec (subtag 184) or f32-vec (subtag 88).
def xa_air_rt_w1u_mmap_read_vec4_routine():
    return [
        sym("routine"),
        "rt_w1u_mmap_read_vec4",
        [
            [sym("handle_v"), sym("val")],
            [sym("boff_v"), sym("val")],
            [sym("count_v"), sym("val")],
            [sym("subtag"), sym("i64")]
        ],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 2],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("handle_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("boff_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("count_v")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let*"),
            [
                [sym("handle"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("handle_v")], 3]],
                [sym("boff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("boff_v")], 3]],
                [sym("count"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("count_v")], 3]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("<="), sym("handle"), 0],
                    [sym("<"), sym("boff"), 0],
                    [sym("<"), sym("count"), 0],
                    [sym("u>"), sym("count"), 16777216]
                ],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
            ],
            [
                sym("let"),
                [[sym("nbytes"), sym("i64"), [sym("shl"), sym("count"), 2]]],
                [
                    sym("if"),
                    [sym("=="), [sym("call"), "rt_w1u_check_range", sym("handle"), sym("boff"), sym("nbytes")], 0],
                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16, sym("nbytes")], 7], -8]],
                        [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                    ],
                    [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], sym("subtag")]],
                    [sym("store"), sym("i64"), sym("pp"), 8, sym("count")],
                    [
                        sym("if"),
                        [sym(">"), sym("nbytes"), 0],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("p"), [sym("-"), sym("totb"), 8]]],
                            0,
                            0
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("vv"), sym("val"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]],
                        [sym("if"), [sym("=="), sym("nbytes"), 0], [sym("ret"), sym("vv")]],
                        [
                            sym("let"),
                            [[sym("info"), sym("ptr"), [sym("alloca"), 8]]],
                            [
                                sym("let"),
                                [[sym("base"), sym("i64"), [sym("call"), "rt_w1u_acquire_reader", sym("handle"), sym("info")]]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("base"), 0],
                                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                                ],
                                [
                                    sym("let"),
                                    [[sym("mlen"), sym("i64"), [sym("load"), sym("i64"), sym("info"), 0]]],
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("u>"), sym("boff"), sym("mlen")],
                                            [sym("u>"), sym("nbytes"), [sym("-"), sym("mlen"), sym("boff")]]
                                        ],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                                            [sym("call-void"), "rt_w1s_io_err"],
                                            [sym("ret"), [None]]
                                        ]
                                    ],
                                    [
                                        sym("memcpy"),
                                        [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("vv")], 5], 16]],
                                        [sym("i64->ptr"), [sym("+"), sym("base"), sym("boff")]],
                                        sym("nbytes")
                                    ],
                                    [sym("call-void"), "rt_w1u_release_reader", sym("handle")],
                                    [sym("ret"), sym("vv")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# fd-mmap-read-i32-vec: bulk copy count little-endian i32s from mapped region into fresh i32-vec (subtag 184).
def xa_air_rt_w1u_fd_mmap_read_i32_vec_routine():
    return [
        sym("routine"),
        "rt_b_fd_mmap_read_i32_vec",
        [[sym("handle_v"), sym("val")], [sym("boff_v"), sym("val")], [sym("count_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("tailcall"), "rt_w1u_mmap_read_vec4", sym("handle_v"), sym("boff_v"), sym("count_v"), 184]
    ]

# fd-mmap-read-f32-vec: bulk copy count IEEE-754 f32s from mapped region into fresh f32-vec (subtag 88).
def xa_air_rt_w1u_fd_mmap_read_f32_vec_routine():
    return [
        sym("routine"),
        "rt_b_fd_mmap_read_f32_vec",
        [[sym("handle_v"), sym("val")], [sym("boff_v"), sym("val")], [sym("count_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("tailcall"), "rt_w1u_mmap_read_vec4", sym("handle_v"), sym("boff_v"), sym("count_v"), 88]
    ]

# uring-probe: test Linux io_uring availability by attempting io_uring_setup and closing.
def xa_air_rt_w1u_uring_probe_routine():
    return [
        sym("routine"),
        "rt_b_uring_probe",
        None,
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 2],
        [
            sym("let"),
            [[sym("params"), sym("ptr"), [sym("alloca"), 120]]],
            [sym("memset"), sym("params"), [sym("trunc"), sym("i8"), 0], 120],
            [
                sym("let"),
                [[sym("fd"), sym("i64"), [sym("sys"), sym("io_uring_setup"), 8, [sym("ptr->i64"), sym("params")]]]],
                [
                    sym("if"),
                    [sym(">="), sym("fd"), 0],
                    [
                        sym("progn"),
                        [sym("sys-void"), sym("close"), sym("fd")],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), 1, 3]]]
                    ],
                    [sym("ret"), [sym("fix-word"), 0]]
                ]
            ]
        ]
    ]

# Internal: perform pwrite64 batch with EINTR/short-write loops and optional fdatasync.
def xa_air_rt_w1u_pwrite_fallback_routine():
    return [
        sym("routine"),
        "rt_w1u_pwrite_fallback",
        [
            [sym("fd"), sym("i64")],
            [sym("n"), sym("i64")],
            [sym("bufs_arr"), sym("i64")],
            [sym("offs_arr"), sym("i64")],
            [sym("lens_arr"), sym("i64")],
            [sym("do_sync"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [[sym("total"), sym("i64"), 0], [sym("i"), sym("i64"), 0]],
            [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [
                    sym("let*"),
                    [
                        [
                            sym("buf"),
                            sym("i64"),
                            [
                                sym("load"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("i"), 8]]],
                                0
                            ]
                        ],
                        [
                            sym("slen"),
                            sym("i64"),
                            [
                                sym("load"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("i"), 8]]],
                                0
                            ]
                        ],
                        [
                            sym("foff"),
                            sym("i64"),
                            [
                                sym("load"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("i"), 8]]],
                                0
                            ]
                        ],
                        [sym("done"), sym("i64"), 0]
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
                                        [sym("+"), sym("foff"), sym("done")]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                            [
                                sym("if"),
                                [sym("<="), sym("rc"), 0],
                                [sym("ret"), [sym("if"), [sym("<"), sym("rc"), 0], sym("rc"), -5]]
                            ],
                            [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rc")]]
                        ]
                    ],
                    [sym("set!"), sym("total"), [sym("+"), sym("total"), sym("done")]]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
            ],
            [
                sym("if"),
                [sym("!="), sym("do_sync"), 0],
                [
                    sym("let"),
                    [[sym("rc"), sym("i64"), -4]],
                    [
                        sym("while"),
                        [sym("=="), sym("rc"), -4],
                        [sym("set!"), sym("rc"), [sym("sys"), sym("fdatasync"), sym("fd")]]
                    ],
                    [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), sym("rc")]]
                ]
            ],
            [sym("ret"), sym("total")]
        ]
    ]

# Internal: perform pread64 batch with EINTR/short-read loops.
def xa_air_rt_w1u_pread_fallback_routine():
    return [
        sym("routine"),
        "rt_w1u_pread_fallback",
        [
            [sym("fd"), sym("i64")],
            [sym("n"), sym("i64")],
            [sym("bufs_arr"), sym("i64")],
            [sym("lens_arr"), sym("i64")],
            [sym("offs_arr"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("i"), sym("i64"), 0]],
            [
                sym("while"),
                [sym("<"), sym("i"), sym("n")],
                [
                    sym("let*"),
                    [
                        [
                            sym("buf"),
                            sym("i64"),
                            [
                                sym("load"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("i"), 8]]],
                                0
                            ]
                        ],
                        [
                            sym("rlen"),
                            sym("i64"),
                            [
                                sym("load"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("i"), 8]]],
                                0
                            ]
                        ],
                        [
                            sym("foff"),
                            sym("i64"),
                            [
                                sym("load"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("i"), 8]]],
                                0
                            ]
                        ],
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
                                        [sym("+"), sym("foff"), sym("done")]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                            [sym("if"), [sym("<"), sym("rc"), 0], [sym("ret"), sym("rc")]],
                            [sym("if"), [sym("=="), sym("rc"), 0], [sym("break")]],
                            [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rc")]]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("i"), 8]]],
                        0,
                        sym("done")
                    ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
            ],
            [sym("ret"), 0]
        ]
    ]

# Internal: real Linux io_uring SQE/CQE batch submission (IORING_OP_WRITE=23 / IORING_OP_READ=22 + FSYNC),
# with transparent fallback to pwrite64/pread64 if io_uring_setup fails or any CQE is short.
def xa_air_rt_w1u_uring_submit_routine():
    return [
        sym("routine"),
        "rt_w1u_uring_submit",
        [
            [sym("fd"), sym("i64")],
            [sym("n"), sym("i64")],
            [sym("bufs_arr"), sym("i64")],
            [sym("offs_arr"), sym("i64")],
            [sym("lens_arr"), sym("i64")],
            [sym("do_sync"), sym("i64")],
            [sym("is_write"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [sym("if"), [sym("u>"), sym("fd"), 2147483647], [sym("ret"), -9]],
        [
            sym("let"),
            [[sym("params"), sym("ptr"), [sym("alloca"), 120]]],
            [sym("memset"), sym("params"), [sym("trunc"), sym("i8"), 0], 120],
            [
                sym("let*"),
                [
                    [sym("req_q"), sym("i64"), [sym("if"), [sym("<"), sym("n"), 8], 8, sym("n")]],
                    [
                        sym("ring_fd"),
                        sym("i64"),
                        [sym("sys"), sym("io_uring_setup"), sym("req_q"), [sym("ptr->i64"), sym("params")]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("ring_fd"), 0],
                    [
                        sym("ret"),
                        [
                            sym("if"),
                            [sym("!="), sym("is_write"), 0],
                            [
                                sym("call"),
                                "rt_w1u_pwrite_fallback",
                                sym("fd"),
                                sym("n"),
                                sym("bufs_arr"),
                                sym("offs_arr"),
                                sym("lens_arr"),
                                sym("do_sync")
                            ],
                            [
                                sym("call"),
                                "rt_w1u_pread_fallback",
                                sym("fd"),
                                sym("n"),
                                sym("bufs_arr"),
                                sym("lens_arr"),
                                sym("offs_arr")
                            ]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("sq_ent"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 0]]],
                        [sym("cq_ent"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 4]]],
                        [sym("feats"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 20]]],
                        [
                            sym("sq_off_tail"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 44]]
                        ],
                        [
                            sym("sq_off_mask"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 48]]
                        ],
                        [
                            sym("sq_off_arr"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 64]]
                        ],
                        [
                            sym("cq_off_head"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 80]]
                        ],
                        [
                            sym("cq_off_tail"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 84]]
                        ],
                        [
                            sym("cq_off_mask"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 88]]
                        ],
                        [
                            sym("cq_off_cqes"),
                            sym("i64"),
                            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 100]]
                        ],
                        [sym("sring_sz"), sym("i64"), [sym("+"), sym("sq_off_arr"), [sym("shl"), sym("sq_ent"), 2]]],
                        [sym("cring_sz"), sym("i64"), [sym("+"), sym("cq_off_cqes"), [sym("shl"), sym("cq_ent"), 4]]],
                        [sym("single_mm"), sym("i64"), [sym("and"), sym("feats"), 1]],
                        [
                            sym("map_s_sz"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("single_mm"), 0], [sym(">"), sym("cring_sz"), sym("sring_sz")]],
                                sym("cring_sz"),
                                sym("sring_sz")
                            ]
                        ],
                        [
                            sym("sq_ptr"),
                            sym("i64"),
                            [sym("sys"), sym("mmap"), 0, sym("map_s_sz"), 3, 32769, sym("ring_fd"), 0]
                        ],
                        [
                            sym("cq_ptr"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("<"), sym("sq_ptr"), 0],
                                -1,
                                [
                                    sym("if"),
                                    [sym("!="), sym("single_mm"), 0],
                                    sym("sq_ptr"),
                                    [sym("sys"), sym("mmap"), 0, sym("cring_sz"), 3, 32769, sym("ring_fd"), 134217728]
                                ]
                            ]
                        ],
                        [sym("sqes_sz"), sym("i64"), [sym("shl"), sym("sq_ent"), 6]],
                        [
                            sym("sqes_ptr"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("<"), sym("cq_ptr"), 0],
                                -1,
                                [sym("sys"), sym("mmap"), 0, sym("sqes_sz"), 3, 32769, sym("ring_fd"), 268435456]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("sq_ptr"), 0],
                            [sym("<"), sym("cq_ptr"), 0],
                            [sym("<"), sym("sqes_ptr"), 0]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym(">="), sym("sqes_ptr"), 0],
                                [sym("sys-void"), sym("munmap"), sym("sqes_ptr"), sym("sqes_sz")]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym(">="), sym("cq_ptr"), 0], [sym("=="), sym("single_mm"), 0]],
                                [sym("sys-void"), sym("munmap"), sym("cq_ptr"), sym("cring_sz")]
                            ],
                            [
                                sym("if"),
                                [sym(">="), sym("sq_ptr"), 0],
                                [sym("sys-void"), sym("munmap"), sym("sq_ptr"), sym("map_s_sz")]
                            ],
                            [sym("sys-void"), sym("close"), sym("ring_fd")],
                            [
                                sym("ret"),
                                [
                                    sym("if"),
                                    [sym("!="), sym("is_write"), 0],
                                    [
                                        sym("call"),
                                        "rt_w1u_pwrite_fallback",
                                        sym("fd"),
                                        sym("n"),
                                        sym("bufs_arr"),
                                        sym("offs_arr"),
                                        sym("lens_arr"),
                                        sym("do_sync")
                                    ],
                                    [
                                        sym("call"),
                                        "rt_w1u_pread_fallback",
                                        sym("fd"),
                                        sym("n"),
                                        sym("bufs_arr"),
                                        sym("lens_arr"),
                                        sym("offs_arr")
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("sq_mask"),
                                sym("i64"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("sq_ptr"), sym("sq_off_mask")]], 0]
                                ]
                            ],
                            [
                                sym("sq_tail"),
                                sym("i64"),
                                [
                                    sym("zext"),
                                    sym("i64"),
                                    [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("sq_ptr"), sym("sq_off_tail")]], 0]
                                ]
                            ],
                            [sym("op_code"), sym("i64"), [sym("if"), [sym("!="), sym("is_write"), 0], 23, 22]],
                            [sym("i"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("n")],
                            [
                                sym("let*"),
                                [
                                    [sym("idx"), sym("i64"), [sym("and"), [sym("+"), sym("sq_tail"), sym("i")], sym("sq_mask")]],
                                    [
                                        sym("sqe"),
                                        sym("ptr"),
                                        [sym("i64->ptr"), [sym("+"), sym("sqes_ptr"), [sym("shl"), sym("idx"), 6]]]
                                    ],
                                    [
                                        sym("buf"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("i"), 8]]],
                                            0
                                        ]
                                    ],
                                    [
                                        sym("slen"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("i"), 8]]],
                                            0
                                        ]
                                    ],
                                    [
                                        sym("foff"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("i"), 8]]],
                                            0
                                        ]
                                    ]
                                ],
                                [sym("memset"), sym("sqe"), [sym("trunc"), sym("i8"), 0], 64],
                                [sym("store"), sym("i8"), sym("sqe"), 0, [sym("trunc"), sym("i8"), sym("op_code")]],
                                [sym("store"), sym("i32"), sym("sqe"), 4, [sym("trunc"), sym("i32"), sym("fd")]],
                                [sym("store"), sym("i64"), sym("sqe"), 8, sym("foff")],
                                [sym("store"), sym("i64"), sym("sqe"), 16, sym("buf")],
                                [sym("store"), sym("i32"), sym("sqe"), 24, [sym("trunc"), sym("i32"), sym("slen")]],
                                [sym("store"), sym("i64"), sym("sqe"), 32, sym("i")],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [
                                        sym("i64->ptr"),
                                        [sym("+"), sym("sq_ptr"), [sym("+"), sym("sq_off_arr"), [sym("shl"), sym("idx"), 2]]]
                                    ],
                                    0,
                                    [sym("trunc"), sym("i32"), sym("idx")]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [
                            sym("store-rel"),
                            sym("i32"),
                            [sym("i64->ptr"), [sym("+"), sym("sq_ptr"), sym("sq_off_tail")]],
                            0,
                            [sym("trunc"), sym("i32"), [sym("+"), sym("sq_tail"), sym("n")]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("erc"), sym("i64"), -4],
                                [sym("got"), sym("i64"), 0],
                                [sym("total"), sym("i64"), 0],
                                [sym("err_rc"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("<"), sym("got"), sym("n")],
                                [
                                    sym("set!"),
                                    sym("erc"),
                                    [
                                        sym("sys"),
                                        sym("io_uring_enter"),
                                        sym("ring_fd"),
                                        [sym("if"), [sym("=="), sym("got"), 0], sym("n"), 0],
                                        [sym("-"), sym("n"), sym("got")],
                                        1,
                                        0,
                                        0
                                    ]
                                ],
                                [sym("if"), [sym("=="), sym("erc"), -4], [sym("continue")]],
                                [
                                    sym("if"),
                                    [sym("<"), sym("erc"), 0],
                                    [sym("progn"), [sym("set!"), sym("err_rc"), sym("erc")], [sym("break")]]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("cq_mask"),
                                            sym("i64"),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("cq_ptr"), sym("cq_off_mask")]], 0]
                                            ]
                                        ],
                                        [
                                            sym("cq_head"),
                                            sym("i64"),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("cq_ptr"), sym("cq_off_head")]], 0]
                                            ]
                                        ],
                                        [
                                            sym("cq_tail"),
                                            sym("i64"),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("cq_ptr"), sym("cq_off_tail")]], 0]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("!="), sym("cq_head"), sym("cq_tail")],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("cidx"), sym("i64"), [sym("and"), sym("cq_head"), sym("cq_mask")]],
                                                [
                                                    sym("cqe"),
                                                    sym("ptr"),
                                                    [
                                                        sym("i64->ptr"),
                                                        [sym("+"), sym("cq_ptr"), [sym("+"), sym("cq_off_cqes"), [sym("shl"), sym("cidx"), 4]]]
                                                    ]
                                                ],
                                                [sym("ud"), sym("i64"), [sym("load"), sym("i64"), sym("cqe"), 0]],
                                                [sym("res"), sym("i64"), [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("cqe"), 8]]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("<"), sym("res"), 0],
                                                [sym("if"), [sym("=="), sym("err_rc"), 0], [sym("set!"), sym("err_rc"), sym("res")]],
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("is_write"), 0],
                                                    [
                                                        sym("let*"),
                                                        [
                                                            [
                                                                sym("want"),
                                                                sym("i64"),
                                                                [
                                                                    sym("load"),
                                                                    sym("i64"),
                                                                    [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("ud"), 8]]],
                                                                    0
                                                                ]
                                                            ],
                                                            [sym("done"), sym("i64"), sym("res")],
                                                            [
                                                                sym("buf"),
                                                                sym("i64"),
                                                                [
                                                                    sym("load"),
                                                                    sym("i64"),
                                                                    [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("ud"), 8]]],
                                                                    0
                                                                ]
                                                            ],
                                                            [
                                                                sym("foff"),
                                                                sym("i64"),
                                                                [
                                                                    sym("load"),
                                                                    sym("i64"),
                                                                    [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("ud"), 8]]],
                                                                    0
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("while"),
                                                            [sym("<"), sym("done"), sym("want")],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [
                                                                        sym("wrc"),
                                                                        sym("i64"),
                                                                        [
                                                                            sym("sys"),
                                                                            sym("pwrite64"),
                                                                            sym("fd"),
                                                                            [sym("+"), sym("buf"), sym("done")],
                                                                            [sym("-"), sym("want"), sym("done")],
                                                                            [sym("+"), sym("foff"), sym("done")]
                                                                        ]
                                                                    ]
                                                                ],
                                                                [sym("if"), [sym("=="), sym("wrc"), -4], [sym("continue")]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("<="), sym("wrc"), 0],
                                                                    [
                                                                        sym("progn"),
                                                                        [sym("set!"), sym("err_rc"), [sym("if"), [sym("<"), sym("wrc"), 0], sym("wrc"), -5]],
                                                                        [sym("break")]
                                                                    ]
                                                                ],
                                                                [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("wrc")]]
                                                            ]
                                                        ],
                                                        [sym("set!"), sym("total"), [sym("+"), sym("total"), sym("done")]]
                                                    ],
                                                    [
                                                        sym("let*"),
                                                        [
                                                            [
                                                                sym("want"),
                                                                sym("i64"),
                                                                [
                                                                    sym("load"),
                                                                    sym("i64"),
                                                                    [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("ud"), 8]]],
                                                                    0
                                                                ]
                                                            ],
                                                            [sym("done"), sym("i64"), sym("res")],
                                                            [
                                                                sym("buf"),
                                                                sym("i64"),
                                                                [
                                                                    sym("load"),
                                                                    sym("i64"),
                                                                    [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("ud"), 8]]],
                                                                    0
                                                                ]
                                                            ],
                                                            [
                                                                sym("foff"),
                                                                sym("i64"),
                                                                [
                                                                    sym("load"),
                                                                    sym("i64"),
                                                                    [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("ud"), 8]]],
                                                                    0
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("and"), [sym(">"), sym("res"), 0], [sym("<"), sym("res"), sym("want")]],
                                                            [
                                                                sym("while"),
                                                                [sym("<"), sym("done"), sym("want")],
                                                                [
                                                                    sym("let"),
                                                                    [
                                                                        [
                                                                            sym("rrc"),
                                                                            sym("i64"),
                                                                            [
                                                                                sym("sys"),
                                                                                sym("pread64"),
                                                                                sym("fd"),
                                                                                [sym("+"), sym("buf"), sym("done")],
                                                                                [sym("-"), sym("want"), sym("done")],
                                                                                [sym("+"), sym("foff"), sym("done")]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [sym("if"), [sym("=="), sym("rrc"), -4], [sym("continue")]],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("<"), sym("rrc"), 0],
                                                                        [sym("progn"), [sym("set!"), sym("err_rc"), sym("rrc")], [sym("break")]]
                                                                    ],
                                                                    [sym("if"), [sym("=="), sym("rrc"), 0], [sym("break")]],
                                                                    [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rrc")]]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("store"),
                                                            sym("i64"),
                                                            [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("ud"), 8]]],
                                                            0,
                                                            sym("done")
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [sym("set!"), sym("cq_head"), [sym("+"), sym("cq_head"), 1]],
                                            [sym("set!"), sym("got"), [sym("+"), sym("got"), 1]]
                                        ]
                                    ],
                                    [
                                        sym("store-rel"),
                                        sym("i32"),
                                        [sym("i64->ptr"), [sym("+"), sym("cq_ptr"), sym("cq_off_head")]],
                                        0,
                                        [sym("trunc"), sym("i32"), sym("cq_head")]
                                    ]
                                ]
                            ],
                            [sym("sys-void"), sym("munmap"), sym("sqes_ptr"), sym("sqes_sz")],
                            [
                                sym("if"),
                                [sym("=="), sym("single_mm"), 0],
                                [sym("sys-void"), sym("munmap"), sym("cq_ptr"), sym("cring_sz")]
                            ],
                            [sym("sys-void"), sym("munmap"), sym("sq_ptr"), sym("map_s_sz")],
                            [sym("sys-void"), sym("close"), sym("ring_fd")],
                            [sym("if"), [sym("<"), sym("err_rc"), 0], [sym("ret"), sym("err_rc")]],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("is_write"), 0], [sym("!="), sym("do_sync"), 0]],
                                [
                                    sym("let"),
                                    [[sym("frc"), sym("i64"), -4]],
                                    [
                                        sym("while"),
                                        [sym("=="), sym("frc"), -4],
                                        [sym("set!"), sym("frc"), [sym("sys"), sym("fdatasync"), sym("fd")]]
                                    ],
                                    [sym("if"), [sym("<"), sym("frc"), 0], [sym("ret"), sym("frc")]]
                                ]
                            ],
                            [sym("ret"), [sym("if"), [sym("!="), sym("is_write"), 0], sym("total"), 0]]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Check vec tag (5) and header kind (104), returning payload pointer or 0 on mismatch.
def xa_air_rt_w1u_check_vec_routine():
    return [
        sym("routine"),
        "rt_w1u_check_vec",
        [[sym("v"), sym("val")], [sym("out"), sym("ptr")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [sym("if"), [sym("!="), [sym("and"), [sym("val->i64"), sym("v")], 7], 5], [sym("ret"), 0]],
        [
            sym("let*"),
            [
                [sym("p"), sym("i64"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0]],
                [sym("kind"), sym("i64"), [sym("and"), sym("hdr"), 248]]
            ],
            [sym("if"), [sym("!="), sym("kind"), 104], [sym("ret"), 0]],
            [
                sym("let"),
                [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 8]]],
                [sym("store"), sym("i64"), sym("out"), 0, sym("n")],
                [sym("ret"), [sym("+"), sym("p"), 16]]
            ]
        ]
    ]

# Internal shared pwrite implementation: rh==0 uses ephemeral ring, rh!=0 uses persistent mapped ring.
# Validates all inputs and prepares stack/mmap scratch BEFORE acquiring persistent ring busy flag.
def xa_air_rt_w1u_pwrite_impl_routine():
    return [
        sym("routine"),
        "rt_w1u_pwrite_impl",
        [
            [sym("rh"), sym("i64")],
            [sym("fd_v"), sym("val")],
            [sym("bufs_v"), sym("val")],
            [sym("offs_v"), sym("val")],
            [sym("sync_v"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [
            sym("let*"),
            [
                [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]],
                [sym("do_sync"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("sync_v")], 3]],
                [sym("binfo"), sym("ptr"), [sym("alloca"), 8]],
                [sym("oinfo"), sym("ptr"), [sym("alloca"), 8]],
                [sym("bufs_data"), sym("i64"), [sym("call"), "rt_w1u_check_vec", sym("bufs_v"), sym("binfo")]],
                [sym("offs_data"), sym("i64"), [sym("call"), "rt_w1u_check_vec", sym("offs_v"), sym("oinfo")]]
            ],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("bufs_data"), 0], [sym("=="), sym("offs_data"), 0]],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1u_bad_vec"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("bn"), sym("i64"), [sym("load"), sym("i64"), sym("binfo"), 0]],
                    [sym("on"), sym("i64"), [sym("load"), sym("i64"), sym("oinfo"), 0]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("bn"), sym("on")],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1u_bad_vec"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("bn"), 1024],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1u_max_batch"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("bn"), 0], [sym("=="), sym("rh"), 0]],
                    [sym("ret"), [sym("fix-word"), 0]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("small_scr"), sym("ptr"), [sym("alloca"), 768]],
                        [sym("use_mm"), sym("i64"), [sym("if"), [sym(">"), sym("bn"), 32], 1, 0]],
                        [
                            sym("mm_ptr"),
                            sym("i64"),
                            [sym("if"), [sym("!="), sym("use_mm"), 0], [sym("call"), "rt_w1s_mmap_anon", 24576, 0], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("use_mm"), 0], [sym("<"), sym("mm_ptr"), 0]],
                        [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("base_s"),
                                sym("i64"),
                                [sym("if"), [sym("!="), sym("use_mm"), 0], sym("mm_ptr"), [sym("ptr->i64"), sym("small_scr")]]
                            ],
                            [sym("stride"), sym("i64"), [sym("if"), [sym("!="), sym("use_mm"), 0], 8192, 256]],
                            [sym("bufs_arr"), sym("i64"), sym("base_s")],
                            [sym("offs_arr"), sym("i64"), [sym("+"), sym("base_s"), sym("stride")]],
                            [sym("lens_arr"), sym("i64"), [sym("+"), sym("base_s"), [sym("*"), sym("stride"), 2]]],
                            [sym("bp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("bufs_v")], 5], 16]],
                            [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("offs_v")], 5], 16]],
                            [sym("i"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("bn")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("bv"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), sym("bp")], [sym("*"), sym("i"), 8]]
                                    ],
                                    [
                                        sym("ov"),
                                        sym("val"),
                                        [sym("load"), sym("val"), [sym("i64->ptr"), sym("op")], [sym("*"), sym("i"), 8]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), [sym("val->i64"), sym("bv")], 7], 2],
                                    [
                                        sym("progn"),
                                        [sym("if"), [sym("!="), sym("use_mm"), 0], [sym("sys-void"), sym("munmap"), sym("mm_ptr"), 24576]],
                                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1u_bad_strv"]],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), [sym("val->i64"), sym("ov")], 7], 0],
                                    [
                                        sym("progn"),
                                        [sym("if"), [sym("!="), sym("use_mm"), 0], [sym("sys-void"), sym("munmap"), sym("mm_ptr"), 24576]],
                                        [sym("call-void"), "rt_err_not_num"],
                                        [sym("ret"), [None]]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [sym("off_i"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("ov")], 3]],
                                        [sym("s_obj"), sym("i64"), [sym("-"), [sym("val->i64"), sym("bv")], 2]],
                                        [sym("s_len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("s_obj")], 8]],
                                        [sym("s_buf"), sym("i64"), [sym("+"), sym("s_obj"), 16]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("<"), sym("off_i"), 0],
                                        [
                                            sym("progn"),
                                            [sym("if"), [sym("!="), sym("use_mm"), 0], [sym("sys-void"), sym("munmap"), sym("mm_ptr"), 24576]],
                                            [sym("call-void"), "rt_w1s_io_err"],
                                            [sym("ret"), [None]]
                                        ]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("i"), 8]]],
                                        0,
                                        sym("s_buf")
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("i"), 8]]],
                                        0,
                                        sym("off_i")
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("i"), 8]]],
                                        0,
                                        sym("s_len")
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("rc"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("rh"), 0],
                                        [
                                            sym("call"),
                                            "rt_w1u_uring_submit",
                                            sym("fd"),
                                            sym("bn"),
                                            sym("bufs_arr"),
                                            sym("offs_arr"),
                                            sym("lens_arr"),
                                            sym("do_sync"),
                                            1
                                        ],
                                        [
                                            sym("call"),
                                            "rt_w1u_ring_acquire_exec",
                                            sym("rh"),
                                            sym("fd"),
                                            sym("bn"),
                                            sym("bufs_arr"),
                                            sym("offs_arr"),
                                            sym("lens_arr"),
                                            sym("do_sync"),
                                            1
                                        ]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("!="), sym("use_mm"), 0], [sym("sys-void"), sym("munmap"), sym("mm_ptr"), 24576]],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
                        ]
                    ]
                ]
            ]
        ]
    ]

# uring-batch-pwrite-sync: validates vec inputs, submits via real io_uring (with pwrite64 fallback).
def xa_air_rt_w1u_uring_batch_pwrite_routine():
    return [
        sym("routine"),
        "rt_b_uring_batch_pwrite_sync",
        [
            [sym("fd_v"), sym("val")],
            [sym("bufs_v"), sym("val")],
            [sym("offs_v"), sym("val")],
            [sym("sync_v"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 4],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("sync_v")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("ret"),
            [sym("call"), "rt_w1u_pwrite_impl", 0, sym("fd_v"), sym("bufs_v"), sym("offs_v"), sym("sync_v")]
        ]
    ]

# Internal shared pread implementation: rh==0 uses ephemeral ring, rh!=0 uses persistent mapped ring.
# Pre-allocates all GC output u8-vec buffers BEFORE acquiring persistent ring busy flag (zero GC while busy=1).
def xa_air_rt_w1u_pread_impl_routine():
    return [
        sym("routine"),
        "rt_w1u_pread_impl",
        [
            [sym("rh"), sym("i64")],
            [sym("fd_v"), sym("val")],
            [sym("lens_v"), sym("val")],
            [sym("offs_v"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [
            sym("let*"),
            [
                [sym("linfo"), sym("ptr"), [sym("alloca"), 8]],
                [sym("oinfo"), sym("ptr"), [sym("alloca"), 8]],
                [sym("lens_data"), sym("i64"), [sym("call"), "rt_w1u_check_vec", sym("lens_v"), sym("linfo")]],
                [sym("offs_data"), sym("i64"), [sym("call"), "rt_w1u_check_vec", sym("offs_v"), sym("oinfo")]]
            ],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("lens_data"), 0], [sym("=="), sym("offs_data"), 0]],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1u_bad_vec"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("fd"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("fd_v")], 3]],
                    [sym("ln"), sym("i64"), [sym("load"), sym("i64"), sym("linfo"), 0]],
                    [sym("on"), sym("i64"), [sym("load"), sym("i64"), sym("oinfo"), 0]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("ln"), sym("on")],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1u_bad_vec"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("ln"), 1024],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_w1u_max_batch"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("ln"), 0], [sym("=="), sym("rh"), 0]],
                    [sym("ret"), [sym("call"), "rt_b_vec", 0, [sym("i64->ptr"), 0]]]
                ],
                [
                    sym("let*"),
                    [[sym("total"), sym("i64"), 0], [sym("vi"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("vi"), sym("ln")],
                        [
                            sym("let*"),
                            [
                                [sym("lp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("lens_v")], 5], 16]],
                                [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("offs_v")], 5], 16]],
                                [
                                    sym("lv"),
                                    sym("val"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), sym("lp")], [sym("*"), sym("vi"), 8]]
                                ],
                                [
                                    sym("ov"),
                                    sym("val"),
                                    [sym("load"), sym("val"), [sym("i64->ptr"), sym("op")], [sym("*"), sym("vi"), 8]]
                                ]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("!="), [sym("and"), [sym("val->i64"), sym("lv")], 7], 0],
                                    [sym("!="), [sym("and"), [sym("val->i64"), sym("ov")], 7], 0]
                                ],
                                [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("rlen"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("lv")], 3]],
                                    [sym("roff"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("ov")], 3]]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<"), sym("rlen"), 0], [sym("<"), sym("roff"), 0]],
                                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                                ],
                                [sym("set!"), sym("total"), [sym("+"), sym("total"), sym("rlen")]],
                                [
                                    sym("if"),
                                    [sym("u>"), sym("total"), 67108864],
                                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("vi"), [sym("+"), sym("vi"), 1]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("vtot"), sym("i64"), [sym("+"), 16, [sym("shl"), sym("ln"), 3]]],
                            [sym("vp"), sym("i64"), [sym("call"), "rt_alloc", sym("vtot")]],
                            [sym("vpp"), sym("ptr"), [sym("i64->ptr"), sym("vp")]]
                        ],
                        [sym("store"), sym("i64"), sym("vpp"), 0, [sym("or"), [sym("shl"), sym("vtot"), 8], 104]],
                        [sym("store"), sym("i64"), sym("vpp"), 8, sym("ln")],
                        [
                            sym("let"),
                            [[sym("ni"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("<"), sym("ni"), sym("ln")],
                                [sym("store"), sym("val"), sym("vpp"), [sym("+"), 16, [sym("*"), sym("ni"), 8]], [None]],
                                [sym("set!"), sym("ni"), [sym("+"), sym("ni"), 1]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("out_v"), sym("val"), [sym("i64->val"), [sym("or"), sym("vp"), 5]]]],
                            [
                                sym("let"),
                                [[sym("ai"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("ai"), sym("ln")],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("lp2"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("lens_v")], 5], 16]],
                                            [
                                                sym("lv2"),
                                                sym("val"),
                                                [sym("load"), sym("val"), [sym("i64->ptr"), sym("lp2")], [sym("*"), sym("ai"), 8]]
                                            ],
                                            [sym("rlen2"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("lv2")], 3]],
                                            [
                                                sym("u8v"),
                                                sym("val"),
                                                [
                                                    sym("call"),
                                                    "rt_b_u8_vec_make",
                                                    [sym("fix-word"), [sym("shl"), sym("rlen2"), 3]],
                                                    [sym("fix-word"), 0]
                                                ]
                                            ],
                                            [sym("out_p"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out_v")], 5], 16]],
                                            [sym("slot_addr"), sym("i64"), [sym("+"), sym("out_p"), [sym("*"), sym("ai"), 8]]]
                                        ],
                                        [sym("store"), sym("val"), [sym("i64->ptr"), sym("slot_addr")], 0, sym("u8v")],
                                        [sym("call-void"), "rt_rem_slot", sym("slot_addr"), [sym("val->i64"), sym("u8v")]]
                                    ],
                                    [sym("set!"), sym("ai"), [sym("+"), sym("ai"), 1]]
                                ]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("small_scr"), sym("ptr"), [sym("alloca"), 768]],
                                    [sym("use_mm"), sym("i64"), [sym("if"), [sym(">"), sym("ln"), 32], 1, 0]],
                                    [
                                        sym("mm_ptr"),
                                        sym("i64"),
                                        [sym("if"), [sym("!="), sym("use_mm"), 0], [sym("call"), "rt_w1s_mmap_anon", 24576, 0], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("use_mm"), 0], [sym("<"), sym("mm_ptr"), 0]],
                                    [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("base_s"),
                                            sym("i64"),
                                            [sym("if"), [sym("!="), sym("use_mm"), 0], sym("mm_ptr"), [sym("ptr->i64"), sym("small_scr")]]
                                        ],
                                        [sym("stride"), sym("i64"), [sym("if"), [sym("!="), sym("use_mm"), 0], 8192, 256]],
                                        [sym("bufs_arr"), sym("i64"), sym("base_s")],
                                        [sym("lens_arr"), sym("i64"), [sym("+"), sym("base_s"), sym("stride")]],
                                        [sym("offs_arr"), sym("i64"), [sym("+"), sym("base_s"), [sym("*"), sym("stride"), 2]]],
                                        [sym("bi"), sym("i64"), 0]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("bi"), sym("ln")],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("out_p"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out_v")], 5], 16]],
                                                [
                                                    sym("u8v"),
                                                    sym("val"),
                                                    [sym("load"), sym("val"), [sym("i64->ptr"), sym("out_p")], [sym("*"), sym("bi"), 8]]
                                                ],
                                                [sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("u8v")], 5], 16]],
                                                [sym("lp3"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("lens_v")], 5], 16]],
                                                [sym("op3"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("offs_v")], 5], 16]],
                                                [
                                                    sym("lv3"),
                                                    sym("val"),
                                                    [sym("load"), sym("val"), [sym("i64->ptr"), sym("lp3")], [sym("*"), sym("bi"), 8]]
                                                ],
                                                [
                                                    sym("ov3"),
                                                    sym("val"),
                                                    [sym("load"), sym("val"), [sym("i64->ptr"), sym("op3")], [sym("*"), sym("bi"), 8]]
                                                ],
                                                [sym("rlen3"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("lv3")], 3]],
                                                [sym("roff3"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("ov3")], 3]]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("bi"), 8]]],
                                                0,
                                                sym("dst")
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("bi"), 8]]],
                                                0,
                                                sym("rlen3")
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("bi"), 8]]],
                                                0,
                                                sym("roff3")
                                            ]
                                        ],
                                        [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1]]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("rc"),
                                                sym("i64"),
                                                [
                                                    sym("if"),
                                                    [sym("=="), sym("rh"), 0],
                                                    [
                                                        sym("call"),
                                                        "rt_w1u_uring_submit",
                                                        sym("fd"),
                                                        sym("ln"),
                                                        sym("bufs_arr"),
                                                        sym("offs_arr"),
                                                        sym("lens_arr"),
                                                        0,
                                                        0
                                                    ],
                                                    [
                                                        sym("call"),
                                                        "rt_w1u_ring_acquire_exec",
                                                        sym("rh"),
                                                        sym("fd"),
                                                        sym("ln"),
                                                        sym("bufs_arr"),
                                                        sym("offs_arr"),
                                                        sym("lens_arr"),
                                                        0,
                                                        0
                                                    ]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("<"), sym("rc"), 0],
                                            [
                                                sym("progn"),
                                                [sym("if"), [sym("!="), sym("use_mm"), 0], [sym("sys-void"), sym("munmap"), sym("mm_ptr"), 24576]],
                                                [sym("call-void"), "rt_w1s_io_err"],
                                                [sym("ret"), [None]]
                                            ]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("ui"), sym("i64"), 0]],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("ui"), sym("ln")],
                                                [
                                                    sym("let*"),
                                                    [
                                                        [sym("out_p2"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out_v")], 5], 16]],
                                                        [
                                                            sym("u8v2"),
                                                            sym("val"),
                                                            [sym("load"), sym("val"), [sym("i64->ptr"), sym("out_p2")], [sym("*"), sym("ui"), 8]]
                                                        ],
                                                        [
                                                            sym("actual"),
                                                            sym("i64"),
                                                            [
                                                                sym("load"),
                                                                sym("i64"),
                                                                [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("ui"), 8]]],
                                                                0
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("store"),
                                                        sym("i64"),
                                                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("u8v2")], 5]],
                                                        8,
                                                        sym("actual")
                                                    ]
                                                ],
                                                [sym("set!"), sym("ui"), [sym("+"), sym("ui"), 1]]
                                            ]
                                        ],
                                        [sym("if"), [sym("!="), sym("use_mm"), 0], [sym("sys-void"), sym("munmap"), sym("mm_ptr"), 24576]],
                                        [sym("ret"), sym("out_v")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# uring-batch-pread-u8: GC-safe batch pread via real io_uring (with pread64 fallback).
def xa_air_rt_w1u_uring_batch_pread_u8_routine():
    return [
        sym("routine"),
        "rt_b_uring_batch_pread_u8",
        [[sym("fd_v"), sym("val")], [sym("lens_v"), sym("val")], [sym("offs_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 2],
        [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [sym("ret"), [sym("call"), "rt_w1u_pread_impl", 0, sym("fd_v"), sym("lens_v"), sym("offs_v")]]
    ]

# Acquire the uring slot-table spinlock.
def xa_air_rt_w1u_uring_lock_routine():
    return [
        sym("routine"),
        "rt_w1u_uring_lock",
        None,
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("lp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_uring_tab"]]]],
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

# Release the uring slot-table spinlock.
def xa_air_rt_w1u_uring_unlock_routine():
    return [
        sym("routine"),
        "rt_w1u_uring_unlock",
        None,
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_uring_tab"]], 0, 0]
    ]

# Uring slot base address: rt_uring_tab + 8 + slot * 128.
def xa_air_rt_w1u_uring_slot_addr_routine():
    return [
        sym("routine"),
        "rt_w1u_uring_slot_addr",
        [[sym("idx"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("ret"),
            [sym("+"), [sym("+"), [sym("sym-addr"), "rt_uring_tab"], 8], [sym("shl"), sym("idx"), 7]]
        ]
    ]

# uring-open: set up and mmap a persistent io_uring ring once (with transparent fallback on ENOSYS/EPERM).
# Slot layout (128B): [0]state [8]gen [16]busy [24]ring_fd [32]sq_ptr [40]sq_sz [48]cq_ptr [56]cq_sz
# [64]sqes_ptr [72]sqes_sz [80]sq_entries [88]packed_sq1 [96]packed_sq2 [104]packed_cq1 [112]cq_cqes [120]single_mm.
def xa_air_rt_w1u_uring_open_routine():
    return [
        sym("routine"),
        "rt_b_uring_open",
        [[sym("entries_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 2],
        [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("entries_v")], 7], 0],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let"),
            [[sym("entries"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("entries_v")], 3]]],
            [
                sym("if"),
                [sym("or"), [sym("<"), sym("entries"), 1], [sym(">"), sym("entries"), 1024]],
                [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]
            ],
            [sym("call-void"), "rt_w1u_uring_lock"],
            [
                sym("let*"),
                [[sym("slot_idx"), sym("i64"), -1], [sym("si"), sym("i64"), 0]],
                [
                    sym("while"),
                    [sym("<"), sym("si"), 64],
                    [
                        sym("let"),
                        [[sym("sa"), sym("i64"), [sym("call"), "rt_w1u_uring_slot_addr", sym("si")]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 0], 0],
                            [sym("progn"), [sym("set!"), sym("slot_idx"), sym("si")], [sym("break")]]
                        ]
                    ],
                    [sym("set!"), sym("si"), [sym("+"), sym("si"), 1]]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("slot_idx"), 0],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_w1u_uring_unlock"],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), -24, 3]]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("sa"), sym("i64"), [sym("call"), "rt_w1u_uring_slot_addr", sym("slot_idx")]],
                        [
                            sym("new_gen"),
                            sym("i64"),
                            [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 8], 1]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 0, 1],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 8, sym("new_gen")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16, 0],
                    [sym("call-void"), "rt_w1u_uring_unlock"],
                    [
                        sym("let"),
                        [[sym("params"), sym("ptr"), [sym("alloca"), 120]]],
                        [sym("memset"), sym("params"), [sym("trunc"), sym("i8"), 0], 120],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("ring_fd"),
                                    sym("i64"),
                                    [sym("sys"), sym("io_uring_setup"), sym("entries"), [sym("ptr->i64"), sym("params")]]
                                ],
                                [sym("ok_fd"), sym("i64"), -1],
                                [sym("sq_ptr"), sym("i64"), 0],
                                [sym("sq_sz"), sym("i64"), 0],
                                [sym("cq_ptr"), sym("i64"), 0],
                                [sym("cq_sz"), sym("i64"), 0],
                                [sym("sqes_ptr"), sym("i64"), 0],
                                [sym("sqes_sz"), sym("i64"), 0],
                                [sym("sq_ent"), sym("i64"), 0],
                                [sym("psq1"), sym("i64"), 0],
                                [sym("psq2"), sym("i64"), 0],
                                [sym("pcq1"), sym("i64"), 0],
                                [sym("cq_cqes"), sym("i64"), 0],
                                [sym("single_mm"), sym("i64"), 0]
                            ],
                            [
                                sym("if"),
                                [sym(">="), sym("ring_fd"), 0],
                                [
                                    sym("let*"),
                                    [
                                        [sym("sqe_n"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 0]]],
                                        [sym("cqe_n"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 4]]],
                                        [sym("feats"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 20]]],
                                        [sym("smm"), sym("i64"), [sym("and"), sym("feats"), 1]],
                                        [sym("sq_tl"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 44]]],
                                        [sym("sq_mk"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 48]]],
                                        [sym("sq_ar"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 64]]],
                                        [sym("cq_hd"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 80]]],
                                        [sym("cq_tl"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 84]]],
                                        [sym("cq_mk"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 88]]],
                                        [sym("cq_cq"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("params"), 100]]],
                                        [sym("ssz0"), sym("i64"), [sym("+"), sym("sq_ar"), [sym("shl"), sym("sqe_n"), 2]]],
                                        [sym("csz0"), sym("i64"), [sym("+"), sym("cq_cq"), [sym("shl"), sym("cqe_n"), 4]]],
                                        [
                                            sym("ssz"),
                                            sym("i64"),
                                            [
                                                sym("if"),
                                                [sym("and"), [sym("!="), sym("smm"), 0], [sym(">"), sym("csz0"), sym("ssz0")]],
                                                sym("csz0"),
                                                sym("ssz0")
                                            ]
                                        ],
                                        [sym("esz"), sym("i64"), [sym("shl"), sym("sqe_n"), 6]],
                                        [sym("sp"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("ssz"), 3, 32769, sym("ring_fd"), 0]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">="), sym("sp"), 0], [sym(">"), sym("sqe_n"), 0]],
                                        [
                                            sym("let"),
                                            [
                                                [
                                                    sym("cp"),
                                                    sym("i64"),
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("smm"), 0],
                                                        sym("sp"),
                                                        [sym("sys"), sym("mmap"), 0, sym("csz0"), 3, 32769, sym("ring_fd"), 134217728]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym(">="), sym("cp"), 0],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("ep"),
                                                            sym("i64"),
                                                            [sym("sys"), sym("mmap"), 0, sym("esz"), 3, 32769, sym("ring_fd"), 268435456]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym(">="), sym("ep"), 0],
                                                        [
                                                            sym("progn"),
                                                            [sym("set!"), sym("ok_fd"), sym("ring_fd")],
                                                            [sym("set!"), sym("sq_ptr"), sym("sp")],
                                                            [sym("set!"), sym("sq_sz"), sym("ssz")],
                                                            [sym("set!"), sym("cq_ptr"), sym("cp")],
                                                            [sym("set!"), sym("cq_sz"), sym("csz0")],
                                                            [sym("set!"), sym("sqes_ptr"), sym("ep")],
                                                            [sym("set!"), sym("sqes_sz"), sym("esz")],
                                                            [sym("set!"), sym("sq_ent"), sym("sqe_n")],
                                                            [sym("set!"), sym("psq1"), [sym("or"), sym("sq_tl"), [sym("shl"), sym("sq_mk"), 32]]],
                                                            [sym("set!"), sym("psq2"), [sym("or"), sym("sq_ar"), [sym("shl"), sym("cq_hd"), 32]]],
                                                            [sym("set!"), sym("pcq1"), [sym("or"), sym("cq_tl"), [sym("shl"), sym("cq_mk"), 32]]],
                                                            [sym("set!"), sym("cq_cqes"), sym("cq_cq")],
                                                            [sym("set!"), sym("single_mm"), sym("smm")]
                                                        ],
                                                        [
                                                            sym("progn"),
                                                            [sym("if"), [sym("=="), sym("smm"), 0], [sym("sys-void"), sym("munmap"), sym("cp"), sym("csz0")]],
                                                            [sym("sys-void"), sym("munmap"), sym("sp"), sym("ssz")],
                                                            [sym("sys-void"), sym("close"), sym("ring_fd")]
                                                        ]
                                                    ]
                                                ],
                                                [
                                                    sym("progn"),
                                                    [sym("sys-void"), sym("munmap"), sym("sp"), sym("ssz")],
                                                    [sym("sys-void"), sym("close"), sym("ring_fd")]
                                                ]
                                            ]
                                        ],
                                        [sym("sys-void"), sym("close"), sym("ring_fd")]
                                    ]
                                ]
                            ],
                            [sym("call-void"), "rt_w1u_uring_lock"],
                            [
                                sym("let"),
                                [[sym("sa2"), sym("i64"), [sym("call"), "rt_w1u_uring_slot_addr", sym("slot_idx")]]],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 24, sym("ok_fd")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 32, sym("sq_ptr")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 40, sym("sq_sz")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 48, sym("cq_ptr")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 56, sym("cq_sz")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 64, sym("sqes_ptr")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 72, sym("sqes_sz")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 80, sym("sq_ent")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 88, sym("psq1")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 96, sym("psq2")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 104, sym("pcq1")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 112, sym("cq_cqes")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 120, sym("single_mm")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa2")], 0, 2],
                                [sym("call-void"), "rt_w1u_uring_unlock"],
                                [
                                    sym("ret"),
                                    [sym("fix-word"), [sym("shl"), [sym("or"), [sym("shl"), sym("new_gen"), 8], sym("slot_idx")], 3]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# uring-close: transition state=3 (closing), wait for busy==0, preserve gen, unmap/close outside lock.
def xa_air_rt_w1u_uring_close_routine():
    return [
        sym("routine"),
        "rt_b_uring_close",
        [[sym("handle_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 2],
        [
            sym("if"),
            [sym("!="), [sym("and"), [sym("val->i64"), sym("handle_v")], 7], 0],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let"),
            [[sym("handle"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("handle_v")], 3]]],
            [sym("if"), [sym("<="), sym("handle"), 0], [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]],
            [
                sym("let*"),
                [
                    [sym("slot_idx"), sym("i64"), [sym("and"), sym("handle"), 255]],
                    [sym("handle_gen"), sym("i64"), [sym("shr"), sym("handle"), 8]]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("slot_idx"), 64],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]
                ],
                [sym("call-void"), "rt_w1u_uring_lock"],
                [
                    sym("let*"),
                    [
                        [sym("sa"), sym("i64"), [sym("call"), "rt_w1u_uring_slot_addr", sym("slot_idx")]],
                        [sym("state"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 0]],
                        [sym("gen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 8]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("!="), sym("state"), 2], [sym("!="), sym("gen"), sym("handle_gen")]],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1u_uring_unlock"],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]
                        ]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 0, 3],
                    [sym("call-void"), "rt_w1u_uring_unlock"],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [sym("call-void"), "rt_w1u_uring_lock"],
                        [
                            sym("if"),
                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16], 0],
                            [sym("break")]
                        ],
                        [sym("call-void"), "rt_w1u_uring_unlock"],
                        [sym("spin-hint")]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("ring_fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24]],
                            [sym("sq_ptr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 32]],
                            [sym("sq_sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 40]],
                            [sym("cq_ptr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 48]],
                            [sym("cq_sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 56]],
                            [sym("sqes_ptr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 64]],
                            [sym("sqes_sz"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 72]],
                            [sym("single_mm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 120]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 32, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 40, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 48, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 56, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 64, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 72, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 80, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 88, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 96, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 104, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 112, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 120, 0],
                        [sym("call-void"), "rt_w1u_uring_unlock"],
                        [
                            sym("if"),
                            [sym(">"), sym("sqes_ptr"), 0],
                            [sym("sys-void"), sym("munmap"), sym("sqes_ptr"), sym("sqes_sz")]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("=="), sym("single_mm"), 0], [sym(">"), sym("cq_ptr"), 0]],
                            [sym("sys-void"), sym("munmap"), sym("cq_ptr"), sym("cq_sz")]
                        ],
                        [
                            sym("if"),
                            [sym(">"), sym("sq_ptr"), 0],
                            [sym("sys-void"), sym("munmap"), sym("sq_ptr"), sym("sq_sz")]
                        ],
                        [sym("if"), [sym(">="), sym("ring_fd"), 0], [sym("sys-void"), sym("close"), sym("ring_fd")]],
                        [sym("ret"), [sym("fix-word"), 0]]
                    ]
                ]
            ]
        ]
    ]

# Internal: execute I/O on the persistent mapped ring via io_uring_enter only (zero setup/mmap/munmap).
# ring_fd<0 falls back to pwrite64/pread64. Handles count > sq_entries via chunking.
# Takes ring_fd + 7 ring metadata fields directly (all i64, reads from slot before call).
def xa_air_rt_w1u_ring_exec_mapped_routine():
    return [
        sym("routine"),
        "rt_w1u_ring_exec_mapped",
        [
            [sym("ring_fd"), sym("i64")],
            [sym("fd"), sym("i64")],
            [sym("n"), sym("i64")],
            [sym("bufs_arr"), sym("i64")],
            [sym("offs_arr"), sym("i64")],
            [sym("lens_arr"), sym("i64")],
            [sym("do_sync"), sym("i64")],
            [sym("is_write"), sym("i64")],
            [sym("rp"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("if"),
            [sym("<"), sym("ring_fd"), 0],
            [
                sym("ret"),
                [
                    sym("if"),
                    [sym("!="), sym("is_write"), 0],
                    [
                        sym("call"),
                        "rt_w1u_pwrite_fallback",
                        sym("fd"),
                        sym("n"),
                        sym("bufs_arr"),
                        sym("offs_arr"),
                        sym("lens_arr"),
                        sym("do_sync")
                    ],
                    [
                        sym("call"),
                        "rt_w1u_pread_fallback",
                        sym("fd"),
                        sym("n"),
                        sym("bufs_arr"),
                        sym("lens_arr"),
                        sym("offs_arr")
                    ]
                ]
            ]
        ],
        [
            sym("let*"),
            [
                [sym("sqes_ptr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rp")], 0]],
                [sym("sq_entries"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rp")], 8]],
                [sym("sq_ptr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rp")], 16]],
                [sym("packed_sq1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rp")], 24]],
                [sym("packed_sq2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rp")], 32]],
                [sym("cq_ptr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rp")], 40]],
                [sym("packed_cq1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rp")], 48]],
                [sym("cq_off_cqes"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("rp")], 56]],
                [sym("sq_off_tail"), sym("i64"), [sym("and"), sym("packed_sq1"), 4294967295]],
                [sym("sq_off_mask"), sym("i64"), [sym("shr"), sym("packed_sq1"), 32]],
                [sym("sq_off_arr"), sym("i64"), [sym("and"), sym("packed_sq2"), 4294967295]],
                [sym("cq_off_head"), sym("i64"), [sym("shr"), sym("packed_sq2"), 32]],
                [sym("cq_off_tail"), sym("i64"), [sym("and"), sym("packed_cq1"), 4294967295]],
                [sym("cq_off_mask"), sym("i64"), [sym("shr"), sym("packed_cq1"), 32]],
                [sym("op_code"), sym("i64"), [sym("if"), [sym("!="), sym("is_write"), 0], 23, 22]],
                [sym("total"), sym("i64"), 0],
                [sym("err_rc"), sym("i64"), 0],
                [sym("base_i"), sym("i64"), 0]
            ],
            [
                sym("while"),
                [sym("and"), [sym("<"), sym("base_i"), sym("n")], [sym("=="), sym("err_rc"), 0]],
                [
                    sym("let*"),
                    [
                        [sym("chunk"), sym("i64"), [sym("-"), sym("n"), sym("base_i")]],
                        [
                            sym("chunk2"),
                            sym("i64"),
                            [sym("if"), [sym("u>"), sym("chunk"), sym("sq_entries")], sym("sq_entries"), sym("chunk")]
                        ],
                        [
                            sym("sq_mask"),
                            sym("i64"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("sq_ptr"), sym("sq_off_mask")]], 0]
                            ]
                        ],
                        [
                            sym("sq_tail"),
                            sym("i64"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("sq_ptr"), sym("sq_off_tail")]], 0]
                            ]
                        ],
                        [sym("ci"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("ci"), sym("chunk2")],
                        [
                            sym("let*"),
                            [
                                [sym("gi"), sym("i64"), [sym("+"), sym("base_i"), sym("ci")]],
                                [sym("idx"), sym("i64"), [sym("and"), [sym("+"), sym("sq_tail"), sym("ci")], sym("sq_mask")]],
                                [
                                    sym("sqe"),
                                    sym("ptr"),
                                    [sym("i64->ptr"), [sym("+"), sym("sqes_ptr"), [sym("shl"), sym("idx"), 6]]]
                                ],
                                [
                                    sym("buf"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("gi"), 8]]],
                                        0
                                    ]
                                ],
                                [
                                    sym("slen"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("gi"), 8]]],
                                        0
                                    ]
                                ],
                                [
                                    sym("foff"),
                                    sym("i64"),
                                    [
                                        sym("load"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("gi"), 8]]],
                                        0
                                    ]
                                ]
                            ],
                            [sym("memset"), sym("sqe"), [sym("trunc"), sym("i8"), 0], 64],
                            [sym("store"), sym("i8"), sym("sqe"), 0, [sym("trunc"), sym("i8"), sym("op_code")]],
                            [sym("store"), sym("i32"), sym("sqe"), 4, [sym("trunc"), sym("i32"), sym("fd")]],
                            [sym("store"), sym("i64"), sym("sqe"), 8, sym("foff")],
                            [sym("store"), sym("i64"), sym("sqe"), 16, sym("buf")],
                            [sym("store"), sym("i32"), sym("sqe"), 24, [sym("trunc"), sym("i32"), sym("slen")]],
                            [sym("store"), sym("i64"), sym("sqe"), 32, sym("ci")],
                            [
                                sym("store"),
                                sym("i32"),
                                [
                                    sym("i64->ptr"),
                                    [sym("+"), sym("sq_ptr"), [sym("+"), sym("sq_off_arr"), [sym("shl"), sym("idx"), 2]]]
                                ],
                                0,
                                [sym("trunc"), sym("i32"), sym("idx")]
                            ]
                        ],
                        [sym("set!"), sym("ci"), [sym("+"), sym("ci"), 1]]
                    ],
                    [
                        sym("store-rel"),
                        sym("i32"),
                        [sym("i64->ptr"), [sym("+"), sym("sq_ptr"), sym("sq_off_tail")]],
                        0,
                        [sym("trunc"), sym("i32"), [sym("+"), sym("sq_tail"), sym("chunk2")]]
                    ],
                    [
                        sym("let"),
                        [[sym("got"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("got"), sym("chunk2")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("erc"),
                                        sym("i64"),
                                        [
                                            sym("sys"),
                                            sym("io_uring_enter"),
                                            sym("ring_fd"),
                                            [sym("if"), [sym("=="), sym("got"), 0], sym("chunk2"), 0],
                                            [sym("-"), sym("chunk2"), sym("got")],
                                            1,
                                            0,
                                            0
                                        ]
                                    ]
                                ],
                                [sym("if"), [sym("=="), sym("erc"), -4], [sym("continue")]],
                                [
                                    sym("if"),
                                    [sym("<"), sym("erc"), 0],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("err_rc"), sym("erc")],
                                        [sym("set!"), sym("got"), sym("chunk2")],
                                        [sym("continue")]
                                    ]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("cq_hd"),
                                            sym("i64"),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("cq_ptr"), sym("cq_off_head")]], 0]
                                            ]
                                        ],
                                        [
                                            sym("cq_tl"),
                                            sym("i64"),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("cq_ptr"), sym("cq_off_tail")]], 0]
                                            ]
                                        ],
                                        [
                                            sym("cq_msk"),
                                            sym("i64"),
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("cq_ptr"), sym("cq_off_mask")]], 0]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("while"),
                                        [sym("!="), sym("cq_hd"), sym("cq_tl")],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("cidx"), sym("i64"), [sym("and"), sym("cq_hd"), sym("cq_msk")]],
                                                [
                                                    sym("cqe"),
                                                    sym("ptr"),
                                                    [
                                                        sym("i64->ptr"),
                                                        [sym("+"), sym("cq_ptr"), [sym("+"), sym("cq_off_cqes"), [sym("shl"), sym("cidx"), 4]]]
                                                    ]
                                                ],
                                                [sym("ud"), sym("i64"), [sym("load"), sym("i64"), sym("cqe"), 0]],
                                                [sym("res"), sym("i64"), [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("cqe"), 8]]],
                                                [sym("gi2"), sym("i64"), [sym("+"), sym("base_i"), sym("ud")]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("u>="), sym("ud"), sym("chunk2")],
                                                [sym("if"), [sym("=="), sym("err_rc"), 0], [sym("set!"), sym("err_rc"), -5]],
                                                [
                                                    sym("if"),
                                                    [sym("<"), sym("res"), 0],
                                                    [sym("if"), [sym("=="), sym("err_rc"), 0], [sym("set!"), sym("err_rc"), sym("res")]],
                                                    [
                                                        sym("if"),
                                                        [sym("!="), sym("is_write"), 0],
                                                        [
                                                            sym("let*"),
                                                            [
                                                                [
                                                                    sym("want"),
                                                                    sym("i64"),
                                                                    [
                                                                        sym("load"),
                                                                        sym("i64"),
                                                                        [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("gi2"), 8]]],
                                                                        0
                                                                    ]
                                                                ],
                                                                [sym("done"), sym("i64"), sym("res")],
                                                                [
                                                                    sym("buf"),
                                                                    sym("i64"),
                                                                    [
                                                                        sym("load"),
                                                                        sym("i64"),
                                                                        [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("gi2"), 8]]],
                                                                        0
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("foff"),
                                                                    sym("i64"),
                                                                    [
                                                                        sym("load"),
                                                                        sym("i64"),
                                                                        [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("gi2"), 8]]],
                                                                        0
                                                                    ]
                                                                ]
                                                            ],
                                                            [
                                                                sym("while"),
                                                                [sym("<"), sym("done"), sym("want")],
                                                                [
                                                                    sym("let"),
                                                                    [
                                                                        [
                                                                            sym("wrc"),
                                                                            sym("i64"),
                                                                            [
                                                                                sym("sys"),
                                                                                sym("pwrite64"),
                                                                                sym("fd"),
                                                                                [sym("+"), sym("buf"), sym("done")],
                                                                                [sym("-"), sym("want"), sym("done")],
                                                                                [sym("+"), sym("foff"), sym("done")]
                                                                            ]
                                                                        ]
                                                                    ],
                                                                    [sym("if"), [sym("=="), sym("wrc"), -4], [sym("continue")]],
                                                                    [
                                                                        sym("if"),
                                                                        [sym("<="), sym("wrc"), 0],
                                                                        [
                                                                            sym("progn"),
                                                                            [sym("set!"), sym("err_rc"), [sym("if"), [sym("<"), sym("wrc"), 0], sym("wrc"), -5]],
                                                                            [sym("break")]
                                                                        ]
                                                                    ],
                                                                    [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("wrc")]]
                                                                ]
                                                            ],
                                                            [sym("set!"), sym("total"), [sym("+"), sym("total"), sym("done")]]
                                                        ],
                                                        [
                                                            sym("let*"),
                                                            [
                                                                [
                                                                    sym("want"),
                                                                    sym("i64"),
                                                                    [
                                                                        sym("load"),
                                                                        sym("i64"),
                                                                        [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("gi2"), 8]]],
                                                                        0
                                                                    ]
                                                                ],
                                                                [sym("done"), sym("i64"), sym("res")],
                                                                [
                                                                    sym("buf"),
                                                                    sym("i64"),
                                                                    [
                                                                        sym("load"),
                                                                        sym("i64"),
                                                                        [sym("i64->ptr"), [sym("+"), sym("bufs_arr"), [sym("*"), sym("gi2"), 8]]],
                                                                        0
                                                                    ]
                                                                ],
                                                                [
                                                                    sym("foff"),
                                                                    sym("i64"),
                                                                    [
                                                                        sym("load"),
                                                                        sym("i64"),
                                                                        [sym("i64->ptr"), [sym("+"), sym("offs_arr"), [sym("*"), sym("gi2"), 8]]],
                                                                        0
                                                                    ]
                                                                ]
                                                            ],
                                                            [
                                                                sym("if"),
                                                                [sym("and"), [sym(">"), sym("res"), 0], [sym("<"), sym("res"), sym("want")]],
                                                                [
                                                                    sym("while"),
                                                                    [sym("<"), sym("done"), sym("want")],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [
                                                                                sym("rrc"),
                                                                                sym("i64"),
                                                                                [
                                                                                    sym("sys"),
                                                                                    sym("pread64"),
                                                                                    sym("fd"),
                                                                                    [sym("+"), sym("buf"), sym("done")],
                                                                                    [sym("-"), sym("want"), sym("done")],
                                                                                    [sym("+"), sym("foff"), sym("done")]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [sym("if"), [sym("=="), sym("rrc"), -4], [sym("continue")]],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("<"), sym("rrc"), 0],
                                                                            [sym("progn"), [sym("set!"), sym("err_rc"), sym("rrc")], [sym("break")]]
                                                                        ],
                                                                        [sym("if"), [sym("=="), sym("rrc"), 0], [sym("break")]],
                                                                        [sym("set!"), sym("done"), [sym("+"), sym("done"), sym("rrc")]]
                                                                    ]
                                                                ]
                                                            ],
                                                            [
                                                                sym("store"),
                                                                sym("i64"),
                                                                [sym("i64->ptr"), [sym("+"), sym("lens_arr"), [sym("*"), sym("gi2"), 8]]],
                                                                0,
                                                                sym("done")
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [sym("set!"), sym("cq_hd"), [sym("+"), sym("cq_hd"), 1]],
                                            [sym("set!"), sym("got"), [sym("+"), sym("got"), 1]]
                                        ],
                                        [
                                            sym("store-rel"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("cq_ptr"), sym("cq_off_head")]],
                                            0,
                                            [sym("trunc"), sym("i32"), sym("cq_hd")]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("base_i"), [sym("+"), sym("base_i"), sym("chunk2")]]
                ]
            ],
            [sym("if"), [sym("<"), sym("err_rc"), 0], [sym("ret"), sym("err_rc")]],
            [
                sym("if"),
                [sym("and"), [sym("!="), sym("is_write"), 0], [sym("!="), sym("do_sync"), 0]],
                [
                    sym("let"),
                    [[sym("frc"), sym("i64"), -4]],
                    [
                        sym("while"),
                        [sym("=="), sym("frc"), -4],
                        [sym("set!"), sym("frc"), [sym("sys"), sym("fdatasync"), sym("fd")]]
                    ],
                    [sym("if"), [sym("<"), sym("frc"), 0], [sym("ret"), sym("frc")]]
                ]
            ],
            [sym("ret"), [sym("if"), [sym("!="), sym("is_write"), 0], sym("total"), 0]]
        ]
    ]

# Internal: validate handle & gen, acquire busy=1 (rejecting -EBUSY if busy), execute mapped ring, release busy=0.
# noguard: zero GC allocations and zero traps can ever occur while busy==1!
def xa_air_rt_w1u_ring_acquire_exec_routine():
    return [
        sym("routine"),
        "rt_w1u_ring_acquire_exec",
        [
            [sym("rh"), sym("i64")],
            [sym("fd"), sym("i64")],
            [sym("n"), sym("i64")],
            [sym("bufs_arr"), sym("i64")],
            [sym("offs_arr"), sym("i64")],
            [sym("lens_arr"), sym("i64")],
            [sym("do_sync"), sym("i64")],
            [sym("is_write"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("slot_idx"), sym("i64"), [sym("and"), sym("rh"), 255]],
                [sym("handle_gen"), sym("i64"), [sym("shr"), sym("rh"), 8]]
            ],
            [
                sym("if"),
                [sym("or"), [sym("<="), sym("rh"), 0], [sym("u>="), sym("slot_idx"), 64]],
                [sym("ret"), -22]
            ],
            [sym("call-void"), "rt_w1u_uring_lock"],
            [
                sym("let*"),
                [
                    [sym("sa"), sym("i64"), [sym("call"), "rt_w1u_uring_slot_addr", sym("slot_idx")]],
                    [sym("state"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 0]],
                    [sym("gen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 8]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), sym("state"), 2], [sym("!="), sym("gen"), sym("handle_gen")]],
                    [sym("progn"), [sym("call-void"), "rt_w1u_uring_unlock"], [sym("ret"), -22]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16], 0],
                    [sym("progn"), [sym("call-void"), "rt_w1u_uring_unlock"], [sym("ret"), -16]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("n"), 0],
                    [sym("progn"), [sym("call-void"), "rt_w1u_uring_unlock"], [sym("ret"), 0]]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16, 1],
                [
                    sym("let*"),
                    [
                        [sym("ring_fd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 24]],
                        [sym("rp"), sym("ptr"), [sym("alloca"), 64]]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("rp"),
                        0,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 64]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("rp"),
                        8,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 80]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("rp"),
                        16,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 32]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("rp"),
                        24,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 88]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("rp"),
                        32,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 96]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("rp"),
                        40,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 48]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("rp"),
                        48,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 104]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("rp"),
                        56,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sa")], 112]
                    ],
                    [sym("call-void"), "rt_w1u_uring_unlock"],
                    [
                        sym("let"),
                        [
                            [
                                sym("rc"),
                                sym("i64"),
                                [
                                    sym("call"),
                                    "rt_w1u_ring_exec_mapped",
                                    sym("ring_fd"),
                                    sym("fd"),
                                    sym("n"),
                                    sym("bufs_arr"),
                                    sym("offs_arr"),
                                    sym("lens_arr"),
                                    sym("do_sync"),
                                    sym("is_write"),
                                    [sym("ptr->i64"), sym("rp")]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_w1u_uring_lock"],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sa")], 16, 0],
                        [sym("call-void"), "rt_w1u_uring_unlock"],
                        [sym("ret"), sym("rc")]
                    ]
                ]
            ]
        ]
    ]

# uring-ring-pwrite-sync: submit batch writes directly on a persistent mapped io_uring ring handle.
def xa_air_rt_w1u_uring_ring_pwrite_sync_routine():
    return [
        sym("routine"),
        "rt_b_uring_ring_pwrite_sync",
        [
            [sym("rh_v"), sym("val")],
            [sym("fd_v"), sym("val")],
            [sym("bufs_v"), sym("val")],
            [sym("offs_v"), sym("val")],
            [sym("sync_v"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 4],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("rh_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("sync_v")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let"),
            [[sym("rh"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("rh_v")], 3]]],
            [sym("if"), [sym("<="), sym("rh"), 0], [sym("ret"), [sym("fix-word"), [sym("shl"), -22, 3]]]],
            [
                sym("ret"),
                [
                    sym("call"),
                    "rt_w1u_pwrite_impl",
                    sym("rh"),
                    sym("fd_v"),
                    sym("bufs_v"),
                    sym("offs_v"),
                    sym("sync_v")
                ]
            ]
        ]
    ]

# uring-ring-pread-u8: submit batch reads directly on a persistent mapped io_uring ring handle.
def xa_air_rt_w1u_uring_ring_pread_u8_routine():
    return [
        sym("routine"),
        "rt_b_uring_ring_pread_u8",
        [
            [sym("rh_v"), sym("val")],
            [sym("fd_v"), sym("val")],
            [sym("lens_v"), sym("val")],
            [sym("offs_v"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("call-void"), "rt_w1s_chk_cap", 2],
        [
            sym("if"),
            [
                sym("or"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("rh_v")], 7], 0],
                [sym("!="), [sym("and"), [sym("val->i64"), sym("fd_v")], 7], 0]
            ],
            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
        ],
        [
            sym("let"),
            [[sym("rh"), sym("i64"), [sym("sar"), [sym("val->i64"), sym("rh_v")], 3]]],
            [
                sym("if"),
                [sym("<="), sym("rh"), 0],
                [sym("progn"), [sym("call-void"), "rt_w1s_io_err"], [sym("ret"), [None]]]
            ],
            [
                sym("ret"),
                [sym("call"), "rt_w1u_pread_impl", sym("rh"), sym("fd_v"), sym("lens_v"), sym("offs_v")]
            ]
        ]
    ]

# Assembles all uring/mmap routines for the runtime linker.
def xa_air_rt_w1u_routines():
    return [
        xa_air_rt_w1u_lock_routine(),
        xa_air_rt_w1u_unlock_routine(),
        xa_air_rt_w1u_slot_addr_routine(),
        xa_air_rt_w1u_fd_mmap_ro_routine(),
        xa_air_rt_w1u_handle_decode_routine(),
        xa_air_rt_w1u_fd_munmap_routine(),
        xa_air_rt_w1u_fd_mmap_len_routine(),
        xa_air_rt_w1u_check_range_routine(),
        xa_air_rt_w1u_acquire_reader_routine(),
        xa_air_rt_w1u_release_reader_routine(),
        xa_air_rt_w1u_fd_mmap_read_u8_routine(),
        xa_air_rt_w1u_fd_mmap_read_i64_routine(),
        xa_air_rt_w1u_fd_mmap_read_i64_vec_routine(),
        xa_air_rt_w1u_fd_mmap_read_f64_vec_routine(),
        xa_air_rt_w1u_mmap_read_vec4_routine(),
        xa_air_rt_w1u_fd_mmap_read_i32_vec_routine(),
        xa_air_rt_w1u_fd_mmap_read_f32_vec_routine(),
        xa_air_rt_w1u_uring_probe_routine(),
        xa_air_rt_w1u_pwrite_fallback_routine(),
        xa_air_rt_w1u_pread_fallback_routine(),
        xa_air_rt_w1u_uring_submit_routine(),
        xa_air_rt_w1u_check_vec_routine(),
        xa_air_rt_w1u_pwrite_impl_routine(),
        xa_air_rt_w1u_uring_batch_pwrite_routine(),
        xa_air_rt_w1u_pread_impl_routine(),
        xa_air_rt_w1u_uring_batch_pread_u8_routine(),
        xa_air_rt_w1u_uring_lock_routine(),
        xa_air_rt_w1u_uring_unlock_routine(),
        xa_air_rt_w1u_uring_slot_addr_routine(),
        xa_air_rt_w1u_uring_open_routine(),
        xa_air_rt_w1u_uring_close_routine(),
        xa_air_rt_w1u_ring_exec_mapped_routine(),
        xa_air_rt_w1u_ring_acquire_exec_routine(),
        xa_air_rt_w1u_uring_ring_pwrite_sync_routine(),
        xa_air_rt_w1u_uring_ring_pread_u8_routine()
    ]

