# [Alien pure view (python) | 38 fns, 0 structs | 0 effectful]
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None

# Shared inline Cheney copy-or-forward AST form for a moving heap pointer `op` (header `chdr`, tag `tg`) stored
# into `[dst-base + dst-off]`. When `maj-p` is non-nil, >= 256 KiB LOS-eligible leaves pause inside the `>= 40` arm.
def xa_air_rt_w1s_gc_copy_slot(op, chdr, tg, dst_base, dst_off, maj_p):
    return [
        sym("if"),
        [sym("!="), chdr, 6152],
        [
            sym("if"),
            [sym("!="), [sym("and"), chdr, 1], 0],
            [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), dst_base],
                dst_off,
                [sym("or"), [sym("-"), chdr, 1], tg]
            ],
            [
                sym("let"),
                [[sym("ctot"), sym("i64"), [sym("shr"), chdr, 8]]],
                [
                    sym("if"),
                    [sym("u>="), sym("ctot"), 40],
                    cons(
                        sym("progn"),
                        append(
                            (
                                [
                                    [
                                        sym("if"),
                                        [sym("u>="), sym("ctot"), 262144],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), [sym("shr"), 2156005508, [sym("shr"), [sym("and"), chdr, 248], 3]], 1], 0],
                                            [sym("ret"), [sym("ptr->i64"), sym("to_p")], sym("scan")]
                                        ]
                                    ]
                                ]
                                if al_truthy(maj_p)
                                else None
                            ),
                            [
                                [sym("store"), sym("i64"), sym("to_p"), 0, chdr],
                                [
                                    sym("let"),
                                    [[sym("off"), sym("i64"), [sym("-"), sym("ctot"), 32]]],
                                    [
                                        sym("while"),
                                        [sym(">"), sym("off"), 8],
                                        [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16],
                                            sym("to_p"),
                                            sym("off"),
                                            [sym("vload"), [sym("vec"), sym("i8"), 16], op, sym("off")]
                                        ],
                                        [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16],
                                            sym("to_p"),
                                            [sym("+"), sym("off"), 16],
                                            [sym("vload"), [sym("vec"), sym("i8"), 16], op, [sym("+"), sym("off"), 16]]
                                        ],
                                        [sym("set!"), sym("off"), [sym("-"), sym("off"), 32]]
                                    ],
                                    [
                                        sym("vstore"),
                                        [sym("vec"), sym("i8"), 16],
                                        sym("to_p"),
                                        8,
                                        [sym("vload"), [sym("vec"), sym("i8"), 16], op, 8]
                                    ],
                                    [
                                        sym("vstore"),
                                        [sym("vec"), sym("i8"), 16],
                                        sym("to_p"),
                                        24,
                                        [sym("vload"), [sym("vec"), sym("i8"), 16], op, 24]
                                    ]
                                ]
                            ]
                        )
                    ),
                    [
                        sym("progn"),
                        [sym("store"), sym("i64"), sym("to_p"), 0, chdr],
                        [
                            sym("if"),
                            [sym("=="), sym("ctot"), 24],
                            [
                                sym("vstore"),
                                [sym("vec"), sym("i8"), 16],
                                sym("to_p"),
                                8,
                                [sym("vload"), [sym("vec"), sym("i8"), 16], op, 8]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("ctot"), 32],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), sym("to_p"), 8, [sym("load"), sym("i64"), op, 8]],
                                    [
                                        sym("vstore"),
                                        [sym("vec"), sym("i8"), 16],
                                        sym("to_p"),
                                        16,
                                        [sym("vload"), [sym("vec"), sym("i8"), 16], op, 16]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("ctot"), 16],
                                    [sym("store"), sym("i64"), sym("to_p"), 8, [sym("load"), sym("i64"), op, 8]]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), op, 0, [sym("or"), [sym("ptr->i64"), sym("to_p")], 1]],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), dst_base],
                    dst_off,
                    [sym("or"), [sym("ptr->i64"), sym("to_p")], tg]
                ],
                [sym("set!"), sym("to_p"), [sym("ptr+"), sym("to_p"), sym("ctot")]]
            ]
        ],
        [
            sym("let"),
            [[sym("np"), sym("i64"), [sym("ptr->i64"), sym("to_p")]]],
            [sym("store"), sym("i64"), sym("to_p"), 0, 6152],
            [
                sym("vstore"),
                [sym("vec"), sym("i8"), 16],
                sym("to_p"),
                8,
                [sym("vload"), [sym("vec"), sym("i8"), 16], op, 8]
            ],
            [sym("store"), sym("i64"), op, 0, [sym("or"), sym("np"), 1]],
            [sym("store"), sym("i64"), [sym("i64->ptr"), dst_base], dst_off, [sym("or"), sym("np"), tg]],
            [sym("set!"), sym("to_p"), [sym("ptr+"), sym("to_p"), 24]]
        ]
    ]

# Single-slot moving-pointer copy helper for zero-spill major Cheney scans (no sbin).
# local
def xa_air_rt_w1s_gc_major_fast_slot(ov_expr, dst_base, dst_off):
    return [
        sym("let"),
        [[sym("ov"), sym("i64"), ov_expr]],
        [
            sym("if"),
            [
                sym("or"),
                [sym("u<"), [sym("-"), sym("ov"), sym("os")], sym("tosz")],
                [sym("u<"), [sym("-"), sym("ov"), sym("ns")], sym("tnsz")]
            ],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7]]],
                [
                    sym("if"),
                    [sym("u<"), [sym("-"), sym("tg"), 1], 6],
                    [
                        sym("let*"),
                        [
                            [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("and"), sym("ov"), -8]]],
                            [sym("chdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0]]
                        ],
                        xa_air_rt_w1s_gc_copy_slot(sym("op"), sym("chdr"), sym("tg"), dst_base, dst_off, True)
                    ]
                ]
            ]
        ]
    ]

# Pair (hdr == 6152) branch of `rt_w1s_gc_scan_major_fast`: zero-spill 2x-MLP across car/cdr (3 copy-slot bodies),
# reloading cdr from L1 after copying car, checking car/cdr aliasing, and keeping `scan` unchanged for LOS pause.
# local
def xa_air_rt_w1s_gc_major_fast_pair():
    return [
        sym("progn"),
        [
            sym("let"),
            [[sym("ov0"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 8]]],
            [
                sym("if"),
                [
                    sym("and"),
                    [
                        sym("or"),
                        [sym("u<"), [sym("-"), sym("ov0"), sym("os")], sym("tosz")],
                        [sym("u<"), [sym("-"), sym("ov0"), sym("ns")], sym("tnsz")]
                    ],
                    [sym("u<"), [sym("-"), [sym("and"), sym("ov0"), 7], 1], 6]
                ],
                [
                    sym("let*"),
                    [
                        [sym("tg0"), sym("i64"), [sym("and"), sym("ov0"), 7]],
                        [sym("op0"), sym("ptr"), [sym("i64->ptr"), [sym("and"), sym("ov0"), -8]]],
                        [sym("chdr0"), sym("i64"), [sym("load"), sym("i64"), sym("op0"), 0]],
                        [sym("chdr1"), sym("i64"), 0]
                    ],
                    [
                        sym("let"),
                        [[sym("ov1p"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 16]]],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("u<"), [sym("-"), sym("ov1p"), sym("os")], sym("tosz")],
                                [sym("u<"), [sym("-"), sym("ov1p"), sym("ns")], sym("tnsz")]
                            ],
                            [
                                sym("if"),
                                [sym("u<"), [sym("-"), [sym("and"), sym("ov1p"), 7], 1], 6],
                                [
                                    sym("set!"),
                                    sym("chdr1"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("and"), sym("ov1p"), -8]], 0]
                                ]
                            ]
                        ]
                    ],
                    xa_air_rt_w1s_gc_copy_slot(sym("op0"), sym("chdr0"), sym("tg0"), sym("scan"), 8, True),
                    [
                        sym("if"),
                        [sym("!="), sym("chdr1"), 0],
                        [
                            sym("let*"),
                            [
                                [sym("ov1"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 16]],
                                [sym("tg1"), sym("i64"), [sym("and"), sym("ov1"), 7]],
                                [sym("op1"), sym("ptr"), [sym("i64->ptr"), [sym("and"), sym("ov1"), -8]]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), [sym("ptr->i64"), sym("op1")], [sym("ptr->i64"), sym("op0")]],
                                [sym("set!"), sym("chdr1"), [sym("load"), sym("i64"), sym("op1"), 0]]
                            ],
                            xa_air_rt_w1s_gc_copy_slot(sym("op1"), sym("chdr1"), sym("tg1"), sym("scan"), 16, True)
                        ]
                    ]
                ],
                xa_air_rt_w1s_gc_major_fast_slot([sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 16], sym("scan"), 16)
            ]
        ],
        [sym("set!"), sym("scan"), [sym("+"), sym("scan"), 24]]
    ]

# Generic (hdr != 6152) branch of `rt_w1s_gc_scan_major_fast`: zero-spill 1-slot loop with fast paths for strings (16),
# HAMT nodes (232), maps (168, root at +16), vectors (104), and closures (32).
# local
def xa_air_rt_w1s_gc_major_fast_generic():
    return [
        sym("let"),
        [
            [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]],
            [sym("sb"), sym("i64"), 0],
            [sym("se"), sym("i64"), 0]
        ],
        [
            sym("if"),
            [sym("=="), sym("sub"), 16],
            [
                sym("progn"),
                [sym("set!"), sym("scan"), [sym("+"), sym("scan"), [sym("shr"), sym("hdr"), 8]]],
                [sym("continue")]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("sub"), 232],
            [
                sym("progn"),
                [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16]],
                [sym("set!"), sym("se"), [sym("+"), sym("scan"), [sym("shr"), sym("hdr"), 8]]]
            ],
            [
                sym("if"),
                [sym("=="), sym("sub"), 168],
                [
                    sym("progn"),
                    [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16]],
                    [sym("set!"), sym("se"), [sym("+"), sym("scan"), 24]]
                ],
                [
                    sym("progn"),
                    [
                        sym("if"),
                        [sym("=="), [sym("and"), [sym("shr"), 577282360, [sym("shr"), sym("sub"), 3]], 1], 0],
                        [
                            sym("progn"),
                            [sym("set!"), sym("scan"), [sym("+"), sym("scan"), [sym("shr"), sym("hdr"), 8]]],
                            [sym("continue")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 104],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 8]]],
                            [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16]],
                            [sym("set!"), sym("se"), [sym("+"), [sym("+"), sym("scan"), 16], [sym("shl"), sym("n"), 3]]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 32],
                            [
                                sym("progn"),
                                [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 32]],
                                [sym("set!"), sym("se"), [sym("+"), sym("scan"), [sym("shr"), sym("hdr"), 8]]]
                            ],
                            [
                                sym("progn"),
                                [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 8]],
                                [sym("set!"), sym("se"), [sym("+"), sym("scan"), 16]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("while"),
            [sym("u<"), sym("sb"), sym("se")],
            xa_air_rt_w1s_gc_major_fast_slot([sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 0], sym("sb"), 0),
            [sym("set!"), sym("sb"), [sym("+"), sym("sb"), 8]]
        ],
        [
            sym("set!"),
            sym("scan"),
            [
                sym("+"),
                sym("scan"),
                [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 0], 8]
            ]
        ]
    ]

# Slot scanner for the sbin major Cheney scanner (zero stack spills): pauses on >= 256 KiB or sbin/LOS hits.
# local
def xa_air_rt_w1s_gc_major_sbin_slot(ov_expr, dst_base, dst_off):
    return [
        sym("let"),
        [[sym("ov"), sym("i64"), ov_expr]],
        [
            sym("if"),
            [
                sym("or"),
                [sym("u<"), [sym("-"), sym("ov"), sym("os")], sym("tosz")],
                [sym("u<"), [sym("-"), sym("ov"), sym("ns")], sym("tnsz")]
            ],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7]]],
                [
                    sym("if"),
                    [sym("u<"), [sym("-"), sym("tg"), 1], 6],
                    [
                        sym("let*"),
                        [
                            [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("and"), sym("ov"), -8]]],
                            [sym("chdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0]]
                        ],
                        xa_air_rt_w1s_gc_copy_slot(sym("op"), sym("chdr"), sym("tg"), dst_base, dst_off, True)
                    ]
                ]
            ],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7]]],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tg"), 2], [sym("=="), sym("tg"), 5]],
                    [
                        sym("let"),
                        [
                            [
                                sym("ohdr"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("and"), sym("ov"), -8]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("!="), [sym("and"), sym("ohdr"), 4], 0],
                                [sym("=="), [sym("and"), sym("ohdr"), 248], 144]
                            ],
                            [sym("ret"), [sym("ptr->i64"), sym("to_p")], sym("scan")]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Pair (hdr == 6152) branch of the call-free sbin major Cheney scanner (TC+69648 has unmarked entries).
def xa_air_rt_w1s_gc_major_sbin_pair():
    return [
        sym("progn"),
        xa_air_rt_w1s_gc_major_sbin_slot([sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 8], sym("scan"), 8),
        xa_air_rt_w1s_gc_major_sbin_slot([sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 16], sym("scan"), 16),
        [sym("set!"), sym("scan"), [sym("+"), sym("scan"), 24]]
    ]

# Generic (hdr != 6152) branch of the call-free sbin major Cheney scanner (TC+69648 has unmarked entries).
def xa_air_rt_w1s_gc_major_sbin_generic():
    return [
        sym("let"),
        [
            [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]],
            [sym("sb"), sym("i64"), 0],
            [sym("se"), sym("i64"), 0]
        ],
        [
            sym("if"),
            [sym("=="), sym("sub"), 16],
            [
                sym("progn"),
                [sym("set!"), sym("scan"), [sym("+"), sym("scan"), [sym("shr"), sym("hdr"), 8]]],
                [sym("continue")]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("sub"), 232],
            [
                sym("progn"),
                [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16]],
                [sym("set!"), sym("se"), [sym("+"), sym("scan"), [sym("shr"), sym("hdr"), 8]]]
            ],
            [
                sym("progn"),
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("shr"), 577282360, [sym("shr"), sym("sub"), 3]], 1], 0],
                    [
                        sym("progn"),
                        [sym("set!"), sym("scan"), [sym("+"), sym("scan"), [sym("shr"), sym("hdr"), 8]]],
                        [sym("continue")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sub"), 104],
                    [
                        sym("let"),
                        [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 8]]],
                        [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16]],
                        [sym("set!"), sym("se"), [sym("+"), [sym("+"), sym("scan"), 16], [sym("shl"), sym("n"), 3]]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 168],
                        [
                            sym("progn"),
                            [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16]],
                            [sym("set!"), sym("se"), [sym("+"), sym("scan"), 24]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 32],
                            [
                                sym("progn"),
                                [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 32]],
                                [sym("set!"), sym("se"), [sym("+"), sym("scan"), [sym("shr"), sym("hdr"), 8]]]
                            ],
                            [
                                sym("progn"),
                                [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 8]],
                                [sym("set!"), sym("se"), [sym("+"), sym("scan"), 16]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("while"),
            [sym("u<"), sym("sb"), sym("se")],
            xa_air_rt_w1s_gc_major_sbin_slot([sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 0], sym("sb"), 0),
            [sym("set!"), sym("sb"), [sym("+"), sym("sb"), 8]]
        ],
        [
            sym("set!"),
            sym("scan"),
            [
                sym("+"),
                sym("scan"),
                [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 0], 8]
            ]
        ]
    ]

# Wraps static pair/generic branches into a call-free leaf major Cheney scanner returning (to_p, pause_obj).
# Pause-protocol invariant: to-space never overlaps [os, os+osz) or [ns, ns+nsz), and rt_w1s_los_reg(is_maj=1)
# registers newly promoted LOS objects already marked, so rescanning a paused object is 100% idempotent.
def xa_air_rt_w1s_gc_wrap_major_fast(name, gen_br, pair_br):
    return [
        sym("routine"),
        name,
        [
            [sym("scan_s"), sym("i64")],
            [sym("to_p_in"), sym("i64")],
            [sym("ns"), sym("i64")],
            [sym("nsz"), sym("i64")],
            [sym("os"), sym("i64")],
            [sym("osz"), sym("i64")]
        ],
        sym("->"),
        [sym("i64"), sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [
                [sym("scan"), sym("i64"), sym("scan_s")],
                [sym("to_p"), sym("ptr"), [sym("i64->ptr"), sym("to_p_in")]],
                [sym("tnsz"), sym("i64"), [sym("and"), [sym("+"), sym("nsz"), 7], -8]],
                [sym("tosz"), sym("i64"), [sym("and"), [sym("+"), sym("osz"), 7], -8]]
            ],
            [
                sym("while"),
                [sym("u<"), sym("scan"), [sym("ptr->i64"), sym("to_p")]],
                [
                    sym("let"),
                    [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 0]]],
                    [sym("if"), [sym("!="), sym("hdr"), 6152], gen_br, pair_br]
                ]
            ],
            [sym("ret"), [sym("ptr->i64"), sym("to_p")], 0]
        ]
    ]

# Builds `rt_w1s_gc_scan_major_fast` (zero-spill 2x-MLP pair + generic scanner) and its `rt_w1s_gc_scan_major_loop` driver.
# local
def xa_air_rt_w1s_rt_w1s_gc_scan_major_loop_forms():
    return [
        xa_air_rt_w1s_gc_wrap_major_fast("rt_w1s_gc_scan_major_fast", xa_air_rt_w1s_gc_major_fast_generic(), xa_air_rt_w1s_gc_major_fast_pair()),
        [
            sym("routine"),
            "rt_w1s_gc_scan_major_loop",
            [
                [sym("scan_s"), sym("i64")],
                [sym("to_p_in"), sym("i64")],
                [sym("ns"), sym("i64")],
                [sym("nsz"), sym("i64")],
                [sym("os"), sym("i64")],
                [sym("osz"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("scan"), sym("i64"), sym("scan_s")],
                    [sym("to_p"), sym("i64"), sym("to_p_in")],
                    [sym("tmp"), sym("ptr"), [sym("alloca"), 8]]
                ],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let-mv"),
                        [[sym("tp"), sym("i64")], [sym("pause"), sym("i64")]],
                        [
                            sym("call"),
                            "rt_w1s_gc_scan_major_fast",
                            sym("scan"),
                            sym("to_p"),
                            sym("ns"),
                            sym("nsz"),
                            sym("os"),
                            sym("osz")
                        ],
                        [sym("if"), [sym("=="), sym("pause"), 0], [sym("ret"), sym("tp")]],
                        [sym("store"), sym("i64"), sym("tmp"), 0, sym("tp")],
                        [
                            sym("set!"),
                            sym("scan"),
                            [
                                sym("call"),
                                "rt_w1s_gc_scan_obj_2gen",
                                sym("pause"),
                                sym("ns"),
                                [sym("+"), sym("ns"), sym("nsz")],
                                sym("os"),
                                [sym("+"), sym("os"), sym("osz")],
                                [sym("ptr->i64"), sym("tmp")],
                                1
                            ]
                        ],
                        [sym("set!"), sym("to_p"), [sym("load"), sym("i64"), sym("tmp"), 0]]
                    ]
                ],
                [sym("ret"), sym("to_p")]
            ]
        ]
    ]

# Part 1 of the xa-air-rt-w1s-gc-arena-routines Alien-S routine bundle: 7 routines.
# local
def xa_air_rt_w1s_gc_arena_routines_part_01():
    return [
        [
            sym("routine"),
            "rt_err_arena_depth",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w1s_arena_depth"]]
        ],
        [
            sym("routine"),
            "rt_w1s_fatal_sb_mem",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 424]], 0, 1],
            [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_w1s_sb_mem"]]
        ],
        [
            sym("routine"),
            "rt_w1s_rem_try_grow",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("cnt"), sym("i64"), [sym("tc-load"), sym("remset-count")]],
                    [sym("cap"), sym("i64"), [sym("tc-load"), sym("remset-cap")]],
                    [sym("buf"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
                    [sym("ncap"), sym("i64"), [sym("if"), [sym("<="), sym("cap"), 0], 512, [sym("shl"), sym("cap"), 1]]],
                    [sym("nbytes"), sym("i64"), [sym("shl"), sym("ncap"), 3]],
                    [sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("nbytes"), 3, 34, -1, 0]]
                ],
                [sym("if"), [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]], [sym("ret"), 0]],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("buf"), 0], [sym(">"), sym("cnt"), 0]],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), sym("m")],
                        [sym("i64->ptr"), sym("buf")],
                        [sym("shl"), sym("cnt"), 3]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("buf"), 0], [sym(">"), sym("cap"), 0]],
                    [sym("sys-void"), sym("munmap"), sym("buf"), [sym("shl"), sym("cap"), 3]]
                ],
                [sym("tc-store"), sym("remset-buf"), sym("m")],
                [sym("tc-store"), sym("remset-cap"), sym("ncap")],
                [sym("ret"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_rem_grow_and_push",
            [[sym("slot_addr"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("call"), "rt_w1s_rem_try_grow"], 0],
                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret")]]
            ],
            [
                sym("let"),
                [[sym("cnt"), sym("i64"), [sym("tc-load"), sym("remset-count")]]],
                [
                    sym("storex"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("tc-load"), sym("remset-buf")]],
                    sym("cnt"),
                    8,
                    0,
                    sym("slot_addr")
                ],
                [sym("tc-store"), sym("remset-count"), [sym("+"), sym("cnt"), 1]]
            ]
        ],
        [
            sym("routine"),
            "rt_rem_slot",
            [[sym("slot_addr"), sym("i64")], [sym("vw"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot_addr")], 0, sym("vw")],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), sym("vw"), 7]]],
                [sym("if"), [sym("u>="), [sym("-"), sym("tg"), 1], 6], [sym("ret")]],
                [
                    sym("let*"),
                    [
                        [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                        [sym("nsz"), sym("i64"), [sym("-"), [sym("tc-load"), sym("nursery-end")], sym("ns")]],
                        [sym("adepth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("adepth"), 0],
                        [
                            sym("progn"),
                            [sym("if"), [sym("u<"), [sym("-"), sym("slot_addr"), sym("ns")], sym("nsz")], [sym("ret")]],
                            [
                                sym("if"),
                                [sym("u>="), [sym("-"), [sym("-"), sym("vw"), sym("tg")], sym("ns")], sym("nsz")],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("obj"), sym("i64"), [sym("-"), sym("vw"), sym("tg")]]],
                            [sym("if"), [sym("u>="), [sym("-"), sym("obj"), sym("ns")], sym("nsz")], [sym("ret")]],
                            [
                                sym("let*"),
                                [
                                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                    [
                                        sym("a0_hp"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 63424]], 0]
                                    ],
                                    [sym("cur_hp"), sym("i64"), [sym("hp-get")]]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("u>="), sym("obj"), sym("a0_hp")], [sym("u<"), sym("obj"), sym("cur_hp")]],
                                    [
                                        sym("let"),
                                        [[sym("abase"), sym("i64"), [sym("tc-load"), sym("arena-base")]]],
                                        [
                                            sym("if"),
                                            [
                                                sym("or"),
                                                [sym("u<"), sym("slot_addr"), sym("abase")],
                                                [sym("u>="), sym("slot_addr"), sym("cur_hp")]
                                            ],
                                            [
                                                sym("let*"),
                                                [
                                                    [
                                                        sym("top_ent"),
                                                        sym("i64"),
                                                        [sym("+"), [sym("+"), sym("tc"), 63424], [sym("shl"), [sym("-"), sym("adepth"), 1], 5]]
                                                    ],
                                                    [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("top_ent")], 16]]
                                                ],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("top_ent")], 16, [sym("or"), sym("fl"), 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("u<"), [sym("-"), sym("slot_addr"), sym("ns")], sym("nsz")], [sym("ret")]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("cnt"), sym("i64"), [sym("tc-load"), sym("remset-count")]],
                            [sym("cap"), sym("i64"), [sym("tc-load"), sym("remset-cap")]],
                            [sym("buf"), sym("i64"), [sym("tc-load"), sym("remset-buf")]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("buf"), 0],
                                [sym(">"), sym("cnt"), 0],
                                [
                                    sym("=="),
                                    [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("buf")], [sym("-"), sym("cnt"), 1], 8, 0],
                                    sym("slot_addr")
                                ]
                            ],
                            [sym("ret")]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("=="), sym("buf"), 0], [sym(">="), sym("cnt"), sym("cap")]],
                            [sym("tailcall"), "rt_w1s_rem_grow_and_push", sym("slot_addr")]
                        ],
                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("buf")], sym("cnt"), 8, 0, sym("slot_addr")],
                        [sym("tc-store"), sym("remset-count"), [sym("+"), sym("cnt"), 1]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_arena_enter",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
                [
                    sym("if"),
                    [sym("!="), sym("depth"), 0],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [sym("u>="), sym("depth"), 64],
                            [sym("progn"), [sym("call-void"), "rt_err_arena_depth"], [sym("ret")]]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                [
                                    sym("ent"),
                                    sym("ptr"),
                                    [sym("i64->ptr"), [sym("+"), [sym("+"), sym("tc"), 63424], [sym("shl"), sym("depth"), 5]]]
                                ],
                                [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                                [sym("caller_fp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("fp-get")]], 0]]
                            ],
                            [sym("store"), sym("i64"), sym("ent"), 0, sym("cur_hp")],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("ent"),
                                8,
                                [
                                    sym("or"),
                                    [
                                        sym("and"),
                                        [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]],
                                        4294967295
                                    ],
                                    [sym("shl"), [sym("tc-load"), sym("remset-count")], 32]
                                ]
                            ],
                            [sym("store"), sym("i64"), sym("ent"), 16, [sym("shl"), [sym("tc-load"), sym("catch-top")], 1]],
                            [sym("store"), sym("i64"), sym("ent"), 24, sym("caller_fp")],
                            [sym("tc-store"), sym("arena-base"), sym("cur_hp")],
                            [sym("tc-store"), sym("arena-depth"), [sym("+"), sym("depth"), 1]],
                            [
                                sym("storex"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), sym("tc"), 72192]],
                                sym("depth"),
                                8,
                                0,
                                [sym("tc-load"), sym("arena-epoch")]
                            ],
                            [sym("tc-store"), sym("arena-epoch"), 0],
                            [sym("ret")]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [sym("ent"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 63424]]],
                        [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                        [sym("caller_fp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("fp-get")]], 0]]
                    ],
                    [sym("store"), sym("i64"), sym("ent"), 0, sym("cur_hp")],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("ent"),
                        8,
                        [
                            sym("or"),
                            [
                                sym("and"),
                                [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]],
                                4294967295
                            ],
                            [sym("shl"), [sym("tc-load"), sym("remset-count")], 32]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("ent"), 16, [sym("shl"), [sym("tc-load"), sym("catch-top")], 1]],
                    [sym("store"), sym("i64"), sym("ent"), 24, sym("caller_fp")],
                    [sym("tc-store"), sym("arena-base"), sym("cur_hp")],
                    [sym("tc-store"), sym("arena-depth"), [sym("+"), sym("depth"), 1]],
                    [
                        sym("if"),
                        [sym("!="), [sym("tc-load"), sym("arena-epoch")], 0],
                        [sym("tc-store"), sym("arena-epoch"), sym("depth")]
                    ],
                    [sym("ret")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_arena_unwind_to",
            [[sym("fp"), sym("i64")], [sym("cb"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("orig_depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]],
                    [sym("depth"), sym("i64"), sym("orig_depth")],
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("arr"), sym("i64"), [sym("+"), sym("tc"), 63424]],
                    [sym("new_abase"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym(">"), sym("depth"), 0],
                    [
                        sym("let*"),
                        [
                            [sym("ent"), sym("i64"), [sym("+"), sym("arr"), [sym("shl"), [sym("-"), sym("depth"), 1], 5]]],
                            [sym("efp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 24]]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), sym("efp"), sym("fp")],
                            [sym("set!"), sym("depth"), [sym("-"), sym("depth"), 1]],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("efp"), sym("fp")],
                                    [sym("!="), sym("cb"), 0],
                                    [
                                        sym("u>="),
                                        [sym("shr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16], 1],
                                        sym("cb")
                                    ]
                                ],
                                [sym("set!"), sym("depth"), [sym("-"), sym("depth"), 1]],
                                [
                                    sym("progn"),
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), sym("ent")],
                                        16,
                                        [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16], 1]
                                    ],
                                    [sym("set!"), sym("new_abase"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 0]],
                                    [sym("break")]
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("<"), sym("depth"), sym("orig_depth")],
                    [sym("call-void"), "rt_w1s_sync_arenas", [sym("+"), sym("arr"), [sym("shl"), sym("depth"), 5]], 0]
                ],
                [sym("tc-store"), sym("arena-depth"), sym("depth")],
                [sym("tc-store"), sym("arena-base"), sym("new_abase")],
                [
                    sym("if"),
                    [sym("and"), [sym("<"), sym("depth"), sym("orig_depth")], [sym(">"), sym("depth"), 0]],
                    [
                        sym("tc-store"),
                        sym("arena-epoch"),
                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("arr"), 8768]], sym("depth"), 8, 0]
                    ]
                ]
            ]
        ]
    ]

# Tree substitution helper: splices dynamically-built peak-tracking forms into quoted routine lists
# at placeholder `'_` (zero extra symbols or static xa_qs_cells .bss in build/alien-compiler).
def xa_air_rt_subst(sym_2, val, x):
    if al_eq(x, sym_2):
        return val
    elif pairp(x):
        return xa_air_rt_subst_l(sym_2, val, x, None)
    else:
        return x

# local
def xa_air_rt_subst_l(sym_2, val, xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_air_rt_subst_l(sym_2, val, tail(xs), cons(xa_air_rt_subst(sym_2, val, head(xs)), acc))

# Second dynamic AST builder (keeps both helpers well below the 150-LOC fn cap; zero static xa_qs_cells).
# local
def xa_air_rt_gc_form_b(k):
    if al_num_eq(k, 0):
        return [
            sym("routine"),
            "rt_w1s_arena_exit_dirty",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("d"), sym("i64"), [sym("tc-load"), sym("arena-depth")]],
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("nd"), sym("i64"), [sym("-"), sym("d"), 1]],
                    [sym("e"), sym("i64"), [sym("+"), [sym("+"), sym("tc"), 63424], [sym("shl"), sym("nd"), 5]]]
                ],
                [sym("call-void"), "rt_w1s_sync_arenas", sym("e"), 0],
                [sym("tc-store"), sym("arena-depth"), sym("nd")],
                [
                    sym("if"),
                    [sym(">"), sym("nd"), 0],
                    [
                        sym("let"),
                        [[sym("o"), sym("i64"), [sym("-"), sym("e"), 32]]],
                        [sym("tc-store"), sym("arena-base"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("o")], 0]],
                        [
                            sym("tc-store"),
                            sym("arena-epoch"),
                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 72192]], sym("nd"), 8, 0]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), sym("o")],
                            16,
                            [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("o")], 16], 1]
                        ],
                        [sym("ret"), sym("v")]
                    ]
                ],
                [sym("tc-store"), sym("arena-base"), 0],
                [
                    sym("tailcall"),
                    "rt_w1s_arena_maybe_shrink",
                    sym("v"),
                    sym("tc"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73768]], 0],
                    0
                ]
            ]
        ]
    elif al_num_eq(k, 1):
        return [
            sym("routine"),
            "rt_w1s_sbin_sweep",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("tb"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0]
                    ],
                    [sym("lv"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("tb"), 0],
                    [
                        sym("let"),
                        [
                            [sym("ln"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tb")], 8]],
                            [sym("ep"), sym("i64"), [sym("+"), sym("tb"), 16]],
                            [sym("i"), sym("i64"), 0],
                            [sym("w"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("ln")],
                            [
                                sym("let"),
                                [[sym("mk"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("i"), 8, 0]]],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), sym("mk"), 1], 0],
                                    [
                                        sym("let"),
                                        [[sym("m"), sym("i64"), [sym("and"), sym("mk"), -2]]],
                                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("w"), 8, 0, sym("m")],
                                        [
                                            sym("set!"),
                                            sym("lv"),
                                            [sym("+"), sym("lv"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0]]
                                        ],
                                        [sym("set!"), sym("w"), [sym("+"), sym("w"), 1]]
                                    ],
                                    [sym("call-void"), "rt_w1s_slab_drop_tc", sym("tc"), sym("mk")]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("w"), 0],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("tb2"),
                                        sym("i64"),
                                        [sym("call"), "rt_w1s_sbin_bytes", [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tb")], 0]]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0, 0],
                                [
                                    sym("impl"),
                                    [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("tb"), sym("tb2")]],
                                    [sym("portable"), [sym("sys-void"), sym("munmap"), sym("tb"), sym("tb2")]]
                                ]
                            ],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tb")], 8, sym("w")],
                                [
                                    sym("if"),
                                    [sym("!="), sym("w"), sym("ln")],
                                    [sym("call-void"), "rt_w1s_sbin_reindex", sym("tb"), sym("w")]
                                ]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]], 0, 0]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69992]], 0, sym("lv")],
                [sym("ret"), sym("lv")]
            ]
        ]
    elif al_num_eq(k, 2):
        return [
            sym("routine"),
            "rt_arena_exit_mv",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("d"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
                [sym("if"), [sym("=="), sym("d"), 0], [sym("ret")]],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [sym("nd"), sym("i64"), [sym("-"), sym("d"), 1]],
                        [sym("a"), sym("i64"), [sym("+"), sym("tc"), 63424]],
                        [
                            sym("nb"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), sym("nd"), 0],
                                0,
                                [
                                    sym("load"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("a"), [sym("shl"), [sym("-"), sym("nd"), 1], 5]]],
                                    0
                                ]
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_w1s_sync_arenas", [sym("+"), sym("a"), [sym("shl"), sym("nd"), 5]], 0],
                    [sym("tc-store"), sym("arena-depth"), sym("nd")],
                    [sym("tc-store"), sym("arena-base"), sym("nb")],
                    [
                        sym("if"),
                        [sym(">"), sym("nd"), 0],
                        [
                            sym("let"),
                            [[sym("o"), sym("i64"), [sym("+"), sym("a"), [sym("shl"), [sym("-"), sym("nd"), 1], 5]]]],
                            [
                                sym("tc-store"),
                                sym("arena-epoch"),
                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 72192]], sym("nd"), 8, 0]
                            ],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("o")],
                                16,
                                [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("o")], 16], 1]
                            ],
                            [sym("ret")]
                        ],
                        [sym("tailcall"), "rt_w1s_nursery_shrink"]
                    ]
                ]
            ]
        ]
    else:
        return [
            sym("routine"),
            "rt_arena_unwind_to_depth",
            [[sym("td"), sym("i64")], [sym("md"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("d"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
                [sym("if"), [sym("u<="), sym("d"), sym("td")], [sym("ret")]],
                [
                    sym("let*"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [sym("a"), sym("i64"), [sym("+"), sym("tc"), 63424]],
                        [sym("dr"), sym("i64"), sym("md")],
                        [sym("k"), sym("i64"), sym("td")]
                    ],
                    [sym("call-void"), "rt_w1s_sync_arenas", [sym("+"), sym("a"), [sym("shl"), sym("td"), 5]], 0],
                    [
                        sym("while"),
                        [sym("<"), sym("k"), sym("d")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("f"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("a"), [sym("shl"), sym("k"), 5]]], 16]
                                ]
                            ],
                            [sym("if"), [sym("!="), [sym("and"), sym("f"), 3], 0], [sym("set!"), sym("dr"), 1]]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                    ],
                    [sym("tc-store"), sym("arena-depth"), sym("td")],
                    [
                        sym("if"),
                        [sym("=="), sym("td"), 0],
                        [sym("progn"), [sym("tc-store"), sym("arena-base"), 0], [sym("ret")]]
                    ],
                    [
                        sym("let"),
                        [[sym("e"), sym("i64"), [sym("+"), sym("a"), [sym("shl"), [sym("-"), sym("td"), 1], 5]]]],
                        [sym("tc-store"), sym("arena-base"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 0]],
                        [
                            sym("tc-store"),
                            sym("arena-epoch"),
                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 72192]], sym("td"), 8, 0]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("dr"), 0],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("e")],
                                16,
                                [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("e")], 16], 1]
                            ]
                        ]
                    ]
                ]
            ]
        ]

# Single dynamic AST builder for Wave 2 GC/LOS/arena peak-tracking forms using TC Page 17 offsets
# (69968=peak-live, 69976=peak-los, 69984=peak-arena, 69992=los-live; zero static xa_qs_cells .bss).
def xa_air_rt_gc_form(k, a, b):
    if al_num_eq(k, 0):
        return [
            sym("let"),
            [
                [sym("x"), sym("i64"), [sym("-"), sym("cur_hp"), sym("saved_hp")]],
                [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69984]]]
            ],
            [
                sym("if"),
                [sym("u>"), sym("x"), [sym("load"), sym("i64"), sym("p"), 0]],
                [sym("store"), sym("i64"), sym("p"), 0, sym("x")]
            ]
        ]
    elif al_num_eq(k, 1):
        return [
            sym("let*"),
            [
                [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69968]]],
                [sym("mbytes"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0]],
                [sym("x"), sym("i64"), [sym("+"), [sym("load"), sym("i64"), sym("p"), 24], sym("mbytes")]],
                [
                    sym("y"),
                    sym("i64"),
                    [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 168]], 0], sym("x")]
                ]
            ],
            [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]],
                0,
                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]], 0], a]
            ],
            [sym("store"), sym("i64"), sym("p"), 24, sym("x")],
            [
                sym("if"),
                [sym("u>"), sym("x"), [sym("load"), sym("i64"), sym("p"), 8]],
                [sym("store"), sym("i64"), sym("p"), 8, sym("x")]
            ],
            [
                sym("if"),
                [sym("u>"), sym("y"), [sym("load"), sym("i64"), sym("p"), 0]],
                [sym("store"), sym("i64"), sym("p"), 0, sym("y")]
            ],
            [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]],
                0,
                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]], 0], 1]
            ]
        ]
    elif al_num_eq(k, 2):
        if al_truthy(b):
            return [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69968]]],
                    [sym("x"), sym("i64"), a],
                    [sym("y"), sym("i64"), [sym("+"), sym("x"), [sym("load"), sym("i64"), sym("p"), 24]]]
                ],
                [sym("tc-store"), sym("gc-bytes-live"), sym("x")],
                [
                    sym("if"),
                    [sym("u>"), sym("y"), [sym("load"), sym("i64"), sym("p"), 0]],
                    [sym("store"), sym("i64"), sym("p"), 0, sym("y")]
                ]
            ]
        else:
            return [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69968]]], [sym("x"), sym("i64"), a]],
                [sym("tc-store"), sym("gc-bytes-live"), sym("x")],
                [
                    sym("if"),
                    [sym("u>"), sym("x"), [sym("load"), sym("i64"), sym("p"), 0]],
                    [sym("store"), sym("i64"), sym("p"), 0, sym("x")]
                ]
            ]
    elif al_num_eq(k, 3):
        return [
            [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69968]]]],
                [
                    sym("if"),
                    [sym("u>"), sym("live_t"), [sym("load"), sym("i64"), sym("p"), 0]],
                    [sym("store"), sym("i64"), sym("p"), 0, sym("live_t")]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("live_los"), [sym("load"), sym("i64"), sym("p"), 8]],
                    [sym("store"), sym("i64"), sym("p"), 8, sym("live_los")]
                ]
            ]
        ]
    elif al_num_eq(k, 4):
        return [
            sym("progn"),
            [sym("store"), sym("i64"), sym("sb"), 2936, [sym("tc-load"), sym("gc-bytes-live")]],
            [
                sym("store"),
                sym("i64"),
                sym("sb"),
                2944,
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69992]], 0]
            ]
        ]
    elif al_num_eq(k, 5):
        return [
            sym("progn"),
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69992]], 0, 0],
            [sym("tc-store"), sym("gc-bytes-live"), 0]
        ]
    elif al_num_eq(k, 6):
        return [
            sym("progn"),
            [sym("tc-store"), sym("gc-bytes-live"), [sym("load"), sym("i64"), sym("sb"), 2936]],
            [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("+"), sym("tc"), 69992]],
                0,
                [sym("load"), sym("i64"), sym("sb"), 2944]
            ]
        ]
    elif al_num_eq(k, 7):
        return [
            sym("routine"),
            "rt_w1s_sync_arenas",
            [[sym("tc"), sym("i64")], [sym("b"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), sym("b"), 0],
                [
                    sym("let"),
                    [
                        [sym("s"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tc")], 0]],
                        [sym("c"), sym("i64"), [sym("hp-get")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("u>="), sym("s"), [sym("tc-load"), sym("nursery-start")]],
                            [sym("u<="), sym("c"), [sym("tc-load"), sym("nursery-end")]],
                            [sym("u>"), sym("c"), sym("s")]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("x"), sym("i64"), [sym("-"), sym("c"), sym("s")]],
                                [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69984]]]
                            ],
                            [
                                sym("if"),
                                [sym("u>"), sym("x"), [sym("load"), sym("i64"), sym("p"), 0]],
                                [sym("store"), sym("i64"), sym("p"), 0, sym("x")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("d"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
                    [
                        sym("if"),
                        [sym("!="), sym("d"), 0],
                        [
                            sym("progn"),
                            [sym("tc-store"), sym("arena-base"), sym("b")],
                            [
                                sym("let"),
                                [[sym("e"), sym("i64"), [sym("+"), sym("tc"), 63424]], [sym("i"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("d")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("e")], 0, sym("b")],
                                    [sym("set!"), sym("e"), [sym("+"), sym("e"), 32]],
                                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    elif al_num_eq(k, 8):
        return xa_air_rt_gc_form_b(0)
    elif al_num_eq(k, 10):
        return xa_air_rt_gc_form_b(1)
    elif al_num_eq(k, 11):
        return xa_air_rt_gc_form_b(2)
    elif al_num_eq(k, 12):
        return xa_air_rt_gc_form_b(3)
    else:
        return [
            sym("if"),
            [sym(">"), [sym("tc-load"), sym("arena-depth")], 0],
            [sym("call-void"), "rt_w1s_sync_arenas", [sym("+"), sym("tc"), 63424], 0]
        ]

# Part 2 of the xa-air-rt-w1s-gc-arena-routines Alien-S routine bundle: 7 routines.
# local
def xa_air_rt_w1s_gc_arena_routines_part_02():
    return cons(
        xa_air_rt_gc_form(7, None, None),
        cons(
            xa_air_rt_gc_form(12, None, None),
            [
                [
                    sym("routine"),
                    "rt_w1s_rlim_ge2",
                    [[sym("need"), sym("i64")]],
                    sym("->"),
                    [sym("i64")],
                    [sym("attrs"), sym("noguard")],
                    [
                        sym("let"),
                        [[sym("rl"), sym("ptr"), [sym("alloca"), 16]], [sym("res"), sym("i64"), 9]],
                        [
                            sym("while"),
                            [sym("!="), sym("res"), 0],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("!="), [sym("sys"), sym("prlimit64"), 0, sym("res"), 0, [sym("ptr->i64"), sym("rl")]], 0],
                                    [sym("u<"), [sym("load"), sym("i64"), sym("rl"), 0], sym("need")]
                                ],
                                [sym("ret"), 0]
                            ],
                            [sym("set!"), sym("res"), [sym("if"), [sym("=="), sym("res"), 9], 2, 0]]
                        ],
                        [sym("ret"), 1]
                    ]
                ],
                [
                    sym("routine"),
                    "rt_w1s_thp_hint",
                    [[sym("base"), sym("i64")], [sym("sz"), sym("i64")], [sym("skip"), sym("i64")]],
                    sym("->"),
                    None,
                    [sym("attrs"), sym("noguard")],
                    [
                        sym("impl"),
                        [
                            sym("linux-kernel"),
                            [
                                sym("let"),
                                [[sym("tcb"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("u>"), sym("sz"), sym("skip")],
                                        [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcb"), 122888]], 0], 0],
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcb"), 123000]], 0], 0],
                                        [
                                            sym("=="),
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0],
                                            0
                                        ]
                                    ],
                                    [
                                        sym("sys-void"),
                                        sym("madvise"),
                                        [sym("+"), sym("base"), sym("skip")],
                                        [sym("-"), sym("sz"), sym("skip")],
                                        14
                                    ]
                                ]
                            ]
                        ],
                        [sym("portable"), [sym("ret")]]
                    ]
                ],
                [
                    sym("routine"),
                    "rt_w1s_thp_hint_heap",
                    [[sym("base"), sym("i64")], [sym("sz"), sym("i64")]],
                    sym("->"),
                    None,
                    [sym("attrs"), sym("noguard")],
                    [
                        sym("tailcall"),
                        "rt_w1s_thp_hint",
                        sym("base"),
                        sym("sz"),
                        [
                            sym("if"),
                            [sym("and"), [sym("u>="), sym("sz"), 16777216], [sym("!="), [sym("tc-load"), sym("non-main")], 0]],
                            0,
                            2097152
                        ]
                    ]
                ],
                [
                    sym("routine"),
                    "rt_w1s_map_nursery",
                    [[sym("sz"), sym("i64")]],
                    sym("->"),
                    [sym("i64")],
                    [sym("attrs"), sym("noguard")],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym(">"), sym("sz"), 0],
                            [sym("u<="), sym("sz"), 1073741824],
                            [
                                sym("=="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0],
                                0
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("rsz"), sym("i64"), [sym("shl"), sym("sz"), 2]]],
                            [
                                sym("if"),
                                [sym("!="), [sym("call"), "rt_w1s_rlim_ge2", [sym("shl"), sym("rsz"), 4]], 0],
                                [
                                    sym("let"),
                                    [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("rsz"), 3, 16418, -1, 0]]],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("m"), 0],
                                        [
                                            sym("progn"),
                                            [sym("call-void"), "rt_w1s_thp_hint", sym("m"), sym("rsz"), 2097152],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0, sym("m")],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_end"]],
                                                0,
                                                [sym("+"), sym("m"), sym("rsz")]
                                            ],
                                            [sym("ret"), sym("m")]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("ret"), [sym("sys"), sym("mmap"), 0, sym("sz"), 3, 34, -1, 0]]
                ],
                [
                    sym("routine"),
                    "rt_w1s_init_heap",
                    [[sym("sz"), sym("i64")]],
                    sym("->"),
                    [sym("i64")],
                    [sym("attrs"), sym("noguard")],
                    [
                        sym("let"),
                        [[sym("sbuf"), sym("ptr"), [sym("alloca"), 8]]],
                        [sym("store"), sym("i64"), sym("sbuf"), 0, -7046029254386353131],
                        [
                            sym("let"),
                            [[sym("got"), sym("i64"), [sym("sys"), sym("getrandom"), [sym("ptr->i64"), sym("sbuf")], 8, 0]]],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]],
                                0,
                                [
                                    sym("if"),
                                    [sym("=="), sym("got"), 8],
                                    [sym("load"), sym("i64"), sym("sbuf"), 0],
                                    -7046029254386353131
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("tab"), sym("i64"), [sym("sys"), sym("mmap"), 0, 135168, 3, 34, -1, 0]]],
                        [sym("if"), [sym("<="), sym("tab"), 0], [sym("ret"), sym("tab")]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0, sym("tab")],
                        [
                            sym("let"),
                            [[sym("nb"), sym("i64"), [sym("call"), "rt_w1s_map_nursery", sym("sz")]]],
                            [
                                sym("if"),
                                [sym(">"), sym("nb"), 0],
                                [sym("call-void"), "rt_w1s_prefault_init", sym("nb"), sym("sz")]
                            ],
                            [sym("ret"), sym("nb")]
                        ]
                    ]
                ]
            ]
        )
    )

# Part 3 of the xa-air-rt-w1s-gc-arena-routines Alien-S routine bundle: 6 routines.
# local
def xa_air_rt_w1s_gc_arena_routines_part_03():
    return [[sym("routine"), "rt_w1s_arena_grow_at", [[sym("need"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("if"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2], [sym("ret"), 0]], [
        sym("let*"),
        [
            [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
            [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
            [sym("step"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
            [
                sym("rb"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0]
            ],
            [
                sym("re0"),
                sym("i64"),
                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_end"]], 0]
            ]
        ],
        [
            sym("if"),
            [
                sym("or"),
                [sym("=="), sym("rb"), 0],
                [sym("!="), sym("ns"), sym("rb")],
                [sym("!="), [sym("hl-get")], sym("ne")],
                [sym("<="), sym("step"), 0],
                [sym("u<="), sym("re0"), sym("ns")],
                [sym("u<="), sym("need"), sym("ne")]
            ],
            [sym("ret"), 0]
        ],
        [
            sym("let"),
            [
                [
                    sym("re"),
                    sym("i64"),
                    [sym("+"), sym("ns"), [sym("call"), "rt_w1s_clamp_cap", [sym("-"), sym("re0"), sym("ns")]]]
                ]
            ],
            [sym("if"), [sym("u>"), sym("need"), sym("re")], [sym("ret"), 0]],
            [
                sym("let*"),
                [
                    [sym("tcb"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("t73"), sym("i64"), [sym("+"), sym("tcb"), 73760]],
                    [sym("hwm"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("t73")], 0]],
                    [sym("cur"), sym("i64"), [sym("-"), sym("ne"), sym("ns")]],
                    [sym("nne"), sym("i64"), sym("ne")]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("t73")], 8], 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("t73")], 8, sym("ne")]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("u<"), sym("cur"), sym("step")], [sym(">"), sym("cur"), 0]],
                    [
                        sym("let*"),
                        [
                            [
                                sym("warm"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("and"), [sym("u>"), sym("hwm"), sym("ne")], [sym("u<="), sym("hwm"), sym("re")]],
                                    [sym("-"), sym("hwm"), sym("ns")],
                                    sym("cur")
                                ]
                            ],
                            [
                                sym("tgt"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("u>="), sym("cur"), 8388608],
                                        [sym("u>"), [sym("-"), sym("need"), sym("ns")], 8388608]
                                    ],
                                    sym("step"),
                                    sym("warm")
                                ]
                            ]
                        ],
                        [
                            sym("while"),
                            [
                                sym("and"),
                                [sym("u<"), sym("tgt"), sym("step")],
                                [sym("u<"), [sym("+"), sym("ns"), sym("tgt")], sym("need")]
                            ],
                            [sym("set!"), sym("tgt"), [sym("shl"), sym("tgt"), 1]]
                        ],
                        [sym("if"), [sym("u>"), sym("tgt"), sym("step")], [sym("set!"), sym("tgt"), sym("step")]],
                        [sym("set!"), sym("nne"), [sym("+"), sym("ns"), sym("tgt")]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u<"), sym("nne"), sym("need")],
                    [
                        sym("let"),
                        [[sym("rem"), sym("i64"), [sym("-"), sym("need"), sym("nne")]]],
                        [
                            sym("if"),
                            [sym("u<"), sym("rem"), [sym("shr"), sym("step"), 2]],
                            [
                                sym("let*"),
                                [
                                    [sym("base_e"), sym("i64"), [sym("+"), sym("ns"), sym("step")]],
                                    [sym("tail"), sym("i64"), [sym("-"), sym("nne"), sym("base_e")]],
                                    [
                                        sym("ts"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("u>"), sym("nne"), sym("base_e")], [sym("u>"), sym("tail"), 262144]],
                                            sym("tail"),
                                            262144
                                        ]
                                    ]
                                ],
                                [
                                    sym("while"),
                                    [sym("and"), [sym("u<"), sym("ts"), sym("step")], [sym("u<"), sym("ts"), sym("rem")]],
                                    [sym("set!"), sym("ts"), [sym("shl"), sym("ts"), 1]]
                                ],
                                [
                                    sym("set!"),
                                    sym("nne"),
                                    [sym("+"), sym("nne"), [sym("if"), [sym("u>"), sym("ts"), sym("step")], sym("step"), sym("ts")]]
                                ]
                            ],
                            [
                                sym("while"),
                                [sym("u<"), sym("nne"), sym("need")],
                                [sym("set!"), sym("nne"), [sym("+"), sym("nne"), sym("step")]]
                            ]
                        ]
                    ]
                ],
                [sym("if"), [sym("u>"), sym("nne"), sym("re")], [sym("set!"), sym("nne"), sym("re")]],
                [sym("tc-store"), sym("nursery-end"), sym("nne")],
                [sym("hl-set"), sym("nne")],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("u>="), [sym("-"), sym("need"), sym("ne")], 4194304],
                        [
                            sym("=="),
                            [
                                sym("or"),
                                [sym("or"), [sym("tc-load"), sym("sandbox")], [sym("tc-load"), sym("non-main")]],
                                [
                                    sym("or"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0],
                                    [
                                        sym("or"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcb"), 122888]], 0],
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcb"), 123000]], 0]
                                    ]
                                ]
                            ],
                            0
                        ],
                        [sym("=="), [sym("call"), "rt_w1s_env_flag1", [sym("data"), "rt_d_w1s_env_noprefault"], 18], 0]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("pf_lo0"), sym("i64"), [sym("+"), sym("need"), 262144]],
                            [
                                sym("pf_lo"),
                                sym("i64"),
                                [sym("if"), [sym("u>"), sym("hwm"), sym("pf_lo0")], sym("hwm"), sym("pf_lo0")]
                            ],
                            [sym("pf_cap"), sym("i64"), [sym("+"), sym("pf_lo"), 67108864]],
                            [
                                sym("pf_hi"),
                                sym("i64"),
                                [sym("if"), [sym("u<"), sym("pf_cap"), sym("nne")], sym("pf_cap"), sym("nne")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("and"), [sym("u>"), sym("pf_lo0"), sym("need")], [sym("u<"), sym("pf_lo"), sym("pf_hi")]],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("t73")], 0, sym("pf_hi")],
                                [
                                    sym("let"),
                                    [[sym("_pid"), sym("i64"), [sym("call"), "rt_w1s_helper_spawn", 1, sym("pf_lo"), sym("pf_hi")]]],
                                    [sym("ret"), 1]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), 1]
            ]
        ]
    ]], [
        sym("routine"),
        "rt_w1s_clamp_cap",
        [[sym("sz"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("mcap"), sym("i64"), [sym("call"), "rt_w1s_max_heap_cap"]]],
            [
                sym("ret"),
                [
                    sym("if"),
                    [sym("and"), [sym(">"), sym("mcap"), 0], [sym("u<"), sym("mcap"), sym("sz")]],
                    sym("mcap"),
                    sym("sz")
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1s_nursery_soft_end",
        [[sym("ns"), sym("i64")], [sym("ne"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [sym("if"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2], [sym("ret"), sym("ne")]],
        [
            sym("let*"),
            [
                [
                    sym("rb"),
                    sym("i64"),
                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0]
                ],
                [
                    sym("sne"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 73768]], 0]
                ],
                [
                    sym("base_ne"),
                    sym("i64"),
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("rb"), 0],
                            [sym("=="), sym("ns"), sym("rb")],
                            [sym("!="), sym("sne"), 0],
                            [sym("u>"), sym("sne"), sym("ns")],
                            [sym("u<"), sym("sne"), sym("ne")]
                        ],
                        sym("sne"),
                        sym("ne")
                    ]
                ],
                [sym("cur"), sym("i64"), [sym("-"), sym("base_ne"), sym("ns")]],
                [
                    sym("lim"),
                    sym("i64"),
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("rb"), 0], [sym("=="), sym("ns"), sym("rb")]],
                        [sym("tc-load"), sym("nursery-size")],
                        sym("cur")
                    ]
                ]
            ],
            [
                sym("ret"),
                [
                    sym("+"),
                    sym("ns"),
                    [
                        sym("call"),
                        "rt_w1s_clamp_cap",
                        [sym("if"), [sym("u<"), sym("lim"), sym("cur")], sym("lim"), sym("cur")]
                    ]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1s_nursery_shrink",
        None,
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [sym("if"), [sym("!="), [sym("tc-load"), sym("arena-depth")], 0], [sym("ret")]],
        [
            sym("let*"),
            [
                [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                [sym("se"), sym("i64"), [sym("call"), "rt_w1s_nursery_soft_end", sym("ns"), sym("ne")]]
            ],
            [
                sym("if"),
                [sym("and"), [sym("u<"), sym("se"), sym("ne")], [sym("u<="), [sym("hp-get")], sym("se")]],
                [
                    sym("progn"),
                    [
                        sym("impl"),
                        [sym("apple"), [sym("if"), [sym("!="), [sym("call"), "rt_pal_darwin_reuse_nur"], 0], [sym("ret")]]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("hl-get")], sym("ne")],
                        [
                            sym("progn"),
                            [sym("tc-store"), sym("nursery-end"), sym("se")],
                            [sym("hl-set"), sym("se")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73768]], 0, 0]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("u<="), sym("ne"), sym("se")],
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73768]], 0], 0]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73768]], 0, 0]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1s_nursery_unmap",
        [[sym("ns"), sym("i64")], [sym("ne"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("rbp_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]]],
                [sym("rep_a"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_end"]]],
                [sym("rb"), sym("i64"), [sym("load-acq"), sym("i64"), sym("rbp_a"), 0]],
                [sym("re"), sym("i64"), [sym("load-acq"), sym("i64"), sym("rep_a"), 0]]
            ],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("!="), sym("rb"), 0],
                    [sym("=="), sym("ns"), sym("rb")],
                    [sym("u>"), sym("re"), sym("rb")]
                ],
                [
                    sym("progn"),
                    [sym("store-rel"), sym("i64"), sym("rbp_a"), 0, 0],
                    [sym("store-rel"), sym("i64"), sym("rep_a"), 0, 0],
                    [
                        sym("let"),
                        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73760]], 0, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73768]], 0, 0]
                    ],
                    [sym("sys-void"), sym("munmap"), sym("rb"), [sym("-"), sym("re"), sym("rb")]]
                ],
                [sym("sys-void"), sym("munmap"), sym("ns"), [sym("-"), sym("ne"), sym("ns")]]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1s_arena_do_reset",
        [[sym("tc"), sym("i64")], [sym("saved_hp"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("if"),
            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0], 0],
            [sym("call-void"), "rt_w1s_fut_weak_sweep", sym("tc"), sym("saved_hp"), [sym("hp-get")], 0, 0, 0]
        ],
        [
            sym("let"),
            [
                [
                    sym("mode"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0]
                ]
            ],
            [
                sym("if"),
                [sym("!="), sym("mode"), 2],
                [
                    sym("progn"),
                    [sym("hp-set"), sym("saved_hp")],
                    [sym("call-void"), "rt_w1s_nursery_shrink"],
                    [sym("ret")]
                ]
            ],
            [
                sym("let"),
                [
                    [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                    [
                        sym("sbhp"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("cur_hp"), sym("sbhp")],
                    [
                        sym("let"),
                        [
                            [sym("recl"), sym("i64"), [sym("-"), sym("cur_hp"), sym("sbhp")]],
                            [
                                sym("mlft"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("u>"), sym("recl"), sym("mlft")],
                            [
                                sym("progn"),
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0, 0],
                                [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                [sym("ret")]
                            ]
                        ],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tc"), 336]],
                            0,
                            [sym("-"), sym("mlft"), sym("recl")]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("saved_hp")],
                [sym("hp-set"), sym("saved_hp")],
                [
                    sym("let*"),
                    [
                        [
                            sym("sb_hl"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0]
                        ],
                        [
                            sym("mlft2"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                        ],
                        [
                            sym("avail"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("u>="), sym("sb_hl"), sym("saved_hp")],
                                [sym("-"), sym("sb_hl"), sym("saved_hp")],
                                0
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("u<"), sym("mlft2"), sym("avail")],
                        [sym("hl-set"), [sym("+"), sym("saved_hp"), sym("mlft2")]],
                        [sym("hl-set"), sym("sb_hl")]
                    ]
                ]
            ]
        ]
    ]]

# Part 4 of the xa-air-rt-w1s-gc-arena-routines Alien-S routine bundle: 3 routines.
# local
def xa_air_rt_w1s_gc_arena_routines_part_04():
    return [
        [
            sym("routine"),
            "rt_w1s_old_try_init",
            [[sym("isz"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("mcap"), sym("i64"), [sym("call"), "rt_w1s_max_heap_cap"]]],
                [
                    sym("if"),
                    [sym("and"), [sym(">"), sym("mcap"), 0], [sym("u>"), sym("isz"), sym("mcap")]],
                    [sym("ret"), 0]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("alt_s"), sym("i64"), [sym("tc-load"), sym("old-alt-start")]],
                    [sym("alt_e"), sym("i64"), [sym("tc-load"), sym("old-alt-end")]]
                ],
                [
                    sym("impl"),
                    [
                        sym("apple"),
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 73792]],
                            0,
                            0
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("alt_s"), 1], 0],
                    [sym("call-void"), "rt_w1s_ring_leave", 0, 0],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), sym("alt_s"), 0], [sym("u>"), sym("alt_e"), sym("alt_s")]],
                        [
                            sym("progn"),
                            [sym("sys-void"), sym("munmap"), sym("alt_s"), [sym("-"), sym("alt_e"), sym("alt_s")]],
                            [sym("tc-store"), sym("old-alt-start"), 0],
                            [sym("tc-store"), sym("old-alt-end"), 0]
                        ]
                    ]
                ]
            ],
            [
                sym("let"),
                [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("isz"), 3, 34, -1, 0]]],
                [sym("if"), [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]], [sym("ret"), 0]],
                [sym("call-void"), "rt_w1s_thp_hint", sym("m"), sym("isz"), 2097152],
                [sym("tc-store"), sym("old-start"), sym("m")],
                [sym("tc-store"), sym("old-bump"), sym("m")],
                [sym("tc-store"), sym("old-end"), [sym("+"), sym("m"), sym("isz")]],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 184]], 0, 0],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("semi-size")], 0],
                    [sym("tc-store"), sym("semi-size"), sym("isz")]
                ],
                [sym("ret"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_gc_entry_nosb",
            [[sym("req"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("tc-store"), sym("is-major"), sym("req")],
            [sym("tailcall"), "rt_gc_entry"]
        ],
        [
            sym("routine"),
            "rt_w1s_sb_charge_evac",
            [[sym("tc"), sym("i64")], [sym("evac_bytes"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("let*"),
                    [
                        [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                        [
                            sym("sbhp"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                        ],
                        [
                            sym("used"),
                            sym("i64"),
                            [sym("if"), [sym("u>"), sym("cur_hp"), sym("sbhp")], [sym("-"), sym("cur_hp"), sym("sbhp")], 0]
                        ],
                        [
                            sym("charge"),
                            sym("i64"),
                            [sym("if"), [sym("u>"), sym("evac_bytes"), sym("used")], sym("evac_bytes"), sym("used")]
                        ],
                        [
                            sym("mlft"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("u>"), sym("charge"), sym("mlft")],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0, 0],
                            [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                            [sym("ret")]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 336]],
                        0,
                        [sym("-"), sym("mlft"), sym("charge")]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("cur_hp")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_sb_gc_entry",
            [[sym("req"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [
                        sym("let"),
                        [
                            [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                            [
                                sym("sbhp"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("u>"), sym("cur_hp"), sym("sbhp")],
                            [
                                sym("let"),
                                [
                                    [sym("used"), sym("i64"), [sym("-"), sym("cur_hp"), sym("sbhp")]],
                                    [
                                        sym("mlft"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("u>"), sym("used"), sym("mlft")],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0, 0],
                                        [sym("call-void"), "rt_w1s_fatal_sb_mem"],
                                        [sym("ret")]
                                    ]
                                ],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("tc"), 336]],
                                    0,
                                    [sym("-"), sym("mlft"), sym("used")]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("cur_hp")]
                            ]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("orig_hl"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0]
                                ]
                            ],
                            [sym("if"), [sym("!="), sym("orig_hl"), 0], [sym("hl-set"), sym("orig_hl")]]
                        ]
                    ]
                ],
                [sym("tc-store"), sym("is-major"), sym("req")],
                [sym("call-void"), "rt_gc_entry"],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [
                        sym("let*"),
                        [
                            [sym("nhp"), sym("i64"), [sym("hp-get")]],
                            [sym("nhl"), sym("i64"), [sym("hl-get")]],
                            [
                                sym("mlft2"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 336]], 0]
                            ],
                            [
                                sym("avail2"),
                                sym("i64"),
                                [sym("if"), [sym("u>="), sym("nhl"), sym("nhp")], [sym("-"), sym("nhl"), sym("nhp")], 0]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 368]], 0, sym("nhl")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 408]], 0, sym("nhp")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 416]], 0, sym("nhp")],
                        [
                            sym("if"),
                            [sym("u<"), sym("mlft2"), sym("avail2")],
                            [sym("hl-set"), [sym("+"), sym("nhp"), sym("mlft2")]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_old_alloc",
            [[sym("nbytes"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>"), sym("nbytes"), 536870912],
                [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0]]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("sz"),
                        sym("i64"),
                        [sym("if"), [sym("<="), sym("nbytes"), 0], 8, [sym("and"), [sym("+"), sym("nbytes"), 7], -8]]
                    ],
                    [sym("mcap"), sym("i64"), [sym("call"), "rt_w1s_max_heap_cap"]],
                    [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym(">"), sym("mcap"), 0], [sym("u>"), sym("sz"), sym("mcap")]],
                    [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("os"), 0],
                    [
                        sym("let"),
                        [
                            [
                                sym("isz"),
                                sym("i64"),
                                [sym("call"), "rt_w1s_old_init_sz", sym("sz"), [sym("tc-load"), sym("nursery-size")]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("call"), "rt_w1s_old_try_init", sym("isz")], 0],
                            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0]]
                        ]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("ob"), sym("i64"), [sym("tc-load"), sym("old-bump")]],
                        [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
                        [
                            sym("soft_oe"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_w1s_old_soft_oe",
                                [sym("tc-load"), sym("base")],
                                [sym("tc-load"), sym("old-start")],
                                sym("oe"),
                                sym("ob"),
                                sym("sz")
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("u>"), [sym("+"), sym("ob"), sym("sz")], sym("soft_oe")],
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_w1s_sb_gc_entry", sym("sz")],
                            [sym("set!"), sym("ob"), [sym("tc-load"), sym("old-bump")]],
                            [sym("set!"), sym("oe"), [sym("tc-load"), sym("old-end")]],
                            [
                                sym("if"),
                                [sym("u>"), [sym("+"), sym("ob"), sym("sz")], sym("oe")],
                                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0]]
                            ]
                        ]
                    ],
                    [
                        sym("impl"),
                        [
                            sym("apple"),
                            [
                                sym("if"),
                                [sym("!="), [sym("call"), "rt_pal_darwin_reuse_old"], 0],
                                [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0]]
                            ]
                        ]
                    ],
                    [sym("tc-store"), sym("old-bump"), [sym("+"), sym("ob"), sym("sz")]],
                    [
                        sym("tc-store"),
                        sym("gc-bytes-alloc"),
                        [sym("+"), [sym("tc-load"), sym("gc-bytes-alloc")], sym("sz")]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("tc-load"), sym("old-alt-start")], 1], 0],
                        [sym("memset"), [sym("i64->ptr"), sym("ob")], [sym("trunc"), sym("i8"), 0], sym("sz")]
                    ],
                    [sym("ret"), sym("ob")]
                ]
            ]
        ]
    ]

# Emit a single 16-byte SIMD copy statement `(vstore (vec i8 16) dp off (vload (vec i8 16) sp off))`.
# local
def xa_w1s_vcpy16(dp, sp, off):
    vt = [sym("vec"), sym("i8"), 16]
    return [sym("vstore"), vt, dp, off, [sym("vload"), vt, sp, off]]

# Zero-call inline object copy (24 B fast path, >= 32 B 32 B-unrolled SSE2/NEON loop, 16 B SIMD),
# avoiding per-object call overhead in both Cheney BFS inner loops while matching rt_w1s_evac_copy_mem throughput.
# local
def xa_w1s_evac_copy_fast(dp_i, sp, hdr, totb):
    return [
        sym("let"),
        [[sym("dpp"), sym("ptr"), [sym("i64->ptr"), dp_i]]],
        [
            sym("if"),
            [sym("=="), totb, 24],
            [sym("progn"), [sym("store"), sym("i64"), sym("dpp"), 0, hdr], xa_w1s_vcpy16(sym("dpp"), sp, 8)],
            [
                sym("if"),
                [sym("u>="), totb, 32],
                [
                    sym("let"),
                    [[sym("end"), sym("i64"), [sym("-"), totb, 32]], [sym("off"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("u<"), sym("off"), sym("end")],
                        xa_w1s_vcpy16(sym("dpp"), sp, sym("off")),
                        [
                            sym("let"),
                            [[sym("i"), sym("i64"), [sym("+"), sym("off"), 16]]],
                            xa_w1s_vcpy16(sym("dpp"), sp, sym("i"))
                        ],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), 32]]
                    ],
                    xa_w1s_vcpy16(sym("dpp"), sp, sym("end")),
                    xa_w1s_vcpy16(sym("dpp"), sp, [sym("+"), sym("end"), 16])
                ],
                [
                    sym("if"),
                    [sym("=="), totb, 16],
                    xa_w1s_vcpy16(sym("dpp"), sp, 0),
                    [sym("store"), sym("i64"), sym("dpp"), 0, hdr]
                ]
            ]
        ]
    ]

# Zero-call inline pointer-slot window [sb, se) for the object at `scan`, avoiding call-mv register spills.
# local
def xa_w1s_evac_scan_step(slot_loop):
    return [
        sym("let*"),
        [
            [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 0]],
            [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]],
            [sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]],
            [sym("sb"), sym("i64"), 0],
            [sym("se"), sym("i64"), 0]
        ],
        [
            sym("if"),
            [sym("=="), sym("sub"), 8],
            [
                sym("progn"),
                [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 8]],
                [sym("set!"), sym("se"), [sym("+"), sym("scan"), 24]]
            ],
            [
                sym("progn"),
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("shr"), 577282360, [sym("shr"), sym("sub"), 3]], 1], 0],
                    [sym("progn"), [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]], [sym("continue")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("sub"), 232], [sym("=="), sym("sub"), 32]],
                    [
                        sym("progn"),
                        [sym("set!"), sym("sb"), [sym("+"), sym("scan"), [sym("if"), [sym("=="), sym("sub"), 32], 32, 16]]],
                        [sym("set!"), sym("se"), [sym("+"), sym("scan"), sym("totb")]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("sub"), 104],
                        [
                            sym("let"),
                            [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 8]]],
                            [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16]],
                            [sym("set!"), sym("se"), [sym("+"), [sym("+"), sym("scan"), 16], [sym("shl"), sym("n"), 3]]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 168],
                            [
                                sym("progn"),
                                [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 16]],
                                [sym("set!"), sym("se"), [sym("+"), sym("scan"), 24]]
                            ],
                            [
                                sym("progn"),
                                [sym("set!"), sym("sb"), [sym("+"), sym("scan"), 8]],
                                [sym("set!"), sym("se"), [sym("+"), sym("scan"), 16]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [sym("set!"), sym("scan"), [sym("+"), sym("scan"), sym("totb")]],
        slot_loop
    ]

# Part 5 of the xa-air-rt-w1s-gc-arena-routines Alien-S routine bundle: 4 routines.
# local
def xa_air_rt_w1s_gc_arena_routines_part_05():
    return [
        [
            sym("routine"),
            "rt_w1s_evac_copy_mem",
            [[sym("dp"), sym("ptr")], [sym("sp"), sym("ptr")], [sym("totb"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("u>="), sym("totb"), 32],
                [
                    sym("let"),
                    [[sym("end"), sym("i64"), [sym("-"), sym("totb"), 32]], [sym("off"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("u<"), sym("off"), sym("end")],
                        xa_w1s_vcpy16(sym("dp"), sym("sp"), sym("off")),
                        [
                            sym("let"),
                            [[sym("i"), sym("i64"), [sym("+"), sym("off"), 16]]],
                            xa_w1s_vcpy16(sym("dp"), sym("sp"), sym("i"))
                        ],
                        [sym("set!"), sym("off"), [sym("+"), sym("off"), 32]]
                    ],
                    xa_w1s_vcpy16(sym("dp"), sym("sp"), sym("end")),
                    xa_w1s_vcpy16(sym("dp"), sym("sp"), [sym("+"), sym("end"), 16]),
                    [sym("ret")]
                ]
            ],
            [
                sym("if"),
                [sym("u>="), sym("totb"), 16],
                [
                    sym("let"),
                    [[sym("end"), sym("i64"), [sym("-"), sym("totb"), 16]]],
                    xa_w1s_vcpy16(sym("dp"), sym("sp"), 0),
                    xa_w1s_vcpy16(sym("dp"), sym("sp"), sym("end")),
                    [sym("ret")]
                ]
            ],
            [
                sym("if"),
                [sym("=="), sym("totb"), 8],
                [sym("store"), sym("i64"), sym("dp"), 0, [sym("load"), sym("i64"), sym("sp"), 0]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_arena_evac_val",
            [[sym("v_i"), sym("i64")], [sym("a_s"), sym("i64")], [sym("a_e"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("if"),
                        [sym("!="), [sym("call"), "rt_pal_darwin_reuse_old"], 0],
                        [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), sym("v_i")]]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("ob0"), sym("i64"), [sym("tc-load"), sym("old-bump")]],
                    [sym("root_i"), sym("i64"), [sym("or"), sym("ob0"), [sym("and"), sym("v_i"), 7]]],
                    [sym("asz"), sym("i64"), [sym("-"), sym("a_e"), sym("a_s")]],
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [
                        sym("nsz"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("ns"), 0], [sym("u>"), sym("ne"), sym("ns")]],
                            [sym("-"), sym("ne"), sym("ns")],
                            0
                        ]
                    ],
                    [sym("scan"), sym("i64"), sym("ob0")],
                    [sym("to_p"), sym("i64"), sym("ob0")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("rop"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("v_i"), [sym("and"), sym("v_i"), 7]]]],
                        [sym("rtot"), sym("i64"), [sym("shr"), [sym("load"), sym("i64"), sym("rop"), 0], 8]]
                    ],
                    [sym("call-void"), "rt_w1s_evac_copy_mem", [sym("i64->ptr"), sym("ob0")], sym("rop"), sym("rtot")],
                    [sym("store"), sym("i64"), sym("rop"), 0, [sym("or"), sym("ob0"), 1]],
                    [sym("set!"), sym("to_p"), [sym("+"), sym("ob0"), sym("rtot")]]
                ],
                [
                    sym("while"),
                    [sym("u<"), sym("scan"), sym("to_p")],
                    xa_w1s_evac_scan_step([
                        sym("while"),
                        [sym("u<"), sym("sb"), sym("se")],
                        [
                            sym("let*"),
                            [
                                [sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 0]],
                                [sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7]]
                            ],
                            [
                                sym("if"),
                                [sym("u<"), [sym("-"), sym("tg"), 1], 6],
                                [
                                    sym("let"),
                                    [[sym("obj"), sym("i64"), [sym("-"), sym("ov"), sym("tg")]]],
                                    [
                                        sym("if"),
                                        [sym("u<"), [sym("-"), sym("obj"), sym("a_s")], sym("asz")],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
                                                [sym("chdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("!="), [sym("and"), sym("chdr"), 1], 0],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("sb")],
                                                    0,
                                                    [sym("or"), [sym("-"), sym("chdr"), 1], sym("tg")]
                                                ],
                                                [
                                                    sym("let"),
                                                    [[sym("ctot"), sym("i64"), [sym("shr"), sym("chdr"), 8]]],
                                                    xa_w1s_evac_copy_fast(sym("to_p"), sym("op"), sym("chdr"), sym("ctot")),
                                                    [sym("store"), sym("i64"), sym("op"), 0, [sym("or"), sym("to_p"), 1]],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 0, [sym("or"), sym("to_p"), sym("tg")]],
                                                    [sym("set!"), sym("to_p"), [sym("+"), sym("to_p"), sym("ctot")]]
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("u<"), [sym("-"), sym("obj"), sym("ns")], sym("nsz")],
                                            [
                                                sym("progn"),
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("or"),
                                                        [sym("=="), [sym("tc-load"), sym("remset-buf")], 0],
                                                        [sym(">="), [sym("tc-load"), sym("remset-count")], [sym("tc-load"), sym("remset-cap")]]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), [sym("call"), "rt_w1s_rem_try_grow"], 0],
                                                        [
                                                            sym("progn"),
                                                            [
                                                                sym("call-void"),
                                                                "rt_w1s_arena_evac_abort",
                                                                sym("v_i"),
                                                                sym("ob0"),
                                                                sym("to_p"),
                                                                sym("a_s"),
                                                                sym("asz")
                                                            ],
                                                            [sym("ret"), sym("root_i")]
                                                        ]
                                                    ]
                                                ],
                                                [sym("call-void"), "rt_rem_slot", sym("sb"), sym("ov")]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("sb"), [sym("+"), sym("sb"), 8]]
                    ])
                ],
                [sym("tc-store"), sym("old-bump"), sym("to_p")],
                [sym("call-void"), "rt_w1s_sb_charge_evac", sym("tc"), [sym("-"), sym("to_p"), sym("ob0")]],
                [sym("call-void"), "rt_w1s_arena_do_reset", sym("tc"), sym("a_s")],
                [sym("ret"), sym("root_i")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_arena_evac_nur",
            [
                [sym("v_i"), sym("i64")],
                [sym("a_s"), sym("i64")],
                [sym("a_e"), sym("i64")],
                [sym("scr_lim"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("asz"), sym("i64"), [sym("-"), sym("a_e"), sym("a_s")]],
                    [sym("rop"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("v_i"), [sym("and"), sym("v_i"), 7]]]],
                    [sym("rhdr"), sym("i64"), [sym("load"), sym("i64"), sym("rop"), 0]],
                    [sym("rtot"), sym("i64"), [sym("shr"), sym("rhdr"), 8]]
                ],
                [sym("if"), [sym("=="), sym("rhdr"), 6312], [sym("ret"), 2]],
                [sym("if"), [sym("u>"), sym("rtot"), [sym("-"), sym("scr_lim"), sym("a_e")]], [sym("ret"), 0]],
                [sym("call-void"), "rt_w1s_evac_copy_mem", [sym("i64->ptr"), sym("a_e")], sym("rop"), sym("rtot")],
                [sym("store"), sym("i64"), sym("rop"), 0, [sym("or"), sym("a_s"), 1]],
                [
                    sym("let*"),
                    [
                        [sym("to_p"), sym("i64"), [sym("+"), sym("a_e"), sym("rtot")]],
                        [sym("scan"), sym("i64"), sym("a_e")]
                    ],
                    [
                        sym("while"),
                        [sym("u<"), sym("scan"), sym("to_p")],
                        xa_w1s_evac_scan_step([
                            sym("while"),
                            [sym("u<"), sym("sb"), sym("se")],
                            [
                                sym("let*"),
                                [
                                    [sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 0]],
                                    [sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7]]
                                ],
                                [
                                    sym("if"),
                                    [sym("u<"), [sym("-"), sym("tg"), 1], 6],
                                    [
                                        sym("let"),
                                        [[sym("obj"), sym("i64"), [sym("-"), sym("ov"), sym("tg")]]],
                                        [
                                            sym("if"),
                                            [sym("u<"), [sym("-"), sym("obj"), sym("a_s")], sym("asz")],
                                            [
                                                sym("let*"),
                                                [
                                                    [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
                                                    [sym("chdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("!="), [sym("and"), sym("chdr"), 1], 0],
                                                    [
                                                        sym("store"),
                                                        sym("i64"),
                                                        [sym("i64->ptr"), sym("sb")],
                                                        0,
                                                        [sym("or"), [sym("-"), sym("chdr"), 1], sym("tg")]
                                                    ],
                                                    [
                                                        sym("let"),
                                                        [[sym("ctot"), sym("i64"), [sym("shr"), sym("chdr"), 8]]],
                                                        [
                                                            sym("if"),
                                                            [
                                                                sym("or"),
                                                                [sym("=="), sym("chdr"), 6312],
                                                                [sym("u>"), sym("ctot"), [sym("-"), sym("scr_lim"), sym("to_p")]]
                                                            ],
                                                            [
                                                                sym("progn"),
                                                                [
                                                                    sym("call-void"),
                                                                    "rt_w1s_evac_unfwd_bfs",
                                                                    sym("v_i"),
                                                                    sym("a_e"),
                                                                    sym("to_p"),
                                                                    sym("a_s"),
                                                                    sym("asz"),
                                                                    sym("asz")
                                                                ],
                                                                [
                                                                    sym("ret"),
                                                                    [
                                                                        sym("if"),
                                                                        [sym("=="), sym("chdr"), 6312],
                                                                        [sym("if"), [sym("u>="), [sym("-"), sym("to_p"), sym("a_e")], 4096], 3, 2],
                                                                        0
                                                                    ]
                                                                ]
                                                            ]
                                                        ],
                                                        xa_w1s_evac_copy_fast(sym("to_p"), sym("op"), sym("chdr"), sym("ctot")),
                                                        [
                                                            sym("let"),
                                                            [[sym("fin"), sym("i64"), [sym("-"), sym("to_p"), sym("asz")]]],
                                                            [sym("store"), sym("i64"), sym("op"), 0, [sym("or"), sym("fin"), 1]],
                                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("sb")], 0, [sym("or"), sym("fin"), sym("tg")]]
                                                        ],
                                                        [sym("set!"), sym("to_p"), [sym("+"), sym("to_p"), sym("ctot")]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("sb"), [sym("+"), sym("sb"), 8]]
                        ])
                    ],
                    [
                        sym("let"),
                        [[sym("evac_bytes"), sym("i64"), [sym("-"), sym("to_p"), sym("a_e")]]],
                        [
                            sym("call-void"),
                            "rt_w1s_evac_copy_mem",
                            [sym("i64->ptr"), sym("a_s")],
                            [sym("i64->ptr"), sym("a_e")],
                            sym("evac_bytes")
                        ],
                        [
                            sym("call-void"),
                            "rt_w1s_arena_do_reset",
                            [sym("tc-load"), sym("base")],
                            [sym("+"), sym("a_s"), sym("evac_bytes")]
                        ],
                        [sym("ret"), 1]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_evac_slots",
            [[sym("p"), sym("i64")], [sym("hdr"), sym("i64")]],
            sym("->"),
            [sym("i64"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]],
                    [sym("sb"), sym("i64"), sym("p")],
                    [sym("se"), sym("i64"), sym("p")]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("sub"), 8],
                    [
                        sym("progn"),
                        [sym("set!"), sym("sb"), [sym("+"), sym("p"), 8]],
                        [sym("set!"), sym("se"), [sym("+"), sym("p"), 24]]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("=="), sym("sub"), 232], [sym("=="), sym("sub"), 32]],
                        [
                            sym("progn"),
                            [sym("set!"), sym("sb"), [sym("+"), sym("p"), [sym("if"), [sym("=="), sym("sub"), 32], 32, 16]]],
                            [sym("set!"), sym("se"), [sym("+"), sym("p"), [sym("shr"), sym("hdr"), 8]]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("sub"), 104],
                            [
                                sym("progn"),
                                [sym("set!"), sym("sb"), [sym("+"), sym("p"), 16]],
                                [
                                    sym("set!"),
                                    sym("se"),
                                    [
                                        sym("+"),
                                        [sym("+"), sym("p"), 16],
                                        [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 8], 3]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("sub"), 168],
                                [
                                    sym("progn"),
                                    [sym("set!"), sym("sb"), [sym("+"), sym("p"), 16]],
                                    [sym("set!"), sym("se"), [sym("+"), sym("p"), 24]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("=="), sym("sub"), 64],
                                        [sym("!="), [sym("and"), [sym("shr"), 38306088, [sym("shr"), sym("sub"), 3]], 1], 0]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("set!"), sym("sb"), [sym("+"), sym("p"), 8]],
                                        [sym("set!"), sym("se"), [sym("+"), sym("p"), 16]]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), sym("sb"), sym("se")]
            ]
        ]
    ]

# Part 6 of the xa-air-rt-w1s-gc-arena-routines Alien-S routine bundle: 6 routines.
# local
def xa_air_rt_w1s_gc_arena_routines_part_06():
    return cons(xa_air_rt_gc_form(11, None, None), [
        [
            sym("routine"),
            "rt_w1s_evac_unfwd",
            [
                [sym("w"), sym("i64")],
                [sym("a_s"), sym("i64")],
                [sym("asz"), sym("i64")],
                [sym("delta"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]],
                [sym("if"), [sym("u>="), [sym("-"), sym("tg"), 1], 6], [sym("ret")]],
                [
                    sym("let"),
                    [[sym("obj"), sym("i64"), [sym("-"), sym("w"), sym("tg")]]],
                    [sym("if"), [sym("u>="), [sym("-"), sym("obj"), sym("a_s")], sym("asz")], [sym("ret")]],
                    [
                        sym("let"),
                        [[sym("h"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]]],
                        [sym("if"), [sym("=="), [sym("and"), sym("h"), 1], 0], [sym("ret")]],
                        [
                            sym("let"),
                            [[sym("dst"), sym("i64"), [sym("+"), [sym("-"), sym("h"), 1], sym("delta")]]],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("obj")],
                                0,
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("dst")], 0]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("dst")], 0, sym("obj")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_evac_unfwd_bfs",
            [
                [sym("v_i"), sym("i64")],
                [sym("ob0"), sym("i64")],
                [sym("to_p"), sym("i64")],
                [sym("a_s"), sym("i64")],
                [sym("asz"), sym("i64")],
                [sym("delta"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("call-void"), "rt_w1s_evac_unfwd", sym("v_i"), sym("a_s"), sym("asz"), sym("delta")],
            [
                sym("let"),
                [[sym("scan"), sym("i64"), sym("ob0")]],
                [
                    sym("while"),
                    [sym("u<"), sym("scan"), sym("to_p")],
                    [
                        sym("let"),
                        [[sym("o"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("scan")], 0]]],
                        [sym("if"), [sym("u>="), [sym("-"), sym("o"), sym("a_s")], sym("asz")], [sym("break")]],
                        [
                            sym("let"),
                            [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("o")], 0]]],
                            [
                                sym("let-mv"),
                                [[sym("sb"), sym("i64")], [sym("se"), sym("i64")]],
                                [sym("call"), "rt_w1s_evac_slots", sym("o"), sym("hdr")],
                                [
                                    sym("while"),
                                    [sym("u<"), sym("sb"), sym("se")],
                                    [
                                        sym("call-void"),
                                        "rt_w1s_evac_unfwd",
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sb")], 0],
                                        sym("a_s"),
                                        sym("asz"),
                                        sym("delta")
                                    ],
                                    [sym("set!"), sym("sb"), [sym("+"), sym("sb"), 8]]
                                ]
                            ],
                            [sym("set!"), sym("scan"), [sym("+"), sym("scan"), [sym("shr"), sym("hdr"), 8]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_arena_evac_abort",
            [
                [sym("v_i"), sym("i64")],
                [sym("ob0"), sym("i64")],
                [sym("to_p"), sym("i64")],
                [sym("a_s"), sym("i64")],
                [sym("asz"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("call-void"),
                "rt_w1s_evac_unfwd_bfs",
                sym("v_i"),
                sym("ob0"),
                sym("to_p"),
                sym("a_s"),
                sym("asz"),
                0
            ],
            [
                sym("let"),
                [
                    [sym("cnt"), sym("i64"), [sym("tc-load"), sym("remset-count")]],
                    [sym("rbuf"), sym("i64"), [sym("tc-load"), sym("remset-buf")]]
                ],
                [
                    sym("while"),
                    [
                        sym("and"),
                        [sym(">"), sym("cnt"), 0],
                        [
                            sym("u<"),
                            [
                                sym("-"),
                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("rbuf")], [sym("-"), sym("cnt"), 1], 8, 0],
                                sym("ob0")
                            ],
                            [sym("-"), sym("to_p"), sym("ob0")]
                        ]
                    ],
                    [sym("set!"), sym("cnt"), [sym("-"), sym("cnt"), 1]]
                ],
                [sym("tc-store"), sym("remset-count"), sym("cnt")]
            ],
            [
                sym("if"),
                [sym("u>"), sym("to_p"), sym("ob0")],
                [
                    sym("memset"),
                    [sym("i64->ptr"), sym("ob0")],
                    [sym("trunc"), sym("i8"), 0],
                    [sym("-"), sym("to_p"), sym("ob0")]
                ]
            ],
            [sym("tc-store"), sym("old-bump"), sym("ob0")],
            [sym("tailcall"), "rt_gc_oom"]
        ],
        [
            sym("routine"),
            "rt_w1s_remset_ptr_obj_p",
            [[sym("from"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("rcnt"), sym("i64"), [sym("tc-load"), sym("remset-count")]],
                    [sym("rbuf"), sym("i64"), [sym("tc-load"), sym("remset-buf")]],
                    [sym("ri"), sym("i64"), sym("from")],
                    [sym("wi"), sym("i64"), sym("from")],
                    [sym("found"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("rbuf"), 0], [sym(">="), sym("from"), sym("rcnt")]],
                    [sym("ret"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("ri"), sym("rcnt")],
                    [
                        sym("let"),
                        [
                            [sym("e"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("rbuf")], sym("ri"), 8, 0]],
                            [sym("keep"), sym("i64"), 1]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("e"), 1], 0],
                            [
                                sym("let*"),
                                [
                                    [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("e"), 1]], 0]],
                                    [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("and"), sym("hdr"), 1], 0],
                                    [
                                        sym("if"),
                                        [
                                            sym("or"),
                                            [sym("=="), sym("sub"), 64],
                                            [sym("!="), [sym("and"), [sym("shr"), 577282362, [sym("shr"), sym("sub"), 3]], 1], 0]
                                        ],
                                        [sym("set!"), sym("found"), 1],
                                        [sym("set!"), sym("keep"), 0]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("keep"), 0],
                            [
                                sym("progn"),
                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("rbuf")], sym("wi"), 8, 0, sym("e")],
                                [sym("set!"), sym("wi"), [sym("+"), sym("wi"), 1]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("ri"), [sym("+"), sym("ri"), 1]]
                ],
                [sym("tc-store"), sym("remset-count"), sym("wi")],
                [sym("ret"), sym("found")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_arena_reset_ret",
            [[sym("v"), sym("val")], [sym("tc"), sym("i64")], [sym("saved_hp"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [
                        sym("had_grow"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73768]], 0]
                    ]
                ],
                [sym("call-void"), "rt_w1s_arena_do_reset", sym("tc"), sym("saved_hp")],
                [sym("tailcall"), "rt_w1s_arena_maybe_shrink", sym("v"), sym("tc"), sym("had_grow"), 0]
            ]
        ]
    ])

# Part 7 of the xa-air-rt-w1s-gc-arena-routines Alien-S routine bundle: 2 routines.
# local
def xa_air_rt_w1s_gc_arena_routines_part_07():
    return cons(xa_air_rt_gc_form(8, None, None), [[sym("routine"), "rt_w1s_arena_exit_evac", [
        [sym("v"), sym("val")],
        [sym("saved_hp"), sym("i64")],
        [sym("cur_hp"), sym("i64")],
        [sym("new_depth"), sym("i64")]
    ], sym("->"), [sym("val")], [sym("let*"), [
        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
        [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]],
        [sym("t73"), sym("i64"), [sym("+"), sym("tc"), 73760]],
        [sym("max_need"), sym("i64"), [sym("-"), sym("cur_hp"), sym("saved_hp")]],
        [sym("had_grow"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("t73")], 8]],
        [sym("nur_aborted"), sym("i64"), 0],
        [sym("nur_done"), sym("i64"), 1],
        [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
        [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
        [sym("hl"), sym("i64"), [sym("hl-get")]],
        [sym("scr_lim0"), sym("i64"), [sym("if"), [sym("u<"), sym("hl"), sym("ne")], sym("hl"), sym("ne")]]
    ], [sym("if"), [
        sym("and"),
        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0], 0],
        [sym("u>="), sym("saved_hp"), sym("ns")]
    ], [sym("let*"), [
        [
            sym("avail"),
            sym("i64"),
            [
                sym("if"),
                [sym("u>"), sym("scr_lim0"), sym("cur_hp")],
                [sym("-"), sym("scr_lim0"), sym("cur_hp")],
                0
            ]
        ],
        [
            sym("cd_a"),
            sym("i64"),
            [
                sym("+"),
                sym("t73"),
                [
                    sym("if"),
                    [
                        sym("!="),
                        [
                            sym("and"),
                            [
                                sym("load"),
                                sym("i64"),
                                [sym("i64->ptr"), [sym("+"), [sym("+"), sym("tc"), 63424], [sym("shl"), sym("new_depth"), 5]]],
                                16
                            ],
                            4
                        ],
                        0
                    ],
                    64,
                    56
                ]
            ]
        ],
        [
            sym("raw"),
            sym("i64"),
            [
                sym("if"),
                [sym("=="), sym("sb"), 2],
                0,
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cd_a")], 0]
            ]
        ],
        [sym("sk"), sym("i64"), [sym("and"), sym("raw"), 63]]
    ], [sym("if"), [sym(">"), sym("avail"), 0], [sym("set!"), sym("nur_done"), 0]], [sym("if"), [sym(">"), sym("sk"), 0], [
        sym("progn"),
        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cd_a")], 0, [sym("-"), sym("raw"), 1]],
        [sym("if"), [sym("!="), sym("had_grow"), 0], [sym("set!"), sym("nur_aborted"), 1]]
    ], [
        sym("let*"),
        [
            [sym("q_asz"), sym("i64"), [sym("shr"), sym("max_need"), 3]],
            [sym("c1"), sym("i64"), [sym("if"), [sym("u<"), sym("q_asz"), 1048576], sym("q_asz"), 1048576]],
            [sym("u_cap"), sym("i64"), [sym("if"), [sym("u>"), sym("c1"), 65536], sym("c1"), 65536]],
            [
                sym("live_cap"),
                sym("i64"),
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), sym("had_grow"), 0],
                        [sym("u>"), sym("max_need"), 131072],
                        [sym("u>"), sym("avail"), sym("u_cap")]
                    ],
                    sym("u_cap"),
                    sym("avail")
                ]
            ]
        ],
        [
            sym("if"),
            [sym("!="), sym("had_grow"), 0],
            [
                sym("let*"),
                [
                    [sym("nsz_e"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                    [
                        sym("soft_sz"),
                        sym("i64"),
                        [
                            sym("-"),
                            [
                                sym("if"),
                                [sym("and"), [sym("u>"), sym("had_grow"), sym("ns")], [sym("u<"), sym("had_grow"), sym("ne")]],
                                sym("had_grow"),
                                sym("ne")
                            ],
                            sym("ns")
                        ]
                    ],
                    [
                        sym("shr_thr"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("and"), [sym(">"), sym("nsz_e"), 0], [sym("u>="), sym("soft_sz"), sym("nsz_e")]],
                            [sym("-"), sym("soft_sz"), [sym("shr"), sym("soft_sz"), 2]],
                            sym("soft_sz")
                        ]
                    ],
                    [sym("u8"), sym("i64"), [sym("+"), [sym("-"), sym("saved_hp"), sym("ns")], 8]],
                    [
                        sym("rem_s"),
                        sym("i64"),
                        [sym("if"), [sym("u>"), sym("shr_thr"), sym("u8")], [sym("-"), sym("shr_thr"), sym("u8")], 0]
                    ],
                    [sym("c2"), sym("i64"), [sym("if"), [sym("u<"), sym("rem_s"), sym("c1")], sym("rem_s"), sym("c1")]]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), sym("new_depth"), 0],
                        [sym(">"), sym("c2"), sym("avail")],
                        [sym("u>"), [sym("+"), sym("cur_hp"), sym("c2")], sym("cur_hp")]
                    ],
                    [
                        sym("let"),
                        [[sym("g_ok"), sym("i64"), 0]],
                        [
                            sym("impl"),
                            [
                                sym("apple"),
                                [
                                    sym("if"),
                                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("t73")], 16], 0],
                                    [
                                        sym("set!"),
                                        sym("g_ok"),
                                        [sym("call"), "rt_w1s_arena_grow_at", [sym("+"), sym("cur_hp"), sym("c2")]]
                                    ]
                                ]
                            ],
                            [
                                sym("portable"),
                                [
                                    sym("set!"),
                                    sym("g_ok"),
                                    [sym("call"), "rt_w1s_arena_grow_at", [sym("+"), sym("cur_hp"), sym("c2")]]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("g_ok"), 0],
                            [
                                sym("progn"),
                                [sym("set!"), sym("scr_lim0"), [sym("tc-load"), sym("nursery-end")]],
                                [sym("set!"), sym("avail"), [sym("-"), sym("scr_lim0"), sym("cur_hp")]],
                                [sym("set!"), sym("live_cap"), sym("avail")],
                                [sym("set!"), sym("nur_done"), 0]
                            ]
                        ]
                    ]
                ],
                [sym("if"), [sym("u<"), sym("c2"), sym("live_cap")], [sym("set!"), sym("live_cap"), sym("c2")]]
            ]
        ],
        [
            sym("if"),
            [sym(">"), sym("live_cap"), 0],
            [
                sym("let"),
                [
                    [
                        sym("ok"),
                        sym("i64"),
                        [
                            sym("call"),
                            "rt_w1s_arena_evac_nur",
                            [sym("val->i64"), sym("v")],
                            sym("saved_hp"),
                            sym("cur_hp"),
                            [sym("+"), sym("cur_hp"), sym("live_cap")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("ok"), 1],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("raw"), 511], 0],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cd_a")], 0, [sym("and"), sym("raw"), -512]]
                        ],
                        [
                            sym("tailcall"),
                            "rt_w1s_arena_maybe_shrink",
                            [sym("i64->val"), [sym("or"), sym("saved_hp"), [sym("and"), [sym("val->i64"), sym("v")], 7]]],
                            sym("tc"),
                            sym("had_grow"),
                            0
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("arm"),
                                sym("b1"),
                                [
                                    sym("or"),
                                    [sym("=="), sym("ok"), 3],
                                    [sym("and"), [sym("=="), sym("ok"), 0], [sym("u>="), [sym("+"), sym("live_cap"), 8], sym("u_cap")]]
                                ]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("u>="), sym("live_cap"), sym("avail")], [sym("u>="), sym("ok"), 2]],
                            [sym("set!"), sym("nur_done"), 1]
                        ],
                        [sym("if"), [sym("=="), sym("ok"), 0], [sym("set!"), sym("nur_aborted"), 1]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("sb"), 2],
                                [sym("or"), sym("arm"), [sym("!="), [sym("and"), sym("raw"), 511], 0]]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("lvl"), sym("i64"), [sym("and"), [sym("shr"), sym("raw"), 6], 7]],
                                    [sym("nraw"), sym("i64"), [sym("and"), sym("raw"), -512]]
                                ],
                                [
                                    sym("if"),
                                    sym("arm"),
                                    [
                                        sym("if"),
                                        [sym("<"), sym("lvl"), 5],
                                        [
                                            sym("set!"),
                                            sym("nraw"),
                                            [sym("or"), sym("nraw"), [sym("if"), [sym("=="), sym("lvl"), 0], [sym("if"), [sym("=="), sym("ok"), 3], 196, 64], [sym("or"), [sym("shl"), 1, [sym("+"), sym("lvl"), 1]], [sym("shl"), [sym("+"), sym("lvl"), 2], 6]]]]
                                        ],
                                        [
                                            sym("let"),
                                            [[sym("s1"), sym("i64"), [sym("+"), [sym("*"), [sym("shr"), sym("raw"), 9], 25214903917], 19194025463083391]]],
                                            [sym("set!"), sym("nraw"), [sym("or"), [sym("+"), 480, [sym("and"), [sym("shr"), sym("s1"), 51], 15]], [sym("shl"), sym("s1"), 9]]]
                                        ]
                                    ]
                                ],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cd_a")], 0, sym("nraw")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]]]], [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("old-start")], 0],
        [
            sym("let*"),
            [
                [sym("init_need"), sym("i64"), [sym("call"), "rt_w1s_clamp_cap", sym("max_need")]],
                [
                    sym("isz"),
                    sym("i64"),
                    [sym("call"), "rt_w1s_old_init_sz", sym("init_need"), [sym("tc-load"), sym("nursery-size")]]
                ]
            ],
            [
                sym("if"),
                [sym("=="), [sym("call"), "rt_w1s_old_try_init", sym("isz")], 0],
                [
                    sym("progn"),
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("=="), sym("nur_done"), 0],
                            [sym("u>"), sym("scr_lim0"), sym("cur_hp")],
                            [
                                sym("=="),
                                [
                                    sym("call"),
                                    "rt_w1s_arena_evac_nur",
                                    [sym("val->i64"), sym("v")],
                                    sym("saved_hp"),
                                    sym("cur_hp"),
                                    sym("scr_lim0")
                                ],
                                1
                            ]
                        ],
                        [
                            sym("tailcall"),
                            "rt_w1s_arena_maybe_shrink",
                            [sym("i64->val"), [sym("or"), sym("saved_hp"), [sym("and"), [sym("val->i64"), sym("v")], 7]]],
                            sym("tc"),
                            sym("had_grow"),
                            0
                        ]
                    ],
                    [sym("call-void"), "rt_gc_oom"],
                    [sym("ret"), sym("v")]
                ]
            ]
        ]
    ], [
        sym("let*"),
        [
            [sym("os2"), sym("i64"), [sym("tc-load"), sym("old-start")]],
            [sym("oe2"), sym("i64"), [sym("tc-load"), sym("old-end")]],
            [
                sym("lim_oe"),
                sym("i64"),
                [sym("+"), sym("os2"), [sym("call"), "rt_w1s_clamp_cap", [sym("-"), sym("oe2"), sym("os2")]]]
            ]
        ],
        [
            sym("if"),
            [sym("u>"), [sym("+"), [sym("tc-load"), sym("old-bump")], sym("max_need")], sym("lim_oe")],
            [
                sym("let"),
                [[sym("kept"), sym("val"), sym("v")]],
                [sym("call-void"), "rt_w1s_sb_gc_entry", 1],
                [sym("ret"), sym("kept")]
            ]
        ],
        [
            sym("let"),
            [
                [
                    sym("evac_v"),
                    sym("i64"),
                    [sym("call"), "rt_w1s_arena_evac_val", [sym("val->i64"), sym("v")], sym("saved_hp"), sym("cur_hp")]
                ]
            ],
            [
                sym("if"),
                [sym(">"), sym("new_depth"), 0],
                [
                    sym("let"),
                    [
                        [
                            sym("outer"),
                            sym("i64"),
                            [sym("+"), [sym("+"), sym("tc"), 63424], [sym("shl"), [sym("-"), sym("new_depth"), 1], 5]]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("outer")],
                        16,
                        [sym("or"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("outer")], 16], 1]
                    ]
                ],
                [
                    sym("tailcall"),
                    "rt_w1s_arena_maybe_shrink",
                    [sym("i64->val"), sym("evac_v")],
                    sym("tc"),
                    [sym("or"), sym("had_grow"), sym("nur_aborted")],
                    sym("nur_aborted")
                ]
            ],
            [sym("ret"), [sym("i64->val"), sym("evac_v")]]
        ]
    ]]]])

# Dynamic builders for rt_w1s_arena_grow and rt_w1s_arena_maybe_shrink (zero static xa_qs_cells .bss).
# local
def xa_w1s_arena_part07b_dyn():
    return [
        [
            sym("routine"),
            "rt_w1s_arena_grow",
            [[sym("need"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("=="), [sym("tc-load"), sym("arena-depth")], 0], [sym("ret"), 0]],
            [sym("tailcall"), "rt_w1s_arena_grow_at", sym("need")]
        ],
        [
            sym("routine"),
            "rt_w1s_arena_maybe_shrink",
            [
                [sym("v"), sym("val")],
                [sym("tc"), sym("i64")],
                [sym("flag"), sym("i64")],
                [sym("half_gc"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("ta"), sym("i64"), [sym("+"), sym("tc"), 122880]]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                        [
                            sym("or"),
                            [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2], [sym("!="), sym("flag"), 0]],
                            [
                                sym("and"),
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ta")], 8], 0],
                                [
                                    sym("!="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ta")], 112], 4611686018427387904],
                                    0
                                ]
                            ]
                        ]
                    ],
                    [sym("tailcall"), "rt_w1s_arena_shrink_ret", sym("v"), sym("half_gc")]
                ],
                [sym("ret"), sym("v")]
            ]
        ]
    ]

# Part 7b of the xa-air-rt-w1s-gc-arena-routines Alien-S routine bundle: 4 routines.
# local
def xa_air_rt_w1s_gc_arena_routines_part_07b():
    return append(
        xa_w1s_arena_part07b_dyn(),
        [
            [
                sym("routine"),
                "rt_w1s_arena_exit_remchk",
                [[sym("v"), sym("val")]],
                sym("->"),
                [sym("val")],
                [
                    sym("let*"),
                    [
                        [sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]],
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [
                            sym("ent"),
                            sym("i64"),
                            [sym("+"), [sym("+"), sym("tc"), 63424], [sym("shl"), [sym("-"), sym("depth"), 1], 5]]
                        ],
                        [sym("saved_ep"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 8]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("call"), "rt_w1s_remset_ptr_obj_p", [sym("shr"), sym("saved_ep"), 32]], 0],
                        [sym("progn"), [sym("call-void"), "rt_arena_exit_mv"], [sym("ret"), sym("v")]]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("ent")],
                        16,
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16], -3]
                    ],
                    [sym("tailcall"), "rt_arena_exit", sym("v")]
                ]
            ],
            [
                sym("routine"),
                "rt_w1s_acr_arena_unspill",
                [[sym("tc"), sym("i64")], [sym("sb"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let*"),
                    [
                        [sym("ta"), sym("i64"), [sym("+"), sym("tc"), 122880]],
                        [sym("acr_m"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ta")], 8]],
                        [sym("acr_i"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ta")], 24]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("acr_m"), 0],
                            [
                                sym("!="),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ta")], 112], 4611686018427387904],
                                0
                            ],
                            [sym("=="), sym("acr_i"), 0],
                            [sym("or"), [sym("=="), sym("sb"), 0], [sym("=="), sym("sb"), 3]]
                        ],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ta")], 120, -1],
                            [sym("call-void"), "rt_gc_entry"],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ta")], 120, 0],
                            [sym("ret"), 1]
                        ]
                    ],
                    [sym("ret"), [sym("if"), [sym("!="), [sym("or"), sym("acr_m"), sym("acr_i")], 0], 1, 0]]
                ]
            ]
        ]
    )

# Part 8 of the xa-air-rt-w1s-gc-arena-routines Alien-S routine bundle: 3 routines.
# local
def xa_air_rt_w1s_gc_arena_routines_part_08():
    return xa_air_rt_subst(sym("_"), xa_air_rt_gc_form(0, None, None), [[sym("routine"), "rt_w1s_arena_shrink_ret", [[sym("v"), sym("val")], [sym("half_gc"), sym("i64")]], sym("->"), [sym("val")], [sym("call-void"), "rt_w1s_nursery_shrink"], [
        sym("let*"),
        [
            [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
            [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
        ],
        [
            sym("if"),
            [sym("!="), [sym("call"), "rt_w1s_acr_arena_unspill", sym("tc"), sym("sb")], 0],
            [sym("ret"), sym("v")]
        ],
        [
            sym("let*"),
            [
                [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                [sym("cur_hp"), sym("i64"), [sym("hp-get")]],
                [sym("nsz_r"), sym("i64"), [sym("-"), sym("ne"), sym("ns")]],
                [sym("used_n"), sym("i64"), [sym("-"), sym("cur_hp"), sym("ns")]],
                [sym("t69"), sym("i64"), [sym("+"), sym("tc"), 69632]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("=="), sym("ns"), 0],
                    [sym("u<="), sym("ne"), sym("ns")],
                    [sym("u>="), [sym("-"), sym("used_n"), 1], sym("nsz_r")],
                    [sym("=="), sym("sb"), 2],
                    [
                        sym("!="),
                        [
                            sym("or"),
                            [sym("tc-load"), sym("is-major")],
                            [
                                sym("or"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("t69")], 16],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("t69")], 88]
                            ]
                        ],
                        0
                    ]
                ],
                [sym("ret"), sym("v")]
            ],
            [
                sym("impl"),
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [[sym("t73"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73760]]]],
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [
                                    sym("or"),
                                    [sym("load"), sym("i64"), sym("t73"), 16],
                                    [sym("or"), [sym("load"), sym("i64"), sym("t73"), 24], [sym("load"), sym("i64"), sym("t73"), 32]]
                                ],
                                0
                            ],
                            [sym("ret"), sym("v")]
                        ]
                    ]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("se"), sym("i64"), [sym("call"), "rt_w1s_nursery_soft_end", sym("ns"), sym("ne")]],
                    [
                        sym("soft_sz"),
                        sym("i64"),
                        [sym("if"), [sym("u>"), sym("se"), sym("ns")], [sym("-"), sym("se"), sym("ns")], 0]
                    ],
                    [sym("nsz0"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                    [sym("nsz_e"), sym("i64"), [sym("if"), [sym("=="), sym("nsz0"), 0], sym("nsz_r"), sym("nsz0")]],
                    [
                        sym("thr"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("half_gc"), 0],
                            [sym("shr"), sym("soft_sz"), 1],
                            [
                                sym("if"),
                                [sym("u>="), sym("soft_sz"), sym("nsz_e")],
                                [sym("-"), sym("soft_sz"), [sym("shr"), sym("soft_sz"), 2]],
                                sym("soft_sz")
                            ]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym(">"), sym("soft_sz"), 0], [sym("u>="), sym("used_n"), sym("thr")]],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [sym("or"), [sym("tc-load"), sym("old-start")], [sym("tc-load"), sym("old-alt-start")]],
                                0
                            ],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [
                                        sym("call"),
                                        "rt_w1s_old_try_init",
                                        [sym("call"), "rt_w1s_old_init_sz", sym("used_n"), sym("nsz_e")]
                                    ],
                                    0
                                ],
                                [sym("ret"), sym("v")]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("os"), sym("i64"), [sym("tc-load"), sym("old-start")]],
                                [sym("oe"), sym("i64"), [sym("tc-load"), sym("old-end")]],
                                [sym("ob"), sym("i64"), [sym("tc-load"), sym("old-bump")]]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("!="), sym("os"), 0], [sym("u>"), sym("oe"), sym("os")]],
                                [
                                    sym("let"),
                                    [[sym("b_oe"), sym("i64"), sym("oe")], [sym("osz"), sym("i64"), [sym("-"), sym("oe"), sym("os")]]],
                                    [
                                        sym("if"),
                                        [
                                            sym("and"),
                                            [sym("u>="), sym("osz"), 65536],
                                            [sym("u<="), sym("osz"), 2097152],
                                            [sym("=="), [sym("and"), sym("osz"), [sym("-"), sym("osz"), 1]], 0]
                                        ],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("semi"), sym("i64"), [sym("tc-load"), sym("semi-size")]],
                                                [
                                                    sym("acr_sl"),
                                                    sym("i64"),
                                                    [
                                                        sym("+"),
                                                        [
                                                            sym("+"),
                                                            sym("os"),
                                                            [sym("+"), [sym("if"), [sym("u<"), sym("semi"), 65536], 65536, sym("semi")], sym("nsz_e")]
                                                        ],
                                                        4096
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("and"), [sym("u>="), sym("acr_sl"), sym("os")], [sym("u<"), sym("acr_sl"), sym("b_oe")]],
                                                [sym("set!"), sym("b_oe"), sym("acr_sl")]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("lim_oe"),
                                                sym("i64"),
                                                [sym("+"), sym("os"), [sym("call"), "rt_w1s_clamp_cap", [sym("-"), sym("b_oe"), sym("os")]]]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [
                                                sym("and"),
                                                [sym("u>="), sym("lim_oe"), sym("ob")],
                                                [sym("u<="), sym("used_n"), [sym("-"), sym("lim_oe"), sym("ob")]]
                                            ],
                                            [sym("call-void"), "rt_gc_entry"]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], [sym("ret"), sym("v")]], [
        sym("routine"),
        "rt_arena_exit",
        [[sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
            [sym("if"), [sym("!="), sym("depth"), 1], [sym("tailcall"), "rt_w1s_arena_exit_nest", sym("v")]],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("ent"), sym("i64"), [sym("+"), sym("tc"), 63424]],
                    [sym("flags"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("flags"), 1], 0],
                    [sym("tailcall"), "rt_w1s_arena_exit_dirty", sym("v")]
                ],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 8], 4294967295],
                        [
                            sym("and"),
                            [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]],
                            4294967295
                        ]
                    ],
                    [sym("tailcall"), "rt_w1s_arena_exit_dirty", sym("v")]
                ],
                [
                    sym("let"),
                    [
                        [sym("saved_hp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 0]],
                        [sym("cur_hp"), sym("i64"), [sym("hp-get")]]
                    ],
                    [
                        sym("if"),
                        [sym("u<="), sym("cur_hp"), sym("saved_hp")],
                        [sym("tailcall"), "rt_w1s_arena_exit_dirty", sym("v")]
                    ],
                    sym("_"),
                    [sym("tc-store"), sym("mv-roots"), 0, [None]],
                    [sym("tc-store"), sym("mv-roots"), 1, [None]],
                    [sym("tc-store"), sym("mv-roots"), 2, [None]],
                    [sym("tc-store"), sym("mv-roots"), 3, [None]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("flags"), 2], 0],
                        [sym("tailcall"), "rt_w1s_arena_exit_remchk", sym("v")]
                    ],
                    [
                        sym("let"),
                        [[sym("z"), sym("i64"), [sym("-"), sym("depth"), 1]]],
                        [sym("tc-store"), sym("arena-depth"), sym("z")],
                        [sym("tc-store"), sym("arena-base"), sym("z")]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("vw"), sym("i64"), [sym("val->i64"), sym("v")]],
                            [sym("tg"), sym("i64"), [sym("and"), sym("vw"), 7]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("u<"), [sym("-"), sym("tg"), 1], 6],
                                [
                                    sym("u<"),
                                    [sym("-"), [sym("-"), sym("vw"), sym("tg")], sym("saved_hp")],
                                    [sym("-"), sym("cur_hp"), sym("saved_hp")]
                                ]
                            ],
                            [sym("tailcall"), "rt_w1s_arena_exit_evac", sym("v"), sym("saved_hp"), sym("cur_hp"), 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0], 0],
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                        ],
                        [sym("tailcall"), "rt_w1s_arena_reset_ret", sym("v"), sym("tc"), sym("saved_hp")]
                    ],
                    [sym("hp-set"), sym("saved_hp")],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73768]], 0], 0],
                            [
                                sym("and"),
                                [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0], 0],
                                [
                                    sym("!="),
                                    [
                                        sym("and"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122992]], 0],
                                        4611686018427387904
                                    ],
                                    0
                                ]
                            ]
                        ],
                        [sym("tailcall"), "rt_w1s_arena_shrink_ret", sym("v"), 0]
                    ],
                    [sym("ret"), sym("v")]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1s_arena_exit_nest",
        [[sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("depth"), sym("i64"), [sym("tc-load"), sym("arena-depth")]]],
            [sym("if"), [sym("=="), sym("depth"), 0], [sym("ret"), sym("v")]],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [sym("new_depth"), sym("i64"), [sym("-"), sym("depth"), 1]],
                    [
                        sym("ent"),
                        sym("i64"),
                        [sym("+"), [sym("+"), sym("tc"), 63424], [sym("shl"), sym("new_depth"), 5]]
                    ],
                    [sym("flags"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 16]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("flags"), 1], 0],
                    [sym("tailcall"), "rt_w1s_arena_exit_dirty", sym("v")]
                ],
                [
                    sym("if"),
                    [
                        sym("!="),
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 8], 4294967295],
                        [
                            sym("and"),
                            [sym("+"), [sym("tc-load"), sym("gc-minor-cnt")], [sym("tc-load"), sym("gc-major-cnt")]],
                            4294967295
                        ]
                    ],
                    [sym("tailcall"), "rt_w1s_arena_exit_dirty", sym("v")]
                ],
                [
                    sym("let"),
                    [
                        [sym("saved_hp"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ent")], 0]],
                        [sym("cur_hp"), sym("i64"), [sym("hp-get")]]
                    ],
                    [
                        sym("if"),
                        [sym("u<="), sym("cur_hp"), sym("saved_hp")],
                        [sym("tailcall"), "rt_w1s_arena_exit_dirty", sym("v")]
                    ],
                    [sym("call-void"), "rt_w1s_sync_arenas", [sym("+"), sym("tc"), 63424], 0],
                    [sym("tc-store"), sym("mv-roots"), 0, [None]],
                    [sym("tc-store"), sym("mv-roots"), 1, [None]],
                    [sym("tc-store"), sym("mv-roots"), 2, [None]],
                    [sym("tc-store"), sym("mv-roots"), 3, [None]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("flags"), 2], 0],
                        [sym("tailcall"), "rt_w1s_arena_exit_remchk", sym("v")]
                    ],
                    [sym("tc-store"), sym("arena-depth"), sym("new_depth")],
                    [
                        sym("tc-store"),
                        sym("arena-base"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ent"), 32]], 0]
                    ],
                    [
                        sym("tc-store"),
                        sym("arena-epoch"),
                        [sym("loadx"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 72192]], sym("new_depth"), 8, 0]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("vw"), sym("i64"), [sym("val->i64"), sym("v")]],
                            [sym("tg"), sym("i64"), [sym("and"), sym("vw"), 7]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("u<"), [sym("-"), sym("tg"), 1], 6],
                                [
                                    sym("u<"),
                                    [sym("-"), [sym("-"), sym("vw"), sym("tg")], sym("saved_hp")],
                                    [sym("-"), sym("cur_hp"), sym("saved_hp")]
                                ]
                            ],
                            [
                                sym("tailcall"),
                                "rt_w1s_arena_exit_evac",
                                sym("v"),
                                sym("saved_hp"),
                                sym("cur_hp"),
                                sym("new_depth")
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0], 0],
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                        ],
                        [sym("tailcall"), "rt_w1s_arena_reset_ret", sym("v"), sym("tc"), sym("saved_hp")]
                    ],
                    [sym("hp-set"), sym("saved_hp")],
                    [sym("ret"), sym("v")]
                ]
            ]
        ]
    ]])

# Per-TC hold table: [capacity, length], dense [mapping | mark] words, then 2*capacity buckets.
# Buckets are dense indices plus one, never addresses or owning references. Capacity is a power of two.
# local
def xa_air_rt_w1s_sbin_routines():
    return cons(
        xa_air_rt_gc_form(10, None, None),
        [
            [
                sym("routine"),
                "rt_w1s_sbin_bytes",
                [[sym("cap"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [
                    sym("let"),
                    [[sym("pgmask"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 16383, 4095]]],
                    [
                        sym("ret"),
                        [
                            sym("and"),
                            [sym("+"), [sym("+"), 16, [sym("*"), sym("cap"), 24]], sym("pgmask")],
                            [sym("xor"), sym("pgmask"), -1]
                        ]
                    ]
                ]
            ],
            [
                sym("routine"),
                "rt_w1s_sbin_slot",
                [[sym("tab"), sym("i64")], [sym("m"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [
                    sym("let*"),
                    [
                        [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0]],
                        [sym("ep"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("tab"), 16]]],
                        [sym("buckets"), sym("i64"), [sym("+"), [sym("+"), sym("tab"), 16], [sym("shl"), sym("cap"), 3]]],
                        [sym("mask"), sym("i64"), [sym("-"), [sym("shl"), sym("cap"), 1], 1]],
                        [
                            sym("i"),
                            sym("i64"),
                            [
                                sym("and"),
                                [sym("shr"), [sym("*"), [sym("shr"), sym("m"), 12], -7046029254386353131], 32],
                                sym("mask")
                            ]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("=="), 1, 1],
                        [
                            sym("let*"),
                            [
                                [sym("slot"), sym("i64"), [sym("+"), sym("buckets"), [sym("shl"), sym("i"), 3]]],
                                [sym("entry"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0]]
                            ],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("=="), sym("entry"), 0],
                                    [
                                        sym("=="),
                                        [sym("and"), [sym("loadx"), sym("i64"), sym("ep"), [sym("-"), sym("entry"), 1], 8, 0], -2],
                                        sym("m")
                                    ]
                                ],
                                [sym("ret"), sym("slot")]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("and"), [sym("+"), sym("i"), 1], sym("mask")]]
                    ],
                    [sym("ret"), 0]
                ]
            ],
            [
                sym("routine"),
                "rt_w1s_sbin_reindex",
                [[sym("tab"), sym("i64")], [sym("len"), sym("i64")]],
                sym("->"),
                None,
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [
                    sym("let*"),
                    [
                        [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0]],
                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 16]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("memset"),
                        [sym("i64->ptr"), [sym("+"), sym("ep"), [sym("shl"), sym("cap"), 3]]],
                        [sym("trunc"), sym("i8"), 0],
                        [sym("shl"), sym("cap"), 4]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("len")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("m"),
                                    sym("i64"),
                                    [sym("and"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("i"), 8, 0], -2]
                                ],
                                [sym("slot"), sym("i64"), [sym("call"), "rt_w1s_sbin_slot", sym("tab"), sym("m")]]
                            ],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0, [sym("+"), sym("i"), 1]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ]
            ],
            [
                sym("routine"),
                "rt_w1s_sbin_mark_in",
                [[sym("tab"), sym("i64")], [sym("m"), sym("i64")]],
                sym("->"),
                None,
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [
                    sym("let*"),
                    [
                        [sym("slot"), sym("i64"), [sym("call"), "rt_w1s_sbin_slot", sym("tab"), sym("m")]],
                        [sym("entry"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("entry"), 0],
                        [
                            sym("storex"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("tab"), 16]],
                            [sym("-"), sym("entry"), 1],
                            8,
                            0,
                            [sym("or"), sym("m"), 1]
                        ]
                    ]
                ]
            ],
            [
                sym("routine"),
                "rt_w1s_sbin_mark",
                [[sym("m"), sym("i64")]],
                sym("->"),
                None,
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [
                        [
                            sym("tab"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69648]], 0]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("tab"), 0],
                        [sym("call-void"), "rt_w1s_sbin_mark_in", sym("tab"), sym("m")]
                    ]
                ]
            ]
        ]
    )

# Bounded process-wide large-slab reuse pool: unified lock/pop/push/drain, guarded TC drop, bucketing, worker alloc.
# Layout of rt_slab_pool (536 B used, 544 B 16B-aligned in .bss): [0]=lock, [8]=cnt (0..32), [16]=total_bytes (<= 33816576), [24+16*i]={addr, bytes}.
# local
def xa_air_rt_w1s_slab_pool():
    return [[sym("routine"), "rt_w1s_slab_pool_op", [[sym("op"), sym("i64")], [sym("a"), sym("i64")], [sym("b"), sym("i64")]], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard"), sym("no-tc")], [sym("impl"), [sym("linux-kernel"), [
        sym("let"),
        [
            [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_slab_pool"]]],
            [sym("res"), sym("i64"), 0],
            [sym("rem"), sym("i64"), 33]
        ],
        [
            sym("if"),
            [sym("=="), sym("op"), 1],
            [
                sym("let*"),
                [
                    [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("a")]],
                    [sym("ot"), sym("i64"), [sym("shr"), [sym("load"), sym("i64"), sym("mp"), 16], 8]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("u>="), sym("ot"), 16], [sym("u<="), sym("ot"), [sym("-"), sym("b"), 24]]],
                    [sym("store"), sym("i64"), sym("mp"), [sym("+"), sym("ot"), 16], 0]
                ],
                [sym("store"), sym("i64"), sym("mp"), 0, 0],
                [sym("store"), sym("i64"), sym("mp"), 16, 0],
                [sym("store"), sym("i64"), sym("mp"), 24, 0]
            ]
        ],
        [
            sym("while"),
            [sym(">"), sym("rem"), 0],
            [
                sym("let"),
                [[sym("ea"), sym("i64"), 0], [sym("eb"), sym("i64"), 0]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("op"), 1],
                        [
                            sym("or"),
                            [sym("=="), [sym("load-acq"), sym("i64"), sym("p"), 8], 0],
                            [
                                sym("and"),
                                [sym("=="), sym("op"), 0],
                                [sym("or"), [sym("u<"), sym("a"), 262144], [sym("u>"), sym("a"), 16793600]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("rem"), -1],
                    [
                        sym("progn"),
                        [
                            sym("while"),
                            [
                                sym("or"),
                                [sym("!="), [sym("load-acq"), sym("i64"), sym("p"), 0], 0],
                                [sym("!="), [sym("xchg"), sym("i64"), sym("p"), 0, 1], 0]
                            ],
                            [sym("spin-hint")]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("cnt"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 8]],
                                [sym("tot"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 16]],
                                [sym("last"), sym("i64"), [sym("-"), sym("cnt"), 1]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("op"), 0],
                                [
                                    sym("let"),
                                    [[sym("i"), sym("i64"), sym("last")]],
                                    [
                                        sym("while"),
                                        [sym(">="), sym("i"), 0],
                                        [
                                            sym("let"),
                                            [[sym("off"), sym("i64"), [sym("+"), 24, [sym("shl"), sym("i"), 4]]]],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("load"), sym("i64"), sym("p"), [sym("+"), sym("off"), 8]], sym("a")],
                                                [
                                                    sym("let"),
                                                    [[sym("lo"), sym("i64"), [sym("+"), 24, [sym("shl"), sym("last"), 4]]]],
                                                    [sym("set!"), sym("res"), [sym("load"), sym("i64"), sym("p"), sym("off")]],
                                                    [sym("store"), sym("i64"), sym("p"), sym("off"), [sym("load"), sym("i64"), sym("p"), sym("lo")]],
                                                    [sym("store"), sym("i64"), sym("p"), [sym("+"), sym("off"), 8], [sym("load"), sym("i64"), sym("p"), [sym("+"), sym("lo"), 8]]],
                                                    [sym("store"), sym("i64"), sym("p"), 8, sym("last")],
                                                    [sym("store"), sym("i64"), sym("p"), 16, [sym("-"), sym("tot"), sym("a")]],
                                                    [sym("break")]
                                                ]
                                            ]
                                        ],
                                        [sym("set!"), sym("i"), [sym("-"), sym("i"), 1]]
                                    ],
                                    [sym("set!"), sym("rem"), -1]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym(">"), sym("cnt"), 0],
                                        [
                                            sym("or"),
                                            [sym("=="), sym("op"), 2],
                                            [sym(">="), sym("cnt"), 32],
                                            [sym("u>"), [sym("+"), sym("tot"), sym("b")], 33816576]
                                        ]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("lo"), sym("i64"), [sym("+"), 24, [sym("shl"), sym("last"), 4]]]],
                                        [sym("set!"), sym("ea"), [sym("load"), sym("i64"), sym("p"), sym("lo")]],
                                        [sym("set!"), sym("eb"), [sym("load"), sym("i64"), sym("p"), [sym("+"), sym("lo"), 8]]],
                                        [sym("store"), sym("i64"), sym("p"), 8, sym("last")],
                                        [sym("store"), sym("i64"), sym("p"), 16, [sym("-"), sym("tot"), sym("eb")]],
                                        [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 1]]
                                    ],
                                    [
                                        sym("progn"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("op"), 1],
                                            [
                                                sym("let"),
                                                [[sym("wo"), sym("i64"), [sym("+"), 24, [sym("shl"), sym("cnt"), 4]]]],
                                                [sym("store"), sym("i64"), sym("p"), sym("wo"), sym("a")],
                                                [sym("store"), sym("i64"), sym("p"), [sym("+"), sym("wo"), 8], sym("b")],
                                                [sym("store"), sym("i64"), sym("p"), 8, [sym("+"), sym("cnt"), 1]],
                                                [sym("store"), sym("i64"), sym("p"), 16, [sym("+"), sym("tot"), sym("b")]]
                                            ]
                                        ],
                                        [sym("set!"), sym("rem"), -1]
                                    ]
                                ]
                            ]
                        ],
                        [sym("store-rel"), sym("i64"), sym("p"), 0, 0]
                    ]
                ],
                [sym("if"), [sym("!="), sym("ea"), 0], [sym("sys-void"), sym("munmap"), sym("ea"), sym("eb")]]
            ],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("=="), sym("res"), 0],
                    [sym("!="), sym("b"), 0],
                    [sym("<="), sym("rem"), 0],
                    [sym("!="), sym("op"), 1]
                ],
                [
                    sym("progn"),
                    [sym("set!"), sym("res"), [sym("sys"), sym("mmap"), 0, sym("a"), 3, 34, -1, 0]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("res"), 0], [sym("u>"), sym("res"), -4096]],
                        [
                            sym("progn"),
                            [sym("set!"), sym("res"), 0],
                            [
                                sym("if"),
                                [sym("and"), [sym("=="), sym("op"), 0], [sym("!="), [sym("load-acq"), sym("i64"), sym("p"), 8], 0]],
                                [sym("progn"), [sym("set!"), sym("op"), 2], [sym("set!"), sym("rem"), 33]]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("if"),
            [sym("and"), [sym("=="), sym("op"), 1], [sym("=="), sym("rem"), 0]],
            [sym("sys-void"), sym("munmap"), sym("a"), sym("b")]
        ],
        [sym("ret"), sym("res")]
    ]], [
        sym("apple"),
        [
            sym("if"),
            [sym("and"), [sym("=="), sym("op"), 0], [sym("!="), sym("b"), 0]],
            [
                sym("let"),
                [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("a"), 3, 34, -1, 0]]],
                [
                    sym("ret"),
                    [sym("if"), [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]], 0, sym("m")]
                ]
            ]
        ],
        [sym("if"), [sym("=="), sym("op"), 1], [sym("call-void"), "rt_pal_munmap_raw", sym("a"), sym("b")]],
        [sym("ret"), 0]
    ], [
        sym("portable"),
        [
            sym("if"),
            [sym("and"), [sym("=="), sym("op"), 0], [sym("!="), sym("b"), 0]],
            [
                sym("let"),
                [[sym("m"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("a"), 3, 34, -1, 0]]],
                [
                    sym("ret"),
                    [sym("if"), [sym("or"), [sym("<="), sym("m"), 0], [sym("u>"), sym("m"), -4096]], 0, sym("m")]
                ]
            ]
        ],
        [sym("if"), [sym("=="), sym("op"), 1], [sym("sys-void"), sym("munmap"), sym("a"), sym("b")]],
        [sym("ret"), 0]
    ]]], [
        sym("routine"),
        "rt_w1s_slab_drop_tc",
        [[sym("tc"), sym("i64")], [sym("m"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [
            sym("if"),
            [sym("=="), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("m")], 8, -1], 1],
            [
                sym("let"),
                [[sym("bytes"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0]]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("tc"), 0],
                        [sym("u>="), sym("bytes"), 262144],
                        [sym("u<="), sym("bytes"), 16793600],
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 16], 4], 0],
                        [
                            sym("u>="),
                            [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320]], 0], 1],
                            2
                        ],
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0], 0],
                        [sym("u>="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 32]], 0], 1048576],
                        [sym("=="), [sym("call"), "rt_w1s_max_heap_cap_tc", sym("tc")], 0]
                    ],
                    [
                        sym("let"),
                        [[sym("_d"), sym("i64"), [sym("call"), "rt_w1s_slab_pool_op", 1, sym("m"), sym("bytes")]]],
                        [sym("set!"), sym("bytes"), sym("bytes")]
                    ],
                    [
                        sym("impl"),
                        [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("m"), sym("bytes")]],
                        [sym("portable"), [sym("sys-void"), sym("munmap"), sym("m"), sym("bytes")]]
                    ]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1s_slab_leaf_bytes",
        [[sym("need"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [
            sym("let"),
            [[sym("c"), sym("i64"), 1048576], [True, sym("i64"), [sym("-"), sym("need"), 16384]]],
            [
                sym("while"),
                [sym("and"), [sym("u<"), sym("c"), True], [sym("u<"), sym("c"), 16777216]],
                [sym("set!"), sym("c"), [sym("shl"), sym("c"), 1]]
            ],
            [sym("if"), [sym("u<="), True, sym("c")], [sym("ret"), [sym("+"), sym("c"), 16384]]],
            [sym("tailcall"), "rt_w1s_los_map_bytes", sym("need")]
        ]
    ], [
        sym("routine"),
        "rt_w1s_worker_slab_alloc",
        [[sym("totb"), sym("i64")], [sym("sub"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard")],
        [
            sym("impl"),
            [
                sym("linux-kernel"),
                [
                    sym("let"),
                    [
                        [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                        [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("tc-load"), sym("non-main")], 2],
                            [sym("u<"), sym("totb"), 1048576],
                            [sym("u>"), sym("totb"), 16777232],
                            [sym("!="), [sym("tc-load"), sym("arena-base")], 0],
                            [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
                            [sym("u<"), [sym("-"), sym("sb"), 1], 2],
                            [sym(">"), [sym("call"), "rt_w1s_max_heap_cap"], 0],
                            [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0], 0],
                            [sym("u<"), [sym("tc-load"), sym("nursery-size")], 1048576],
                            [
                                sym("u>="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]], 0],
                                16777216
                            ]
                        ],
                        [sym("ret"), 0]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("bytes"), sym("i64"), [sym("call"), "rt_w1s_slab_leaf_bytes", [sym("+"), sym("totb"), 24]]],
                            [sym("m"), sym("i64"), [sym("call"), "rt_w1s_slab_pool_op", 0, sym("bytes"), 0]]
                        ],
                        [sym("if"), [sym("=="), sym("m"), 0], [sym("ret"), 0]],
                        [
                            sym("let"),
                            [[sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("m")]]],
                            [sym("store"), sym("i64"), sym("mp"), 0, sym("bytes")],
                            [sym("store"), sym("i64"), sym("mp"), 8, 1],
                            [
                                sym("store"),
                                sym("i64"),
                                sym("mp"),
                                16,
                                [sym("or"), [sym("shl"), sym("totb"), 8], [sym("or"), sym("sub"), 4]]
                            ],
                            [sym("store"), sym("i64"), sym("mp"), 24, sym("n")],
                            [sym("store"), sym("i64"), sym("mp"), [sym("+"), sym("totb"), 16], 0],
                            [
                                sym("if"),
                                [sym("=="), [sym("call"), "rt_w1s_los_reg", sym("tc"), sym("m"), sym("totb"), 0], 0],
                                [sym("progn"), [sym("sys-void"), sym("munmap"), sym("m"), sym("bytes")], [sym("ret"), 0]]
                            ],
                            [sym("ret"), [sym("+"), sym("m"), 16]]
                        ]
                    ]
                ]
            ],
            [sym("portable"), [sym("ret"), 0]]
        ]
    ]]

# Non-moving Large-Object Space (LOS) promotion helpers for pointer-free leaves (>= 256 KiB): slabs use the exact
# xf-leaf layout ([bytes, refcnt, hdr|4, payload..., freeze_memo=0]) tracked in TC+69648 so major GC marks in O(1)
# without copying, minor GC skips them, actor spawn/send shares them zero-copy, and actor/lib teardown frees them.
# local
def xa_air_rt_w1s_los_routines():
    return xa_air_rt_subst(sym("_"), xa_air_rt_gc_form(1, sym("totb"), None), [
        [
            sym("routine"),
            "rt_w1s_los_map_bytes",
            [[sym("need"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [[sym("mask"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 16383, 4095]]],
                [sym("ret"), [sym("and"), [sym("+"), sym("need"), sym("mask")], [sym("xor"), sym("mask"), -1]]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_los_reg",
            [
                [sym("tc"), sym("i64")],
                [sym("m"), sym("i64")],
                [sym("totb"), sym("i64")],
                [sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0]
                    ],
                    [
                        sym("cap"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("=="), sym("tab"), 0],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0]
                        ]
                    ],
                    [
                        sym("len"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("=="), sym("tab"), 0],
                            0,
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("=="), sym("tab"), 0], [sym(">="), sym("len"), sym("cap")]],
                    [
                        sym("let*"),
                        [
                            [sym("ncap"), sym("i64"), [sym("if"), [sym("=="), sym("cap"), 0], 128, [sym("shl"), sym("cap"), 1]]],
                            [sym("tsz"), sym("i64"), [sym("call"), "rt_w1s_sbin_bytes", sym("ncap")]],
                            [sym("ntab"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("tsz"), 3, 34, -1, 0]]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("ntab"), 0], [sym("u>"), sym("ntab"), -4096]],
                            [sym("ret"), 0]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ntab")], 0, sym("ncap")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ntab")], 8, sym("len")],
                        [
                            sym("if"),
                            [sym("!="), sym("tab"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), sym("ntab"), 16]],
                                    [sym("i64->ptr"), [sym("+"), sym("tab"), 16]],
                                    [sym("shl"), sym("len"), 3]
                                ],
                                [sym("call-void"), "rt_w1s_sbin_reindex", sym("ntab"), sym("len")],
                                [
                                    sym("impl"),
                                    [
                                        sym("apple"),
                                        [sym("call-void"), "rt_pal_munmap_raw", sym("tab"), [sym("call"), "rt_w1s_sbin_bytes", sym("cap")]]
                                    ],
                                    [
                                        sym("portable"),
                                        [sym("sys-void"), sym("munmap"), sym("tab"), [sym("call"), "rt_w1s_sbin_bytes", sym("cap")]]
                                    ]
                                ]
                            ]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0, sym("ntab")],
                        [sym("set!"), sym("tab"), sym("ntab")]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("slot"), sym("i64"), [sym("call"), "rt_w1s_sbin_slot", sym("tab"), sym("m")]]],
                    [
                        sym("if"),
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0], 0],
                        [sym("ret"), 1]
                    ],
                    [
                        sym("storex"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tab"), 16]],
                        sym("len"),
                        8,
                        0,
                        [sym("if"), [sym("!="), sym("is_maj"), 0], [sym("or"), sym("m"), 1], sym("m")]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot")], 0, [sym("+"), sym("len"), 1]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, [sym("+"), sym("len"), 1]],
                    [sym("if"), [sym("=="), sym("is_maj"), 0], sym("_")],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_los_try_promote",
            [
                [sym("op_i"), sym("i64")],
                [sym("chdr"), sym("i64")],
                [sym("tg"), sym("i64")],
                [sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [sym("wasm32"), [sym("ret"), 0]],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [[sym("out"), sym("i64"), 0]],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("is_maj"), 0], [sym("=="), [sym("call"), "rt_w1s_max_heap_cap"], 0]],
                            [
                                sym("let*"),
                                [
                                    [sym("sub"), sym("i64"), [sym("and"), sym("chdr"), 248]],
                                    [sym("totb"), sym("i64"), [sym("shr"), sym("chdr"), 8]],
                                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                                    [sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("=="), [sym("and"), sym("chdr"), 7], 0],
                                        [sym("u>="), sym("totb"), 262144],
                                        [sym("u<="), sym("totb"), 536870912],
                                        [sym("u>="), [sym("-"), sym("sb"), 1], 2],
                                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122904]], 0], 0],
                                        [
                                            sym("or"),
                                            [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0], 0],
                                            [sym("and"), [sym("!="), sym("sub"), 56], [sym("!="), sym("sub"), 136]]
                                        ],
                                        [
                                            sym("or"),
                                            [sym("and"), [sym("=="), sym("tg"), 2], [sym("=="), sym("sub"), 16]],
                                            [
                                                sym("and"),
                                                [sym("=="), sym("tg"), 5],
                                                [
                                                    sym("or"),
                                                    [sym("=="), sym("sub"), 56],
                                                    [sym("=="), sym("sub"), 88],
                                                    [sym("=="), sym("sub"), 136],
                                                    [sym("=="), sym("sub"), 184],
                                                    [sym("=="), sym("sub"), 248]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("bytes"), sym("i64"), [sym("call"), "rt_w1s_los_map_bytes", [sym("+"), sym("totb"), 24]]],
                                            [sym("m"), sym("i64"), [sym("call"), "rt_w1s_slab_pool_op", 0, sym("bytes"), 1]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("m"), 0],
                                            [
                                                sym("if"),
                                                [sym("=="), [sym("call"), "rt_w1s_los_reg", sym("tc"), sym("m"), sym("totb"), 1], 0],
                                                [
                                                    sym("impl"),
                                                    [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("m"), sym("bytes")]],
                                                    [sym("portable"), [sym("sys-void"), sym("munmap"), sym("m"), sym("bytes")]]
                                                ],
                                                [
                                                    sym("let"),
                                                    [
                                                        [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("m")]],
                                                        [sym("nobj"), sym("i64"), [sym("+"), sym("m"), 16]]
                                                    ],
                                                    [sym("store"), sym("i64"), sym("mp"), 0, sym("bytes")],
                                                    [sym("store"), sym("i64"), sym("mp"), 8, 1],
                                                    [sym("store"), sym("i64"), sym("mp"), 16, [sym("or"), sym("chdr"), 4]],
                                                    [
                                                        sym("memcpy"),
                                                        [sym("i64->ptr"), [sym("+"), sym("m"), 24]],
                                                        [sym("i64->ptr"), [sym("+"), sym("op_i"), 8]],
                                                        [sym("-"), sym("totb"), 8]
                                                    ],
                                                    [sym("store"), sym("i64"), sym("mp"), [sym("+"), sym("totb"), 16], 0],
                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 0, [sym("or"), sym("nobj"), 1]],
                                                    [sym("set!"), sym("out"), [sym("or"), sym("nobj"), sym("tg")]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_los_drop",
            [[sym("m"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("if"),
                [sym("!="), [sym("xadd"), sym("i64"), [sym("i64->ptr"), sym("m")], 8, -1], 1],
                [sym("ret")]
            ],
            [
                sym("let"),
                [[sym("bytes"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("m")], 0]]],
                [
                    sym("impl"),
                    [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("m"), sym("bytes")]],
                    [sym("portable"), [sym("sys-void"), sym("munmap"), sym("m"), sym("bytes")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_los_release_all_tc",
            [[sym("tc"), sym("i64")], [sym("unmap_tab"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69704]], 0, 0],
            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69712]], 0, 0],
            [
                sym("let"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                        [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0]],
                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 16]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("len")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("m"),
                                    sym("i64"),
                                    [sym("and"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("i"), 8, 0], -2]
                                ]
                            ],
                            [sym("call-void"), "rt_w1s_los_drop", sym("m")]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, 0],
                    [
                        sym("if"),
                        [sym("!="), sym("unmap_tab"), 0],
                        [
                            sym("let"),
                            [[sym("bytes"), sym("i64"), [sym("call"), "rt_w1s_sbin_bytes", sym("cap")]]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69648]], 0, 0],
                            [
                                sym("impl"),
                                [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("tab"), sym("bytes")]],
                                [sym("portable"), [sym("sys-void"), sym("munmap"), sym("tab"), sym("bytes")]]
                            ]
                        ],
                        [sym("if"), [sym("!="), sym("len"), 0], [sym("call-void"), "rt_w1s_sbin_reindex", sym("tab"), 0]]
                    ]
                ]
            ]
        ]
    ])

# ACR-aware initial old-gen sizing and soft-end cap for rt_old_alloc so pooled 64 KiB..2 MiB ACR actor slabs stay in
# their bucket instead of mapping 1 MiB up front or filling past 2 MiB and thrashing raw unpooled mmap/munmap pairs.
# local
def xa_air_rt_w1s_old_sizing_routines():
    return [
        [
            sym("routine"),
            "rt_w1s_old_init_sz",
            [[sym("sz"), sym("i64")], [sym("nsz"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("pgmask"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 16383, 4095]],
                    [
                        sym("need_sz"),
                        sym("i64"),
                        [sym("and"), [sym("+"), sym("sz"), sym("pgmask")], [sym("xor"), sym("pgmask"), -1]]
                    ],
                    [sym("mcap"), sym("i64"), [sym("call"), "rt_w1s_max_heap_cap"]],
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0], 0],
                    [
                        sym("let*"),
                        [
                            [sym("base0"), sym("i64"), [sym("if"), [sym("u>"), sym("nsz"), 1048576], sym("nsz"), 1048576]],
                            [
                                sym("base_sz"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">"), sym("mcap"), 0], [sym("u>"), sym("base0"), sym("mcap")]],
                                    sym("mcap"),
                                    sym("base0")
                                ]
                            ]
                        ],
                        [
                            sym("ret"),
                            [sym("if"), [sym("u<"), sym("base_sz"), sym("need_sz")], sym("need_sz"), sym("base_sz")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("ret"), [sym("if"), [sym("u<"), sym("need_sz"), 65536], 65536, sym("need_sz")]]
                ],
                [sym("if"), [sym("u>"), sym("need_sz"), 2097152], [sym("ret"), sym("need_sz")]],
                [
                    sym("let*"),
                    [
                        [sym("want0"), sym("i64"), [sym("+"), [sym("+"), [sym("shl"), sym("sz"), 2], sym("nsz")], 4096]],
                        [
                            sym("want"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("and"), [sym(">"), sym("mcap"), 0], [sym("u>"), sym("want0"), sym("mcap")]],
                                [sym("if"), [sym("u>"), sym("need_sz"), sym("mcap")], sym("need_sz"), sym("mcap")],
                                sym("want0")
                            ]
                        ]
                    ],
                    [sym("if"), [sym("u<="), sym("want"), 65536], [sym("ret"), 65536]],
                    [sym("if"), [sym("u<="), sym("want"), 131072], [sym("ret"), 131072]],
                    [sym("if"), [sym("u<="), sym("want"), 262144], [sym("ret"), 262144]],
                    [sym("if"), [sym("u<="), sym("want"), 524288], [sym("ret"), 524288]],
                    [sym("if"), [sym("u<="), sym("want"), 1048576], [sym("ret"), 1048576]],
                    [sym("ret"), 2097152]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_old_soft_oe",
            [
                [sym("tc"), sym("i64")],
                [sym("os"), sym("i64")],
                [sym("oe"), sym("i64")],
                [sym("ob"), sym("i64")],
                [sym("sz"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("mcap"), sym("i64"), [sym("call"), "rt_w1s_max_heap_cap"]]],
                [
                    sym("if"),
                    [sym("and"), [sym(">"), sym("mcap"), 0], [sym("u>"), [sym("-"), sym("oe"), sym("os")], sym("mcap")]],
                    [sym("set!"), sym("oe"), [sym("+"), sym("os"), sym("mcap")]]
                ]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122888]], 0], 0],
                    [sym("=="), sym("ob"), sym("os")],
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 122904]], 0], 0]
                ],
                [sym("ret"), sym("oe")]
            ],
            [
                sym("let"),
                [[sym("osz"), sym("i64"), [sym("-"), sym("oe"), sym("os")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u<"), sym("osz"), 65536],
                        [sym("u>"), sym("osz"), 2097152],
                        [sym("!="), [sym("and"), sym("osz"), [sym("-"), sym("osz"), 1]], 0]
                    ],
                    [sym("ret"), sym("oe")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("nsz"), sym("i64"), [sym("tc-load"), sym("nursery-size")]],
                        [sym("semi"), sym("i64"), [sym("tc-load"), sym("semi-size")]],
                        [sym("base"), sym("i64"), [sym("if"), [sym("u<"), sym("semi"), 65536], 65536, sym("semi")]],
                        [sym("r4"), sym("i64"), [sym("shl"), sym("sz"), 2]],
                        [sym("span"), sym("i64"), [sym("if"), [sym("u<"), sym("base"), sym("r4")], sym("r4"), sym("base")]],
                        [
                            sym("lim1"),
                            sym("i64"),
                            [sym("+"), [sym("+"), sym("os"), [sym("+"), sym("span"), sym("nsz")]], 4096]
                        ],
                        [sym("margin"), sym("i64"), [sym("+"), [sym("+"), sym("nsz"), sym("sz")], 8192]],
                        [
                            sym("lim2"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("u>"), sym("osz"), sym("margin")],
                                [sym("+"), sym("os"), [sym("-"), sym("osz"), sym("margin")]],
                                sym("oe")
                            ]
                        ],
                        [
                            sym("lim"),
                            sym("i64"),
                            [sym("if"), [sym("u<"), sym("lim1"), sym("lim2")], sym("lim1"), sym("lim2")]
                        ]
                    ],
                    [sym("ret"), [sym("if"), [sym("u<"), sym("lim"), sym("oe")], sym("lim"), sym("oe")]]
                ]
            ]
        ]
    ]

# Drop future blocks during collection without requiring a current TC.
# local
def xa_air_rt_w1s_gc_future_release():
    return [
        [
            sym("routine"),
            "rt_w1s_fut_release_blk",
            [[sym("blk"), sym("i64")], [sym("tab"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("<="), sym("blk"), 2], [sym("ret")]],
            [
                sym("let"),
                [
                    [
                        sym("old"),
                        sym("i64"),
                        [sym("xadd"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 56]], 0, -1]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("old"), 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("enc"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("blk"), 40]], 0]
                            ]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), [sym("and"), sym("enc"), 7], 0],
                                [sym("!="), sym("enc"), 7],
                                [sym("!="), [sym("and"), sym("enc"), -8], 0]
                            ],
                            [
                                sym("let*"),
                                [
                                    [sym("em"), sym("i64"), [sym("and"), sym("enc"), -8]],
                                    [sym("fl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("em")], 16]],
                                    [sym("eab"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("em")], 8]],
                                    [
                                        sym("need_w2p"),
                                        sym("b1"),
                                        [
                                            sym("or"),
                                            [
                                                sym("and"),
                                                [sym("=="), [sym("and"), [sym("shr"), sym("fl"), 62], 1], 0],
                                                [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 60], 1], 0]
                                            ],
                                            [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 61], 1], 0],
                                            [sym("!="), [sym("and"), [sym("shr"), sym("fl"), 58], 1], 0]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("and"), sym("need_w2p"), [sym("!="), sym("tab"), 0]],
                                    [
                                        sym("progn"),
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("blk")],
                                            0,
                                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16]
                                        ],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16, sym("blk")],
                                        [sym("ret")]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym(">"), sym("eab"), 0],
                                    [
                                        sym("impl"),
                                        [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("em"), sym("eab")]],
                                        [sym("portable"), [sym("sys-void"), sym("munmap"), sym("em"), sym("eab")]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("bsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 16384, 4096]]],
                            [
                                sym("impl"),
                                [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("blk"), sym("bsz")]],
                                [sym("portable"), [sym("sys-void"), sym("munmap"), sym("blk"), sym("bsz")]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Part 9 of the xa-air-rt-w1s-gc-arena-routines Alien-S routine bundle: 5 routines.
# local
def xa_air_rt_w1s_gc_arena_routines_part_09():
    return [
        [
            sym("routine"),
            "rt_w1s_fut_weak_reg_tc",
            [
                [sym("tc"), sym("i64")],
                [sym("fut_obj"), sym("i64")],
                [sym("blk"), sym("i64")],
                [sym("free_fn"), sym("i64")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("tab"), 0],
                    [
                        sym("let"),
                        [
                            [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                            [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0]]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("len"), sym("cap")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("old_bytes"),
                                        sym("i64"),
                                        [sym("and"), [sym("+"), [sym("+"), 32, [sym("*"), sym("cap"), 24]], 4095], -4096]
                                    ],
                                    [sym("new_bytes"), sym("i64"), [sym("shl"), sym("old_bytes"), 1]],
                                    [sym("new_cap"), sym("i64"), [sym("udiv"), [sym("-"), sym("new_bytes"), 32], 24]],
                                    [sym("ntab"), sym("i64"), [sym("sys"), sym("mmap"), 0, sym("new_bytes"), 3, 34, -1, 0]]
                                ],
                                [
                                    sym("if"),
                                    [sym("or"), [sym("<="), sym("ntab"), 0], [sym("u>"), sym("ntab"), -4096]],
                                    [sym("ret"), 0]
                                ],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), sym("ntab")],
                                    [sym("i64->ptr"), sym("tab")],
                                    [sym("+"), 32, [sym("*"), sym("len"), 24]]
                                ],
                                [sym("sys-void"), sym("munmap"), sym("tab"), sym("old_bytes")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ntab")], 0, sym("new_cap")],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0, sym("ntab")],
                                [sym("set!"), sym("tab"), sym("ntab")]
                            ]
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("set!"), sym("tab"), [sym("sys"), sym("mmap"), 0, 4096, 3, 34, -1, 0]],
                        [
                            sym("if"),
                            [sym("or"), [sym("<="), sym("tab"), 0], [sym("u>"), sym("tab"), -4096]],
                            [sym("ret"), 0]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0, 169],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 24, 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0, sym("tab")]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("len2"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                        [
                            sym("ep"),
                            sym("ptr"),
                            [sym("i64->ptr"), [sym("+"), [sym("+"), sym("tab"), 32], [sym("*"), sym("len2"), 24]]]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("ep"), 0, sym("fut_obj")],
                    [sym("store"), sym("i64"), sym("ep"), 8, sym("blk")],
                    [sym("store"), sym("i64"), sym("ep"), 16, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, [sym("+"), sym("len2"), 1]],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fut_weak_reg",
            [[sym("fut_obj"), sym("i64")], [sym("blk"), sym("i64")], [sym("free_fn"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("tailcall"),
                "rt_w1s_fut_weak_reg_tc",
                [sym("tc-load"), sym("base")],
                sym("fut_obj"),
                sym("blk"),
                sym("free_fn")
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fut_weak_unreg",
            [[sym("blk"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 32]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("len")],
                        [
                            sym("let"),
                            [[sym("off"), sym("i64"), [sym("*"), sym("i"), 24]]],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("off"), 8]],
                                    sym("blk")
                                ],
                                [
                                    sym("let"),
                                    [[sym("last"), sym("i64"), [sym("-"), sym("len"), 1]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("i"), sym("last")],
                                        [
                                            sym("let"),
                                            [[sym("loff"), sym("i64"), [sym("*"), sym("last"), 24]]],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("ep")],
                                                sym("off"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("loff")]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("ep")],
                                                [sym("+"), sym("off"), 8],
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("loff"), 8]]
                                            ],
                                            [
                                                sym("store"),
                                                sym("i64"),
                                                [sym("i64->ptr"), sym("ep")],
                                                [sym("+"), sym("off"), 16],
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("loff"), 16]]
                                            ]
                                        ]
                                    ],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, sym("last")],
                                    [sym("ret")]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fut_weak_sweep",
            [
                [sym("tc"), sym("i64")],
                [sym("ns"), sym("i64")],
                [sym("ne"), sym("i64")],
                [sym("os"), sym("i64")],
                [sym("oe"), sym("i64")],
                [sym("is_maj"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 32]],
                        [sym("nsz"), sym("i64"), [sym("-"), sym("ne"), sym("ns")]],
                        [sym("osz"), sym("i64"), [sym("-"), sym("oe"), sym("os")]],
                        [sym("i"), sym("i64"), 0],
                        [sym("w"), sym("i64"), 0],
                        [sym("has_old"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("len")],
                        [
                            sym("let*"),
                            [
                                [sym("off"), sym("i64"), [sym("*"), sym("i"), 24]],
                                [sym("fobj"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("off")]],
                                [
                                    sym("blk"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("off"), 8]]
                                ],
                                [
                                    sym("in_n"),
                                    sym("b1"),
                                    [sym("and"), [sym("!="), sym("ns"), 0], [sym("u<"), [sym("-"), sym("fobj"), sym("ns")], sym("nsz")]]
                                ],
                                [
                                    sym("in_o"),
                                    sym("b1"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("is_maj"), 0],
                                        [sym("!="), sym("os"), 0],
                                        [sym("u<"), [sym("-"), sym("fobj"), sym("os")], sym("osz")]
                                    ]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("or"), sym("in_n"), sym("in_o")],
                                [
                                    sym("let"),
                                    [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("fobj")], 0]]],
                                    [
                                        sym("if"),
                                        [sym("!="), [sym("and"), sym("hdr"), 1], 0],
                                        [
                                            sym("let"),
                                            [
                                                [sym("moved"), sym("i64"), [sym("-"), sym("hdr"), 1]],
                                                [sym("woff"), sym("i64"), [sym("*"), sym("w"), 24]]
                                            ],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("woff"), sym("moved")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("woff"), 8], sym("blk")],
                                            [sym("set!"), sym("w"), [sym("+"), sym("w"), 1]]
                                        ],
                                        [sym("call-void"), "rt_w1s_fut_release_blk", sym("blk"), sym("tab")]
                                    ]
                                ],
                                [
                                    sym("let"),
                                    [[sym("woff"), sym("i64"), [sym("*"), sym("w"), 24]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("w"), sym("i")],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], sym("woff"), sym("fobj")],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), sym("woff"), 8], sym("blk")]
                                        ]
                                    ],
                                    [sym("set!"), sym("w"), [sym("+"), sym("w"), 1]],
                                    [
                                        sym("if"),
                                        [sym("and"), [sym("!="), sym("os"), 0], [sym("u<"), [sym("-"), sym("fobj"), sym("os")], sym("osz")]],
                                        [sym("set!"), sym("has_old"), 1]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, sym("w")],
                    [
                        sym("if"),
                        [sym("!="), sym("is_maj"), 0],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 24, [sym("shl"), sym("w"), 32]],
                        [
                            sym("if"),
                            [sym("and"), [sym("!="), sym("os"), 0], [sym("!="), sym("has_old"), 0]],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("tab")],
                                24,
                                [sym("+"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 24], 1]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fut_drain_final",
            [[sym("tab"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [
                    [sym("tp"), sym("ptr"), [sym("i64->ptr"), sym("tab")]],
                    [sym("bsz"), sym("i64"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 16384, 4096]],
                    [sym("blk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16]]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("blk"), 0],
                    [
                        sym("store"),
                        sym("i64"),
                        sym("tp"),
                        16,
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("blk")], 0]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("m"),
                                sym("i64"),
                                [sym("and"), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("blk")], 40], -8]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("m"), 0],
                            [
                                sym("let*"),
                                [
                                    [sym("mp"), sym("ptr"), [sym("i64->ptr"), sym("m")]],
                                    [sym("bytes"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 8]]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("mp"), 16], 288230376151711744], 0],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("rp"),
                                                sym("i64"),
                                                [sym("+"), sym("m"), [sym("+"), 48, [sym("load"), sym("i64"), sym("mp"), 32]]]
                                            ],
                                            [sym("nr"), sym("i64"), [sym("load"), sym("i64"), sym("mp"), 40]],
                                            [sym("i"), sym("i64"), 0]
                                        ],
                                        [
                                            sym("while"),
                                            [sym("<"), sym("i"), sym("nr")],
                                            [
                                                sym("let*"),
                                                [
                                                    [sym("r"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("rp")], sym("i"), 8, 0]],
                                                    [sym("k"), sym("i64"), [sym("and"), sym("r"), 7]]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("or"), [sym("=="), sym("k"), 1], [sym("=="), sym("k"), 3]],
                                                    [sym("call-void"), "rt_w1s_los_drop", [sym("-"), sym("r"), sym("k")]],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("k"), 2],
                                                        [sym("call-void"), "rt_w1s_fut_release_blk", [sym("-"), sym("r"), 2], sym("tab")]
                                                    ]
                                                ]
                                            ],
                                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("impl"),
                                    [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("m"), sym("bytes")]],
                                    [sym("portable"), [sym("sys-void"), sym("munmap"), sym("m"), sym("bytes")]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("impl"),
                        [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("blk"), sym("bsz")]],
                        [sym("portable"), [sym("sys-void"), sym("munmap"), sym("blk"), sym("bsz")]]
                    ],
                    [sym("set!"), sym("blk"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 16]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_fut_weak_release_all",
            [[sym("tc"), sym("i64")], [sym("unmap_tab"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [
                    [
                        sym("tab"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0]
                    ]
                ],
                [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
                [
                    sym("let"),
                    [
                        [sym("len"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8]],
                        [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0]],
                        [sym("ep"), sym("i64"), [sym("+"), sym("tab"), 32]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("len")],
                        [
                            sym("call-void"),
                            "rt_w1s_fut_release_blk",
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ep")], [sym("+"), [sym("*"), sym("i"), 24], 8]],
                            sym("tab")
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 8, 0],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("tab")], 24, 0],
                    [
                        sym("if"),
                        [sym("!="), sym("unmap_tab"), 0],
                        [
                            sym("let"),
                            [
                                [
                                    sym("bytes"),
                                    sym("i64"),
                                    [sym("and"), [sym("+"), [sym("+"), 32, [sym("*"), sym("cap"), 24]], 4095], -4096]
                                ]
                            ],
                            [sym("call-void"), "rt_w1s_fut_drain_final", sym("tab")],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0, 0],
                            [
                                sym("impl"),
                                [sym("apple"), [sym("call-void"), "rt_pal_munmap_raw", sym("tab"), sym("bytes")]],
                                [sym("portable"), [sym("sys-void"), sym("munmap"), sym("tab"), sym("bytes")]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Part 10 of the xa-air-rt-w1s-gc-arena-routines Alien-S routine bundle: 2 routines.
# local
def xa_air_rt_w1s_gc_arena_routines_part_10():
    return [[
        sym("routine"),
        "rt_w1s_fut_weak_unmap_tab",
        [[sym("tc"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [
                [
                    sym("tab"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0]
                ]
            ],
            [sym("if"), [sym("=="), sym("tab"), 0], [sym("ret")]],
            [
                sym("let*"),
                [
                    [sym("cap"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("tab")], 0]],
                    [
                        sym("bytes"),
                        sym("i64"),
                        [sym("and"), [sym("+"), [sym("+"), 32, [sym("*"), sym("cap"), 24]], 4095], -4096]
                    ]
                ],
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 69720]], 0, 0],
                [sym("sys-void"), sym("munmap"), sym("tab"), sym("bytes")]
            ]
        ]
    ], [sym("routine"), "rt_w1s_gc_copy_2gen", [
        [sym("v"), sym("i64")],
        [sym("ns"), sym("i64")],
        [sym("ne"), sym("i64")],
        [sym("os"), sym("i64")],
        [sym("oe"), sym("i64")],
        [sym("to_slot"), sym("i64")],
        [sym("is_maj"), sym("i64")]
    ], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [sym("let"), [[sym("tg"), sym("i64"), [sym("and"), sym("v"), 7]]], [sym("if"), [sym("u>="), [sym("-"), sym("tg"), 1], 6], [sym("ret"), sym("v")]], [
        sym("let*"),
        [
            [sym("obj"), sym("i64"), [sym("-"), sym("v"), sym("tg")]],
            [
                sym("nsz"),
                sym("i64"),
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("ns"), 0], [sym("u>"), sym("ne"), sym("ns")]],
                    [sym("-"), sym("ne"), sym("ns")],
                    0
                ]
            ],
            [
                sym("osz"),
                sym("i64"),
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("is_maj"), 0],
                        [sym("!="), sym("os"), 0],
                        [sym("u>"), sym("oe"), sym("os")]
                    ],
                    [sym("-"), sym("oe"), sym("os")],
                    0
                ]
            ]
        ],
        [
            sym("if"),
            [
                sym("not"),
                [
                    sym("or"),
                    [sym("u<"), [sym("-"), sym("obj"), sym("os")], sym("osz")],
                    [sym("u<"), [sym("-"), sym("obj"), sym("ns")], sym("nsz")]
                ]
            ],
            [
                sym("progn"),
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("or"), [sym("=="), sym("tg"), 2], [sym("=="), sym("tg"), 5]],
                        [sym("or"), [sym("!="), sym("is_maj"), 0], [sym("=="), sym("os"), 0]]
                    ],
                    [
                        sym("if"),
                        [
                            sym("!="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69648]], 0],
                            0
                        ],
                        [
                            sym("let"),
                            [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]]],
                            [
                                sym("if"),
                                [
                                    sym("or"),
                                    [sym("!="), [sym("and"), sym("hdr"), 4], 0],
                                    [sym("=="), [sym("and"), sym("hdr"), 248], 144]
                                ],
                                [sym("call-void"), "rt_w1s_sbin_mark", [sym("-"), sym("obj"), 16]]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), sym("v")]
            ]
        ],
        [
            sym("let"),
            [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]]],
            [
                sym("if"),
                [sym("!="), [sym("and"), sym("hdr"), 1], 0],
                [sym("ret"), [sym("or"), [sym("-"), sym("hdr"), 1], sym("tg")]]
            ],
            [
                sym("let"),
                [[sym("totb"), sym("i64"), [sym("shr"), sym("hdr"), 8]]],
                [
                    sym("if"),
                    [sym("and"), [sym("!="), sym("is_maj"), 0], [sym("u>="), sym("totb"), 262144]],
                    [
                        sym("let"),
                        [
                            [
                                sym("lv"),
                                sym("i64"),
                                [sym("call"), "rt_w1s_los_try_promote", sym("obj"), sym("hdr"), sym("tg"), 1]
                            ]
                        ],
                        [sym("if"), [sym("!="), sym("lv"), 0], [sym("ret"), sym("lv")]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [sym("dst"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0]],
                        [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
                        [sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("dst")]]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("to_slot")],
                        0,
                        [sym("+"), sym("dst"), sym("totb")]
                    ],
                    [sym("store"), sym("i64"), sym("dp"), 0, sym("hdr")],
                    [
                        sym("if"),
                        [sym("=="), sym("totb"), 24],
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("dp"), 8, [sym("load"), sym("i64"), sym("op"), 8]],
                            [sym("store"), sym("i64"), sym("dp"), 16, [sym("load"), sym("i64"), sym("op"), 16]]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("totb"), 16],
                            [sym("store"), sym("i64"), sym("dp"), 8, [sym("load"), sym("i64"), sym("op"), 8]],
                            [
                                sym("if"),
                                [sym("=="), sym("totb"), 32],
                                [
                                    sym("progn"),
                                    [sym("store"), sym("i64"), sym("dp"), 8, [sym("load"), sym("i64"), sym("op"), 8]],
                                    [sym("store"), sym("i64"), sym("dp"), 16, [sym("load"), sym("i64"), sym("op"), 16]],
                                    [sym("store"), sym("i64"), sym("dp"), 24, [sym("load"), sym("i64"), sym("op"), 24]]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("totb"), 40],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), sym("dp"), 8, [sym("load"), sym("i64"), sym("op"), 8]],
                                        [sym("store"), sym("i64"), sym("dp"), 16, [sym("load"), sym("i64"), sym("op"), 16]],
                                        [sym("store"), sym("i64"), sym("dp"), 24, [sym("load"), sym("i64"), sym("op"), 24]],
                                        [sym("store"), sym("i64"), sym("dp"), 32, [sym("load"), sym("i64"), sym("op"), 32]]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("totb"), 48],
                                        [
                                            sym("progn"),
                                            [sym("store"), sym("i64"), sym("dp"), 8, [sym("load"), sym("i64"), sym("op"), 8]],
                                            [sym("store"), sym("i64"), sym("dp"), 16, [sym("load"), sym("i64"), sym("op"), 16]],
                                            [sym("store"), sym("i64"), sym("dp"), 24, [sym("load"), sym("i64"), sym("op"), 24]],
                                            [sym("store"), sym("i64"), sym("dp"), 32, [sym("load"), sym("i64"), sym("op"), 32]],
                                            [sym("store"), sym("i64"), sym("dp"), 40, [sym("load"), sym("i64"), sym("op"), 40]]
                                        ],
                                        [
                                            sym("let"),
                                            [
                                                [sym("sp"), sym("i64"), [sym("+"), sym("obj"), 8]],
                                                [sym("wp"), sym("i64"), [sym("+"), sym("dst"), 8]],
                                                [sym("end_p"), sym("i64"), [sym("+"), sym("dst"), sym("totb")]]
                                            ],
                                            [
                                                sym("while"),
                                                [sym("u<="), [sym("+"), sym("wp"), 16], sym("end_p")],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("wp")],
                                                    0,
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0]
                                                ],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("wp")],
                                                    8,
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 8]
                                                ],
                                                [sym("set!"), sym("sp"), [sym("+"), sym("sp"), 16]],
                                                [sym("set!"), sym("wp"), [sym("+"), sym("wp"), 16]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("u<"), sym("wp"), sym("end_p")],
                                                [
                                                    sym("store"),
                                                    sym("i64"),
                                                    [sym("i64->ptr"), sym("wp")],
                                                    0,
                                                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("sp")], 0]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("store"), sym("i64"), sym("op"), 0, [sym("or"), sym("dst"), 1]],
                    [sym("ret"), [sym("or"), sym("dst"), sym("tg")]]
                ]
            ]
        ]
    ]]]]

# Part 11 of the xa-air-rt-w1s-gc-arena-routines Alien-S routine bundle: static-quoted rt_w1s_gc_scan_range_2gen (>= 128 cells).
# local
def xa_air_rt_w1s_gc_arena_routines_part_11():
    return [[sym("routine"), "rt_w1s_gc_scan_range_2gen", [
        [sym("s_i"), sym("i64")],
        [sym("e_i"), sym("i64")],
        [sym("ns"), sym("i64")],
        [sym("ne"), sym("i64")],
        [sym("os"), sym("i64")],
        [sym("oe"), sym("i64")],
        [sym("to_slot"), sym("i64")],
        [sym("is_maj"), sym("i64")]
    ], sym("->"), None, [sym("attrs"), sym("noguard")], [sym("let"), [
        [sym("cur"), sym("i64"), sym("s_i")],
        [
            sym("nsz"),
            sym("i64"),
            [
                sym("if"),
                [sym("and"), [sym("!="), sym("ns"), 0], [sym("u>"), sym("ne"), sym("ns")]],
                [sym("-"), sym("ne"), sym("ns")],
                0
            ]
        ],
        [
            sym("osz"),
            sym("i64"),
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("!="), sym("is_maj"), 0],
                    [sym("!="), sym("os"), 0],
                    [sym("u>"), sym("oe"), sym("os")]
                ],
                [sym("-"), sym("oe"), sym("os")],
                0
            ]
        ],
        [
            sym("sbin_tab"),
            sym("i64"),
            [
                sym("if"),
                [sym("or"), [sym("!="), sym("is_maj"), 0], [sym("=="), sym("os"), 0]],
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69648]], 0],
                0
            ]
        ],
        [
            sym("to_p"),
            sym("ptr"),
            [sym("i64->ptr"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0]]
        ]
    ], [sym("while"), [sym("u<"), sym("cur"), sym("e_i")], [sym("let*"), [
        [sym("ov"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]],
        [sym("tg"), sym("i64"), [sym("and"), sym("ov"), 7]]
    ], [
        sym("if"),
        [sym("u<"), [sym("-"), sym("tg"), 1], 6],
        [
            sym("let"),
            [[sym("obj"), sym("i64"), [sym("-"), sym("ov"), sym("tg")]]],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("u<"), [sym("-"), sym("obj"), sym("os")], sym("osz")],
                    [sym("u<"), [sym("-"), sym("obj"), sym("ns")], sym("nsz")]
                ],
                [
                    sym("let*"),
                    [
                        [sym("op"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
                        [sym("chdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), sym("chdr"), 6152],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("chdr"), 1], 0],
                            [
                                sym("store"),
                                sym("i64"),
                                [sym("i64->ptr"), sym("cur")],
                                0,
                                [sym("or"), [sym("-"), sym("chdr"), 1], sym("tg")]
                            ],
                            [
                                sym("let"),
                                [[sym("ctot"), sym("i64"), [sym("shr"), sym("chdr"), 8]], [sym("lv"), sym("i64"), 0]],
                                [
                                    sym("if"),
                                    [sym("and"), [sym("!="), sym("is_maj"), 0], [sym("u>="), sym("ctot"), 262144]],
                                    [
                                        sym("set!"),
                                        sym("lv"),
                                        [sym("call"), "rt_w1s_los_try_promote", sym("obj"), sym("chdr"), sym("tg"), 1]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("lv"), 0],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, sym("lv")],
                                        [
                                            sym("if"),
                                            [sym("or"), [sym("!="), sym("is_maj"), 0], [sym("=="), sym("os"), 0]],
                                            [
                                                sym("set!"),
                                                sym("sbin_tab"),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 69648]], 0]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("i64"), sym("to_p"), 0, sym("chdr")],
                                        [
                                            sym("if"),
                                            [sym("u>="), sym("ctot"), 56],
                                            [
                                                sym("let"),
                                                [[sym("off"), sym("i64"), [sym("-"), sym("ctot"), 32]]],
                                                [sym("while"), [sym(">"), sym("off"), 8], [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("to_p"), sym("off"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("op"), sym("off")]], [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("to_p"), [sym("+"), sym("off"), 16], [sym("vload"), [sym("vec"), sym("i8"), 16], sym("op"), [sym("+"), sym("off"), 16]]], [sym("set!"), sym("off"), [sym("-"), sym("off"), 32]]],
                                                [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("to_p"), 8, [sym("vload"), [sym("vec"), sym("i8"), 16], sym("op"), 8]],
                                                [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("to_p"), 24, [sym("vload"), [sym("vec"), sym("i8"), 16], sym("op"), 24]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("ctot"), 24],
                                                [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("to_p"), 8, [sym("vload"), [sym("vec"), sym("i8"), 16], sym("op"), 8]],
                                                [sym("if"), [sym("=="), sym("ctot"), 32], [sym("progn"), [sym("store"), sym("i64"), sym("to_p"), 8, [sym("load"), sym("i64"), sym("op"), 8]], [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("to_p"), 16, [sym("vload"), [sym("vec"), sym("i8"), 16], sym("op"), 16]]], [sym("if"), [sym("=="), sym("ctot"), 40], [sym("progn"), [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("to_p"), 8, [sym("vload"), [sym("vec"), sym("i8"), 16], sym("op"), 8]], [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("to_p"), 24, [sym("vload"), [sym("vec"), sym("i8"), 16], sym("op"), 24]]], [sym("if"), [sym("=="), sym("ctot"), 48], [sym("progn"), [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("to_p"), 8, [sym("vload"), [sym("vec"), sym("i8"), 16], sym("op"), 8]], [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("to_p"), 24, [sym("vload"), [sym("vec"), sym("i8"), 16], sym("op"), 24]], [sym("store"), sym("i64"), sym("to_p"), 40, [sym("load"), sym("i64"), sym("op"), 40]]], [sym("if"), [sym("=="), sym("ctot"), 16], [sym("store"), sym("i64"), sym("to_p"), 8, [sym("load"), sym("i64"), sym("op"), 8]]]]]]
                                            ]
                                        ],
                                        [sym("store"), sym("i64"), sym("op"), 0, [sym("or"), [sym("ptr->i64"), sym("to_p")], 1]],
                                        [
                                            sym("store"),
                                            sym("i64"),
                                            [sym("i64->ptr"), sym("cur")],
                                            0,
                                            [sym("or"), [sym("ptr->i64"), sym("to_p")], sym("tg")]
                                        ],
                                        [sym("set!"), sym("to_p"), [sym("ptr+"), sym("to_p"), sym("ctot")]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("np"), sym("i64"), [sym("ptr->i64"), sym("to_p")]]],
                            [sym("store"), sym("i64"), sym("to_p"), 0, 6152],
                            [
                                sym("vstore"),
                                [sym("vec"), sym("i8"), 16],
                                sym("to_p"),
                                8,
                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("op"), 8]
                            ],
                            [sym("store"), sym("i64"), sym("op"), 0, [sym("or"), sym("np"), 1]],
                            [sym("store"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0, [sym("or"), sym("np"), sym("tg")]],
                            [sym("set!"), sym("to_p"), [sym("ptr+"), sym("to_p"), 24]]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("sbin_tab"), 0],
                        [sym("or"), [sym("=="), sym("tg"), 2], [sym("=="), sym("tg"), 5]]
                    ],
                    [
                        sym("let"),
                        [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0]]],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("!="), [sym("and"), sym("hdr"), 4], 0],
                                [sym("=="), [sym("and"), sym("hdr"), 248], 144]
                            ],
                            [sym("call-void"), "rt_w1s_sbin_mark_in", sym("sbin_tab"), [sym("-"), sym("obj"), 16]]
                        ]
                    ]
                ]
            ]
        ]
    ]], [sym("set!"), sym("cur"), [sym("+"), sym("cur"), 8]]], [sym("store"), sym("i64"), [sym("i64->ptr"), sym("to_slot")], 0, [sym("ptr->i64"), sym("to_p")]]]]]

# Part 12 of the xa-air-rt-w1s-gc-arena-routines Alien-S routine bundle: `rt_w1s_gc_scan_major_fast` and its `rt_w1s_gc_scan_major_loop` driver.
# local
def xa_air_rt_w1s_gc_arena_routines_part_12():
    return xa_air_rt_w1s_rt_w1s_gc_scan_major_loop_forms()

# Assembles the gc-arena-routines Alien-S v2 routine bundle by appending its 12 decomposed parts.
def xa_air_rt_w1s_gc_arena_routines():
    return append(
        xa_air_rt_w1s_gc_arena_routines_part_01(),
        xa_air_rt_w1s_gc_arena_routines_part_02(),
        xa_air_rt_w1s_gc_arena_routines_part_03(),
        xa_air_rt_w1s_gc_arena_routines_part_04(),
        xa_air_rt_w1s_gc_arena_routines_part_05(),
        xa_air_rt_w1s_gc_arena_routines_part_06(),
        xa_air_rt_w1s_gc_arena_routines_part_07(),
        xa_air_rt_w1s_gc_arena_routines_part_07b(),
        xa_air_rt_w1s_gc_arena_routines_part_08(),
        xa_air_rt_w1s_sbin_routines(),
        xa_air_rt_w1s_slab_pool(),
        xa_air_rt_w1s_los_routines(),
        xa_air_rt_w1s_old_sizing_routines(),
        append(xa_air_rt_w1s_gc_future_release(), xa_air_rt_w1s_max_heap_routines()),
        xa_air_rt_w1s_gc_arena_routines_part_09(),
        xa_air_rt_w1s_gc_arena_routines_part_10(),
        xa_air_rt_w1s_gc_arena_routines_part_11(),
        xa_air_rt_w1s_gc_arena_routines_part_12(),
        xa_air_rt_w1s_gc_arena_routines_b()
    )

# Returns the adaptive main-nursery routines: once the init prefix retires (rt_w1s_promote_init_prefix) the main
# thread allocates in a soft prefix [ns, ns + soft) of its nursery that minor collections grow toward nursery-size
# when they find enough survivors or stack roots, so a program that allocates little keeps a small resident set.
def xa_air_rt_w1s_nursery_routines():
    return [
        [
            sym("routine"),
            "rt_w1s_nursery_soft0",
            [[sym("nsz"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("eff"), sym("i64"), [sym("call"), "rt_w1s_clamp_cap", sym("nsz")]]],
                [
                    sym("if"),
                    [sym("or"), [sym("u<"), sym("eff"), 1048576], [sym("!="), [sym("call"), "rt_w1s_compile_run_p"], 0]],
                    [sym("ret"), sym("eff")]
                ]
            ],
            [sym("ret"), 1048576]
        ],
        [
            sym("routine"),
            "rt_w1s_nursery_next_end",
            [[sym("ns"), sym("i64")], [sym("ne"), sym("i64")], [sym("surv"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]],
                    [
                        sym("rb"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0]
                    ],
                    [sym("nsz"), sym("i64"), [sym("call"), "rt_w1s_clamp_cap", [sym("tc-load"), sym("nursery-size")]]],
                    [
                        sym("sne"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73768]], 0]
                    ],
                    [sym("sb2"), sym("b1"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2]],
                    [
                        sym("base_ne"),
                        sym("i64"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("not"), sym("sb2")],
                                [sym("!="), sym("rb"), 0],
                                [sym("=="), sym("ns"), sym("rb")],
                                [sym("!="), sym("sne"), 0],
                                [sym("u>"), sym("sne"), sym("ns")],
                                [sym("u<"), sym("sne"), sym("ne")]
                            ],
                            sym("sne"),
                            sym("ne")
                        ]
                    ],
                    [sym("cur"), sym("i64"), [sym("-"), sym("base_ne"), sym("ns")]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("not"), sym("sb2")], [sym("!="), sym("sne"), 0]],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 73768]], 0, 0]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("rb"), 0],
                        [sym("!="), sym("ns"), sym("rb")],
                        sym("sb2"),
                        [sym("u>="), sym("cur"), sym("nsz")]
                    ],
                    [sym("tailcall"), "rt_w1s_nursery_soft_end", sym("ns"), sym("base_ne")]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("top"),
                            sym("i64"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_argv"]], 0]
                        ],
                        [sym("fp"), sym("i64"), [sym("fp-get")]],
                        [sym("s0"), sym("i64"), [sym("if"), [sym("u<"), sym("nsz"), 1048576], sym("nsz"), 1048576]],
                        [
                            sym("work"),
                            sym("i64"),
                            [
                                sym("+"),
                                sym("surv"),
                                [
                                    sym("if"),
                                    [sym("u>"), sym("top"), sym("fp")],
                                    [sym("shr"), [sym("-"), sym("top"), sym("fp")], 3],
                                    0
                                ]
                            ]
                        ],
                        [
                            sym("nxt"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("u>="), [sym("*"), sym("work"), 6], sym("cur")],
                                [
                                    sym("if"),
                                    [sym("u>="), sym("surv"), [sym("shr"), sym("s0"), 1]],
                                    sym("nsz"),
                                    [sym("shl"), sym("cur"), 1]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("u>="), [sym("shl"), sym("work"), 4], sym("cur")],
                                        [
                                            sym("or"),
                                            [sym("u>="), [sym("tc-load"), sym("gc-bytes-live")], sym("cur")],
                                            [
                                                sym("and"),
                                                [sym("u>="), [sym("tc-load"), sym("gc-bytes-live")], [sym("shr"), sym("cur"), 1]],
                                                [sym("u>="), [sym("tc-load"), sym("gc-bytes-alloc")], [sym("shl"), sym("cur"), 3]]
                                            ]
                                        ]
                                    ],
                                    [sym("shl"), sym("cur"), 1],
                                    sym("cur")
                                ]
                            ]
                        ]
                    ],
                    [sym("if"), [sym("u>"), sym("nxt"), sym("nsz")], [sym("set!"), sym("nxt"), sym("nsz")]],
                    [
                        sym("if"),
                        [sym("and"), [sym("u<"), sym("cur"), sym("s0")], [sym("u<"), sym("nxt"), sym("nsz")]],
                        [
                            sym("progn"),
                            [
                                sym("call-void"),
                                "rt_w2s_thp_advise",
                                [sym("+"), sym("ns"), sym("cur")],
                                [sym("and"), [sym("+"), [sym("+"), sym("ns"), sym("s0")], 2097151], -2097152],
                                15
                            ],
                            [sym("ret"), [sym("+"), sym("ns"), sym("s0")]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("u>"), sym("nxt"), sym("cur")],
                        [
                            sym("call-void"),
                            "rt_w1s_nursery_grow_pf",
                            [sym("+"), sym("ns"), sym("cur")],
                            [sym("+"), sym("ns"), sym("nxt")]
                        ]
                    ],
                    [sym("ret"), [sym("+"), sym("ns"), sym("nxt")]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_nursery_lift",
            [[sym("need"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [sym("nsz"), sym("i64"), [sym("call"), "rt_w1s_clamp_cap", [sym("tc-load"), sym("nursery-size")]]],
                    [sym("full"), sym("i64"), [sym("+"), sym("ns"), sym("nsz")]],
                    [
                        sym("rb"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0]
                    ],
                    [sym("tgt"), sym("i64"), [sym("-"), sym("ne"), sym("ns")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), sym("rb"), 0],
                        [sym("!="), sym("ns"), sym("rb")],
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("!="), [sym("hl-get")], sym("ne")],
                        [sym("u>="), sym("ne"), sym("full")],
                        [sym("u<="), sym("need"), sym("ne")],
                        [sym("u>"), sym("need"), sym("full")],
                        [sym("=="), sym("tgt"), 0]
                    ],
                    [sym("ret"), 0]
                ],
                [
                    sym("while"),
                    [sym("u<"), [sym("+"), sym("ns"), sym("tgt")], sym("need")],
                    [sym("set!"), sym("tgt"), [sym("shl"), sym("tgt"), 1]]
                ],
                [sym("if"), [sym("u>"), sym("tgt"), sym("nsz")], [sym("set!"), sym("tgt"), sym("nsz")]],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 73768]],
                    0,
                    0
                ],
                [sym("tc-store"), sym("nursery-end"), [sym("+"), sym("ns"), sym("tgt")]],
                [sym("hl-set"), [sym("+"), sym("ns"), sym("tgt")]],
                [sym("ret"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_nursery_unsoft",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
                    [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]],
                    [
                        sym("full"),
                        sym("i64"),
                        [sym("+"), sym("ns"), [sym("call"), "rt_w1s_clamp_cap", [sym("tc-load"), sym("nursery-size")]]]
                    ],
                    [
                        sym("rb"),
                        sym("i64"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_nur_rsv_base"]], 0]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("rb"), 0],
                        [sym("=="), sym("ns"), sym("rb")],
                        [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("u<"), sym("ne"), sym("full")]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("impl"),
                            [
                                sym("apple"),
                                [sym("if"), [sym("!="), [sym("call"), "rt_pal_darwin_reuse_nur"], 0], [sym("ret"), [sym("hl-get")]]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), [sym("hl-get")], sym("ne")],
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), [sym("tc-load"), sym("base")], 73768]],
                                    0,
                                    0
                                ],
                                [sym("tc-store"), sym("nursery-end"), sym("full")],
                                [sym("hl-set"), sym("full")]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), [sym("hl-get")]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_nursery_grow_pf",
            [[sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tcb"), sym("i64"), [sym("tc-load"), sym("base")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u<"), sym("hi"), [sym("+"), sym("lo"), 4194304]],
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcb"), 176]], 0], 0],
                        [
                            sym("!="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_opt_sbworker"]], 0],
                            0
                        ],
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("!="), [sym("tc-load"), sym("non-main")], 0],
                        [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tcb"), 123000]], 0], 0]
                    ],
                    [sym("ret")]
                ]
            ],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_w1s_env_flag1", [sym("data"), "rt_d_w1s_env_noprefault"], 18], 0],
                [sym("ret")]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("end"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("u<"), [sym("+"), sym("lo"), 67108864], sym("hi")],
                            [sym("+"), sym("lo"), 67108864],
                            sym("hi")
                        ]
                    ],
                    [sym("_pid"), sym("i64"), [sym("call"), "rt_w1s_helper_spawn", 1, sym("lo"), sym("end")]]
                ],
                [sym("ret")]
            ]
        ]
    ]

# Opt-in hard old-gen heap cap helpers (compile-time `--gc-max-heap` baked constant + `ALIEN_MAX_HEAP=<bytes>` env).
# local
def xa_air_rt_w1s_max_heap_routines():
    return [
        [
            sym("routine"),
            "rt_w1s_baked_max_heap",
            [[sym("probe"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let*"),
                [
                    [
                        sym("m"),
                        sym("i64"),
                        [sym("if"), [sym("=="), sym("probe"), 1], 744023336510881794, 744023336510881793]
                    ],
                    [sym("raw"), sym("i64"), [sym("and"), sym("m"), 4294967295]]
                ],
                [sym("if"), [sym("u>"), sym("raw"), 1048576], [sym("ret"), 0]],
                [sym("ret"), [sym("shl"), sym("raw"), 12]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_env_max_heap",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [
                    [
                        sym("envp"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0]
                    ],
                    [sym("idx"), sym("i64"), 0]
                ],
                [sym("if"), [sym("=="), sym("envp"), 0], [sym("ret"), -1]],
                [
                    sym("while"),
                    [sym("=="), 1, 1],
                    [
                        sym("let"),
                        [
                            [
                                sym("ent"),
                                sym("i64"),
                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("envp")], sym("idx"), 8, 0]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("ent"), 0], [sym("ret"), -1]],
                        [
                            sym("let"),
                            [[sym("ep"), sym("ptr"), [sym("i64->ptr"), sym("ent")]]],
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), 0]], 65],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), 1]], 76],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), 2]], 73],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), 3]], 69],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), 4]], 78],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), 5]], 95],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), 6]], 77],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), 7]], 65],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), 8]], 88],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), 9]], 95],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), 10]], 72],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), 11]], 69],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), 12]], 65],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), 13]], 80],
                                    [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), 14]], 61]
                                ],
                                [
                                    sym("let"),
                                    [[sym("k"), sym("i64"), 15], [sym("v"), sym("i64"), 0], [sym("ndig"), sym("i64"), 0]],
                                    [
                                        sym("while"),
                                        [sym("=="), 1, 1],
                                        [
                                            sym("let"),
                                            [[sym("ch"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("ep"), sym("k")]]]],
                                            [sym("if"), [sym("=="), sym("ch"), 0], [sym("break")]],
                                            [
                                                sym("if"),
                                                [sym("or"), [sym("<"), sym("ch"), 48], [sym(">"), sym("ch"), 57]],
                                                [sym("progn"), [sym("set!"), sym("ndig"), 0], [sym("break")]]
                                            ],
                                            [sym("set!"), sym("ndig"), [sym("+"), sym("ndig"), 1]],
                                            [
                                                sym("if"),
                                                [sym("u<"), sym("v"), 4294967296],
                                                [
                                                    sym("let"),
                                                    [
                                                        [
                                                            sym("nv"),
                                                            sym("i64"),
                                                            [
                                                                sym("+"),
                                                                [sym("+"), [sym("shl"), sym("v"), 3], [sym("shl"), sym("v"), 1]],
                                                                [sym("-"), sym("ch"), 48]
                                                            ]
                                                        ]
                                                    ],
                                                    [sym("set!"), sym("v"), [sym("if"), [sym("u>"), sym("nv"), 4294967296], 4294967296, sym("nv")]]
                                                ]
                                            ],
                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym(">"), sym("ndig"), 0],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("v"), 0],
                                            [sym("ret"), 0],
                                            [
                                                sym("let*"),
                                                [
                                                    [sym("v0"), sym("i64"), [sym("if"), [sym("u<"), sym("v"), 65536], 65536, sym("v")]],
                                                    [
                                                        sym("v1"),
                                                        sym("i64"),
                                                        [
                                                            sym("if"),
                                                            [sym("=="), [sym("arch-id")], 1],
                                                            [sym("and"), [sym("+"), sym("v0"), 16383], -16384],
                                                            [sym("and"), [sym("+"), sym("v0"), 4095], -4096]
                                                        ]
                                                    ]
                                                ],
                                                [sym("ret"), [sym("if"), [sym("u>"), sym("v1"), 4294967296], 4294967296, sym("v1")]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("idx"), [sym("+"), sym("idx"), 1]]
                    ]
                ],
                [sym("ret"), -1]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_max_heap_cap_tc",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("if"), [sym("=="), sym("tc"), 0], [sym("ret"), 0]],
            [
                sym("let"),
                [
                    [
                        sym("cached"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 70128]], 0]
                    ]
                ],
                [sym("if"), [sym("<"), sym("cached"), 0], [sym("ret"), 0]],
                [sym("if"), [sym(">"), sym("cached"), 0], [sym("ret"), sym("cached")]],
                [
                    sym("let*"),
                    [
                        [sym("ev"), sym("i64"), [sym("call"), "rt_w1s_env_max_heap"]],
                        [
                            sym("cap"),
                            sym("i64"),
                            [sym("if"), [sym(">="), sym("ev"), 0], sym("ev"), [sym("call"), "rt_w1s_baked_max_heap", sym("tc")]]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("tc"), 70128]],
                        0,
                        [sym("if"), [sym(">"), sym("cap"), 0], sym("cap"), -1]
                    ],
                    [sym("ret"), sym("cap")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1s_max_heap_cap",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1s_max_heap_cap_tc", [sym("tc-load"), sym("base")]]
        ]
    ]

