# [Alien pure view (python) | 133 fns, 0 structs | 0 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Compact Wasm32 no-op Linux/multicore GC hook overrides plus 2-gen weak-symbol sweeper (`rt_w1s_gc_sweep_syms_2gen`).
# Preserves the portable 2-generation GC (`rt_gc_run`, `rt_alloc_slow`, `rt_gc_grow_for`, `rt_old_alloc`, `rt_rem_slot`)
# so peak linear memory, large-live-heap churn, and `alien_wasm_gc_stress` match native 2-gen GC.
# local
def xa_be_wasm_diet_gc_hooks(uses_syms, rt_set):
    h0 = [
        (
            [
                sym("routine"),
                "rt_w1s_gc_sweep_syms_2gen",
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
                    [[sym("dirty"), sym("i64"), [sym("tc-load"), sym("weak-sym-dirty")]]],
                    [
                        sym("if"),
                        [sym("=="), sym("is_maj"), 0],
                        [sym("if"), [sym("=="), [sym("and"), sym("dirty"), 1], 0], [sym("ret")]],
                        [sym("if"), [sym("=="), [sym("and"), sym("dirty"), 3], 0], [sym("ret")]]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("bkts"),
                                sym("i64"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("bkts"), 0], [sym("ret")]],
                        [
                            sym("let*"),
                            [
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
                                [sym("bp"), sym("i64"), sym("bkts")],
                                [sym("bend"), sym("i64"), [sym("+"), sym("bkts"), 131072]],
                                [sym("any_surv"), sym("i64"), 0]
                            ],
                            [
                                sym("while"),
                                [sym("u<"), sym("bp"), sym("bend")],
                                [
                                    sym("let"),
                                    [[sym("cur"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("bp")], 0]]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("cur"), 0],
                                        [
                                            sym("let"),
                                            [[sym("pa"), sym("i64"), sym("bp")]],
                                            [
                                                sym("while"),
                                                [sym("!="), sym("cur"), 0],
                                                [
                                                    sym("let"),
                                                    [[sym("nxt"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]],
                                                    [
                                                        sym("if"),
                                                        [
                                                            sym("or"),
                                                            [sym("u<"), [sym("-"), sym("cur"), sym("ns")], sym("nsz")],
                                                            [sym("u<"), [sym("-"), sym("cur"), sym("os")], sym("osz")]
                                                        ],
                                                        [
                                                            sym("let"),
                                                            [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 0]]],
                                                            [
                                                                sym("if"),
                                                                [sym("!="), [sym("and"), sym("hdr"), 1], 0],
                                                                [
                                                                    sym("let"),
                                                                    [[sym("mv"), sym("i64"), [sym("-"), sym("hdr"), 1]]],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0, sym("mv")],
                                                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("mv")], 24, sym("nxt")],
                                                                    [sym("set!"), sym("pa"), [sym("+"), sym("mv"), 24]],
                                                                    [sym("set!"), sym("any_surv"), 1]
                                                                ],
                                                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("pa")], 0, sym("nxt")]
                                                            ]
                                                        ],
                                                        [sym("set!"), sym("pa"), [sym("+"), sym("cur"), 24]]
                                                    ],
                                                    [sym("set!"), sym("cur"), sym("nxt")]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("bp"), [sym("+"), sym("bp"), 8]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("is_maj"), 0],
                                [sym("tc-store"), sym("weak-sym-dirty"), [sym("if"), [sym("!="), sym("any_surv"), 0], 2, 0]],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("tc-load"), sym("old-start")], 0],
                                    [sym("tc-store"), sym("weak-sym-dirty"), [sym("if"), [sym("!="), sym("any_surv"), 0], 1, 0]],
                                    [
                                        sym("tc-store"),
                                        sym("weak-sym-dirty"),
                                        [
                                            sym("if"),
                                            [sym("or"), [sym("!="), sym("any_surv"), 0], [sym("!="), [sym("and"), sym("dirty"), 2], 0]],
                                            2,
                                            0
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
            if al_truthy(uses_syms)
            else [
                sym("routine"),
                "rt_w1s_gc_sweep_syms_2gen",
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
                [sym("ret")]
            ]
        ),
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
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_w1s_sbin_sweep",
            [[sym("tc"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_w1s_ring_ok",
            [[sym("ns"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_w1s_ring_leave",
            [[sym("os"), sym("i64")], [sym("oe"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_w1s_ring_cap",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), 0]
        ],
        [
            sym("routine"),
            "rt_w1s_thp_hint",
            [[sym("base"), sym("i64")], [sym("sz"), sym("i64")], [sym("skip"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_w1s_thp_hint_heap",
            [[sym("base"), sym("i64")], [sym("sz"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_w1s_env_old_va_cap",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("ret"), -1]
        ]
    ]
    if (not (rt_set.get("rt_w1s_gc_scan_major_loop") is None)):
        return cons(
            [
                sym("routine"),
                "rt_w1s_gc_scan_major_loop_sbin",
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
                    sym("tailcall"),
                    "rt_w1s_gc_scan_major_loop",
                    sym("scan_s"),
                    sym("to_p_in"),
                    sym("ns"),
                    sym("nsz"),
                    sym("os"),
                    sym("osz")
                ]
            ],
            h0
        )
    else:
        return h0

# Compact single-threaded Wasm32 symbol interner core routines (hash, hit probe, arena-safe old-gen alloc, `rt_intern_buf*`).
# local
def xa_be_wasm_diet_sym_core():
    return [
        [
            sym("routine"),
            "rt_wasm_sym_hash",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("h"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]], 0]
                    ],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                        sym("let*"),
                        [
                            [
                                sym("c0"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
                            ],
                            [
                                sym("c"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("and"), [sym(">="), sym("c0"), 65], [sym("<="), sym("c0"), 90]],
                                    [sym("+"), sym("c0"), 32],
                                    sym("c0")
                                ]
                            ]
                        ],
                        [sym("set!"), sym("h"), [sym("*"), [sym("xor"), sym("h"), sym("c")], 1099511628211]],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 33]]]
            ]
        ],
        [
            sym("routine"),
            "rt_wasm_intern_hit",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")], [sym("h"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [
                        sym("bkts"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0]
                    ],
                    [
                        sym("cur"),
                        sym("i64"),
                        [
                            sym("load"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("bkts"), [sym("shl"), [sym("and"), sym("h"), 16383], 3]]],
                            0
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 0],
                    [
                        sym("if"),
                        [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 16], sym("h")],
                        [
                            sym("let*"),
                            [
                                [sym("nm"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 8], 2]],
                                [sym("nlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("nm")], 8]]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("nlen"), sym("n")],
                                [
                                    sym("let"),
                                    [[sym("k"), sym("i64"), 0], [sym("eqp"), sym("i64"), 1]],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("k"), sym("n")],
                                        [
                                            sym("let*"),
                                            [
                                                [
                                                    sym("c0"),
                                                    sym("i64"),
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("k")]]
                                                ],
                                                [
                                                    sym("c"),
                                                    sym("i64"),
                                                    [
                                                        sym("if"),
                                                        [sym("and"), [sym(">="), sym("c0"), 65], [sym("<="), sym("c0"), 90]],
                                                        [sym("+"), sym("c0"), 32],
                                                        sym("c0")
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("if"),
                                                [
                                                    sym("!="),
                                                    sym("c"),
                                                    [
                                                        sym("zext"),
                                                        sym("i64"),
                                                        [sym("load"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("nm"), 16]], sym("k")]
                                                    ]
                                                ],
                                                [sym("progn"), [sym("set!"), sym("eqp"), 0], [sym("break")]]
                                            ]
                                        ],
                                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                    ],
                                    [sym("if"), [sym("!="), sym("eqp"), 0], [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 3]]]]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("cur"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("cur")], 24]]
                ],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_intern_str_wasm",
            [[sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                [sym("tailcall"), "rt_str_alloc", sym("n")]
            ],
            [
                sym("let*"),
                [
                    [sym("sz"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), sym("n"), 16], 7], -8]],
                    [sym("p"), sym("i64"), [sym("call"), "rt_old_alloc", sym("sz")]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("sz"), 8], 16]],
                [sym("store"), sym("i64"), sym("pp"), 8, sym("n")],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 2]]]
            ]
        ],
        [
            sym("routine"),
            "rt_intern_link_wasm",
            [[sym("nm"), sym("val")], [sym("h"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("in_ar"), sym("i64"), [sym("if"), [sym("!="), [sym("tc-load"), sym("arena-depth")], 0], 1, 0]],
                    [
                        sym("p"),
                        sym("i64"),
                        [
                            sym("if"),
                            [sym("!="), sym("in_ar"), 0],
                            [sym("call"), "rt_old_alloc", 32],
                            [sym("call"), "rt_alloc", 32]
                        ]
                    ],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                    [
                        sym("slot_a"),
                        sym("i64"),
                        [
                            sym("+"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0],
                            [sym("shl"), [sym("and"), sym("h"), 16383], 3]
                        ]
                    ],
                    [sym("head"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0]]
                ],
                [sym("store"), sym("i64"), sym("pp"), 0, 8216],
                [sym("store"), sym("val"), sym("pp"), 8, sym("nm")],
                [sym("store"), sym("i64"), sym("pp"), 16, sym("h")],
                [sym("store"), sym("i64"), sym("pp"), 24, sym("head")],
                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("slot_a")], 0, sym("p")],
                [
                    sym("tc-store"),
                    sym("weak-sym-dirty"),
                    [
                        sym("or"),
                        [sym("tc-load"), sym("weak-sym-dirty")],
                        [sym("if"), [sym("!="), sym("in_ar"), 0], 2, 1]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 3]]]
            ]
        ],
        [
            sym("routine"),
            "rt_intern_buf_ptr",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("h"), sym("i64"), [sym("call"), "rt_wasm_sym_hash", sym("buf"), sym("n")]],
                    [sym("hit"), sym("val"), [sym("call"), "rt_wasm_intern_hit", sym("buf"), sym("n"), sym("h")]]
                ],
                [sym("if"), [sym("!="), [sym("val->i64"), sym("hit")], 7], [sym("ret"), sym("hit")]],
                [
                    sym("if"),
                    [sym("=="), sym("n"), 0],
                    [
                        sym("tailcall"),
                        "rt_intern_link_wasm",
                        [sym("load"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]], 0],
                        sym("h")
                    ]
                ],
                [
                    sym("if"),
                    [sym("<="), sym("n"), 512],
                    [
                        sym("let"),
                        [[sym("tmp"), sym("ptr"), [sym("alloca"), 512]], [sym("i"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("n")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("c0"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
                                    ],
                                    [
                                        sym("c"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("and"), [sym(">="), sym("c0"), 65], [sym("<="), sym("c0"), 90]],
                                            [sym("+"), sym("c0"), 32],
                                            sym("c0")
                                        ]
                                    ]
                                ],
                                [sym("store"), sym("i8"), sym("tmp"), sym("i"), [sym("trunc"), sym("i8"), sym("c")]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("nm"), sym("val"), [sym("call"), "rt_intern_str_wasm", sym("n")]]],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2], 16]],
                                sym("tmp"),
                                sym("n")
                            ],
                            [sym("tailcall"), "rt_intern_link_wasm", sym("nm"), sym("h")]
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("nm"), sym("val"), [sym("call"), "rt_intern_str_wasm", sym("n")]], [sym("i"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("n")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("c0"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("buf")], sym("i")]]
                                ],
                                [
                                    sym("c"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("and"), [sym(">="), sym("c0"), 65], [sym("<="), sym("c0"), 90]],
                                        [sym("+"), sym("c0"), 32],
                                        sym("c0")
                                    ]
                                ]
                            ],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2], 16]],
                                sym("i"),
                                [sym("trunc"), sym("i8"), sym("c")]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ]
                    ],
                    [sym("tailcall"), "rt_intern_link_wasm", sym("nm"), sym("h")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_intern_buf",
            [[sym("buf"), sym("i64")], [sym("n"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("tailcall"), "rt_intern_buf_ptr", sym("buf"), sym("n")]
        ]
    ]

# Compact single-threaded Wasm32 symbol string/range entrypoints and startup blob initializers.
# local
def xa_be_wasm_diet_sym_routines(has_cstr_num):
    tail_2 = [
        [
            sym("routine"),
            "rt_b_string_to_symbol",
            [[sym("s"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("let"),
                    [[sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]]],
                    [
                        sym("if"),
                        [sym("<="), sym("slen"), 512],
                        [sym("tailcall"), "rt_intern_buf_ptr", [sym("+"), [sym("-"), sym("ws"), 2], 16], sym("slen")]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("h"),
                                sym("i64"),
                                [sym("call"), "rt_wasm_sym_hash", [sym("+"), [sym("-"), sym("ws"), 2], 16], sym("slen")]
                            ],
                            [
                                sym("hit"),
                                sym("val"),
                                [sym("call"), "rt_wasm_intern_hit", [sym("+"), [sym("-"), sym("ws"), 2], 16], sym("slen"), sym("h")]
                            ]
                        ],
                        [sym("if"), [sym("!="), [sym("val->i64"), sym("hit")], 7], [sym("ret"), sym("hit")]],
                        [
                            sym("let"),
                            [
                                [sym("nm"), sym("val"), [sym("call"), "rt_intern_str_wasm", sym("slen")]],
                                [sym("i"), sym("i64"), 0]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("src"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("s")], 2], 16]],
                                    [sym("dst"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nm")], 2], 16]]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("slen")],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("c0"),
                                                sym("i64"),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("src")], sym("i")]]
                                            ],
                                            [
                                                sym("c"),
                                                sym("i64"),
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym(">="), sym("c0"), 65], [sym("<="), sym("c0"), 90]],
                                                    [sym("+"), sym("c0"), 32],
                                                    sym("c0")
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("store"),
                                            sym("i8"),
                                            [sym("i64->ptr"), sym("dst")],
                                            sym("i"),
                                            [sym("trunc"), sym("i8"), sym("c")]
                                        ],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                    ]
                                ]
                            ],
                            [sym("tailcall"), "rt_intern_link_wasm", sym("nm"), sym("h")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_str_range_to_sym",
            [[sym("s"), sym("val")], [sym("i"), sym("val")], [sym("j"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("i")]],
                    [sym("wj"), sym("i64"), [sym("val->i64"), sym("j")]]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("wi"), 7], 0], [sym("!="), [sym("and"), sym("wj"), 7], 0]],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("si"), sym("i64"), [sym("sar"), sym("wi"), 3]],
                        [sym("sj"), sym("i64"), [sym("sar"), sym("wj"), 3]],
                        [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
                        [sym("ts"), sym("i64"), [sym("and"), sym("ws"), 7]],
                        [sym("bstr"), sym("val"), sym("s")],
                        [sym("off"), sym("i64"), 0],
                        [sym("slen"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("ts"), 2],
                        [
                            sym("set!"),
                            sym("slen"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), sym("ts"), 5],
                                [
                                    sym("=="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5]], 0], 248],
                                    200
                                ]
                            ],
                            [
                                sym("let"),
                                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("ws"), 5]]]],
                                [sym("set!"), sym("bstr"), [sym("load"), sym("val"), sym("sp"), 8]],
                                [sym("set!"), sym("off"), [sym("load"), sym("i64"), sym("sp"), 16]],
                                [sym("set!"), sym("slen"), [sym("load"), sym("i64"), sym("sp"), 24]]
                            ],
                            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("si"), 0],
                            [sym(">"), sym("si"), sym("sj")],
                            [sym(">"), sym("sj"), sym("slen")]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let"),
                        [[sym("rlen"), sym("i64"), [sym("-"), sym("sj"), sym("si")]]],
                        [
                            sym("if"),
                            [sym("<="), sym("rlen"), 512],
                            [
                                sym("tailcall"),
                                "rt_intern_buf_ptr",
                                [
                                    sym("+"),
                                    [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2], [sym("+"), 16, sym("off")]],
                                    sym("si")
                                ],
                                sym("rlen")
                            ]
                        ],
                        [
                            sym("let"),
                            [[sym("tmp"), sym("val"), [sym("call"), "rt_str_alloc", sym("rlen")]]],
                            [
                                sym("memcpy"),
                                [sym("i64->ptr"), [sym("+"), [sym("-"), [sym("val->i64"), sym("tmp")], 2], 16]],
                                [
                                    sym("i64->ptr"),
                                    [
                                        sym("+"),
                                        [sym("+"), [sym("-"), [sym("val->i64"), sym("bstr")], 2], [sym("+"), 16, sym("off")]],
                                        sym("si")
                                    ]
                                ],
                                sym("rlen")
                            ],
                            [sym("tailcall"), "rt_b_string_to_symbol", sym("tmp")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_init_syms_wasm",
            [[sym("slots"), sym("i64")], [sym("cnt"), sym("i64")], [sym("blob"), sym("i64")]],
            sym("->"),
            None,
            [
                sym("let"),
                [[sym("i"), sym("i64"), 0], [sym("p"), sym("i64"), sym("blob")]],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("cnt")],
                    [
                        sym("let*"),
                        [
                            [
                                sym("n"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0]]
                            ],
                            [sym("sv"), sym("val"), [sym("call"), "rt_intern_buf_ptr", [sym("+"), sym("p"), 4], sym("n")]]
                        ],
                        [
                            sym("store"),
                            sym("val"),
                            [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3]]],
                            0,
                            sym("sv")
                        ],
                        [sym("set!"), sym("p"), [sym("+"), [sym("+"), sym("p"), 4], sym("n")]],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ]
            ]
        ]
    ]
    return xa_append_fast(
        xa_be_wasm_diet_sym_core(),
        (
            cons(
                [
                    sym("routine"),
                    "rt_init_bigs_wasm",
                    [[sym("slots"), sym("i64")], [sym("cnt"), sym("i64")], [sym("blob"), sym("i64")]],
                    sym("->"),
                    None,
                    [
                        sym("let"),
                        [[sym("i"), sym("i64"), 0], [sym("p"), sym("i64"), sym("blob")]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("cnt")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("n"),
                                        sym("i64"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("p")], 0]]
                                    ],
                                    [sym("bv"), sym("val"), [sym("call"), "rt_cstr_to_num", [sym("+"), sym("p"), 4], sym("n")]]
                                ],
                                [
                                    sym("store"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("+"), sym("slots"), [sym("shl"), sym("i"), 3]]],
                                    0,
                                    sym("bv")
                                ],
                                [sym("set!"), sym("p"), [sym("+"), [sym("+"), sym("p"), 4], sym("n")]],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ]
                ],
                tail_2
            )
            if al_truthy(has_cstr_num)
            else tail_2
        )
    )

# Compact Wasm32 `rt_init_main_tc` routine: skips `rt_sym_buckets`/`rt_intern_buf` when `uses-syms` is nil
# and skips unused nursery mmap when `uses-heap` is nil.
# local
def xa_be_wasm_diet_init_tc_routine(uses_syms, uses_heap):
    return [
        sym("routine"),
        "rt_init_main_tc",
        [[sym("argc"), sym("i64")], [sym("argv"), sym("i64")], [sym("nursery_bytes"), sym("i64")]],
        sym("->"),
        None,
        [sym("attrs"), sym("noguard")],
        (
            [
                sym("let"),
                [[sym("nur"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", sym("nursery_bytes")]]],
                [
                    sym("if"),
                    [sym("or"), [sym("<="), sym("nur"), 0], [sym("u>"), sym("nur"), -4096]],
                    [sym("call-void"), "rt_pal_exit", 1]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("sym-addr"), "rt_semi_size"]],
                    0,
                    sym("nursery_bytes")
                ],
                [
                    sym("let"),
                    [[sym("end"), sym("i64"), [sym("+"), sym("nur"), sym("nursery_bytes")]]],
                    [sym("tc-store"), sym("nursery-start"), sym("nur")],
                    [sym("tc-store"), sym("nursery-end"), sym("end")],
                    [sym("tc-store"), sym("nursery-size"), sym("nursery_bytes")],
                    [sym("tc-store"), sym("semi-size"), sym("nursery_bytes")],
                    [sym("tc-store"), sym("ffi-saved-hp"), sym("nur")],
                    [sym("tc-store"), sym("ffi-saved-hl"), sym("end")],
                    [sym("hp-set"), sym("nur")],
                    [sym("hl-set"), sym("end")]
                ]
            ]
            if al_truthy(uses_heap)
            else [
                sym("store"),
                sym("i64"),
                [sym("i64->ptr"), [sym("sym-addr"), "rt_semi_size"]],
                0,
                sym("nursery_bytes")
            ]
        ),
        [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_hash_seed"]],
            0,
            -7046029254386353131
        ],
        [
            sym("store"),
            sym("i64"),
            [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]],
            0,
            [sym("+"), [sym("sym-addr"), "rt_str_empty"], 2]
        ],
        (
            [
                sym("progn"),
                [
                    sym("let"),
                    [[sym("tab"), sym("i64"), [sym("call"), "rt_pal_mmap_anon_raw", 135168]]],
                    [
                        sym("if"),
                        [sym("or"), [sym("<="), sym("tab"), 0], [sym("u>"), sym("tab"), -4096]],
                        [sym("call-void"), "rt_pal_exit", 1]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_sym_buckets"]], 0, sym("tab")]
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("tv"),
                            sym("val"),
                            [sym("call"), "rt_intern_buf_ptr", [sym("+"), [sym("sym-addr"), "rt_wasm_static_str_t"], 16], 1]
                        ]
                    ],
                    [sym("store"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]], 0, sym("tv")]
                ]
            ]
            if al_truthy(uses_syms)
            else [
                sym("progn"),
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_static_sym_t"]],
                    8,
                    [sym("+"), [sym("sym-addr"), "rt_wasm_static_str_t"], 2]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    [sym("i64->ptr"), [sym("sym-addr"), "rt_val_t"]],
                    0,
                    [sym("+"), [sym("sym-addr"), "rt_wasm_static_sym_t"], 3]
                ]
            ]
        ),
        [sym("tc-store"), sym("ffi-saved-hp"), [sym("hp-get")]],
        [sym("tc-store"), sym("ffi-saved-hl"), [sym("hl-get")]],
        [sym("tc-store"), sym("ffi-tramp-prev"), 1]
    ]

# Compact `rt_b_number_to_string` (dropping the 2.4 KiB `rt_d_w1n_i100_strs` table and pruning `rt_w1n_fmt_big` when
# `has-big` is false), plus a compact loop `rt_w1n_fmt_u64` under `--wasm-compact` (dropping ~4.4 KiB of unrolled helpers).
# local
def xa_be_wasm_diet_fmt_num_routines(has_big, compact_p):
    n2s = [
        sym("routine"),
        "rt_b_number_to_string",
        [[sym("n"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("n")]]],
            [
                sym("if"),
                [sym("=="), [sym("and"), sym("w"), 7], 0],
                [
                    sym("let"),
                    [
                        [sym("mask"), sym("i64"), [sym("sar"), sym("w"), 63]],
                        [sym("x"), sym("i64"), [sym("sar"), sym("w"), 3]]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1n_fmt_u64",
                        [sym("-"), [sym("xor"), sym("x"), sym("mask")], sym("mask")],
                        [sym("and"), sym("mask"), 1]
                    ]
                ]
            ],
            (
                [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("w"), 7], 6],
                    [sym("tailcall"), "rt_w1n_fmt_big", sym("n")]
                ]
                if al_truthy(has_big)
                else [sym("set!"), sym("w"), sym("w")]
            ),
            [sym("call-void"), "rt_err_not_num"],
            [sym("ret"), [None]]
        ]
    ]
    if (not al_truthy(compact_p)):
        return [n2s]
    else:
        return [
            n2s,
            [
                sym("routine"),
                "rt_w1n_fmt_u64",
                [[sym("u"), sym("i64")], [sym("neg"), sym("i64")]],
                sym("->"),
                [sym("val")],
                [
                    sym("let"),
                    [
                        [sym("tmp"), sym("i64"), sym("u")],
                        [sym("nd"), sym("i64"), [sym("if"), [sym("!="), sym("neg"), 0], 2, 1]]
                    ],
                    [
                        sym("while"),
                        [sym("u>="), sym("tmp"), 10],
                        [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1]],
                        [sym("set!"), sym("tmp"), [sym("udiv"), sym("tmp"), 10]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("nd")]],
                            [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2]],
                            [sym("rem"), sym("i64"), sym("u")],
                            [sym("idx"), sym("i64"), [sym("-"), sym("nd"), 1]]
                        ],
                        [
                            sym("while"),
                            [sym("u>="), sym("rem"), 10],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                sym("idx"),
                                [sym("trunc"), sym("i8"), [sym("+"), [sym("urem"), sym("rem"), 10], 48]]
                            ],
                            [sym("set!"), sym("rem"), [sym("udiv"), sym("rem"), 10]],
                            [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1]]
                        ],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                            sym("idx"),
                            [sym("trunc"), sym("i8"), [sym("+"), sym("rem"), 48]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), sym("neg"), 0],
                            [
                                sym("store"),
                                sym("i8"),
                                [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                                0,
                                [sym("trunc"), sym("i8"), 45]
                            ]
                        ],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ]

# Compact Wasm32 `rt_w1d_strbuf_push_i64` and `rt_fbip_strbuf_push_i64` (replaces 4 KiB unrolled SWAR8).
# local
def xa_be_wasm_diet_strbuf_i64_routines():
    return [
        [
            sym("routine"),
            "rt_w1d_strbuf_push_i64",
            [[sym("sb"), sym("val")], [sym("value"), sym("val")], [sym("unique"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [
                sym("let*"),
                [
                    [sym("x"), sym("i64"), [sym("call"), "rt_w1d_val_to_i64", sym("value")]],
                    [sym("neg"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0], 1, 0]],
                    [sym("u"), sym("i64"), [sym("if"), [sym("<"), sym("x"), 0], [sym("-"), 0, sym("x")], sym("x")]],
                    [sym("buf"), sym("ptr"), [sym("alloca"), 24]],
                    [sym("idx"), sym("i64"), 24]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("u"), 0],
                    [
                        sym("progn"),
                        [sym("set!"), sym("idx"), 23],
                        [sym("store"), sym("i8"), sym("buf"), 23, [sym("trunc"), sym("i8"), 48]]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("u"), 0],
                        [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1]],
                        [
                            sym("store"),
                            sym("i8"),
                            sym("buf"),
                            sym("idx"),
                            [sym("trunc"), sym("i8"), [sym("+"), [sym("urem"), sym("u"), 10], 48]]
                        ],
                        [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("neg"), 0],
                    [
                        sym("progn"),
                        [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1]],
                        [sym("store"), sym("i8"), sym("buf"), sym("idx"), [sym("trunc"), sym("i8"), 45]]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("cnt"), sym("i64"), [sym("-"), 24, sym("idx")]]],
                    [
                        sym("let-mv"),
                        [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
                        [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("cnt"), sym("unique")],
                        [
                            sym("let"),
                            [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]]],
                            [
                                sym("memcpy"),
                                [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19]],
                                [sym("ptr+"), sym("buf"), sym("idx")],
                                sym("cnt")
                            ],
                            [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("cnt")]],
                            [sym("ret"), sym("out")]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_i64",
            [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
        ]
    ]

# Compact Wasm32 `rt_crc32c_sw` building its 4x256 slice-by-4 Castagnoli table lazily in BSS (0 B in `.data`, full speed).
# local
def xa_be_wasm_diet_crc32c_routines():
    return [
        [
            sym("routine"),
            "rt_crc32c_sw",
            [[sym("seed"), sym("i64")], [sym("base"), sym("i64")], [sym("len"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("tab"), sym("i64"), [sym("sym-addr"), "rt_wasm_crc32c_tab"]]],
                [
                    sym("if"),
                    [
                        sym("=="),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_crc32c_init"]], 0],
                        0
                    ],
                    [
                        sym("let"),
                        [[sym("i"), sym("i64"), 0]],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 256],
                            [
                                sym("let"),
                                [[sym("c"), sym("i64"), sym("i")], [sym("k"), sym("i64"), 0]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("k"), 8],
                                    [
                                        sym("set!"),
                                        sym("c"),
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), sym("c"), 1], 0],
                                            [sym("xor"), [sym("shr"), sym("c"), 1], 2197175160],
                                            [sym("shr"), sym("c"), 1]
                                        ]
                                    ],
                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                ],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), sym("tab")],
                                    [sym("shl"), sym("i"), 2],
                                    [sym("trunc"), sym("i32"), sym("c")]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [sym("set!"), sym("i"), 0],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 256],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("c0"),
                                        sym("i64"),
                                        [
                                            sym("zext"),
                                            sym("i64"),
                                            [sym("load"), sym("i32"), [sym("i64->ptr"), sym("tab")], [sym("shl"), sym("i"), 2]]
                                        ]
                                    ],
                                    [
                                        sym("c1"),
                                        sym("i64"),
                                        [
                                            sym("xor"),
                                            [sym("shr"), sym("c0"), 8],
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [
                                                    sym("load"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), sym("tab")],
                                                    [sym("shl"), [sym("and"), sym("c0"), 255], 2]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("c2"),
                                        sym("i64"),
                                        [
                                            sym("xor"),
                                            [sym("shr"), sym("c1"), 8],
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [
                                                    sym("load"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), sym("tab")],
                                                    [sym("shl"), [sym("and"), sym("c1"), 255], 2]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("c3"),
                                        sym("i64"),
                                        [
                                            sym("xor"),
                                            [sym("shr"), sym("c2"), 8],
                                            [
                                                sym("zext"),
                                                sym("i64"),
                                                [
                                                    sym("load"),
                                                    sym("i32"),
                                                    [sym("i64->ptr"), sym("tab")],
                                                    [sym("shl"), [sym("and"), sym("c2"), 255], 2]
                                                ]
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), [sym("+"), sym("tab"), 1024]],
                                    [sym("shl"), sym("i"), 2],
                                    [sym("trunc"), sym("i32"), sym("c1")]
                                ],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), [sym("+"), sym("tab"), 2048]],
                                    [sym("shl"), sym("i"), 2],
                                    [sym("trunc"), sym("i32"), sym("c2")]
                                ],
                                [
                                    sym("store"),
                                    sym("i32"),
                                    [sym("i64->ptr"), [sym("+"), sym("tab"), 3072]],
                                    [sym("shl"), sym("i"), 2],
                                    [sym("trunc"), sym("i32"), sym("c3")]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_wasm_crc32c_init"]], 0, 1]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("crc"), sym("i64"), [sym("xor"), [sym("and"), sym("seed"), 4294967295], 4294967295]],
                        [sym("pos"), sym("i64"), 0],
                        [sym("lim4"), sym("i64"), [sym("-"), sym("len"), 3]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("pos"), sym("lim4")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("w"),
                                    sym("i64"),
                                    [
                                        sym("xor"),
                                        sym("crc"),
                                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("base")], sym("pos")]]
                                    ]
                                ],
                                [
                                    sym("t3"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("tab"), 3072]],
                                            [sym("shl"), [sym("and"), sym("w"), 255], 2]
                                        ]
                                    ]
                                ],
                                [
                                    sym("t2"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("tab"), 2048]],
                                            [sym("shl"), [sym("and"), [sym("shr"), sym("w"), 8], 255], 2]
                                        ]
                                    ]
                                ],
                                [
                                    sym("t1"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), [sym("+"), sym("tab"), 1024]],
                                            [sym("shl"), [sym("and"), [sym("shr"), sym("w"), 16], 255], 2]
                                        ]
                                    ]
                                ],
                                [
                                    sym("t0"),
                                    sym("i64"),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i32"),
                                            [sym("i64->ptr"), sym("tab")],
                                            [sym("shl"), [sym("and"), [sym("shr"), sym("w"), 24], 255], 2]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("crc"),
                                [sym("xor"), [sym("xor"), sym("t3"), sym("t2")], [sym("xor"), sym("t1"), sym("t0")]]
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
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("base")], sym("pos")]]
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
        ]
    ]

# Compact Wasm32 `rt_b_error` formatting multi-argument user errors without native actor/JIT sandbox hooks,
# plus `rt_wasm_error_str` for specialized single-string `(error msg)` sites without pulling `rt_b_format_sexp`.
# local
def xa_be_wasm_diet_error_routines():
    return [
        [
            sym("routine"),
            "rt_wasm_error_str",
            [[sym("msg"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_restore_heap_regs"],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_err_pfx"]],
            [sym("call-void"), "rt_write_cstr", 2, sym("msg")],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_nl"]],
            [sym("sys-void"), sym("exit_group"), 1],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_wasm_chk_tag2",
            [[sym("v"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("v")], 7], 2],
                [sym("call-void"), "rt_err_type"]
            ],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_wasm_chk_pair",
            [[sym("v"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("v")], 7], 1],
                [sym("call-void"), "rt_err_pair"]
            ],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_wasm_chk_sub",
            [[sym("v"), sym("val")], [sym("sub"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("w"), 7], 5],
                        [
                            sym("!="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                            sym("sub")
                        ]
                    ],
                    [sym("call-void"), "rt_err_type"]
                ]
            ],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_wasm_vref0",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]]]],
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("load"), sym("i64"), sym("p"), 0], 248], 104],
                    [sym("ret"), [sym("load"), sym("val"), sym("p"), 16]],
                    [sym("ret"), [sym("load"), sym("val"), sym("p"), 8]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_wasm_vref1",
            [[sym("v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_b_vec_ref", sym("v"), [sym("i64->val"), 8]]
        ],
        [
            sym("routine"),
            "rt_wasm_match_adt2",
            [
                [sym("v"), sym("val")],
                [sym("vlen"), sym("val")],
                [sym("t0"), sym("i64")],
                [sym("t1"), sym("i64")],
                [sym("ma"), sym("val")],
                [sym("mf"), sym("val")]
            ],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("lf"), sym("i64"), [sym("val->i64"), sym("vlen")]]],
                [sym("if"), [sym("<"), sym("lf"), 8], [sym("call-void"), "rt_wasm_error_str", sym("mf")]],
                [
                    sym("let"),
                    [[sym("tg"), sym("i64"), [sym("val->i64"), [sym("call"), "rt_wasm_vref0", sym("v")]]]],
                    [
                        sym("if"),
                        [sym("=="), sym("tg"), sym("t0")],
                        [
                            sym("progn"),
                            [sym("if"), [sym("!="), sym("lf"), 16], [sym("call-void"), "rt_wasm_error_str", sym("ma")]],
                            [sym("ret"), 1]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("tg"), sym("t1")],
                        [
                            sym("progn"),
                            [sym("if"), [sym("!="), sym("lf"), 16], [sym("call-void"), "rt_wasm_error_str", sym("ma")]],
                            [sym("ret"), 0]
                        ]
                    ],
                    [sym("call-void"), "rt_wasm_error_str", sym("mf")],
                    [sym("ret"), 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_wasm_chk_i64",
            [[sym("v"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("v")], 7], 0],
                [sym("call-void"), "rt_err_i64_val", sym("v")]
            ],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_wasm_chk_int",
            [[sym("v"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("v")], 7], 0],
                [sym("call-void"), "rt_err_not_num"]
            ],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_wasm_chk_tag_msg",
            [[sym("v"), sym("val")], [sym("tg"), sym("i64")], [sym("msg"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("val->i64"), sym("v")], 7], sym("tg")],
                [sym("call-void"), "rt_wasm_error_str", sym("msg")]
            ],
            [sym("ret")]
        ],
        [
            sym("routine"),
            "rt_wasm_chk_struct",
            [[sym("v"), sym("val")], [sym("len_fx"), sym("i64")], [sym("sym"), sym("val")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), sym("w"), 7], 5],
                        [
                            sym("=="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                            104
                        ],
                        [
                            sym("=="),
                            [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8], 3],
                            sym("len_fx")
                        ],
                        [
                            sym("=="),
                            [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 16]],
                            [sym("val->i64"), sym("sym")]
                        ]
                    ],
                    [sym("ret")]
                ],
                [sym("call-void"), "rt_wasm_error_str", [sym("data"), "rt_d_msg_type"]],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_wasm_chk_adt",
            [[sym("v"), sym("val")], [sym("lo_w"), sym("i64")], [sym("hi_w"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("v")]]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), [sym("and"), sym("w"), 7], 5],
                        [
                            sym("=="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                            104
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("lfx"),
                                sym("i64"),
                                [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8], 3]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("lfx"), 8],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("t0"),
                                        sym("i64"),
                                        [sym("val->i64"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 16]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("=="), [sym("and"), sym("t0"), 7], 0],
                                        [sym(">="), sym("t0"), sym("lo_w")],
                                        [sym("<"), sym("t0"), sym("hi_w")]
                                    ],
                                    [sym("ret"), sym("lfx")]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("call-void"), "rt_wasm_error_str", [sym("data"), "rt_d_msg_type"]],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_wasm_f64_from_num",
            [[sym("x"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                    [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 0],
                    [sym("tailcall"), "rt_f64_box", [sym("i64->f64"), [sym("sar"), sym("w"), 3]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    [
                        sym("progn"),
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                                216
                            ],
                            [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                        ],
                        [sym("ret"), sym("x")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tg"), 6],
                    [
                        sym("let"),
                        [[sym("f"), sym("f64"), [sym("call"), "rt_f64_unbox", sym("x")]]],
                        [sym("tailcall"), "rt_f64_box", sym("f")]
                    ]
                ],
                [sym("call-void"), "rt_err_not_num"],
                [sym("ret"), [None]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_error",
            [[sym("argc"), sym("i64")], [sym("argv"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [
                sym("let"),
                [[sym("av"), sym("i64"), [sym("ptr->i64"), sym("argv")]], [sym("i"), sym("i64"), 0]],
                [sym("call-void"), "rt_restore_heap_regs"],
                [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_err_pfx"]],
                [
                    sym("if"),
                    [sym("<="), sym("argc"), 0],
                    [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_msg_error"]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("argc")],
                    [
                        sym("if"),
                        [sym(">"), sym("i"), 0],
                        [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_sp"]]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("a"), sym("val"), [sym("loadx"), sym("val"), [sym("i64->ptr"), sym("av")], sym("i"), 8, 0]],
                            [
                                sym("s"),
                                sym("val"),
                                [
                                    sym("if"),
                                    [sym("=="), [sym("and"), [sym("val->i64"), sym("a")], 7], 2],
                                    sym("a"),
                                    [sym("call"), "rt_b_format_sexp", sym("a")]
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_write_cstr", 2, sym("s")]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_nl"]],
                [sym("sys-void"), sym("exit_group"), 1],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_err_vsz",
            [[sym("mx"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("noreturn")],
            [sym("call-void"), "rt_restore_heap_regs"],
            [
                sym("if"),
                [
                    sym("not"),
                    [
                        sym("or"),
                        [sym("=="), sym("mx"), 33554432],
                        [sym("=="), sym("mx"), 134217724],
                        [sym("=="), sym("mx"), 268435456]
                    ]
                ],
                [sym("tailcall"), "rt_prim_oob"]
            ],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_err_pfx"]],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_ef_vsz1"]],
            [
                sym("let"),
                [
                    [sym("buf"), sym("ptr"), [sym("alloca"), 16]],
                    [sym("idx"), sym("i64"), 16],
                    [sym("u"), sym("i64"), sym("mx")]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("u"), 0],
                    [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1]],
                    [
                        sym("store"),
                        sym("i8"),
                        sym("buf"),
                        sym("idx"),
                        [sym("trunc"), sym("i8"), [sym("+"), [sym("urem"), sym("u"), 10], 48]]
                    ],
                    [sym("set!"), sym("u"), [sym("udiv"), sym("u"), 10]]
                ],
                [
                    sym("call-void"),
                    "rt_write_all",
                    2,
                    [sym("+"), [sym("ptr->i64"), sym("buf")], sym("idx")],
                    [sym("-"), 16, sym("idx")]
                ]
            ],
            [sym("call-void"), "rt_write_cstr", 2, [sym("data"), "rt_d_ef_vsz2"]],
            [sym("sys-void"), sym("exit_group"), 1],
            [sym("ret")]
        ]
    ]

# Subtype-pruned `rt_err_i64_msg` omitting unconstructible subtype error strings from closed-world `.data`.
# local
def xa_be_wasm_diet_err_i64_routine(caps):
    nop = [sym("set!"), sym("sub"), sym("sub")]
    a_big = (
        [sym("if"), [sym("=="), sym("tg"), 6], [sym("ret"), [sym("data"), "rt_d_msg_i64ovf"]]]
        if al_truthy(caps.get("has-big"))
        else [sym("set!"), sym("tg"), sym("tg")]
    )
    a_sym = (
        [sym("if"), [sym("=="), sym("tg"), 3], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_sym"]]]
        if al_truthy(caps.get("uses-syms"))
        else [sym("set!"), sym("tg"), sym("tg")]
    )
    a_vec = (
        [sym("if"), [sym("=="), sym("sub"), 104], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_vec"]]]
        if al_truthy(caps.get("has-vec"))
        else nop
    )
    a_f32v = (
        [sym("if"), [sym("=="), sym("sub"), 88], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_f32v"]]]
        if al_truthy(caps.get("has-f32v"))
        else nop
    )
    a_i64v = (
        [sym("if"), [sym("=="), sym("sub"), 136], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_i64v"]]]
        if al_truthy(caps.get("has-i64v"))
        else nop
    )
    a_map = (
        [sym("if"), [sym("=="), sym("sub"), 168], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_map"]]]
        if al_truthy(caps.get("has-map"))
        else nop
    )
    a_i32v = (
        [sym("if"), [sym("=="), sym("sub"), 184], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_i32v"]]]
        if al_truthy(caps.get("has-i32v"))
        else nop
    )
    a_slc = (
        [sym("if"), [sym("=="), sym("sub"), 200], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_slice"]]]
        if al_truthy(caps.get("has-slice"))
        else nop
    )
    a_f64 = (
        [sym("if"), [sym("=="), sym("sub"), 216], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_f64"]]]
        if al_truthy(caps.get("has-f64"))
        else nop
    )
    a_u8v = (
        [sym("if"), [sym("=="), sym("sub"), 248], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_u8v"]]]
        if al_truthy(caps.get("has-u8v"))
        else nop
    )
    a_f64v = (
        [sym("if"), [sym("=="), sym("sub"), 56], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_f64v"]]]
        if al_truthy(caps.get("has-f64v"))
        else nop
    )
    a_pid = (
        [sym("if"), [sym("=="), sym("sub"), 72], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_pid"]]]
        if al_truthy(caps.get("has-pid"))
        else nop
    )
    a_st = (
        [
            sym("if"),
            [sym("or"), [sym("=="), sym("sub"), 120], [sym("=="), sym("sub"), 152]],
            [sym("ret"), [sym("data"), "rt_d_msg_i64ty_struct"]]
        ]
        if (al_truthy(caps.get("has-f64s")) or al_truthy(caps.get("has-i64s")))
        else nop
    )
    return [
        sym("routine"),
        "rt_err_i64_msg",
        [[sym("w"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let"),
            [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]],
            a_big,
            [sym("if"), [sym("=="), sym("tg"), 0], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_int"]]],
            [sym("if"), [sym("=="), sym("tg"), 1], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_pair"]]],
            [sym("if"), [sym("=="), sym("tg"), 2], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_str"]]],
            a_sym,
            [sym("if"), [sym("=="), sym("tg"), 4], [sym("ret"), [sym("data"), "rt_d_msg_i64ty_fn"]]],
            [
                sym("if"),
                [sym("=="), sym("tg"), 5],
                [
                    sym("if"),
                    [sym("u<"), sym("w"), 4096],
                    [sym("ret"), [sym("data"), "rt_d_msg_i64ty_obj"]],
                    [
                        sym("let"),
                        [
                            [
                                sym("sub"),
                                sym("i64"),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                            ]
                        ],
                        a_vec,
                        a_f32v,
                        a_i64v,
                        a_map,
                        a_i32v,
                        a_slc,
                        a_f64,
                        a_u8v,
                        a_f64v,
                        a_pid,
                        a_st,
                        [sym("ret"), [sym("data"), "rt_d_msg_i64ty_obj"]]
                    ]
                ]
            ],
            [sym("ret"), [sym("data"), "rt_d_msg_i64ty_nil"]]
        ]
    ]

# Compact Wasm32 `rt_w1d_has_nan` (returns 0 when no float subtypes exist; DAG/cycle-safe compact scan otherwise).
# local
def xa_be_wasm_diet_has_nan_routines(has_flt):
    if (not al_truthy(has_flt)):
        return [
            [
                sym("routine"),
                "rt_w1d_has_nan",
                [[sym("root_w"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard")],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_w1d_eq_self_fast",
                [[sym("w"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard")],
                [sym("ret"), 1]
            ]
        ]
    else:
        return [
            [
                sym("routine"),
                "rt_wasm_nan_vis",
                [[sym("w"), sym("i64")], [sym("st"), sym("ptr")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let*"),
                    [
                        [sym("vp"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 0]],
                        [sym("vc"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 8]],
                        [sym("vl"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 16]]
                    ],
                    [
                        sym("if"),
                        [sym(">="), [sym("+"), sym("vl"), sym("vl")], sym("vc")],
                        [
                            sym("let*"),
                            [
                                [sym("nc"), sym("i64"), [sym("if"), [sym("=="), sym("vc"), 64], 512, [sym("shl"), sym("vc"), 1]]],
                                [sym("nv"), sym("i64"), [sym("sys"), sym("mmap"), 0, [sym("shl"), sym("nc"), 3], 3, 34, -1, 0]]
                            ],
                            [sym("if"), [sym("or"), [sym("<="), sym("nv"), 0], [sym("u>"), sym("nv"), -4096]], [sym("ret"), -1]],
                            [
                                sym("let"),
                                [[sym("j"), sym("i64"), 0], [sym("nm"), sym("i64"), [sym("-"), sym("nc"), 1]]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("j"), sym("vc")],
                                    [
                                        sym("let"),
                                        [[sym("k"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("vp")], sym("j"), 8, 0]]],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("k"), 0],
                                            [
                                                sym("let"),
                                                [
                                                    [
                                                        sym("sl"),
                                                        sym("i64"),
                                                        [sym("and"), [sym("*"), [sym("shr"), sym("k"), 3], -7046029254386353131], sym("nm")]
                                                    ]
                                                ],
                                                [
                                                    sym("while"),
                                                    [sym("!="), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("nv")], sym("sl"), 8, 0], 0],
                                                    [sym("set!"), sym("sl"), [sym("and"), [sym("+"), sym("sl"), 1], sym("nm")]]
                                                ],
                                                [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("nv")], sym("sl"), 8, 0, sym("k")]
                                            ]
                                        ]
                                    ],
                                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("vc"), 64],
                                [sym("sys-void"), sym("munmap"), sym("vp"), [sym("shl"), sym("vc"), 3]]
                            ],
                            [sym("set!"), sym("vp"), sym("nv")],
                            [sym("set!"), sym("vc"), sym("nc")],
                            [sym("store"), sym("i64"), sym("st"), 0, sym("vp")],
                            [sym("store"), sym("i64"), sym("st"), 8, sym("vc")]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("msk"), sym("i64"), [sym("-"), sym("vc"), 1]],
                            [
                                sym("sl"),
                                sym("i64"),
                                [sym("and"), [sym("*"), [sym("shr"), sym("w"), 3], -7046029254386353131], sym("msk")]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("=="), 1, 1],
                            [
                                sym("let"),
                                [[sym("e"), sym("i64"), [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("vp")], sym("sl"), 8, 0]]],
                                [sym("if"), [sym("=="), sym("e"), sym("w")], [sym("ret"), 1]],
                                [
                                    sym("if"),
                                    [sym("=="), sym("e"), 0],
                                    [
                                        sym("progn"),
                                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("vp")], sym("sl"), 8, 0, sym("w")],
                                        [sym("store"), sym("i64"), sym("st"), 16, [sym("+"), sym("vl"), 1]],
                                        [sym("ret"), 0]
                                    ]
                                ],
                                [sym("set!"), sym("sl"), [sym("and"), [sym("+"), sym("sl"), 1], sym("msk")]]
                            ]
                        ],
                        [sym("ret"), 0]
                    ]
                ]
            ],
            [
                sym("routine"),
                "rt_wasm_nan_push",
                [[sym("w"), sym("i64")], [sym("st"), sym("ptr")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]],
                    [sym("if"), [sym("and"), [sym("!="), sym("tg"), 1], [sym("!="), sym("tg"), 5]], [sym("ret"), 0]],
                    [
                        sym("let"),
                        [
                            [sym("sp"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 24]],
                            [sym("sc"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 32]],
                            [sym("sl"), sym("i64"), [sym("load"), sym("i64"), sym("st"), 40]]
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("sl"), sym("sc")],
                            [
                                sym("let*"),
                                [
                                    [sym("nc"), sym("i64"), [sym("if"), [sym("=="), sym("sc"), 64], 512, [sym("shl"), sym("sc"), 1]]],
                                    [sym("ns"), sym("i64"), [sym("sys"), sym("mmap"), 0, [sym("shl"), sym("nc"), 3], 3, 34, -1, 0]]
                                ],
                                [sym("if"), [sym("or"), [sym("<="), sym("ns"), 0], [sym("u>"), sym("ns"), -4096]], [sym("ret"), 1]],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), sym("ns")],
                                    [sym("i64->ptr"), sym("sp")],
                                    [sym("shl"), sym("sl"), 3]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("sc"), 64],
                                    [sym("sys-void"), sym("munmap"), sym("sp"), [sym("shl"), sym("sc"), 3]]
                                ],
                                [sym("set!"), sym("sp"), sym("ns")],
                                [sym("set!"), sym("sc"), sym("nc")],
                                [sym("store"), sym("i64"), sym("st"), 24, sym("sp")],
                                [sym("store"), sym("i64"), sym("st"), 32, sym("sc")]
                            ]
                        ],
                        [sym("storex"), sym("i64"), [sym("i64->ptr"), sym("sp")], sym("sl"), 8, 0, sym("w")],
                        [sym("store"), sym("i64"), sym("st"), 40, [sym("+"), sym("sl"), 1]],
                        [sym("ret"), 0]
                    ]
                ]
            ],
            [
                sym("routine"),
                "rt_w1d_has_nan",
                [[sym("root_w"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [[sym("tg0"), sym("i64"), [sym("and"), sym("root_w"), 7]]],
                    [sym("if"), [sym("and"), [sym("!="), sym("tg0"), 1], [sym("!="), sym("tg0"), 5]], [sym("ret"), 0]],
                    [
                        sym("let*"),
                        [
                            [sym("vbuf"), sym("ptr"), [sym("alloca"), 512]],
                            [sym("sbuf"), sym("ptr"), [sym("alloca"), 512]],
                            [sym("st"), sym("ptr"), [sym("alloca"), 48]],
                            [sym("res"), sym("i64"), 0]
                        ],
                        [sym("memset"), sym("vbuf"), [sym("trunc"), sym("i8"), 0], 512],
                        [sym("store"), sym("i64"), sym("st"), 0, [sym("ptr->i64"), sym("vbuf")]],
                        [sym("store"), sym("i64"), sym("st"), 8, 64],
                        [sym("store"), sym("i64"), sym("st"), 16, 0],
                        [sym("store"), sym("i64"), sym("st"), 24, [sym("ptr->i64"), sym("sbuf")]],
                        [sym("store"), sym("i64"), sym("st"), 32, 64],
                        [sym("store"), sym("i64"), sym("st"), 40, 1],
                        [sym("store"), sym("i64"), sym("sbuf"), 0, sym("root_w")],
                        [
                            sym("while"),
                            [sym(">"), [sym("load"), sym("i64"), sym("st"), 40], 0],
                            [
                                sym("let*"),
                                [
                                    [sym("sl"), sym("i64"), [sym("-"), [sym("load"), sym("i64"), sym("st"), 40], 1]],
                                    [
                                        sym("cur"),
                                        sym("i64"),
                                        [
                                            sym("loadx"),
                                            sym("i64"),
                                            [sym("i64->ptr"), [sym("load"), sym("i64"), sym("st"), 24]],
                                            sym("sl"),
                                            8,
                                            0
                                        ]
                                    ],
                                    [sym("tg"), sym("i64"), [sym("and"), sym("cur"), 7]]
                                ],
                                [sym("store"), sym("i64"), sym("st"), 40, sym("sl")],
                                [
                                    sym("if"),
                                    [sym("=="), sym("tg"), 1],
                                    [
                                        sym("let"),
                                        [[sym("vr"), sym("i64"), [sym("call"), "rt_wasm_nan_vis", sym("cur"), sym("st")]]],
                                        [sym("if"), [sym("<"), sym("vr"), 0], [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]],
                                        [
                                            sym("if"),
                                            [sym("=="), sym("vr"), 0],
                                            [
                                                sym("let"),
                                                [[sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]]]],
                                                [
                                                    sym("if"),
                                                    [
                                                        sym("or"),
                                                        [
                                                            sym("!="),
                                                            [sym("call"), "rt_wasm_nan_push", [sym("load"), sym("i64"), sym("pp"), 16], sym("st")],
                                                            0
                                                        ],
                                                        [
                                                            sym("!="),
                                                            [sym("call"), "rt_wasm_nan_push", [sym("load"), sym("i64"), sym("pp"), 8], sym("st")],
                                                            0
                                                        ]
                                                    ],
                                                    [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("=="), sym("tg"), 5],
                                        [
                                            sym("let*"),
                                            [
                                                [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("cur"), 5]]],
                                                [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 0]],
                                                [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]]
                                            ],
                                            [
                                                sym("if"),
                                                [sym("=="), sym("sub"), 216],
                                                [
                                                    sym("let"),
                                                    [[sym("fv"), sym("f64"), [sym("load"), sym("f64"), sym("op"), 8]]],
                                                    [
                                                        sym("if"),
                                                        [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                                                        [sym("progn"), [sym("set!"), sym("res"), 1], [sym("break")]]
                                                    ]
                                                ],
                                                [
                                                    sym("if"),
                                                    [sym("or"), [sym("=="), sym("sub"), 56], [sym("=="), sym("sub"), 88], [sym("=="), sym("sub"), 120]],
                                                    [
                                                        sym("let"),
                                                        [[sym("vr"), sym("i64"), [sym("call"), "rt_wasm_nan_vis", sym("cur"), sym("st")]]],
                                                        [sym("if"), [sym("<"), sym("vr"), 0], [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]],
                                                        [
                                                            sym("if"),
                                                            [sym("=="), sym("vr"), 0],
                                                            [
                                                                sym("let"),
                                                                [
                                                                    [
                                                                        sym("n"),
                                                                        sym("i64"),
                                                                        [
                                                                            sym("if"),
                                                                            [sym("=="), sym("sub"), 120],
                                                                            [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8], 16], 3],
                                                                            [sym("load"), sym("i64"), sym("op"), 8]
                                                                        ]
                                                                    ],
                                                                    [sym("k"), sym("i64"), 0]
                                                                ],
                                                                [
                                                                    sym("if"),
                                                                    [
                                                                        sym("and"),
                                                                        [sym("=="), sym("sub"), 120],
                                                                        [
                                                                            sym("!="),
                                                                            [sym("call"), "rt_wasm_nan_push", [sym("load"), sym("i64"), sym("op"), 8], sym("st")],
                                                                            0
                                                                        ]
                                                                    ],
                                                                    [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]
                                                                ],
                                                                [
                                                                    sym("while"),
                                                                    [sym("<"), sym("k"), sym("n")],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [
                                                                                sym("fv"),
                                                                                sym("f64"),
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("=="), sym("sub"), 88],
                                                                                    [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("op"), sym("k"), 4, 16]],
                                                                                    [sym("loadx"), sym("f64"), sym("op"), sym("k"), 8, 16]
                                                                                ]
                                                                            ]
                                                                        ],
                                                                        [
                                                                            sym("if"),
                                                                            [sym("not"), [sym("f-ord"), sym("fv"), sym("fv")]],
                                                                            [sym("progn"), [sym("set!"), sym("res"), 1], [sym("break")]]
                                                                        ]
                                                                    ],
                                                                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                                ],
                                                                [sym("if"), [sym("!="), sym("res"), 0], [sym("break")]]
                                                            ]
                                                        ]
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("=="), sym("sub"), 168],
                                                        [
                                                            sym("let"),
                                                            [[sym("rh"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 16]]],
                                                            [
                                                                sym("if"),
                                                                [sym("and"), [sym(">"), [sym("load"), sym("i64"), sym("op"), 8], 0], [sym("!="), sym("rh"), 7]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("!="), [sym("call"), "rt_wasm_nan_push", sym("rh"), sym("st")], 0],
                                                                    [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]
                                                                ]
                                                            ]
                                                        ],
                                                        [
                                                            sym("if"),
                                                            [sym("or"), [sym("=="), sym("sub"), 104], [sym("=="), sym("sub"), 232]],
                                                            [
                                                                sym("let"),
                                                                [[sym("vr"), sym("i64"), [sym("call"), "rt_wasm_nan_vis", sym("cur"), sym("st")]]],
                                                                [sym("if"), [sym("<"), sym("vr"), 0], [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]],
                                                                [
                                                                    sym("if"),
                                                                    [sym("=="), sym("vr"), 0],
                                                                    [
                                                                        sym("let"),
                                                                        [
                                                                            [
                                                                                sym("n"),
                                                                                sym("i64"),
                                                                                [
                                                                                    sym("if"),
                                                                                    [sym("=="), sym("sub"), 104],
                                                                                    [sym("load"), sym("i64"), sym("op"), 8],
                                                                                    [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8], 16], 3]
                                                                                ]
                                                                            ],
                                                                            [sym("k"), sym("i64"), 0]
                                                                        ],
                                                                        [
                                                                            sym("while"),
                                                                            [sym("<"), sym("k"), sym("n")],
                                                                            [
                                                                                sym("if"),
                                                                                [
                                                                                    sym("!="),
                                                                                    [sym("call"), "rt_wasm_nan_push", [sym("loadx"), sym("i64"), sym("op"), sym("k"), 8, 16], sym("st")],
                                                                                    0
                                                                                ],
                                                                                [sym("progn"), [sym("set!"), sym("res"), 4], [sym("break")]]
                                                                            ],
                                                                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                                                                        ],
                                                                        [sym("if"), [sym("!="), sym("res"), 0], [sym("break")]]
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
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), sym("st"), 8], 64],
                            [
                                sym("sys-void"),
                                sym("munmap"),
                                [sym("load"), sym("i64"), sym("st"), 0],
                                [sym("shl"), [sym("load"), sym("i64"), sym("st"), 8], 3]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("load"), sym("i64"), sym("st"), 32], 64],
                            [
                                sym("sys-void"),
                                sym("munmap"),
                                [sym("load"), sym("i64"), sym("st"), 24],
                                [sym("shl"), [sym("load"), sym("i64"), sym("st"), 32], 3]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("res"), 4],
                            [sym("progn"), [sym("call-void"), "rt_gc_oom"], [sym("ret"), 0]]
                        ],
                        [sym("ret"), sym("res")]
                    ]
                ]
            ],
            [
                sym("routine"),
                "rt_w1d_eq_self_fast",
                [[sym("w"), sym("i64")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [[sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]],
                    [sym("if"), [sym("and"), [sym("!="), sym("tg"), 1], [sym("!="), sym("tg"), 5]], [sym("ret"), 1]],
                    [sym("ret"), [sym("if"), [sym("=="), [sym("call"), "rt_w1d_has_nan", sym("w")], 0], 1, 0]]
                ]
            ]
        ]

# Subtype-pruned `rt_b_put` omitting unreachable typed-vector / map arms proven unconstructible in `caps`.
# local
def xa_be_wasm_diet_put_routine(caps, rt_set):
    a0 = (
        [
            [
                sym("if"),
                [sym("=="), sym("sub"), 248],
                [sym("tailcall"), "rt_b_u8_vec_set", sym("col"), sym("k"), sym("v")]
            ]
        ]
        if (al_truthy(caps.get("has-u8v")) and (not (rt_set.get("rt_b_u8_vec_set") is None)))
        else None
    )
    a1 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 184],
                [sym("tailcall"), "rt_b_i32_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            a0
        )
        if (al_truthy(caps.get("has-i32v")) and (not (rt_set.get("rt_b_i32_vec_set") is None)))
        else a0
    )
    a2 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 88],
                [sym("tailcall"), "rt_b_f32_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            a1
        )
        if (al_truthy(caps.get("has-f32v")) and (not (rt_set.get("rt_b_f32_vec_set") is None)))
        else a1
    )
    a3 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 56],
                [sym("tailcall"), "rt_b_f64_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            a2
        )
        if (al_truthy(caps.get("has-f64v")) and (not (rt_set.get("rt_b_f64_vec_set") is None)))
        else a2
    )
    a4 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 136],
                [sym("tailcall"), "rt_b_i64_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            a3
        )
        if (al_truthy(caps.get("has-i64v")) and (not (rt_set.get("rt_b_i64_vec_set") is None)))
        else a3
    )
    a5 = (
        cons(
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("=="), sym("sub"), 104],
                    [sym("=="), sym("sub"), 120],
                    [sym("=="), sym("sub"), 152]
                ],
                [sym("tailcall"), "rt_b_vec_set", sym("col"), sym("k"), sym("v")]
            ],
            a4
        )
        if ((al_truthy(caps.get("has-vec")) or
                al_truthy(caps.get("has-f64s")) or
                al_truthy(caps.get("has-i64s"))) and
            (not (rt_set.get("rt_b_vec_set") is None)))
        else a4
    )
    a6 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 168],
                [sym("tailcall"), "rt_w1d_map_put_unchecked", sym("col"), sym("k"), sym("v")]
            ],
            a5
        )
        if (al_truthy(caps.get("has-map")) and (not (rt_set.get("rt_w1d_map_put_unchecked") is None)))
        else a5
    )
    return [
        sym("routine"),
        "rt_b_put",
        [[sym("col"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
                [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
            ],
            (
                [sym("set!"), sym("tg"), sym("tg")]
                if (a6 is None)
                else [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    cons(
                        sym("let"),
                        cons(
                            [
                                [
                                    sym("sub"),
                                    sym("i64"),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                                ]
                            ],
                            a6
                        )
                    )
                ]
            ),
            [sym("tailcall"), "rt_w1d_err_expects_val", [sym("data"), "rt_d_ef_put"], sym("w")]
        ]
    ]

# Subtype-pruned `rt_b_at` omitting unreachable typed-vector / slice / raw-struct arms proven unconstructible in `caps`.
# local
def xa_be_wasm_diet_at_routine(caps, rt_set):
    a0 = (
        [
            [
                sym("if"),
                [sym("=="), sym("sub"), 248],
                [sym("tailcall"), "rt_b_u8_vec_ref", sym("col"), sym("idx")]
            ]
        ]
        if (al_truthy(caps.get("has-u8v")) and (not (rt_set.get("rt_b_u8_vec_ref") is None)))
        else None
    )
    a1 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 184],
                [sym("tailcall"), "rt_b_i32_vec_ref", sym("col"), sym("idx")]
            ],
            a0
        )
        if (al_truthy(caps.get("has-i32v")) and (not (rt_set.get("rt_b_i32_vec_ref") is None)))
        else a0
    )
    a2 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 88],
                [sym("tailcall"), "rt_b_f32_vec_ref", sym("col"), sym("idx")]
            ],
            a1
        )
        if (al_truthy(caps.get("has-f32v")) and (not (rt_set.get("rt_b_f32_vec_ref") is None)))
        else a1
    )
    a3 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 56],
                [sym("tailcall"), "rt_b_f64_vec_ref", sym("col"), sym("idx")]
            ],
            a2
        )
        if (al_truthy(caps.get("has-f64v")) and (not (rt_set.get("rt_b_f64_vec_ref") is None)))
        else a2
    )
    a4 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 136],
                [sym("tailcall"), "rt_b_i64_vec_ref", sym("col"), sym("idx")]
            ],
            a3
        )
        if (al_truthy(caps.get("has-i64v")) and (not (rt_set.get("rt_b_i64_vec_ref") is None)))
        else a3
    )
    a5 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 200],
                [sym("tailcall"), "rt_b_slice_ref", sym("col"), sym("idx")]
            ],
            a4
        )
        if (al_truthy(caps.get("has-slice")) and (not (rt_set.get("rt_b_slice_ref") is None)))
        else a4
    )
    a6 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 152],
                [sym("tailcall"), "rt_w1d_raws_at", sym("col"), sym("idx"), 1]
            ],
            a5
        )
        if (al_truthy(caps.get("has-i64s")) and (not (rt_set.get("rt_w1d_raws_at") is None)))
        else a5
    )
    a7 = (
        cons(
            [
                sym("if"),
                [sym("=="), sym("sub"), 120],
                [sym("tailcall"), "rt_w1d_raws_at", sym("col"), sym("idx"), 0]
            ],
            a6
        )
        if (al_truthy(caps.get("has-f64s")) and (not (rt_set.get("rt_w1d_raws_at") is None)))
        else a6
    )
    a8 = (
        cons(
            [sym("if"), [sym("=="), sym("sub"), 104], [sym("tailcall"), "rt_b_vec_ref", sym("col"), sym("idx")]],
            a7
        )
        if (al_truthy(caps.get("has-vec")) and (not (rt_set.get("rt_b_vec_ref") is None)))
        else a7
    )
    return [
        sym("routine"),
        "rt_b_at",
        [[sym("col"), sym("val")], [sym("idx"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("w"), sym("i64"), [sym("val->i64"), sym("col")]],
                [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
            ],
            [
                sym("if"),
                [sym("=="), sym("tg"), 2],
                [sym("tailcall"), "rt_b_char_code_at", sym("col"), sym("idx")]
            ],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("tg"), 1], [sym("=="), sym("w"), 7]],
                [sym("tailcall"), "rt_b_nth", sym("idx"), sym("col")]
            ],
            (
                [sym("set!"), sym("tg"), sym("tg")]
                if (a8 is None)
                else [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    cons(
                        sym("let"),
                        cons(
                            [
                                [
                                    sym("sub"),
                                    sym("i64"),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                                ]
                            ],
                            a8
                        )
                    )
                ]
            ),
            [sym("tailcall"), "rt_w1d_err_expects_val", [sym("data"), "rt_d_ef_at"], sym("w")]
        ]
    ]

# Subtype-pruned `rt_b_str` omitting `rt_b_f64_to_str` and `rt_b_slice_to_string` when unconstructible.
# local
def xa_be_wasm_diet_str_routine(caps, rt_set):
    a0 = (
        [[sym("if"), [sym("=="), sym("sub"), 216], [sym("tailcall"), "rt_b_f64_to_str", sym("x")]]]
        if (al_truthy(caps.get("has-f64")) and (not (rt_set.get("rt_b_f64_to_str") is None)))
        else None
    )
    a1 = (
        cons(
            [sym("if"), [sym("=="), sym("sub"), 200], [sym("tailcall"), "rt_b_slice_to_string", sym("x")]],
            a0
        )
        if (al_truthy(caps.get("has-slice")) and (not (rt_set.get("rt_b_slice_to_string") is None)))
        else a0
    )
    return [
        sym("routine"),
        "rt_b_str",
        [[sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("let*"),
            [
                [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
            ],
            [sym("if"), [sym("=="), sym("tg"), 2], [sym("ret"), sym("x")]],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("tg"), 6]],
                [sym("tailcall"), "rt_b_number_to_string", sym("x")]
            ],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("tg"), 3], [sym("=="), sym("w"), 7]],
                [sym("tailcall"), "rt_b_symbol_to_string", sym("x")]
            ],
            (
                [sym("set!"), sym("tg"), sym("tg")]
                if (a1 is None)
                else [
                    sym("if"),
                    [sym("=="), sym("tg"), 5],
                    cons(
                        sym("let"),
                        cons(
                            [
                                [
                                    sym("sub"),
                                    sym("i64"),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248]
                                ]
                            ],
                            a1
                        )
                    )
                ]
            ),
            [sym("tailcall"), "rt_b_format_sexp", sym("x")]
        ]
    ]

# Subtype-pruned `rt_w1d_fmt_inner` omitting unreachable float, symbol, slice, typed-vec, map, pid, and vec arms.
# local
def xa_be_wasm_diet_fmt_inner_routine(caps, rt_set):
    noop = [sym("set!"), sym("sub"), sym("sub")]
    f64_arm = (
        [
            sym("if"),
            [sym("=="), sym("sub"), 216],
            [sym("ret"), [sym("call-rt"), "rt_b_f64_to_str", sym("x")]]
        ]
        if (al_truthy(caps.get("has-f64")) and (not (rt_set.get("rt_b_f64_to_str") is None)))
        else noop
    )
    sym_arm = (
        [sym("if"), [sym("=="), sym("tg"), 3], [sym("tailcall"), "rt_w1d_fmt_sym", sym("x")]]
        if al_truthy(caps.get("uses-syms"))
        else [sym("set!"), sym("tg"), sym("tg")]
    )
    slc_arm = (
        [sym("if"), [sym("=="), sym("sub"), 200], [sym("tailcall"), "rt_w1d_quote_bytes", sym("x"), 1]]
        if al_truthy(caps.get("has-slice"))
        else noop
    )
    map_arm = (
        [
            sym("if"),
            [sym("=="), sym("sub"), 168],
            [
                sym("tailcall"),
                "rt_w1d_fmt_tag_len",
                [sym("data"), "rt_d_fmt_map_pfx"],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]
            ]
        ]
        if al_truthy(caps.get("has-map"))
        else noop
    )
    i64v_arm = (
        [
            sym("if"),
            [sym("=="), sym("sub"), 136],
            [
                sym("tailcall"),
                "rt_w1d_fmt_tag_len",
                [sym("data"), "rt_d_fmt_i64v_pfx"],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]
            ]
        ]
        if al_truthy(caps.get("has-i64v"))
        else noop
    )
    f64v_arm = (
        [
            sym("if"),
            [sym("=="), sym("sub"), 56],
            [
                sym("tailcall"),
                "rt_w1d_fmt_tag_len",
                [sym("data"), "rt_d_fmt_f64v_pfx"],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]
            ]
        ]
        if al_truthy(caps.get("has-f64v"))
        else noop
    )
    f32v_arm = (
        [
            sym("if"),
            [sym("=="), sym("sub"), 88],
            [
                sym("tailcall"),
                "rt_w1d_fmt_tag_len",
                [sym("data"), "rt_d_fmt_f32v_pfx"],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]
            ]
        ]
        if al_truthy(caps.get("has-f32v"))
        else noop
    )
    i32v_arm = (
        [
            sym("if"),
            [sym("=="), sym("sub"), 184],
            [
                sym("tailcall"),
                "rt_w1d_fmt_tag_len",
                [sym("data"), "rt_d_fmt_i32v_pfx"],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]
            ]
        ]
        if al_truthy(caps.get("has-i32v"))
        else noop
    )
    u8v_arm = (
        [
            sym("if"),
            [sym("=="), sym("sub"), 248],
            [
                sym("tailcall"),
                "rt_w1d_fmt_tag_len",
                [sym("data"), "rt_d_fmt_u8v_pfx"],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]
            ]
        ]
        if al_truthy(caps.get("has-u8v"))
        else noop
    )
    pid_arm = (
        [
            sym("if"),
            [sym("=="), sym("sub"), 72],
            [
                sym("let*"),
                [
                    [sym("pv"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]],
                    [sym("ns"), sym("val"), [sym("call"), "rt_w1d_u64_to_str", [sym("shr"), sym("pv"), 32]]],
                    [sym("ls"), sym("val"), [sym("call"), "rt_w1d_u64_to_str", [sym("and"), sym("pv"), 4294967295]]],
                    [
                        sym("s1"),
                        sym("val"),
                        [sym("call"), "rt_str_append2", [sym("data"), "rt_d_fmt_pid_pfx"], sym("ns")]
                    ],
                    [sym("s2"), sym("val"), [sym("call"), "rt_str_append2", sym("s1"), [sym("data"), "rt_d_fmt_dotch"]]],
                    [sym("s3"), sym("val"), [sym("call"), "rt_str_append2", sym("s2"), sym("ls")]]
                ],
                [sym("tailcall"), "rt_str_append2", sym("s3"), [sym("data"), "rt_d_fmt_gt"]]
            ]
        ]
        if al_truthy(caps.get("has-pid"))
        else noop
    )
    eb_arm = (
        [
            sym("if"),
            [sym("=="), sym("sub"), 64],
            [
                sym("tailcall"),
                "rt_w1d_fmt_tag_len",
                [sym("data"), "rt_d_fmt_eb_pfx"],
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 24]
            ]
        ]
        if al_truthy(caps.get("has-ext-bytes"))
        else noop
    )
    vec_arm = (
        [
            sym("if"),
            [sym("=="), sym("sub"), 104],
            [
                sym("let"),
                [
                    [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 8]],
                    [sym("rchunks"), sym("val"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_vec_open"], [None]]],
                    [sym("tot"), sym("i64"), 2],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                        sym("if"),
                        [sym(">"), sym("i"), 0],
                        [
                            sym("progn"),
                            [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_sp"], sym("rchunks")]],
                            [sym("set!"), sym("tot"), [sym("+"), sym("tot"), 1]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("el"),
                                sym("val"),
                                [
                                    sym("loadx"),
                                    sym("val"),
                                    [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("x")], 5]],
                                    sym("i"),
                                    8,
                                    16
                                ]
                            ],
                            [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("el")]]
                        ],
                        [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", sym("es"), sym("rchunks")]],
                        [
                            sym("set!"),
                            sym("tot"),
                            [
                                sym("+"),
                                sym("tot"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("es")], 2]], 8]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [
                    sym("set!"),
                    sym("rchunks"),
                    [sym("call"), "rt_b_cons", [sym("data"), "rt_d_rparen"], sym("rchunks")]
                ],
                [sym("tailcall"), "rt_w1d_join_rev_chunks", sym("rchunks"), [sym("+"), sym("tot"), 1]]
            ]
        ]
        if al_truthy(caps.get("has-vec"))
        else noop
    )
    raws_arm = (
        [
            sym("if"),
            [sym("or"), [sym("=="), sym("sub"), 120], [sym("=="), sym("sub"), 152]],
            [
                sym("let"),
                [
                    [sym("n"), sym("i64"), [sym("shr"), [sym("-"), [sym("shr"), sym("hdr"), 8], 8], 3]],
                    [sym("rchunks"), sym("val"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_vec_open"], [None]]],
                    [sym("tot"), sym("i64"), 2],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("n")],
                    [
                        sym("if"),
                        [sym(">"), sym("i"), 0],
                        [
                            sym("progn"),
                            [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", [sym("data"), "rt_d_sp"], sym("rchunks")]],
                            [sym("set!"), sym("tot"), [sym("+"), sym("tot"), 1]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("oc"), sym("i64"), [sym("-"), [sym("val->i64"), sym("x")], 5]],
                            [
                                sym("el"),
                                sym("val"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("i"), 0],
                                    [sym("load"), sym("val"), [sym("i64->ptr"), sym("oc")], 8],
                                    (
                                        [
                                            sym("if"),
                                            [sym("=="), sym("sub"), 120],
                                            [
                                                sym("call"),
                                                "rt_f64_box",
                                                [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8, 8]
                                            ],
                                            [
                                                sym("call"),
                                                "rt_w1d_i64_to_val",
                                                [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8, 8]
                                            ]
                                        ]
                                        if (al_truthy(caps.get("has-f64s")) and (not (rt_set.get("rt_f64_box") is None)))
                                        else [
                                            sym("call"),
                                            "rt_w1d_i64_to_val",
                                            [sym("loadx"), sym("i64"), [sym("i64->ptr"), sym("oc")], sym("i"), 8, 8]
                                        ]
                                    )
                                ]
                            ],
                            [sym("es"), sym("val"), [sym("call"), "rt_b_format_sexp", sym("el")]]
                        ],
                        [sym("set!"), sym("rchunks"), [sym("call"), "rt_b_cons", sym("es"), sym("rchunks")]],
                        [
                            sym("set!"),
                            sym("tot"),
                            [
                                sym("+"),
                                sym("tot"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("es")], 2]], 8]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [
                    sym("set!"),
                    sym("rchunks"),
                    [sym("call"), "rt_b_cons", [sym("data"), "rt_d_rparen"], sym("rchunks")]
                ],
                [sym("tailcall"), "rt_w1d_join_rev_chunks", sym("rchunks"), [sym("+"), sym("tot"), 1]]
            ]
        ]
        if ((al_truthy(caps.get("has-f64s")) or al_truthy(caps.get("has-i64s"))) and
            (not (rt_set.get("rt_w1d_i64_to_val") is None)))
        else noop
    )
    return [
        sym("routine"),
        "rt_w1d_fmt_inner",
        [[sym("x"), sym("val")]],
        sym("->"),
        [sym("val")],
        [
            sym("let*"),
            [
                [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
                [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7]]
            ],
            [sym("if"), [sym("=="), sym("w"), 7], [sym("ret"), [sym("data"), "rt_d_nil"]]],
            [
                sym("if"),
                [sym("=="), sym("w"), [sym("val->i64"), [sym("true")]]],
                [sym("ret"), [sym("data"), "rt_d_t"]]
            ],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("tg"), 6]],
                [sym("tailcall"), "rt_b_number_to_string", sym("x")]
            ],
            [sym("if"), [sym("=="), sym("tg"), 2], [sym("tailcall"), "rt_w1d_quote_bytes", sym("x"), 0]],
            sym_arm,
            [sym("if"), [sym("=="), sym("tg"), 4], [sym("ret"), [sym("data"), "rt_d_clo_str"]]],
            [sym("if"), [sym("=="), sym("tg"), 1], [sym("tailcall"), "rt_w1d_fmt_list", sym("x")]],
            [
                sym("if"),
                [sym("=="), sym("tg"), 5],
                [
                    sym("let*"),
                    [
                        [sym("op_i"), sym("i64"), [sym("-"), sym("w"), 5]],
                        [sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("op_i")], 0]],
                        [sym("sub"), sym("i64"), [sym("and"), sym("hdr"), 248]]
                    ],
                    f64_arm,
                    slc_arm,
                    map_arm,
                    i64v_arm,
                    f64v_arm,
                    f32v_arm,
                    i32v_arm,
                    u8v_arm,
                    [sym("if"), [sym("=="), sym("sub"), 176], [sym("ret"), [sym("data"), "rt_d_fmt_fut"]]],
                    eb_arm,
                    pid_arm,
                    vec_arm,
                    raws_arm
                ]
            ],
            [sym("ret"), [sym("data"), "rt_d_obj_str"]]
        ]
    ]

# Build one zero-float stub routine `(a val) (b val) -> val` raising `rt_err_not_num`.
# local
def xa_be_wasm_diet_no_f64_one(nm):
    return [
        sym("routine"),
        nm,
        [[sym("a"), sym("val")], [sym("b"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [sym("call-void"), "rt_err_not_num"],
        [sym("ret"), [None]]
    ]

# Zero-float stubs for `rt_b_f64_{add,sub,mul,div}` when `has-f64` is provably false.
# local
def xa_be_wasm_diet_no_f64_arith(rt_set):
    r0 = (
        [xa_be_wasm_diet_no_f64_one("rt_b_f64_div")]
        if (not (rt_set.get("rt_b_f64_div") is None))
        else None
    )
    r1 = (
        cons(xa_be_wasm_diet_no_f64_one("rt_b_f64_mul"), r0)
        if (not (rt_set.get("rt_b_f64_mul") is None))
        else r0
    )
    r2 = (
        cons(xa_be_wasm_diet_no_f64_one("rt_b_f64_sub"), r1)
        if (not (rt_set.get("rt_b_f64_sub") is None))
        else r1
    )
    if (not (rt_set.get("rt_b_f64_add") is None)):
        return cons(xa_be_wasm_diet_no_f64_one("rt_b_f64_add"), r2)
    else:
        return r2

# Compact HAMT map entrypoints delegating to the generic `rt_w1d_map_put_slow` / `rt_w1d_map_find_slow` routines,
# dropping ~16 KiB of duplicated 2-level unrolled native-x64 HAMT specializations while keeping exact semantics.
# local
def xa_be_wasm_diet_hamt_routines(rt_set):
    has_err = al_bool((not (rt_set.get("rt_w1d_err_not_map_val") is None)))
    p0 = (
        [
            [
                sym("routine"),
                "rt_w1d_map_put_unchecked",
                [[sym("m"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [sym("tailcall"), "rt_w1d_map_put_slow", sym("m"), sym("k"), sym("v")]
            ],
            [
                sym("routine"),
                "rt_b_map_put",
                [[sym("m"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("w"), 7], 5],
                            [
                                sym("!="),
                                [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                                168
                            ]
                        ],
                        [sym("tailcall"), "rt_w1d_err_not_map_val"]
                    ],
                    [sym("tailcall"), "rt_w1d_map_put_slow", sym("m"), sym("k"), sym("v")]
                ]
            ],
            [
                sym("routine"),
                "rt_fbip_map_put",
                [[sym("m"), sym("val")], [sym("k"), sym("val")], [sym("v"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [sym("tailcall"), "rt_b_map_put", sym("m"), sym("k"), sym("v")]
            ]
        ]
        if (al_truthy(has_err) and (not (rt_set.get("rt_w1d_map_put_slow") is None)))
        else None
    )
    g0 = (
        [
            [
                sym("routine"),
                "rt_b_map_get_raw",
                [[sym("m"), sym("val")], [sym("k"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [
                        [
                            sym("r"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("m")]], 11]
                        ]
                    ],
                    [sym("if"), [sym("=="), [sym("val->i64"), sym("r")], 7], [sym("ret"), [None]]],
                    [sym("tailcall"), "rt_w1d_map_find_slow", sym("r"), sym("k"), 1]
                ]
            ],
            [
                sym("routine"),
                "rt_b_map_has_raw",
                [[sym("m"), sym("val")], [sym("k"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [
                        [
                            sym("r"),
                            sym("val"),
                            [sym("load"), sym("val"), [sym("i64->ptr"), [sym("val->i64"), sym("m")]], 11]
                        ]
                    ],
                    [sym("if"), [sym("=="), [sym("val->i64"), sym("r")], 7], [sym("ret"), [None]]],
                    [sym("tailcall"), "rt_w1d_map_find_slow", sym("r"), sym("k"), 2]
                ]
            ],
            [
                sym("routine"),
                "rt_b_map_get",
                [[sym("m"), sym("val")], [sym("k"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("w"), 7], 5],
                            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 168]
                        ],
                        [sym("tailcall"), "rt_w1d_err_not_map_val"]
                    ],
                    [sym("tailcall"), "rt_b_map_get_raw", sym("m"), sym("k")]
                ]
            ],
            [
                sym("routine"),
                "rt_b_map_has",
                [[sym("m"), sym("val")], [sym("k"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("let"),
                    [[sym("w"), sym("i64"), [sym("val->i64"), sym("m")]]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("w"), 7], 5],
                            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 168]
                        ],
                        [sym("tailcall"), "rt_w1d_err_not_map_val"]
                    ],
                    [sym("tailcall"), "rt_b_map_has_raw", sym("m"), sym("k")]
                ]
            ]
        ]
        if (al_truthy(has_err) and (not (rt_set.get("rt_w1d_map_find_slow") is None)))
        else None
    )
    return xa_append_fast(p0, g0)

# Subtype-pruned `rt_w1d_key_cmp_atom` omitting unconstructible vector/slice/float/symbol arms and avoiding `rt_b_str`
# on rank-10 atoms when `has-pid` is false (`#<fn>` < `#<future>` < `#<obj>` matches `rt_b_str` order exactly).
# All arm templates live in one quoted list (>= 128 cells) so they pack into the lazy static quote DAG (zero init-prefix cost).
# local
def xa_be_wasm_diet_key_cmp_atom_routine(caps):
    tpl = [
        [sym("set!"), sym("ra"), sym("ra")],
        [
            sym("if"),
            [sym("=="), sym("ra"), 1],
            [
                sym("tailcall"),
                "rt_w1d_cmp_f64",
                [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5]], 8],
                [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5]], 8]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("ra"), 3],
            [
                sym("let"),
                [
                    [sym("sa"), sym("val"), [sym("call"), "rt_b_symbol_to_string", sym("a")]],
                    [sym("sb"), sym("val"), [sym("call"), "rt_b_symbol_to_string", sym("b")]]
                ],
                [sym("tailcall"), "rt_w1d_cmp_str", sym("sa"), sym("sb")]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("ra"), 8],
            [
                sym("let*"),
                [
                    [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5]]],
                    [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5]]],
                    [sym("sa"), sym("val"), [sym("load"), sym("val"), sym("oa"), 8]],
                    [sym("sb"), sym("val"), [sym("load"), sym("val"), sym("ob"), 8]]
                ],
                [
                    sym("tailcall"),
                    "rt_w1d_cmp_bytes",
                    [
                        sym("+"),
                        [sym("-"), [sym("val->i64"), sym("sa")], 2],
                        [sym("+"), 16, [sym("load"), sym("i64"), sym("oa"), 16]]
                    ],
                    [sym("load"), sym("i64"), sym("oa"), 24],
                    [
                        sym("+"),
                        [sym("-"), [sym("val->i64"), sym("sb")], 2],
                        [sym("+"), 16, [sym("load"), sym("i64"), sym("ob"), 16]]
                    ],
                    [sym("load"), sym("i64"), sym("ob"), 24]
                ]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("ra"), 9],
            [
                sym("let*"),
                [
                    [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5]]],
                    [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5]]],
                    [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8]],
                    [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 8]]
                ],
                [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1]],
                [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1]],
                [
                    sym("let"),
                    [[sym("i"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("la")],
                        [
                            sym("let"),
                            [
                                [sym("va"), sym("i64"), [sym("loadx"), sym("i64"), sym("oa"), sym("i"), 8, 16]],
                                [sym("vb"), sym("i64"), [sym("loadx"), sym("i64"), sym("ob"), sym("i"), 8, 16]]
                            ],
                            [sym("if"), [sym("<"), sym("va"), sym("vb")], [sym("ret"), -1]],
                            [sym("if"), [sym(">"), sym("va"), sym("vb")], [sym("ret"), 1]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("ra"), 11],
            [
                sym("let*"),
                [
                    [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5]]],
                    [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5]]],
                    [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8]],
                    [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 8]]
                ],
                [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1]],
                [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1]],
                [
                    sym("let"),
                    [[sym("i"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("la")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("cf"),
                                    sym("i64"),
                                    [
                                        sym("call"),
                                        "rt_w1d_cmp_f64",
                                        [sym("loadx"), sym("f64"), sym("oa"), sym("i"), 8, 16],
                                        [sym("loadx"), sym("f64"), sym("ob"), sym("i"), 8, 16]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("!="), sym("cf"), 0], [sym("ret"), sym("cf")]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("ra"), 12],
            [
                sym("let*"),
                [
                    [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5]]],
                    [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5]]],
                    [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8]],
                    [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 8]]
                ],
                [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1]],
                [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1]],
                [
                    sym("let"),
                    [[sym("i"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("la")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("cf"),
                                    sym("i64"),
                                    [
                                        sym("call"),
                                        "rt_w1d_cmp_f64",
                                        [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("oa"), sym("i"), 4, 16]],
                                        [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("ob"), sym("i"), 4, 16]]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("!="), sym("cf"), 0], [sym("ret"), sym("cf")]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("ra"), 13],
            [
                sym("let*"),
                [
                    [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5]]],
                    [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5]]],
                    [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8]],
                    [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 8]]
                ],
                [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1]],
                [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1]],
                [
                    sym("let"),
                    [[sym("i"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("la")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("va"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("oa"), sym("i"), 4, 16]]
                                ],
                                [
                                    sym("vb"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("ob"), sym("i"), 4, 16]]
                                ]
                            ],
                            [sym("if"), [sym("<"), sym("va"), sym("vb")], [sym("ret"), -1]],
                            [sym("if"), [sym(">"), sym("va"), sym("vb")], [sym("ret"), 1]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("if"),
            [sym("=="), sym("ra"), 14],
            [
                sym("let*"),
                [
                    [sym("oa"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("a")], 5]]],
                    [sym("ob"), sym("ptr"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("b")], 5]]],
                    [sym("la"), sym("i64"), [sym("load"), sym("i64"), sym("oa"), 8]],
                    [sym("lb"), sym("i64"), [sym("load"), sym("i64"), sym("ob"), 8]]
                ],
                [sym("if"), [sym("<"), sym("la"), sym("lb")], [sym("ret"), -1]],
                [sym("if"), [sym(">"), sym("la"), sym("lb")], [sym("ret"), 1]],
                [
                    sym("let"),
                    [[sym("i"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("la")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("va"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("loadx"), sym("i8"), sym("oa"), sym("i"), 1, 16]]
                                ],
                                [
                                    sym("vb"),
                                    sym("i64"),
                                    [sym("zext"), sym("i64"), [sym("loadx"), sym("i8"), sym("ob"), sym("i"), 1, 16]]
                                ]
                            ],
                            [sym("if"), [sym("<"), sym("va"), sym("vb")], [sym("ret"), -1]],
                            [sym("if"), [sym(">"), sym("va"), sym("vb")], [sym("ret"), 1]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("let*"),
            [
                [sym("sa"), sym("val"), [sym("call"), "rt_b_str", sym("a")]],
                [sym("sb"), sym("val"), [sym("call"), "rt_b_str", sym("b")]]
            ],
            [sym("tailcall"), "rt_w1d_cmp_str", sym("sa"), sym("sb")]
        ],
        [
            sym("let*"),
            [
                [sym("wa"), sym("i64"), [sym("val->i64"), sym("a")]],
                [sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]],
                [sym("ta"), sym("i64"), [sym("and"), sym("wa"), 7]],
                [sym("tb"), sym("i64"), [sym("and"), sym("wb"), 7]],
                [
                    sym("ka"),
                    sym("i64"),
                    [
                        sym("if"),
                        [sym("=="), sym("ta"), 4],
                        0,
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), sym("ta"), 5],
                                [
                                    sym("=="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wa"), 5]], 0], 248],
                                    176
                                ]
                            ],
                            1,
                            2
                        ]
                    ]
                ],
                [
                    sym("kb"),
                    sym("i64"),
                    [
                        sym("if"),
                        [sym("=="), sym("tb"), 4],
                        0,
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), sym("tb"), 5],
                                [
                                    sym("=="),
                                    [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wb"), 5]], 0], 248],
                                    176
                                ]
                            ],
                            1,
                            2
                        ]
                    ]
                ]
            ],
            [
                sym("ret"),
                [
                    sym("if"),
                    [sym("<"), sym("ka"), sym("kb")],
                    -1,
                    [sym("if"), [sym(">"), sym("ka"), sym("kb")], 1, 0]
                ]
            ]
        ],
        [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("ra"), sym("i64")]],
        [sym("i64")],
        [sym("if"), [sym("=="), sym("ra"), 0], [sym("tailcall"), "rt_w1d_cmp_num", sym("a"), sym("b")]],
        [sym("if"), [sym("=="), sym("ra"), 2], [sym("tailcall"), "rt_w1d_cmp_str", sym("a"), sym("b")]],
        [sym("if"), [sym("=="), sym("ra"), 4], [sym("ret"), 0]]
    ]
    noop = nth(0, tpl)
    return [
        sym("routine"),
        "rt_w1d_key_cmp_atom",
        nth(11, tpl),
        sym("->"),
        nth(12, tpl),
        nth(13, tpl),
        (nth(1, tpl) if al_truthy(caps.get("has-f64")) else noop),
        nth(14, tpl),
        (nth(2, tpl) if al_truthy(caps.get("uses-syms")) else noop),
        nth(15, tpl),
        (nth(3, tpl) if al_truthy(caps.get("has-slice")) else noop),
        (nth(4, tpl) if al_truthy(caps.get("has-i64v")) else noop),
        (nth(5, tpl) if al_truthy(caps.get("has-f64v")) else noop),
        (nth(6, tpl) if al_truthy(caps.get("has-f32v")) else noop),
        (nth(7, tpl) if al_truthy(caps.get("has-i32v")) else noop),
        (nth(8, tpl) if al_truthy(caps.get("has-u8v")) else noop),
        (nth(9, tpl) if al_truthy(caps.get("has-pid")) else nth(10, tpl))
    ]

# Compact Wasm32 f32 dot/sum kernels without software FMA or dead AVX2 tiled branches.
# Exact IEEE-754 parity: f32->f64(a)*f32->f64(b) has at most 48 significand bits (exact in f64), so fadd(fmul) == fma.
# local
def xa_be_wasm_diet_f32_dot_routines():
    return [
        [
            sym("routine"),
            "rt_w1d_f32_red_chunk",
            [
                [sym("a"), sym("val")],
                [sym("b"), sym("val")],
                [sym("start"), sym("i64")],
                [sym("m"), sym("i64")],
                [sym("has_avx"), sym("i64")],
                [sym("dot"), sym("i64")]
            ],
            sym("->"),
            [sym("f64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [
                        sym("pa"),
                        sym("ptr"),
                        [
                            sym("i64->ptr"),
                            [
                                sym("+"),
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("a")], 5], 16],
                                [sym("shl"), sym("start"), 2]
                            ]
                        ]
                    ],
                    [
                        sym("pb"),
                        sym("ptr"),
                        [
                            sym("i64->ptr"),
                            [
                                sym("+"),
                                [sym("+"), [sym("-"), [sym("val->i64"), sym("b")], 5], 16],
                                [sym("shl"), sym("start"), 2]
                            ]
                        ]
                    ],
                    [sym("k"), sym("i64"), 0],
                    [sym("acc"), sym("f64"), [sym("f"), 0.0]]
                ],
                [
                    sym("if"),
                    [sym("!="), sym("dot"), 0],
                    [
                        sym("while"),
                        [sym("<"), sym("k"), sym("m")],
                        [
                            sym("set!"),
                            sym("acc"),
                            [
                                sym("fadd"),
                                sym("acc"),
                                [
                                    sym("fmul"),
                                    [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0]],
                                    [sym("f32->f64"), [sym("load"), sym("f32"), sym("pb"), 0]]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 4]],
                        [sym("set!"), sym("pb"), [sym("ptr+"), sym("pb"), 4]],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("k"), sym("m")],
                        [
                            sym("set!"),
                            sym("acc"),
                            [sym("fadd"), sym("acc"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0]]]
                        ],
                        [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 4]],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                    ]
                ],
                [sym("ret"), sym("acc")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_f32_dot32_sc",
            [[sym("qp"), sym("i64")], [sym("rp"), sym("i64")], [sym("dim"), sym("i64")]],
            sym("->"),
            [sym("f64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [
                    [sym("acc"), sym("ptr"), [sym("alloca"), 128]],
                    [sym("pq"), sym("ptr"), [sym("i64->ptr"), sym("qp")]],
                    [sym("pr"), sym("ptr"), [sym("i64->ptr"), sym("rp")]],
                    [sym("lim16"), sym("i64"), [sym("and"), sym("dim"), -16]],
                    [sym("j"), sym("i64"), 0],
                    [sym("k"), sym("i64"), 0],
                    [sym("d"), sym("f64"), [sym("f"), 0.0]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("j"), 16],
                    [sym("storex"), sym("f64"), sym("acc"), sym("j"), 8, 0, [sym("f"), 0.0]],
                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("k"), sym("lim16")],
                    [sym("set!"), sym("j"), 0],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), 16],
                        [
                            sym("storex"),
                            sym("f64"),
                            sym("acc"),
                            sym("j"),
                            8,
                            0,
                            [
                                sym("f32->f64"),
                                [
                                    sym("f64->f32"),
                                    [
                                        sym("fadd"),
                                        [
                                            sym("fmul"),
                                            [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pq"), sym("j"), 4, 0]],
                                            [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pr"), sym("j"), 4, 0]]
                                        ],
                                        [sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8, 0]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                    ],
                    [sym("set!"), sym("pq"), [sym("ptr+"), sym("pq"), 64]],
                    [sym("set!"), sym("pr"), [sym("ptr+"), sym("pr"), 64]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 16]]
                ],
                [
                    sym("if"),
                    [sym("<="), [sym("+"), sym("k"), 8], sym("dim")],
                    [
                        sym("progn"),
                        [sym("set!"), sym("j"), 0],
                        [
                            sym("while"),
                            [sym("<"), sym("j"), 8],
                            [
                                sym("storex"),
                                sym("f64"),
                                sym("acc"),
                                sym("j"),
                                8,
                                0,
                                [
                                    sym("f32->f64"),
                                    [
                                        sym("f64->f32"),
                                        [
                                            sym("fadd"),
                                            [
                                                sym("fmul"),
                                                [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pq"), sym("j"), 4, 0]],
                                                [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pr"), sym("j"), 4, 0]]
                                            ],
                                            [sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8, 0]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                        ],
                        [sym("set!"), sym("pq"), [sym("ptr+"), sym("pq"), 32]],
                        [sym("set!"), sym("pr"), [sym("ptr+"), sym("pr"), 32]],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                    ]
                ],
                [sym("set!"), sym("j"), 0],
                [
                    sym("while"),
                    [sym("<"), sym("j"), 8],
                    [
                        sym("storex"),
                        sym("f64"),
                        sym("acc"),
                        sym("j"),
                        8,
                        0,
                        [
                            sym("f32->f64"),
                            [
                                sym("f64->f32"),
                                [
                                    sym("fadd"),
                                    [sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8, 0],
                                    [sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8, 64]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                ],
                [
                    sym("set!"),
                    sym("d"),
                    [
                        sym("fadd"),
                        [
                            sym("fadd"),
                            [sym("fadd"), [sym("load"), sym("f64"), sym("acc"), 0], [sym("load"), sym("f64"), sym("acc"), 32]],
                            [sym("fadd"), [sym("load"), sym("f64"), sym("acc"), 16], [sym("load"), sym("f64"), sym("acc"), 48]]
                        ],
                        [
                            sym("fadd"),
                            [sym("fadd"), [sym("load"), sym("f64"), sym("acc"), 8], [sym("load"), sym("f64"), sym("acc"), 40]],
                            [sym("fadd"), [sym("load"), sym("f64"), sym("acc"), 24], [sym("load"), sym("f64"), sym("acc"), 56]]
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("k"), sym("dim")],
                    [
                        sym("set!"),
                        sym("d"),
                        [
                            sym("fadd"),
                            sym("d"),
                            [
                                sym("fmul"),
                                [sym("f32->f64"), [sym("load"), sym("f32"), sym("pq"), 0]],
                                [sym("f32->f64"), [sym("load"), sym("f32"), sym("pr"), 0]]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("pq"), [sym("ptr+"), sym("pq"), 4]],
                    [sym("set!"), sym("pr"), [sym("ptr+"), sym("pr"), 4]],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                ],
                [sym("ret"), sym("d")]
            ]
        ]
    ]

# Compact Wasm32 64-round SHA-256 block compression loop (replaces 3.4 KiB 8x-unrolled x86-64 scalar block).
# local
def xa_be_wasm_diet_compact_sha256_routine():
    return [
        [
            sym("routine"),
            "rt_w1d_sha256_block_scalar",
            [[sym("st"), sym("ptr")], [sym("blk"), sym("i64")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("wbuf"), sym("ptr"), [sym("alloca"), 256]],
                    [sym("kp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_k64"]]]],
                    [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("blk")]],
                    [sym("m32"), sym("i64"), 4294967295],
                    [sym("i"), sym("i64"), 0]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 16],
                    [
                        sym("let"),
                        [
                            [
                                sym("w"),
                                sym("i64"),
                                [
                                    sym("shr"),
                                    [sym("bswap64"), [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("bp"), sym("i"), 4, 0]]],
                                    32
                                ]
                            ]
                        ],
                        [sym("storex"), sym("i32"), sym("wbuf"), sym("i"), 4, 0, [sym("trunc"), sym("i32"), sym("w")]]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), 64],
                    [
                        sym("let*"),
                        [
                            [
                                sym("w15"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("wbuf"), [sym("-"), sym("i"), 15], 4, 0]]
                            ],
                            [
                                sym("w2"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("wbuf"), [sym("-"), sym("i"), 2], 4, 0]]
                            ],
                            [
                                sym("s0"),
                                sym("i64"),
                                [
                                    sym("xor"),
                                    [
                                        sym("xor"),
                                        [sym("or"), [sym("shr"), sym("w15"), 7], [sym("and"), [sym("shl"), sym("w15"), 25], sym("m32")]],
                                        [sym("or"), [sym("shr"), sym("w15"), 18], [sym("and"), [sym("shl"), sym("w15"), 14], sym("m32")]]
                                    ],
                                    [sym("shr"), sym("w15"), 3]
                                ]
                            ],
                            [
                                sym("s1"),
                                sym("i64"),
                                [
                                    sym("xor"),
                                    [
                                        sym("xor"),
                                        [sym("or"), [sym("shr"), sym("w2"), 17], [sym("and"), [sym("shl"), sym("w2"), 15], sym("m32")]],
                                        [sym("or"), [sym("shr"), sym("w2"), 19], [sym("and"), [sym("shl"), sym("w2"), 13], sym("m32")]]
                                    ],
                                    [sym("shr"), sym("w2"), 10]
                                ]
                            ],
                            [
                                sym("wi"),
                                sym("i64"),
                                [
                                    sym("+"),
                                    [
                                        sym("+"),
                                        [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("wbuf"), [sym("-"), sym("i"), 16], 4, 0]],
                                        sym("s0")
                                    ],
                                    [
                                        sym("+"),
                                        [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("wbuf"), [sym("-"), sym("i"), 7], 4, 0]],
                                        sym("s1")
                                    ]
                                ]
                            ]
                        ],
                        [sym("storex"), sym("i32"), sym("wbuf"), sym("i"), 4, 0, [sym("trunc"), sym("i32"), sym("wi")]]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [
                    sym("let"),
                    [
                        [sym("a"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 0]]],
                        [sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 4]]],
                        [sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 8]]],
                        [sym("d"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 12]]],
                        [sym("e"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 16]]],
                        [sym("f"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 20]]],
                        [sym("g"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 24]]],
                        [sym("h"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 28]]]
                    ],
                    [sym("set!"), sym("i"), 0],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), 64],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("s1"),
                                    sym("i64"),
                                    [
                                        sym("xor"),
                                        [
                                            sym("xor"),
                                            [sym("or"), [sym("shr"), sym("e"), 6], [sym("and"), [sym("shl"), sym("e"), 26], sym("m32")]],
                                            [sym("or"), [sym("shr"), sym("e"), 11], [sym("and"), [sym("shl"), sym("e"), 21], sym("m32")]]
                                        ],
                                        [sym("or"), [sym("shr"), sym("e"), 25], [sym("and"), [sym("shl"), sym("e"), 7], sym("m32")]]
                                    ]
                                ],
                                [
                                    sym("ch"),
                                    sym("i64"),
                                    [
                                        sym("xor"),
                                        [sym("and"), sym("e"), sym("f")],
                                        [sym("and"), [sym("xor"), sym("e"), sym("m32")], sym("g")]
                                    ]
                                ],
                                [
                                    sym("t1"),
                                    sym("i64"),
                                    [
                                        sym("and"),
                                        [
                                            sym("+"),
                                            [sym("+"), [sym("+"), sym("h"), sym("s1")], sym("ch")],
                                            [
                                                sym("+"),
                                                [sym("loadx"), sym("i64"), sym("kp"), sym("i"), 8, 0],
                                                [sym("zext"), sym("i64"), [sym("loadx"), sym("i32"), sym("wbuf"), sym("i"), 4, 0]]
                                            ]
                                        ],
                                        sym("m32")
                                    ]
                                ],
                                [
                                    sym("s0"),
                                    sym("i64"),
                                    [
                                        sym("xor"),
                                        [
                                            sym("xor"),
                                            [sym("or"), [sym("shr"), sym("a"), 2], [sym("and"), [sym("shl"), sym("a"), 30], sym("m32")]],
                                            [sym("or"), [sym("shr"), sym("a"), 13], [sym("and"), [sym("shl"), sym("a"), 19], sym("m32")]]
                                        ],
                                        [sym("or"), [sym("shr"), sym("a"), 22], [sym("and"), [sym("shl"), sym("a"), 10], sym("m32")]]
                                    ]
                                ],
                                [
                                    sym("maj"),
                                    sym("i64"),
                                    [
                                        sym("xor"),
                                        [sym("xor"), [sym("and"), sym("a"), sym("b")], [sym("and"), sym("a"), sym("c")]],
                                        [sym("and"), sym("b"), sym("c")]
                                    ]
                                ],
                                [sym("t2"), sym("i64"), [sym("and"), [sym("+"), sym("s0"), sym("maj")], sym("m32")]]
                            ],
                            [sym("set!"), sym("h"), sym("g")],
                            [sym("set!"), sym("g"), sym("f")],
                            [sym("set!"), sym("f"), sym("e")],
                            [sym("set!"), sym("e"), [sym("and"), [sym("+"), sym("d"), sym("t1")], sym("m32")]],
                            [sym("set!"), sym("d"), sym("c")],
                            [sym("set!"), sym("c"), sym("b")],
                            [sym("set!"), sym("b"), sym("a")],
                            [sym("set!"), sym("a"), [sym("and"), [sym("+"), sym("t1"), sym("t2")], sym("m32")]]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        0,
                        [
                            sym("trunc"),
                            sym("i32"),
                            [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 0]], sym("a")]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        4,
                        [
                            sym("trunc"),
                            sym("i32"),
                            [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 4]], sym("b")]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        8,
                        [
                            sym("trunc"),
                            sym("i32"),
                            [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 8]], sym("c")]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        12,
                        [
                            sym("trunc"),
                            sym("i32"),
                            [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 12]], sym("d")]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        16,
                        [
                            sym("trunc"),
                            sym("i32"),
                            [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 16]], sym("e")]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        20,
                        [
                            sym("trunc"),
                            sym("i32"),
                            [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 20]], sym("f")]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        24,
                        [
                            sym("trunc"),
                            sym("i32"),
                            [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 24]], sym("g")]
                        ]
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        sym("st"),
                        28,
                        [
                            sym("trunc"),
                            sym("i32"),
                            [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("st"), 28]], sym("h")]
                        ]
                    ]
                ],
                [sym("ret")]
            ]
        ]
    ]

# Compact Wasm32 `rt_w1d_heap_down_max` and `rt_b_bytes_concat` under `--wasm-compact`.
# local
def xa_be_wasm_diet_compact_heap_routines():
    return [
        [
            sym("routine"),
            "rt_wasm_pair_lt",
            [[sym("k1"), sym("f64")], [sym("p1"), sym("f64")], [sym("k2"), sym("f64")], [sym("p2"), sym("f64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard")],
            [sym("if"), [sym("f<"), sym("k1"), sym("k2")], [sym("ret"), 1]],
            [sym("if"), [sym("f<"), sym("k2"), sym("k1")], [sym("ret"), 0]],
            [
                sym("let*"),
                [
                    [
                        sym("a"),
                        sym("i64"),
                        [
                            sym("select"),
                            [sym("f-ord"), sym("k1"), sym("k1")],
                            [sym("f64->bits"), sym("k1")],
                            9223372036854775807
                        ]
                    ],
                    [
                        sym("b"),
                        sym("i64"),
                        [
                            sym("select"),
                            [sym("f-ord"), sym("k2"), sym("k2")],
                            [sym("f64->bits"), sym("k2")],
                            9223372036854775807
                        ]
                    ]
                ],
                [sym("set!"), sym("a"), [sym("xor"), sym("a"), [sym("shr"), [sym("sar"), sym("a"), 63], 1]]],
                [sym("set!"), sym("b"), [sym("xor"), sym("b"), [sym("shr"), [sym("sar"), sym("b"), 63], 1]]],
                [
                    sym("if"),
                    [sym("!="), sym("a"), sym("b")],
                    [sym("ret"), [sym("select"), [sym("<"), sym("a"), sym("b")], 1, 0]]
                ],
                [
                    sym("set!"),
                    sym("a"),
                    [
                        sym("select"),
                        [sym("f-ord"), sym("p1"), sym("p1")],
                        [sym("f64->bits"), sym("p1")],
                        9223372036854775807
                    ]
                ],
                [
                    sym("set!"),
                    sym("b"),
                    [
                        sym("select"),
                        [sym("f-ord"), sym("p2"), sym("p2")],
                        [sym("f64->bits"), sym("p2")],
                        9223372036854775807
                    ]
                ],
                [sym("set!"), sym("a"), [sym("xor"), sym("a"), [sym("shr"), [sym("sar"), sym("a"), 63], 1]]],
                [sym("set!"), sym("b"), [sym("xor"), sym("b"), [sym("shr"), [sym("sar"), sym("b"), 63], 1]]],
                [
                    sym("if"),
                    [sym("!="), sym("a"), sym("b")],
                    [sym("ret"), [sym("select"), [sym("<"), sym("a"), sym("b")], 1, 0]]
                ],
                [sym("set!"), sym("a"), [sym("f64->bits"), sym("k1")]],
                [sym("set!"), sym("b"), [sym("f64->bits"), sym("k2")]],
                [
                    sym("if"),
                    [sym("!="), sym("a"), sym("b")],
                    [sym("ret"), [sym("select"), [sym("<"), sym("a"), sym("b")], 1, 0]]
                ],
                [
                    sym("ret"),
                    [sym("select"), [sym("<"), [sym("f64->bits"), sym("p1")], [sym("f64->bits"), sym("p2")]], 1, 0]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_heap_down_max",
            [
                [sym("h"), sym("i64")],
                [sym("n"), sym("i64")],
                [sym("i"), sym("i64")],
                [sym("key"), sym("f64")],
                [sym("pay"), sym("f64")],
                [sym("e"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("pe"), sym("i64"), [sym("+"), sym("h"), [sym("shl"), sym("n"), 4]]],
                    [sym("dh"), sym("i64"), [sym("-"), 16, sym("h")]],
                    [sym("pj"), sym("i64"), [sym("+"), sym("h"), [sym("shl"), sym("i"), 4]]],
                    [sym("pl"), sym("i64"), [sym("+"), [sym("+"), sym("pj"), sym("pj")], sym("dh")]],
                    [sym("x"), sym("f64"), sym("key")],
                    [sym("y"), sym("f64"), sym("pay")],
                    [sym("left"), sym("i64"), sym("e")]
                ],
                [
                    sym("while"),
                    [sym(">="), sym("left"), 0],
                    [
                        sym("while"),
                        [sym("u<"), sym("pl"), sym("pe")],
                        [
                            sym("let"),
                            [[sym("pc"), sym("i64"), sym("pl")]],
                            [
                                sym("if"),
                                [sym("u<"), [sym("+"), sym("pl"), 16], sym("pe")],
                                [
                                    sym("if"),
                                    [
                                        sym("!="),
                                        [
                                            sym("call"),
                                            "rt_wasm_pair_lt",
                                            [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pl")], 0],
                                            [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pl")], 8],
                                            [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pl")], 16],
                                            [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pl")], 24]
                                        ],
                                        0
                                    ],
                                    [sym("set!"), sym("pc"), [sym("+"), sym("pl"), 16]]
                                ]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("ck"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pc")], 0]],
                                    [sym("cp"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pc")], 8]]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("call"), "rt_wasm_pair_lt", sym("x"), sym("y"), sym("ck"), sym("cp")], 0],
                                    [
                                        sym("progn"),
                                        [sym("store"), sym("f64"), [sym("i64->ptr"), sym("pj")], 0, sym("ck")],
                                        [sym("store"), sym("f64"), [sym("i64->ptr"), sym("pj")], 8, sym("cp")],
                                        [sym("set!"), sym("pj"), sym("pc")],
                                        [sym("set!"), sym("pl"), [sym("+"), [sym("+"), sym("pc"), sym("pc")], sym("dh")]]
                                    ],
                                    [sym("set!"), sym("pl"), sym("pe")]
                                ]
                            ]
                        ]
                    ],
                    [sym("store"), sym("f64"), [sym("i64->ptr"), sym("pj")], 0, sym("x")],
                    [sym("store"), sym("f64"), [sym("i64->ptr"), sym("pj")], 8, sym("y")],
                    [sym("set!"), sym("left"), [sym("-"), sym("left"), 1]],
                    [
                        sym("if"),
                        [sym(">="), sym("left"), 0],
                        [
                            sym("progn"),
                            [sym("set!"), sym("pe"), [sym("-"), sym("pe"), 16]],
                            [sym("set!"), sym("pj"), [sym("-"), 16, sym("dh")]],
                            [sym("set!"), sym("x"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pe")], 0]],
                            [sym("set!"), sym("y"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pe")], 8]],
                            [
                                sym("store"),
                                sym("f64"),
                                [sym("i64->ptr"), sym("pe")],
                                0,
                                [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pj")], 0]
                            ],
                            [
                                sym("store"),
                                sym("f64"),
                                [sym("i64->ptr"), sym("pe")],
                                8,
                                [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pj")], 8]
                            ],
                            [sym("set!"), sym("pl"), [sym("+"), sym("pj"), 16]]
                        ]
                    ]
                ],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_concat",
            [[sym("lst"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [[sym("cur"), sym("i64"), [sym("val->i64"), sym("lst")]], [sym("tot"), sym("i64"), 0]],
                [
                    sym("if"),
                    [sym("=="), sym("cur"), 7],
                    [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]], 0]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("cur"), 7], 1],
                    [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 16], 7],
                    [
                        sym("let"),
                        [[sym("hd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 8]]],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("hd"), 7], 2],
                            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                        ],
                        [sym("ret"), [sym("i64->val"), sym("hd")]]
                    ]
                ],
                [
                    sym("while"),
                    [sym("!="), sym("cur"), 7],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("cur"), 7], 1],
                        [sym("progn"), [sym("call-void"), "rt_err_pair"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("let"),
                        [[sym("hd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 8]]],
                        [
                            sym("if"),
                            [sym("!="), [sym("and"), sym("hd"), 7], 2],
                            [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                        ],
                        [
                            sym("set!"),
                            sym("tot"),
                            [sym("+"), sym("tot"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("hd"), 2]], 8]]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("tot"), 0],
                            [sym("progn"), [sym("call-void"), "rt_err_str_big_val"], [sym("ret"), [None]]]
                        ]
                    ],
                    [
                        sym("set!"),
                        sym("cur"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("cur"), 1]], 16]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("tot"), 0],
                    [sym("ret"), [sym("load"), sym("val"), [sym("i64->ptr"), [sym("sym-addr"), "rt_val_empty_str"]], 0]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("tot")]],
                        [sym("dp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                        [sym("c2"), sym("i64"), [sym("val->i64"), sym("lst")]]
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("c2"), 7],
                        [
                            sym("let*"),
                            [
                                [sym("hd"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("c2"), 1]], 8]],
                                [sym("sl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("hd"), 2]], 8]]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("sl"), 0],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), sym("dp")],
                                    [sym("i64->ptr"), [sym("+"), [sym("-"), sym("hd"), 2], 16]],
                                    sym("sl")
                                ]
                            ],
                            [sym("set!"), sym("dp"), [sym("+"), sym("dp"), sym("sl")]],
                            [sym("set!"), sym("c2"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("c2"), 1]], 16]]
                        ]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ]
    ]

# Build one `rt_alloc_vecK_wasm` routine form for `k` slots (`params` = `(a b ...)`).
# local
def xa_be_wasm_diet_mk_alloc_vec_rt(k, params):
    sz = al_wrap((16 + al_wrap((8 * k))))
    hdr = (al_wrap((sz << 8)) | 104)
    pds = xa_be_wasm_diet_val_params(params, None)
    sts = xa_be_wasm_diet_vec_stores(params, 16, None)
    return [
        sym("routine"),
        ("rt_alloc_vec" + (str(k) + "_wasm")),
        pds,
        sym("->"),
        [sym("val")],
        cons(
            sym("let*"),
            cons(
                [
                    [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sz]],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                cons(
                    [sym("store"), sym("i64"), sym("pp"), 0, hdr],
                    cons(
                        [sym("store"), sym("i64"), sym("pp"), 8, k],
                        xa_append_fast(sts, [[sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]])
                    )
                )
            )
        )
    ]

# Wrap parameter symbol list `ps` into `((p val) ...)` declarations.
# local
def xa_be_wasm_diet_val_params(ps, acc):
    if (ps is None):
        return reverse(acc)
    else:
        return xa_be_wasm_diet_val_params(tail(ps), cons([head(ps), sym("val")], acc))

# Emit `(store val pp off p)` forms for each symbol in `ps`.
# local
def xa_be_wasm_diet_vec_stores(ps, off, acc):
    if (ps is None):
        return reverse(acc)
    else:
        return xa_be_wasm_diet_vec_stores(tail(ps), al_wrap((off + 8)), cons([sym("store"), sym("val"), sym("pp"), off, head(ps)], acc))

# Build deduplicated `rt_tvec_set_<tag>_wasm` + `rt_b_<tag>_vec_set` + `rt_fbip_<tag>_vec_set` routines.
# local
def xa_be_wasm_diet_mk_tvec_set(tag, sub, err_fn, conv_ty, conv_fn, st_ty, stride, st_expr):
    wnm = ("rt_tvec_set_" + (tag + "_wasm"))
    return [
        [
            sym("routine"),
            wnm,
            [
                [sym("v"), sym("val")],
                [sym("idx"), sym("val")],
                [sym("val_v"), sym("val")],
                [sym("uniq"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [sym("w"), sym("i64"), [sym("val->i64"), sym("v")]],
                    [sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("w"), 7], 5],
                        [
                            sym("!="),
                            [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 0], 248],
                            sub
                        ]
                    ],
                    [sym("tailcall"), err_fn, sym("w")]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("wi"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("let"),
                    [
                        [sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3]],
                        [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5]], 8]]
                    ],
                    [sym("if"), [sym("<"), sym("i"), 0], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
                    [sym("if"), [sym("u>="), sym("i"), sym("n")], [sym("tailcall"), "rt_prim_oob_val"]],
                    [
                        sym("let*"),
                        [
                            [sym("cv"), conv_ty, [sym("call"), conv_fn, sym("val_v")]],
                            [
                                sym("c"),
                                sym("val"),
                                [
                                    sym("if"),
                                    [
                                        sym("and"),
                                        [sym("!="), sym("uniq"), 0],
                                        [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                                        [sym("!="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), [sym("val->i64"), sym("v")], 5]], 0]
                                    ],
                                    sym("v"),
                                    [sym("call"), "rt_tvec_copy_wasm", sym("v")]
                                ]
                            ]
                        ],
                        [
                            sym("storex"),
                            st_ty,
                            [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("c")], 5]],
                            sym("i"),
                            stride,
                            16,
                            st_expr
                        ],
                        [sym("ret"), sym("c")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            ("rt_b_" + (tag + "_vec_set")),
            [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), wnm, sym("v"), sym("idx"), sym("val_v"), 0]
        ],
        [
            sym("routine"),
            ("rt_fbip_" + (tag + "_vec_set")),
            [[sym("v"), sym("val")], [sym("idx"), sym("val")], [sym("val_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), wnm, sym("v"), sym("idx"), sym("val_v"), 1]
        ]
    ]

# Compact Wasm32 fixed-size vec allocators and deduplicated `rt_b_*` / `rt_fbip_*` typed-vector setters under `--wasm-compact`.
# local
def xa_be_wasm_diet_compact_vec_routines():
    return xa_append_fast(
        [
            xa_be_wasm_diet_mk_alloc_vec_rt(1, [sym("a")]),
            xa_be_wasm_diet_mk_alloc_vec_rt(2, [sym("a"), sym("b")]),
            xa_be_wasm_diet_mk_alloc_vec_rt(3, [sym("a"), sym("b"), sym("c")]),
            xa_be_wasm_diet_mk_alloc_vec_rt(4, [sym("a"), sym("b"), sym("c"), sym("d")]),
            xa_be_wasm_diet_mk_alloc_vec_rt(5, [sym("a"), sym("b"), sym("c"), sym("d"), sym("e")]),
            xa_be_wasm_diet_mk_alloc_vec_rt(6, [sym("a"), sym("b"), sym("c"), sym("d"), sym("e"), sym("f")]),
            xa_be_wasm_diet_mk_alloc_vec_rt(7, [sym("a"), sym("b"), sym("c"), sym("d"), sym("e"), sym("f"), sym("g")]),
            xa_be_wasm_diet_mk_alloc_vec_rt(8, [sym("a"), sym("b"), sym("c"), sym("d"), sym("e"), sym("f"), sym("g"), sym("h")]),
            [
                sym("routine"),
                "rt_tvec_copy_wasm",
                [[sym("v"), sym("val")]],
                sym("->"),
                [sym("val")],
                [
                    sym("let*"),
                    [
                        [
                            sym("totb"),
                            sym("i64"),
                            [
                                sym("shr"),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]], 0],
                                8
                            ]
                        ],
                        [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]]
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), sym("p")],
                        [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("v")], 5]],
                        sym("totb")
                    ],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), sym("p")],
                        0,
                        [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("p")], 0], -5]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                ]
            ]
        ],
        xa_append_fast(
            xa_be_wasm_diet_mk_tvec_set("f32", 88, "rt_w1d_err_not_f32v_val", sym("i32"), "rt_w1d_val_to_f32_bits", sym("i32"), 4, sym("cv")),
            xa_append_fast(
                xa_be_wasm_diet_mk_tvec_set("i32", 184, "rt_w1d_err_not_i32v_val", sym("i64"), "rt_w1d_val_to_i32", sym("i32"), 4, [sym("trunc"), sym("i32"), sym("cv")]),
                xa_be_wasm_diet_mk_tvec_set("u8", 248, "rt_w1d_err_not_u8v_val", sym("i64"), "rt_w1d_val_to_u8", sym("i8"), 1, [sym("trunc"), sym("i8"), sym("cv")])
            )
        )
    )

# Compact deduplicated FBIP beam and vector-batch entrypoints (in-place when unique, copy otherwise without pulling `rt_b_*`).
# local
def xa_be_wasm_diet_compact_fbip_beam_routines():
    return [
        [
            sym("routine"),
            "rt_fbip_f64_beam_reset",
            [
                [sym("s"), sym("val")],
                [sym("beam_v"), sym("val")],
                [sym("k_v"), sym("val")],
                [sym("a_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [
                    sym("=="),
                    [sym("call"), "rt_w1d_beam_reset_chk", sym("s"), sym("beam_v"), sym("k_v"), sym("a_v")],
                    0
                ],
                [sym("ret"), [None]]
            ],
            [
                sym("let"),
                [
                    [
                        sym("c"),
                        sym("val"),
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_w1d_f64v_inplace", sym("s")], 0],
                            sym("s"),
                            [sym("call"), "rt_w1d_f64v_copy", sym("s")]
                        ]
                    ]
                ],
                [
                    sym("call-void"),
                    "rt_w1d_beam_reset_run",
                    [sym("val->i64"), sym("c")],
                    [sym("sar"), [sym("val->i64"), sym("beam_v")], 3],
                    [sym("sar"), [sym("val->i64"), sym("k_v")], 3],
                    [sym("sar"), [sym("val->i64"), sym("a_v")], 3]
                ],
                [sym("ret"), sym("c")]
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_f64_beam_merge",
            [
                [sym("s"), sym("val")],
                [sym("ko_v"), sym("val")],
                [sym("ids"), sym("val")],
                [sym("io_v"), sym("val")],
                [sym("cnt_v"), sym("val")],
                [sym("beam_v"), sym("val")],
                [sym("skip"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [
                    sym("=="),
                    [
                        sym("call"),
                        "rt_w1d_beam_merge_chk",
                        sym("s"),
                        sym("ko_v"),
                        sym("ids"),
                        sym("io_v"),
                        sym("cnt_v"),
                        sym("beam_v"),
                        sym("skip")
                    ],
                    0
                ],
                [sym("ret"), [None]]
            ],
            [
                sym("let"),
                [
                    [
                        sym("c"),
                        sym("val"),
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_w1d_f64v_inplace", sym("s")], 0],
                            sym("s"),
                            [sym("call"), "rt_w1d_f64v_copy", sym("s")]
                        ]
                    ]
                ],
                [
                    sym("call-void"),
                    "rt_w1d_beam_merge_run",
                    [sym("val->i64"), sym("c")],
                    [sym("sar"), [sym("val->i64"), sym("ko_v")], 3],
                    [sym("val->i64"), sym("ids")],
                    [sym("sar"), [sym("val->i64"), sym("io_v")], 3],
                    [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3],
                    [sym("sar"), [sym("val->i64"), sym("beam_v")], 3],
                    [sym("val->i64"), sym("skip")]
                ],
                [sym("ret"), sym("c")]
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_f64_beam_sort",
            [[sym("s"), sym("val")], [sym("beam_v"), sym("val")], [sym("m_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("=="), [sym("call"), "rt_w1d_beam_chk", sym("s"), sym("beam_v")], 0],
                [sym("ret"), [None]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("m_v")], 7], 0],
                    [sym("<"), [sym("val->i64"), sym("m_v")], 0]
                ],
                [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [
                sym("let"),
                [
                    [
                        sym("c"),
                        sym("val"),
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_w1d_f64v_inplace", sym("s")], 0],
                            sym("s"),
                            [sym("call"), "rt_w1d_f64v_copy", sym("s")]
                        ]
                    ]
                ],
                [
                    sym("call-void"),
                    "rt_w1d_beam_sort_run",
                    [sym("val->i64"), sym("c")],
                    [sym("sar"), [sym("val->i64"), sym("beam_v")], 3],
                    [sym("sar"), [sym("val->i64"), sym("m_v")], 3]
                ],
                [sym("ret"), sym("c")]
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_f32_beam_step",
            [
                [sym("s"), sym("val")],
                [sym("b_v"), sym("val")],
                [sym("q"), sym("val")],
                [sym("fl"), sym("val")],
                [sym("rs_v"), sym("val")],
                [sym("v"), sym("val")],
                [sym("off_v"), sym("val")],
                [sym("cnt_v"), sym("val")],
                [sym("skip"), sym("val")],
                [sym("sl_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [
                        sym("lim"),
                        sym("i64"),
                        [
                            sym("call"),
                            "rt_w1d_beam_step_chk",
                            sym("s"),
                            sym("b_v"),
                            sym("q"),
                            sym("fl"),
                            sym("rs_v"),
                            sym("v"),
                            sym("off_v"),
                            sym("cnt_v"),
                            sym("skip"),
                            sym("sl_v")
                        ]
                    ]
                ],
                [sym("if"), [sym("<"), sym("lim"), 0], [sym("ret"), [None]]],
                [
                    sym("let"),
                    [
                        [
                            sym("c"),
                            sym("val"),
                            [
                                sym("if"),
                                [sym("!="), [sym("call"), "rt_w1d_f64v_inplace", sym("s")], 0],
                                sym("s"),
                                [sym("call"), "rt_w1d_f64v_copy", sym("s")]
                            ]
                        ]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1d_beam_step_run",
                        [sym("val->i64"), sym("c")],
                        [sym("sar"), [sym("val->i64"), sym("b_v")], 3],
                        [sym("val->i64"), sym("q")],
                        [sym("val->i64"), sym("fl")],
                        [sym("sar"), [sym("val->i64"), sym("rs_v")], 3],
                        [sym("val->i64"), sym("v")],
                        [sym("sar"), [sym("val->i64"), sym("off_v")], 3],
                        [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3],
                        [sym("val->i64"), sym("skip")],
                        [sym("sar"), [sym("val->i64"), sym("sl_v")], 3]
                    ],
                    [sym("ret"), sym("c")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_f32_beam_search",
            [
                [sym("s"), sym("val")],
                [sym("b_v"), sym("val")],
                [sym("q"), sym("val")],
                [sym("fl"), sym("val")],
                [sym("rs_v"), sym("val")],
                [sym("g"), sym("val")],
                [sym("gb_v"), sym("val")],
                [sym("gs_v"), sym("val")],
                [sym("skip"), sym("val")],
                [sym("sl_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [
                        sym("lim"),
                        sym("i64"),
                        [
                            sym("call"),
                            "rt_w1d_beam_search_chk",
                            sym("s"),
                            sym("b_v"),
                            sym("q"),
                            sym("fl"),
                            sym("rs_v"),
                            sym("g"),
                            sym("gb_v"),
                            sym("gs_v"),
                            sym("skip"),
                            sym("sl_v")
                        ]
                    ]
                ],
                [sym("if"), [sym("<"), sym("lim"), 0], [sym("ret"), [None]]],
                [
                    sym("let"),
                    [
                        [
                            sym("c"),
                            sym("val"),
                            [
                                sym("if"),
                                [sym("!="), [sym("call"), "rt_w1d_f64v_inplace", sym("s")], 0],
                                sym("s"),
                                [sym("call"), "rt_w1d_f64v_copy", sym("s")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [
                            sym("=="),
                            [
                                sym("call"),
                                "rt_w1d_beam_search_run",
                                [sym("val->i64"), sym("c")],
                                [sym("sar"), [sym("val->i64"), sym("b_v")], 3],
                                [sym("val->i64"), sym("q")],
                                [sym("val->i64"), sym("fl")],
                                [sym("sar"), [sym("val->i64"), sym("rs_v")], 3],
                                [sym("val->i64"), sym("g")],
                                [sym("sar"), [sym("val->i64"), sym("gb_v")], 3],
                                [sym("sar"), [sym("val->i64"), sym("gs_v")], 3],
                                [sym("val->i64"), sym("skip")],
                                [sym("sar"), [sym("val->i64"), sym("sl_v")], 3],
                                sym("lim")
                            ],
                            0
                        ],
                        [sym("ret"), [None]]
                    ],
                    [sym("ret"), sym("c")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_f32_vec_dot_batch",
            [
                [sym("q"), sym("val")],
                [sym("fl"), sym("val")],
                [sym("dim_v"), sym("val")],
                [sym("rs_v"), sym("val")],
                [sym("ids"), sym("val")],
                [sym("off_v"), sym("val")],
                [sym("cnt_v"), sym("val")],
                [sym("out"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [
                    sym("=="),
                    [
                        sym("call"),
                        "rt_w1d_f32_dots_chk",
                        sym("q"),
                        sym("fl"),
                        sym("dim_v"),
                        sym("rs_v"),
                        sym("cnt_v"),
                        sym("out")
                    ],
                    0
                ],
                [sym("ret"), [None]]
            ],
            [
                sym("if"),
                [
                    sym("=="),
                    [
                        sym("call"),
                        "rt_w1d_f32_dot_ids_chk",
                        sym("fl"),
                        sym("dim_v"),
                        sym("rs_v"),
                        sym("ids"),
                        sym("off_v"),
                        sym("cnt_v")
                    ],
                    0
                ],
                [sym("ret"), [None]]
            ],
            [
                sym("let"),
                [
                    [
                        sym("c"),
                        sym("val"),
                        [
                            sym("if"),
                            [sym("!="), [sym("call"), "rt_w1d_f64v_inplace", sym("out")], 0],
                            sym("out"),
                            [sym("call"), "rt_w1d_f64v_copy", sym("out")]
                        ]
                    ]
                ],
                [
                    sym("call-void"),
                    "rt_w1d_f32_dots",
                    [sym("+"), [sym("val->i64"), sym("q")], 11],
                    [sym("+"), [sym("val->i64"), sym("fl")], 11],
                    [sym("sar"), [sym("val->i64"), sym("dim_v")], 3],
                    [sym("sar"), [sym("val->i64"), sym("rs_v")], 3],
                    [
                        sym("+"),
                        [sym("+"), [sym("val->i64"), sym("ids")], 11],
                        [sym("shl"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3], 2]
                    ],
                    0,
                    [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3],
                    [sym("+"), [sym("val->i64"), sym("c")], 11]
                ],
                [sym("ret"), sym("c")]
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_f32_vec_rng_select",
            [
                [sym("g"), sym("val")],
                [sym("ob_v"), sym("val")],
                [sym("mt_v"), sym("val")],
                [sym("s"), sym("val")],
                [sym("b_v"), sym("val")],
                [sym("qadd"), sym("val")],
                [sym("fl"), sym("val")],
                [sym("dim_v"), sym("val")],
                [sym("rs_v"), sym("val")],
                [sym("mc_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [
                    sym("=="),
                    [
                        sym("call"),
                        "rt_w1d_rng_chk",
                        sym("g"),
                        sym("ob_v"),
                        sym("mt_v"),
                        sym("s"),
                        sym("b_v"),
                        sym("qadd"),
                        sym("fl"),
                        sym("dim_v"),
                        sym("rs_v"),
                        sym("mc_v")
                    ],
                    0
                ],
                [sym("ret"), [None]]
            ],
            [
                sym("let"),
                [
                    [
                        sym("c"),
                        sym("val"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("!="), [sym("call"), "rt_w1d_vec_writable", [sym("-"), [sym("val->i64"), sym("g")], 5]], 0]
                            ],
                            sym("g"),
                            [sym("call"), "rt_tvec_copy_wasm", sym("g")]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("=="),
                        [
                            sym("call"),
                            "rt_w1d_rng_run",
                            [sym("val->i64"), sym("c")],
                            [sym("sar"), [sym("val->i64"), sym("ob_v")], 3],
                            [sym("sar"), [sym("val->i64"), sym("mt_v")], 3],
                            [sym("val->i64"), sym("s")],
                            [sym("sar"), [sym("val->i64"), sym("b_v")], 3],
                            [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("val->i64"), sym("qadd")]], 3],
                            [sym("val->i64"), sym("fl")],
                            [sym("sar"), [sym("val->i64"), sym("dim_v")], 3],
                            [sym("sar"), [sym("val->i64"), sym("rs_v")], 3],
                            [sym("sar"), [sym("val->i64"), sym("mc_v")], 3]
                        ],
                        0
                    ],
                    [sym("ret"), [None]]
                ],
                [sym("ret"), sym("c")]
            ]
        ]
    ]

# Assemble all compact Wasm32 runtime overrides for raw-level overlay (pruned by closed-world `caps`).
# local
def xa_be_wasm_rt_diet_overrides_for(caps, rt_set, compact_p):
    uses_syms = al_bool((not (caps.get("uses-syms") is None)))
    uses_heap = al_bool((not (caps.get("uses-heap") is None)))
    has_big = al_bool((not (caps.get("has-big") is None)))
    has_flt = (
        al_bool((not (caps.get("has-f64") is None))) or
        (
            al_bool((not (caps.get("has-f64v") is None))) or
            (al_bool((not (caps.get("has-f32v") is None))) or al_bool((not (caps.get("has-f64s") is None))))
        )
    )
    r0 = cons(
        [
            sym("routine"),
            "rt_restore_heap_regs",
            None,
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [sym("ret")]
        ],
        cons(
            xa_be_wasm_diet_init_tc_routine(uses_syms, uses_heap),
            xa_append_fast(
                xa_be_wasm_diet_gc_hooks(uses_syms, rt_set),
                xa_append_fast(
                    xa_be_wasm_diet_hamt_routines(rt_set),
                    xa_append_fast(xa_be_wasm_diet_f32_dot_routines(), xa_be_wasm_diet_sym_routines(True))
                )
            )
        )
    )
    r0b = (
        xa_append_fast(
            xa_be_wasm_diet_compact_sha256_routine(),
            xa_append_fast(
                xa_be_wasm_diet_compact_heap_routines(),
                xa_append_fast(
                    xa_be_wasm_diet_compact_vec_routines(),
                    xa_append_fast(xa_be_wasm_diet_compact_fbip_beam_routines(), r0)
                )
            )
        )
        if al_truthy(compact_p)
        else r0
    )
    r1 = (r0b if al_truthy(has_flt) else xa_append_fast(xa_be_wasm_diet_no_f64_arith(rt_set), r0b))
    r2 = cons(
        [
            sym("routine"),
            "rt_f64_parse_fast_raw",
            [[sym("s"), sym("val")], [sym("slen"), sym("i64")]],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [sym("tailcall"), "rt_w1n_f64_parse_general", sym("s"), sym("slen")]
        ],
        r1
    )
    r3 = xa_append_fast(
        xa_be_wasm_diet_fmt_num_routines(has_big, compact_p),
        xa_append_fast(
            xa_be_wasm_diet_strbuf_i64_routines(),
            xa_append_fast(
                xa_be_wasm_diet_crc32c_routines(),
                xa_append_fast(
                    xa_be_wasm_diet_error_routines(),
                    xa_append_fast(xa_be_wasm_diet_has_nan_routines(has_flt), r2)
                )
            )
        )
    )
    return cons(
        xa_be_wasm_diet_put_routine(caps, rt_set),
        cons(
            xa_be_wasm_diet_at_routine(caps, rt_set),
            cons(
                xa_be_wasm_diet_str_routine(caps, rt_set),
                cons(
                    xa_be_wasm_diet_fmt_inner_routine(caps, rt_set),
                    cons(xa_be_wasm_diet_err_i64_routine(caps), cons(xa_be_wasm_diet_key_cmp_atom_routine(caps), r3))
                )
            )
        )
    )

# True when `nm` is a generic arithmetic/formatting dispatcher whose `rt_f64_box` edge only runs if an f64 already exists.
# local
def xa_be_wasm_generic_f64_hub_p(nm):
    return xa_be_wasm_str_case(
        nm,
        ("rt_add2"(
            "rt_sub2",
            "rt_mul2",
            "rt_div2",
            "rt_mod2",
            "rt_w1n_add_slow",
            "rt_w1n_sub_slow",
            "rt_w1n_mul_slow",
            "rt_b_f64_add",
            "rt_b_f64_sub",
            "rt_b_f64_mul",
            "rt_b_f64_div",
            "rt_w1n_f64_add_slow",
            "rt_w1n_f64_sub_slow",
            "rt_w1n_f64_mul_slow",
            "rt_w1n_f64_div_slow",
            "rt_w1d_raws_at",
            "rt_w1d_fmt_inner",
            "rt_f64_box",
            "rt_w1d_f64_box",
            "rt_ffi_box_f64",
            "rt_b_f64_vec_ref",
            "rt_b_f32_vec_ref",
            "rt_vec_ref_raw"
        ))(True),
        else_(None)
    )

# True when any non-hub surviving raw routine in `ks` calls `rt_f64_box` or `rt_w1d_f64_box`.
# local
def xa_be_wasm_raw_has_f64_prod_p(ks, body_m, td, bclo_tbl):
    if (ks is None):
        return None
    else:
        nm = head(ks)
        bh = (None if al_truthy(xa_be_wasm_generic_f64_hub_p(nm)) else xa_sb_get(nm, body_m))
        refs = (None if (bh is None) else xa_air_rt_raw_scan_body(tail(bh), td, bclo_tbl, None))
        if (al_truthy(xa_air_v_in_list_p("rt_f64_box", refs)) or
            al_truthy(xa_air_v_in_list_p("rt_w1d_f64_box", refs))):
            return True
        else:
            return xa_be_wasm_raw_has_f64_prod_p(tail(ks), body_m, td, bclo_tbl)

# True when any routine name in `names` is retained in shaken runtime set `rt-set`.
# local
def xa_be_wasm_rt_any_p(names, rt_set):
    if (names is None):
        return None
    elif (not (rt_set.get(head(names)) is None)):
        return True
    else:
        return xa_be_wasm_rt_any_p(tail(names), rt_set)

# Set capability key `k` in `m` when already set or any runtime producer in `prods` survived in `rt-set`.
# local
def xa_be_wasm_cap_or_rt(m, k, prods, rt_set):
    if ((not (m.get(k) is None)) or al_truthy(xa_be_wasm_rt_any_p(prods, rt_set))):
        return map_put(m, k, True)
    else:
        return m

# Refine closed-world capability flags from raw shaken `visited` + `body-m` before lowering, ensuring
# runtime-constructed BigInts, typed vectors, slices, pids, symbols, arenas, heap, and floats are never missed.
# local
def xa_be_wasm_refine_caps_raw(caps0, visited, body_m, td, bclo_tbl):
    c1 = xa_be_wasm_cap_or_rt(caps0, "has-big", [
        "rt_alloc_big",
        "rt_w1n_alloc_big_raw",
        "rt_i64_to_val",
        "rt_u64_to_val",
        "rt_w1d_i64_to_val",
        "rt_big_norm",
        "rt_cstr_to_num"
    ], visited)
    c2 = xa_be_wasm_cap_or_rt(c1, "has-u8v", [
        "rt_b_u8_vec_make",
        "rt_b_u8_vec_from_list",
        "rt_w1d_u8_vec_make_slow",
        "rt_b_f64_vec_mask_filter",
        "rt_b_i32_vec_mask_range",
        "rt_b_sys_fd_read_bytes",
        "rt_ffi_read_bytes"
    ], visited)
    c3 = xa_be_wasm_cap_or_rt(c2, "has-i32v", [
        "rt_b_i32_vec_make",
        "rt_b_i32_vec_from_list",
        "rt_w1d_i32_vec_make_slow",
        "rt_b_f64_vec_filter_sel",
        "rt_b_i32_vec_filter_range",
        "rt_b_i32_vec_filter_sel",
        "rt_b_i32_vec_pack_cond",
        "rt_b_i32_vec_add"
    ], visited)
    c4 = xa_be_wasm_cap_or_rt(c3, "has-i64v", [
        "rt_b_i64_vec_make",
        "rt_b_i64_vec_from_list",
        "rt_w1d_i64_vec_make_slow",
        "rt_b_i32_vec_hist",
        "rt_b_i64_vec_radix_part8",
        "rt_ffi_read_i64_vec"
    ], visited)
    c5 = xa_be_wasm_cap_or_rt(c4, "has-f32v", [
        "rt_b_f32_vec_make",
        "rt_b_f32_vec_from_list",
        "rt_w1d_f32_vec_make_slow",
        "rt_b_f32_vec_add",
        "rt_b_f32_vec_scale"
    ], visited)
    c6 = xa_be_wasm_cap_or_rt(c5, "has-f64v", [
        "rt_b_f64_vec_make",
        "rt_b_f64_vec_from_list",
        "rt_w1d_f64_vec_make_slow",
        "rt_b_i64_vec_hash_sum",
        "rt_b_i64_vec_radix_part8",
        "rt_ffi_read_f64_vec",
        "rt_b_fd_mmap_read_f64_vec"
    ], visited)
    c7 = xa_be_wasm_cap_or_rt(c6, "has-slice", ["rt_b_slice", "rt_w1d_slice_alloc_slow"], visited)
    c7b = xa_be_wasm_cap_or_rt(c7, "has-pid", ["rt_b_spawn", "rt_b_self", "rt_b_make_pid"], visited)
    c8 = xa_be_wasm_cap_or_rt(c7b, "uses-syms", [
        "rt_intern_buf",
        "rt_intern_buf_ptr",
        "rt_b_string_to_symbol",
        "rt_str_range_to_sym",
        "rt_init_syms_wasm"
    ], visited)
    c9 = xa_be_wasm_cap_or_rt(c8, "uses-arena", ["rt_arena_enter", "rt_arena_exit", "rt_arena_exit_mv", "rt_w2p_wasm_arena_unwind"], visited)
    c10 = xa_be_wasm_cap_or_rt(c9, "uses-heap", [
        "rt_alloc",
        "rt_alloc_slow",
        "rt_str_alloc",
        "rt_old_alloc",
        "rt_gc_run",
        "rt_b_cons",
        "rt_b_vec",
        "rt_b_map_from_pairs",
        "rt_intern_buf_ptr"
    ], visited)
    c11 = (map_put(c10, "uses-heap", True) if al_truthy(c10.get("uses-syms")) else c10)
    has_f64 = (
        True
        if (not (c11.get("has-f64") is None))
        else (
            True
            if (not (c11.get("has-f64v") is None))
            else (
                True
                if (not (c11.get("has-f32v") is None))
                else (
                    xa_be_wasm_raw_has_f64_prod_p(map_keys(visited), body_m, td, bclo_tbl)
                    if ((not (visited.get("rt_f64_box") is None)) or (not (visited.get("rt_w1d_f64_box") is None)))
                    else None
                )
            )
        )
    )
    if al_truthy(has_f64):
        return map_put(c11, "has-f64", True)
    else:
        return c11

# Overlay Alien-S routine forms `forms` onto `(list body-m alias-m sigs lbl-m form-m ovr-set)`.
# local
def xa_be_wasm_overlay_forms(forms, st, mark_ovr):
    if (forms is None):
        return st
    else:
        f = head(forms)
        if (pairp(f) and al_equal(xa_air_rt_kw_str(head(f)), "routine")):
            hdr = xa_air_rt_parse_routine_hdr(f)
            nm = nth(0, hdr)
            ps = nth(1, hdr)
            rs = nth(2, hdr)
            ats = nth(3, hdr)
            bd = nth(4, hdr)
            ar = (-1 if al_truthy(xa_air_rt_variadic_rt_p(nm)) else xa_list_len(ps))
            return xa_be_wasm_overlay_forms(tail(forms), [
                xa_sb_put(nm, bd, nth(0, st)),
                xa_air_rt_shake_reg_attr_aliases(ats, nm, xa_sb_put(nm, nm, nth(1, st))),
                xa_sb_put(nm, rs, nth(2, st)),
                xa_air_rt_reg_entry_aliases(ats, ar, xa_sb_put(nm, [nm, None, ar], nth(3, st))),
                map_put(nth(4, st), nm, f),
                (map_put(nth(5, st), nm, True) if al_truthy(mark_ovr) else nth(5, st))
            ], mark_ovr)
        else:
            return xa_be_wasm_overlay_forms(tail(forms), st, mark_ovr)

# Collect exact Wasm32 runtime roots from user AIR operands `ops` (`const-p` true only for `h.const`).
# local
def xa_be_wasm_root_ops(ops, dm, const_p, acc):
    if (ops is None):
        return acc
    else:
        op = head(ops)
        tg = xa_air_v_op_tag(op)
        a1 = xa_air_v_op_arg1(op)
        acc1 = (cons("rt_init_syms_wasm", cons("rt_intern_buf_ptr", acc)) if (al_truthy(const_p) and
            al_eq(tg, sym("imm-sym")) and
            (not al_equal(string_downcase(str(a1)), "t"))) else (cons("rt_init_bigs_wasm", cons("rt_cstr_to_num", acc)) if (al_truthy(const_p) and
            al_eq(tg, sym("imm-i")) and
            numberp(a1) and
            (not f64p(a1)) and
            (not al_truthy(xa_be_a64_fixnum_fits(a1)))) else ((
            lambda e:
                (
                    lambda kd:
                        (cons("rt_init_syms_wasm", cons("rt_intern_buf_ptr", acc)) if al_equal(kd, "symbol") else (cons("rt_init_bigs_wasm", cons("rt_cstr_to_num", acc)) if al_equal(kd, "bigint") else (cons(
                            "rt_b_cons",
                            cons(
                                "rt_b_vec",
                                cons(
                                    "rt_w2p_alloc_vec_nil",
                                    cons(
                                        "rt_rem_slot",
                                        cons("rt_b_map_from_pairs", cons("rt_init_syms_wasm", cons("rt_intern_buf_ptr", acc)))
                                    )
                                )
                            )
                        ) if (al_equal(kd, "pair") or al_equal(kd, "vec") or al_equal(kd, "map")) else acc)))
                )(("" if (e is None) else nth(0, e)))
        )((None if (dm is None) else dm.get(a1))) if al_eq(tg, sym("imm-data")) else acc)))
        return xa_be_wasm_root_ops(tail(ops), dm, const_p, acc1)

# Collect exact Wasm32 runtime roots from user AIR instructions `i..n-1` onto `acc`.
# local
def xa_be_wasm_root_insts(insts, i, n, dm, acc):
    if (i >= n):
        return acc
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        a0 = xa_be_wasm_root_ops(args, dm, al_equal(op, "h.const"), acc)
        a1 = ((
            lambda cn:
                (cons(cn, a0) if (stringp(cn) and al_truthy(string_eq_at(cn, 0, "rt_"))) else a0)
        )(xa_air_v_callee_name(args)) if (al_equal(op, "call") or al_equal(op, "call.u") or al_equal(op, "call.rt")) else ((
            lambda sn:
                (cons(sn, a0) if al_truthy(string_eq_at(sn, 0, "rt_")) else a0)
        )(str(xa_air_v_op_arg1(head(args)))) if al_equal(op, "l.sym.addr") else (cons("rt_cons_slow", cons("rt_alloc_slow", cons("rt_alloc", cons("rt_gc_run", a0)))) if al_equal(op, "l.alloc") else (cons(
            "rt_alloc_slow",
            cons("rt_alloc", cons("rt_gc_run", cons("rt_wasm_alloc_fill", cons("rt_rem_slot", a0))))
        ) if al_equal(op, "l.alloc.fill") else (cons("rt_rem_slot", a0) if al_equal(op, "l.store.wb") else ((
            cons("rt_alloc_clo", cons("rt_alloc_slow", cons("rt_gc_run", cons("rt_err_arity_clo", a0))))
            if (xa_list_len(args) > 1)
            else cons("rt_err_arity_clo", a0)
        ) if al_equal(op, "h.clo.new") else (cons("rt_err_notfn", cons("rt_err_arity_clo", a0)) if (al_equal(op, "call.clo") or al_equal(op, "h.mv.call")) else (cons("rt_div_zero", a0) if (al_equal(op, "l.sdiv") or
            al_equal(op, "l.udiv") or
            al_equal(op, "l.srem") or
            al_equal(op, "l.urem")) else (cons(
            "rt_arena_enter",
            cons(
                "rt_arena_exit",
                cons("rt_arena_exit_mv", cons("rt_arena_unwind_to_depth", cons("rt_w2p_wasm_arena_unwind", a0)))
            )
        ) if (al_equal(op, "h.arena.enter") or al_equal(op, "h.arena.exit")) else (cons("rt_wasm_bswap64", a0) if al_equal(op, "l.bswap") else (cons("rt_wasm_mulh", a0) if al_equal(op, "l.mulh") else (cons("rt_wasm_umulh", a0) if al_equal(op, "l.umulh") else (cons(("rt_wasm_sys_" + str(xa_air_v_op_arg1(head(args)))), a0) if al_equal(op, "l.sys") else (cons("rt_fma_soft_f64", cons("rt_fma_soft_f32", a0)) if (al_equal(op, "l.fma") or al_equal(op, "v.fma")) else (cons("rt_fmsub_soft_f64", cons("rt_fmsub_soft_f32", a0)) if (al_equal(op, "l.fmsub") or al_equal(op, "v.fmsub")) else (cons("rt_f16_to_f32", a0) if (al_equal(op, "l.f16.widen") or al_equal(op, "v.f16.widen")) else (cons("rt_f32_to_f16", a0) if (al_equal(op, "l.f16.narrow") or al_equal(op, "v.f16.narrow")) else a0)))))))))))))))))
        return xa_be_wasm_root_insts(insts, al_wrap((i + 1)), n, dm, a1)

# Collect exact Wasm32 runtime roots across blocks `bi..nb-1` of a user function (including `unreachable` -> `rt_err_type`).
# local
def xa_be_wasm_root_blks(blks, bi, nb, dm, acc):
    if (bi >= nb):
        return acc
    else:
        b = xa_air_v_blk_at(blks, bi)
        insts = xa_air_blk_insts(b)
        a0 = xa_be_wasm_root_insts(insts, 0, xa_air_v_ninsts(insts), dm, acc)
        tm = xa_air_blk_term(b)
        top = ("" if (tm is None) else str(xa_air_term_op(tm)))
        targs = (None if (tm is None) else xa_air_term_args(tm))
        a1 = xa_be_wasm_root_ops(targs, dm, None, a0)
        rg = (
            cons("rt_wasm_retguard", cons("rt_err_i64_val", cons("rt_err_type", a1)))
            if ((not (tm is None)) and (not (xa_be_wasm_retguard(xa_air_term_attrs(tm)) is None)))
            else a1
        )
        a2 = ((
            lambda cn:
                (cons(cn, rg) if (stringp(cn) and al_truthy(string_eq_at(cn, 0, "rt_"))) else rg)
        )(xa_air_v_callee_name(targs)) if (al_equal(top, "tailcall") or al_equal(top, "tailcall.u") or al_equal(top, "tailcall.rt")) else (cons("rt_err_notfn", cons("rt_err_arity_clo", rg)) if al_equal(top, "tailcall.clo") else ((
            lambda k:
                cons(
                    ("rt_b_error" if al_equal(k, "user") else ("rt_wasm_error_str" if al_equal(k, "user_str") else xa_air_rt_trap_label(k))),
                    rg
                )
        )(str(xa_air_v_op_arg1(head(targs)))) if al_equal(top, "trap") else (cons("rt_err_type", rg) if al_equal(top, "unreachable") else rg))))
        return xa_be_wasm_root_blks(blks, al_wrap((bi + 1)), nb, dm, a2)

# Collect exact Wasm32 runtime roots across all user functions `fns`.
# local
def xa_be_wasm_root_fns(fns, dm, acc):
    if (fns is None):
        return acc
    else:
        blks = xa_air_fn_blocks(head(fns))
        return xa_be_wasm_root_fns(tail(fns), dm, xa_be_wasm_root_blks(blks, 0, xa_air_v_nblks(blks), dm, acc))

# True when `s` is a built-in Wasm32 backend intrinsic or unconditionally emitted Wasm static data cell (safe on the
# zero-portable fast path without overlaying `xa-be-wasm-rt-diet-overrides-for`).
# local
def xa_be_wasm_fast_builtin_p(s):
    return (
        al_equal(s, "rt_wasm_memory_size") or
        (
            al_equal(s, "rt_wasm_memory_grow") or
            (
                al_equal(s, "rt_wasm_host_write") or
                (
                    al_equal(s, "rt_wasm_host_read") or
                    (
                        al_equal(s, "rt_wasm_host_exit") or
                        (
                            al_equal(s, "rt_wasm_clock_ns") or
                            (
                                al_equal(s, "rt_wasm_wall_ns") or
                                (
                                    al_equal(s, "rt_wasm_stack_trap") or
                                    (
                                        al_equal(s, "rt_wasm_oob_trap") or
                                        (
                                            al_equal(s, "rt_wasm_sync_memlim") or
                                            (
                                                al_equal(s, "rt_wasm_host_return") or
                                                (
                                                    al_equal(s, "rt_wasm_reset_state") or
                                                    (
                                                        al_equal(s, "rt_wasm_restore_state") or
                                                        (
                                                            al_equal(s, "rt_wasm_image_end") or
                                                            (
                                                                al_equal(s, "rt_wasm_mmap_base") or
                                                                (
                                                                    al_equal(s, "rt_wasm_mm_brk") or
                                                                    (
                                                                        al_equal(s, "rt_wasm_mm_free") or
                                                                        (
                                                                            al_equal(s, "rt_wasm_ffi_base") or
                                                                            (
                                                                                al_equal(s, "rt_wasm_ffi_extent") or
                                                                                (
                                                                                    al_equal(s, "rt_wasm_ffi_free_head") or
                                                                                    (
                                                                                        al_equal(s, "rt_wasm_ffi_limit") or
                                                                                        (
                                                                                            al_equal(s, "rt_wasm_msg_oob") or
                                                                                            (
                                                                                                al_equal(s, "rt_wasm_msg_stk") or
                                                                                                (
                                                                                                    al_equal(s, "rt_wasm_sp_nl") or
                                                                                                    (
                                                                                                        al_equal(s, "rt_wasm_tail_argv") or
                                                                                                        (
                                                                                                            al_equal(s, "rt_wasm_scratch_cells") or
                                                                                                            (
                                                                                                                al_equal(s, "rt_wasm_static_str_t") or
                                                                                                                (
                                                                                                                    al_equal(s, "rt_wasm_static_sym_t") or
                                                                                                                    (
                                                                                                                        al_equal(s, "rt_semi_size") or
                                                                                                                        (
                                                                                                                            al_equal(s, "rt_hash_seed") or
                                                                                                                            (
                                                                                                                                al_equal(s, "rt_val_empty_str") or
                                                                                                                                (al_equal(s, "rt_str_empty") or (al_equal(s, "rt_val_t") or al_equal(s, "rt_main_stk_limit")))
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# True when every symbol in `ks` is either in `own-alias` or a built-in Wasm32 intrinsic/static data cell.
# local
def xa_be_wasm_all_fast_ok_p(ks, own_alias):
    if (ks is None):
        return True
    else:
        s = head(ks)
        if (al_truthy(xa_sb_has_p(s, own_alias)) or al_truthy(xa_be_wasm_fast_builtin_p(s))):
            return xa_be_wasm_all_fast_ok_p(tail(ks), own_alias)
        else:
            return None

# Filter routine forms in `forms` to those visited in `vis` and matching `want-ovr` membership in `ovr-set`.
# local
def xa_be_wasm_pick_forms(forms, vis, ovr_set, want_ovr, acc):
    if (forms is None):
        return reverse(acc)
    else:
        f = head(forms)
        if (pairp(f) and al_equal(xa_air_rt_kw_str(head(f)), "routine")):
            nm = xa_air_rt_routine_name(f)
            keep = (
                al_bool((not (vis.get(nm) is None))) and
                al_eq(al_bool((not (ovr_set.get(nm) is None))), want_ovr)
            )
            return xa_be_wasm_pick_forms(tail(forms), vis, ovr_set, want_ovr, (cons(f, acc) if al_truthy(keep) else acc))
        else:
            return xa_be_wasm_pick_forms(tail(forms), vis, ovr_set, want_ovr, acc)

# Collect visited own/override forms from `form-m` in deterministic order `names` (deduplicated via `seen`).
# local
def xa_be_wasm_pick_own(names, vis, form_m, seen, acc):
    if (names is None):
        return reverse(acc)
    else:
        nm = head(names)
        if ((vis.get(nm) is None) or (not (seen.get(nm) is None))):
            return xa_be_wasm_pick_own(tail(names), vis, form_m, seen, acc)
        else:
            f = form_m.get(nm)
            return xa_be_wasm_pick_own(tail(names), vis, form_m, map_put(seen, nm, True), (acc if (f is None) else cons(f, acc)))

# True when every key in `ks` is mapped to a non-nil value in `m2`.
# local
def xa_be_wasm_map_keys_in_p(ks, m2):
    if (ks is None):
        return True
    elif (m2.get(head(ks)) is None):
        return None
    else:
        return xa_be_wasm_map_keys_in_p(tail(ks), m2)

# True when maps `m1` and `m2` contain the exact same key set (used for monotonic fixpoint convergence).
# local
def xa_be_wasm_map_eq_p(m1, m2):
    return (xa_be_wasm_map_keys_in_p(map_keys(m1), m2) if al_num_eq(al_len(m1), al_len(m2)) else None)

# Compute exact raw-shaking roots for one fixpoint iteration given base `roots`, current `caps`, and previous `vis`.
# local
def xa_be_wasm_rt_iter_roots(roots, caps, vis):
    w0 = (
        xa_append_fast(["rt_gc_run", "rt_alloc_slow", "rt_rem_slot", "rt_wasm_alloc_fill"], roots)
        if al_truthy(caps.get("uses-heap"))
        else roots
    )
    w1 = (
        xa_append_fast(["rt_arena_unwind_to_depth", "rt_w2p_wasm_arena_unwind"], w0)
        if al_truthy(caps.get("uses-arena"))
        else w0
    )
    w2 = (
        cons("rt_init_syms_wasm", cons("rt_intern_buf_ptr", w1))
        if al_truthy(caps.get("uses-syms"))
        else w1
    )
    w3 = (
        cons("rt_init_bigs_wasm", cons("rt_cstr_to_num", w2))
        if al_truthy(caps.get("has-big"))
        else w2
    )
    w4 = (
        cons("rt_err_notfn", w3)
        if ((not (vis is None)) and al_truthy(vis.get("rt_call_clo")))
        else w3
    )
    if ((not (vis is None)) and al_truthy(vis.get("rt_call_clo_vec"))):
        return cons("rt_err_notfn", cons("rt_err_not_vec", cons("rt_prim_oob", w4)))
    else:
        return w4

# True when S-expr `x` is a kind-64 / code-22 test `(== sub 64)`, `(== kind 64)`, or `(== code 22)`.
# local
def xa_be_wasm_eb_test_p(x):
    return (
        pairp(x) and
        (
            al_eq(head(x), sym("==")) and
            (
                pairp(tail(x)) and
                (
                    pairp(tail(tail(x))) and
                    (
                        al_bool((tail(tail(tail(x))) is None)) and
                        (
                            ((al_eq(nth(1, x), sym("sub")) or al_eq(nth(1, x), sym("kind"))) and al_equal(nth(2, x), 64)) or
                            (al_eq(nth(1, x), sym("code")) and al_equal(nth(2, x), 22))
                        )
                    )
                )
            )
        )
    )

# Strip kind-64 / code-22 arms and revert GC bitmasks in one Alien-S expression when `has-ext-bytes` is false.
# Uses explicit continuation stack so Stage-0 compliance holds (zero non-tail direct self-recursion).
# local
def xa_be_wasm_strip_eb_expr(expr):
    return xa_be_wasm_strip_eb_step(expr, None)

# Continuation trampoline for `xa-be-wasm-strip-eb-expr`.
# local
def xa_be_wasm_strip_eb_step(x, k):
    if al_equal(x, 38306088):
        return xa_be_wasm_strip_eb_cont(38305832, k)
    elif al_equal(x, 577282360):
        return xa_be_wasm_strip_eb_cont(577282104, k)
    elif al_equal(x, 577282362):
        return xa_be_wasm_strip_eb_cont(577282106, k)
    elif (not pairp(x)):
        return xa_be_wasm_strip_eb_cont(x, k)
    elif (al_eq(head(x), sym("if")) and
        pairp(tail(x)) and
        al_truthy(xa_be_wasm_eb_test_p(nth(1, x))) and
        (tail(tail(tail(x))) is None)):
        return xa_be_wasm_strip_eb_cont([sym("progn")], k)
    else:
        return xa_be_wasm_strip_eb_list(x, None, al_eq(head(x), sym("or")), k)

# Strip elements of list `xs`, dropping `(== sub 64)` from `(or ...)` forms.
# local
def xa_be_wasm_strip_eb_list(xs, acc, or_p, k):
    if (xs is None):
        return xa_be_wasm_strip_eb_cont(reverse(acc), k)
    elif (al_truthy(or_p) and al_truthy(xa_be_wasm_eb_test_p(head(xs)))):
        return xa_be_wasm_strip_eb_list(tail(xs), acc, or_p, k)
    else:
        return xa_be_wasm_strip_eb_step(head(xs), cons([acc, tail(xs), or_p], k))

# Apply one continuation frame of `xa-be-wasm-strip-eb-step`.
# local
def xa_be_wasm_strip_eb_cont(v, k):
    if (k is None):
        return v
    else:
        fr = head(k)
        return xa_be_wasm_strip_eb_list(nth(1, fr), cons(v, nth(0, fr)), nth(2, fr), tail(k))

# Collect routine forms matching `nms` from `forms` into a name -> form map for zero-bloat Wasm32 pruning.
# local
def xa_be_wasm_eb_collect_forms(forms, acc):
    if (forms is None):
        return acc
    else:
        f = head(forms)
        return xa_be_wasm_eb_collect_forms(tail(forms), (
            map_put(acc, nth(1, f), f)
            if (pairp(f) and
                al_equal(xa_air_rt_kw_str(head(f)), "routine") and
                pairp(tail(f)) and
                stringp(nth(1, f)) and
                al_truthy(xa_be_wasm_has_str_p([
                    "rt_type_name",
                    "rt_w1d_hash_d",
                    "rt_wasm_retguard",
                    "rt_gc_scan_obj",
                    "rt_w1s_gc_scan_major_loop",
                    "rt_w1s_gc_scan_minor_loop",
                    "rt_w1s_arena_evac_val",
                    "rt_w1s_evac_slots",
                    "rt_w1s_remset_ptr_obj_p",
                    "rt_w1s_gc_scan_obj_2gen",
                    "rt_w1s_gc_scan_obj_minor"
                ], nth(1, f))))
            else acc
        ))

# Produce stripped Wasm32 overrides for shared routines containing kind-64 / code-22 arms when `has-ext-bytes` is nil.
# local
def xa_be_wasm_eb_zero_bloat_overrides(caps, eb_fmap, st_base):
    if al_truthy(caps.get("has-ext-bytes")):
        return None
    else:
        return xa_be_wasm_eb_zb_loop([
            "rt_type_name",
            "rt_w1d_hash_d",
            "rt_wasm_retguard",
            "rt_gc_scan_obj",
            "rt_w1s_gc_scan_major_loop",
            "rt_w1s_gc_scan_minor_loop",
            "rt_w1s_arena_evac_val",
            "rt_w1s_evac_slots",
            "rt_w1s_remset_ptr_obj_p",
            "rt_w1s_gc_scan_obj_2gen",
            "rt_w1s_gc_scan_obj_minor"
        ], eb_fmap, nth(4, st_base), None)

# Lookup and strip each named routine in `nms` from `ovrmap` (preferred) or `base-fmap`, prepending to `acc`.
# local
def xa_be_wasm_eb_zb_loop(nms, base_fmap, ovrmap, acc):
    if (nms is None):
        return acc
    else:
        nm = head(nms)
        f0 = ovrmap.get(nm)
        f = (base_fmap.get(nm) if (f0 is None) else f0)
        return xa_be_wasm_eb_zb_loop(tail(nms), base_fmap, ovrmap, (acc if (f is None) else cons(xa_be_wasm_strip_eb_expr(f), acc)))

# Run monotonic capability-refinement and raw runtime shaking to a genuine fixpoint (fails closed if `rem` exhausts).
# local
def xa_be_wasm_rt_fixpoint(rem, caps, vis, st0, rt_full_set, own_base, base_roots, td, bclo_tbl, compact_p, eb_fmap):
    ovrs0 = xa_append_fast(
        own_base,
        xa_append_fast(
            xa_be_wasm_rt_override_routines(),
            xa_be_wasm_rt_diet_overrides_for(caps, rt_full_set, compact_p)
        )
    )
    st_pre = xa_be_wasm_overlay_forms(ovrs0, st0, True)
    zb = xa_be_wasm_eb_zero_bloat_overrides(caps, eb_fmap, st_pre)
    st = (st_pre if (zb is None) else xa_be_wasm_overlay_forms(zb, st_pre, True))
    w = xa_be_wasm_rt_iter_roots(base_roots, caps, vis)
    vis_next = xa_air_rt_raw_worklist_indexed(w, {}, nth(1, st), nth(0, st), td, bclo_tbl, None)
    caps_next = xa_be_wasm_refine_caps_raw(caps, vis_next, nth(0, st), td, bclo_tbl)
    if ((not (vis is None)) and
        al_truthy(xa_be_wasm_map_eq_p(caps, caps_next)) and
        al_truthy(xa_be_wasm_map_eq_p(vis, vis_next))):
        return [caps_next, vis_next, st]
    elif (rem <= 1):
        raise RuntimeError("xa-be-wasm: runtime capability/shaking fixpoint did not converge")
    else:
        return xa_be_wasm_rt_fixpoint(al_wrap((rem - 1)), caps_next, vis_next, st0, rt_full_set, own_base, base_roots, td, bclo_tbl, compact_p, eb_fmap)

# True when string `s` appears in string list `xs` (Stage-0 tail-recursive).
# local
def xa_be_wasm_has_str_p(xs, s):
    if (xs is None):
        return None
    elif al_equal(head(xs), s):
        return True
    else:
        return xa_be_wasm_has_str_p(tail(xs), s)

# Build Wasm32 runtime functions and data in a single pre-lowering pass with a zero-portable fast path.
# Returns `(list rfns own-fns rt-dm rt-lbl-map rt-mod-data caps bclo-refs1)`.
def xa_be_wasm_build_rt(td, lmod, cmod, dm, bclo_flbls, bclo_refs0, exps, exts, caps0):
    bclo_tbl = xa_air_rt_bclo_table()
    r0 = xa_be_wasm_root_fns(xa_air_mod_funcs(lmod), dm, xa_append_fast(bclo_flbls, ["rt_init_main_tc", "rt_wasm_ffi_alloc", "rt_wasm_ffi_free"]))
    r1 = (cons("rt_err_arity_clo", r0) if pairp(bclo_flbls) else r0)
    r2 = (
        xa_append_fast(
            [
                "rt_ffi_i64_to_val",
                "rt_ffi_u64_to_val",
                "rt_ffi_bool_to_val",
                "rt_ffi_box_f64",
                "rt_ffi_cstr_to_val",
                "rt_ffi_val_to_i64",
                "rt_ffi_val_to_u64",
                "rt_ffi_val_to_i32",
                "rt_ffi_val_to_u32",
                "rt_ffi_val_to_bool",
                "rt_ffi_val_to_f64",
                "rt_ffi_val_to_f32",
                "rt_ffi_cleanup_unwind"
            ],
            r1
        )
        if pairp(exps)
        else r1
    )
    r3a = (
        cons("rt_ffi_cleanup_unwind", r2)
        if (pairp(exts) or al_truthy(caps0.get("uses-ffi-cleanup")))
        else r2
    )
    r3 = (
        cons("rt_ffi_handle_poison_busy", r3a)
        if (al_truthy(xa_be_wasm_has_str_p(r0, "rt_ffi_handle_take")) or
            al_truthy(xa_be_wasm_has_str_p(r0, "rt_ffi_handle_new")))
        else r3a
    )
    r4 = (
        xa_append_fast(
            [
                "rt_arena_unwind_to_depth",
                "rt_w2p_wasm_arena_unwind",
                "rt_arena_enter",
                "rt_arena_exit",
                "rt_arena_exit_mv"
            ],
            r3
        )
        if al_truthy(caps0.get("uses-arena"))
        else r3
    )
    r5 = (
        cons("rt_init_syms_wasm", cons("rt_intern_buf_ptr", r4))
        if al_truthy(caps0.get("uses-syms"))
        else r4
    )
    r6 = (
        cons("rt_init_bigs_wasm", cons("rt_cstr_to_num", r5))
        if al_truthy(caps0.get("has-big"))
        else r5
    )
    own_base = xa_append_fast(
        xa_be_wasm_rt_sys_routines(),
        xa_append_fast(xa_be_wasm_rt_helper_routines(), xa_be_wasm_rt_ffi_routines())
    )
    fast_try = (
        al_bool((caps0.get("uses-heap") is None)) and
        (
            al_bool((caps0.get("uses-syms") is None)) and
            (
                al_bool((caps0.get("uses-arena") is None)) and
                (
                    al_bool((caps0.get("uses-ffi-cleanup") is None)) and
                    (al_bool((exps is None)) and (al_bool((exts is None)) and al_bool((bclo_flbls is None))))
                )
            )
        )
    )
    fast_forms = (
        cons(
            xa_be_wasm_diet_init_tc_routine(None, None),
            cons(
                [
                    sym("routine"),
                    "rt_restore_heap_regs",
                    None,
                    sym("->"),
                    None,
                    [sym("attrs"), sym("noguard")],
                    [sym("ret")]
                ],
                cons(
                    [
                        sym("routine"),
                        "rt_sb_stack_err",
                        None,
                        sym("->"),
                        None,
                        [sym("attrs"), sym("noguard"), sym("noreturn")],
                        [sym("call-void"), "rt_wasm_stack_trap"],
                        [sym("ret")]
                    ],
                    own_base
                )
            )
        )
        if al_truthy(fast_try)
        else None
    )
    fst = (
        xa_be_wasm_overlay_forms(fast_forms, [{}, {}, xa_be_wasm_intrinsic_sigs(xa_air_rt_default_sigs()), {}, {}, {}], True)
        if al_truthy(fast_try)
        else None
    )
    fvis = (
        xa_air_rt_raw_worklist_indexed(r6, {}, nth(1, fst), nth(0, fst), td, bclo_tbl, None)
        if al_truthy(fast_try)
        else None
    )
    if (al_truthy(fast_try) and al_truthy(xa_be_wasm_all_fast_ok_p(map_keys(fvis), nth(1, fst)))):
        ofrms = xa_be_wasm_pick_own(map_keys(nth(5, fst)), fvis, nth(4, fst), {}, None)
        ofns = xa_air_rt_lower_routines(ofrms, td, nth(2, fst))
        return [None, ofns, {}, {}, None, caps0, bclo_refs0]
    else:
        return xa_be_wasm_build_rt_general(td, cmod, r6, own_base, bclo_refs0, bclo_tbl, caps0)

# General single-pass Wasm32 runtime builder when at least one portable runtime routine is reachable.
# local
def xa_be_wasm_build_rt_general(td, cmod, roots, own_base, bclo_refs0, bclo_tbl, caps0):
    wo = nth(8, td)
    compact_p = (al_bool((not (wo is None))) and al_bool((not (wo.get("compact") is None))))
    forms = xa_air_rt_full_merged_forms_for(td)
    maps = xa_air_rt_raw_build_maps_and_lbls(
        forms,
        {},
        {},
        xa_be_wasm_intrinsic_sigs(xa_air_rt_default_sigs()),
        None,
        {}
    )
    st0 = [nth(0, maps), nth(1, maps), nth(2, maps), nth(4, maps), {}, {}]
    rt_full_set = nth(0, maps)
    sys_roots = [
        "rt_sb_stack_err",
        "rt_wasm_sys_mmap",
        "rt_wasm_sys_munmap",
        "rt_wasm_sys_write",
        "rt_wasm_sys_read",
        "rt_wasm_sys_exit_group",
        "rt_wasm_sys_exit",
        "rt_wasm_sys_clock_gettime",
        "rt_wasm_bswap64",
        "rt_wasm_umulh",
        "rt_wasm_mulh"
    ]
    base_roots = xa_append_fast(sys_roots, roots)
    eb_fmap = xa_be_wasm_eb_collect_forms(forms, {})
    fp = xa_be_wasm_rt_fixpoint(16, caps0, None, st0, rt_full_set, own_base, base_roots, td, bclo_tbl, compact_p, eb_fmap)
    caps = nth(0, fp)
    vis = nth(1, fp)
    st = nth(2, fp)
    dr = xa_air_rt_split_mod_items(forms, None, None)
    rt_mod_data = xa_air_rt_raw_live_data(head(dr), vis, None)
    rfns_raw = xa_be_wasm_pick_forms(tail(dr), vis, nth(5, st), None, None)
    own_raw = xa_be_wasm_pick_own(map_keys(nth(5, st)), vis, nth(4, st), {}, None)
    rfns = xa_air_rt_lower_routines(rfns_raw, td, nth(2, st))
    own_fns = xa_air_rt_lower_routines(own_raw, td, nth(2, st))
    rt_mod = xa_air_mk_mod("xa_rt_full", rt_mod_data, xa_append_fast(rfns, own_fns), ["privileged"])
    bclo_refs1 = xa_air_m4b_merge_bclos(bclo_refs0, xa_air_rt_collect_bclo_refs(rt_mod, cmod))
    rt_dm = xa_air_build_data_map_loop(rt_mod_data, {})
    rt_lbl_map = xa_air_rt_add_tramp_lbls(nth(3, st))
    return [rfns, own_fns, rt_dm, rt_lbl_map, rt_mod_data, caps, bclo_refs1]

# Return the first missing runtime dependency name for stub `nm` in `mc`, or nil when all required helpers exist.
def xa_be_wasm_stub_missing_dep(nm, mc):
    return xa_be_wasm_str_case(
        nm,
        "rt_gc_entry"(("rt_gc_run" if (xa_be_wasm_fn_info("rt_gc_run", mc) is None) else None)),
        "rt_call_clo"(("rt_err_notfn" if (xa_be_wasm_fn_info("rt_err_notfn", mc) is None) else None)),
        "rt_call_clo_vec"(("rt_err_notfn" if (xa_be_wasm_fn_info("rt_err_notfn", mc) is None) else ("rt_err_not_vec" if (xa_be_wasm_fn_info("rt_err_not_vec", mc) is None) else ("rt_prim_oob" if (xa_be_wasm_fn_info("rt_prim_oob", mc) is None) else None)))),
        "__wasm_alloc_hdr"(("rt_alloc_slow" if (xa_be_wasm_fn_info("rt_alloc_slow", mc) is None) else None)),
        ("__wasm_sdiv"("__wasm_udiv", "__wasm_srem", "__wasm_urem"))(("rt_div_zero" if (xa_be_wasm_fn_info("rt_div_zero", mc) is None) else None)),
        else_(None)
    )

# Fail closed at build time if any reachable stub in `live-seen` is missing a required runtime dependency.
def xa_be_wasm_verify_live_stubs(specs, live_seen, mc):
    if (specs is None):
        return True
    else:
        nm = nth(0, head(specs))
        idx = xa_be_wasm_fidx(nm, mc)
        dep = (None if (live_seen.get(idx) is None) else xa_be_wasm_stub_missing_dep(nm, mc))
        if (not (dep is None)):
            raise RuntimeError(("xa-be-wasm: reachable stub " + nm + " missing required runtime helper " + dep))
        else:
            return xa_be_wasm_verify_live_stubs(tail(specs), live_seen, mc)

# True when runtime builtin `nm` always returns a tagged string (tag 2).
# local
def xa_be_wasm_str_rt_p(nm):
    return xa_be_wasm_str_case(
        nm,
        ("rt_b_str"(
            "rt_str_append2",
            "rt_b_string_append",
            "rt_b_string_join",
            "rt_b_substring",
            "rt_b_string_downcase",
            "rt_b_symbol_to_string",
            "rt_b_number_to_string",
            "rt_b_format_sexp",
            "rt_b_f64_to_str",
            "rt_b_slice_to_string",
            "rt_b_strbuf_to_str",
            "rt_b_bytes_concat",
            "rt_b_read_file",
            "rt_b_mmap_file",
            "rt_wasm_print_str_fd"
        ))(True),
        else_(None)
    )

# True when `fn` mentions any `rt_b_print`, `rt_b_print_err`, `rt_b_str`, or single-arg `trap user`.
# local
def xa_be_wasm_fn_has_ps_p(blks, bi, nb):
    if (bi >= nb):
        return None
    else:
        b = xa_air_v_blk_at(blks, bi)
        tm = xa_air_blk_term(b)
        top = ("" if (tm is None) else str(xa_air_term_op(tm)))
        targs = (None if (tm is None) else xa_air_term_args(tm))
        tn = (xa_air_v_callee_name(targs) if al_equal(top, "tailcall.rt") else None)
        is_uerr = (
            al_equal(top, "trap") and
            (
                al_bool(al_num_eq(xa_list_len(targs), 2)) and
                al_equal(str(xa_air_v_op_arg1(head(targs))), "user")
            )
        )
        if (al_equal(tn, "rt_b_print") or
            al_equal(tn, "rt_b_print_err") or
            al_equal(tn, "rt_b_str") or
            al_truthy(is_uerr) or
            al_truthy(xa_be_wasm_insts_has_ps_p(xa_air_blk_insts(b), 0, xa_air_v_ninsts(xa_air_blk_insts(b))))):
            return True
        else:
            return xa_be_wasm_fn_has_ps_p(blks, al_wrap((bi + 1)), nb)

# Helper for `xa-be-wasm-fn-has-ps-p` over block instructions `i..n-1`.
# local
def xa_be_wasm_insts_has_ps_p(insts, i, n):
    if (i >= n):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        cn = (
            xa_air_v_callee_name(xa_air_inst_args(ins))
            if al_equal(str(xa_air_inst_op(ins)), "call.rt")
            else None
        )
        if (al_equal(cn, "rt_b_print") or al_equal(cn, "rt_b_print_err") or al_equal(cn, "rt_b_str")):
            return True
        else:
            return xa_be_wasm_insts_has_ps_p(insts, al_wrap((i + 1)), n)

# Collect direct string-typed and fixnum-typed SSA defs across instructions `i..n-1` into `(cons sm fm)`.
# local
def xa_be_wasm_sf_insts(insts, i, n, dm, sm, fm):
    if (i >= n):
        return cons(sm, fm)
    else:
        ins = xa_air_v_inst_at(insts, i)
        ds = xa_air_inst_dsts(ins)
        if ((ds is None) or pairp(tail(ds))):
            return xa_be_wasm_sf_insts(insts, al_wrap((i + 1)), n, dm, sm, fm)
        else:
            dn = xa_air_v_dst_name(head(ds))
            op = str(xa_air_inst_op(ins))
            args = xa_air_inst_args(ins)
            fk = xa_air_h2l_extract_fact_kind(xa_air_inst_facts(ins))
            is_s = (
                True
                if al_equal(fk, "string")
                else al_or(
                    (
                        (
                            (
                                True
                                if al_eq(xa_air_v_op_tag(head(args)), sym("imm-str"))
                                else (
                                    (
                                        lambda e:
                                            (pairp(e) and al_equal(nth(0, e), "string"))
                                    )((None if (dm is None) else dm.get(xa_air_v_op_arg1(head(args)))))
                                    if al_eq(xa_air_v_op_tag(head(args)), sym("imm-data"))
                                    else None
                                )
                            )
                            if pairp(args)
                            else None
                        )
                        if al_equal(op, "h.const")
                        else None
                    ),
                    lambda: (
                        True
                        if (al_equal(op, "l.tag") and
                            pairp(tail(args)) and
                            al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) and
                            al_equal(xa_air_v_op_arg1(nth(1, args)), 2))
                        else (xa_be_wasm_str_rt_p(xa_air_v_callee_name(args)) if al_equal(op, "call.rt") else None)
                    )
                )
            )
            is_f = (
                True
                if al_equal(fk, "fix")
                else (
                    True
                    if al_equal(op, "l.fix.word")
                    else (
                        (
                            (
                                (
                                    (
                                        xa_be_a64_fixnum_fits(xa_air_v_op_arg1(head(args)))
                                        if (not f64p(xa_air_v_op_arg1(head(args))))
                                        else None
                                    )
                                    if numberp(xa_air_v_op_arg1(head(args)))
                                    else None
                                )
                                if al_eq(xa_air_v_op_tag(head(args)), sym("imm-i"))
                                else None
                            )
                            if pairp(args)
                            else None
                        )
                        if al_equal(op, "h.const")
                        else None
                    )
                )
            )
            return xa_be_wasm_sf_insts(insts, al_wrap((i + 1)), n, dm, (map_put(sm, dn, True) if al_truthy(is_s) else sm), (map_put(fm, dn, True) if al_truthy(is_f) else fm))

# Collect `(blk-ref name args)` nodes from an operand worklist `stk` onto `acc` (100% tail-recursive).
# local
def xa_be_wasm_collect_brefs(stk, acc):
    if (not pairp(stk)):
        return acc
    else:
        x = head(stk)
        rem = tail(stk)
        if (not pairp(x)):
            return xa_be_wasm_collect_brefs(rem, acc)
        elif al_eq(head(x), sym("blk-ref")):
            return xa_be_wasm_collect_brefs(rem, cons(x, acc))
        elif al_eq(head(x), sym("var")):
            return xa_be_wasm_collect_brefs(rem, acc)
        elif symbolp(head(x)):
            return xa_be_wasm_collect_brefs(cons(tail(x), rem), acc)
        else:
            return xa_be_wasm_collect_brefs(cons(head(x), cons(tail(x), rem)), acc)

# Collect `(blk-ref ...)` nodes from block instructions `i..n-1` (covers `h.catch.enter` handler edges).
# local
def xa_be_wasm_inst_brefs(insts, i, n, acc):
    if (i >= n):
        return acc
    else:
        ins = xa_air_v_inst_at(insts, i)
        return xa_be_wasm_inst_brefs(insts, al_wrap((i + 1)), n, xa_be_wasm_collect_brefs(xa_air_inst_args(ins), acc))

# Collect direct `(sm fm)` facts and per-block outgoing `(blk-ref ...)` edges (instructions + terminators).
# local
def xa_be_wasm_sf_blks(blks, bi, nb, dm, sm, fm, bmap, raw_edges):
    if (bi >= nb):
        return [sm, fm, bmap, raw_edges]
    else:
        b = xa_air_v_blk_at(blks, bi)
        bn = xa_air_blk_name(b)
        insts = xa_air_blk_insts(b)
        ni = xa_air_v_ninsts(insts)
        sf = xa_be_wasm_sf_insts(insts, 0, ni, dm, sm, fm)
        tm = xa_air_blk_term(b)
        eb0 = xa_be_wasm_inst_brefs(insts, 0, ni, None)
        ebs = (eb0 if (tm is None) else xa_be_wasm_collect_brefs(xa_air_term_args(tm), eb0))
        return xa_be_wasm_sf_blks(blks, al_wrap((bi + 1)), nb, dm, head(sf), tail(sf), map_put(bmap, bn, b), map_put(raw_edges, bn, ebs))

# Prepend target block names of block-refs `brs` onto worklist `wl`.
# local
def xa_be_wasm_push_bref_tgts(brs, wl):
    if (brs is None):
        return wl
    else:
        return xa_be_wasm_push_bref_tgts(tail(brs), cons(nth(1, head(brs)), wl))

# Compute the exact set of block names reachable from entry worklist `wl` over `raw-edges`.
# local
def xa_be_wasm_cfg_reach(wl, reach, raw_edges):
    if (wl is None):
        return reach
    elif (not (reach.get(head(wl)) is None)):
        return xa_be_wasm_cfg_reach(tail(wl), reach, raw_edges)
    else:
        bn = head(wl)
        return xa_be_wasm_cfg_reach(xa_be_wasm_push_bref_tgts(raw_edges.get(bn), tail(wl)), map_put(reach, bn, True), raw_edges)

# Record reachable outgoing edges `brs` from `src-bn` into `(list in-cnt rpreds rincs)` (counting multiplicity).
# local
def xa_be_wasm_add_reach_edges(brs, src_bn, in_cnt, rpreds, rincs):
    if (brs is None):
        return [in_cnt, rpreds, rincs]
    else:
        br = head(brs)
        tn = nth(1, br)
        as_ = nth(2, br)
        c = in_cnt.get(tn)
        return xa_be_wasm_add_reach_edges(tail(brs), src_bn, map_put(in_cnt, tn, (1 if (c is None) else al_wrap((c + 1)))), map_put(rpreds, tn, cons(src_bn, rpreds.get(tn))), (rincs if (as_ is None) else map_put(rincs, tn, cons(cons(src_bn, as_), rincs.get(tn)))))

# Build `(list in-cnt rpreds rincs)` restricted to edges leaving reachable blocks in `reach`.
# local
def xa_be_wasm_build_reach_cfg(blks, bi, nb, reach, raw_edges, in_cnt, rpreds, rincs):
    if (bi >= nb):
        return [in_cnt, rpreds, rincs]
    else:
        bn = xa_air_blk_name(xa_air_v_blk_at(blks, bi))
        if (reach.get(bn) is None):
            return xa_be_wasm_build_reach_cfg(blks, al_wrap((bi + 1)), nb, reach, raw_edges, in_cnt, rpreds, rincs)
        else:
            st = xa_be_wasm_add_reach_edges(raw_edges.get(bn), bn, in_cnt, rpreds, rincs)
            return xa_be_wasm_build_reach_cfg(blks, al_wrap((bi + 1)), nb, reach, raw_edges, nth(0, st), nth(1, st), nth(2, st))

# Scan block instructions for `(l.eq (l.and (l.val.bits v) 7) 2)` tag-2 guard on `cond-nm`; return `v` or nil.
# local
def xa_be_wasm_blk_tag2_var(insts, i, n, cond_nm, bm, am, em):
    if (i >= n):
        return em.get(cond_nm)
    else:
        ins = xa_air_v_inst_at(insts, i)
        ds = xa_air_inst_dsts(ins)
        dn = (xa_air_v_dst_name(head(ds)) if (pairp(ds) and (tail(ds) is None)) else None)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        bm1 = (
            map_put(bm, dn, xa_air_v_op_arg1(head(args)))
            if (al_truthy(dn) and
                al_equal(op, "l.val.bits") and
                pairp(args) and
                al_eq(xa_air_v_op_tag(head(args)), sym("var")))
            else bm
        )
        am1 = (
            map_put(am, dn, bm1.get(xa_air_v_op_arg1(head(args))))
            if (al_truthy(dn) and
                al_equal(op, "l.and") and
                pairp(tail(args)) and
                al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(1, args)), 7) and
                al_truthy(bm1.get(xa_air_v_op_arg1(head(args)))))
            else am
        )
        em1 = (
            map_put(em, dn, am1.get(xa_air_v_op_arg1(head(args))))
            if (al_truthy(dn) and
                al_equal(op, "l.eq") and
                pairp(tail(args)) and
                al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(1, args)), 2) and
                al_truthy(am1.get(xa_air_v_op_arg1(head(args)))))
            else em
        )
        return xa_be_wasm_blk_tag2_var(insts, al_wrap((i + 1)), n, cond_nm, bm1, am1, em1)

# Attach tag-2 guard var `gv` strictly to single-predecessor true-branch targets (`in-cnt[tn] == 1`, `tn != entry`,
# `tn != g`, `tn != fn-blk`), never to the guard block `g` itself or any block before it.
# local
def xa_be_wasm_seed_guards(blks, bi, nb, entry, reach, in_cnt, sg):
    if (bi >= nb):
        return sg
    else:
        b = xa_air_v_blk_at(blks, bi)
        bn = xa_air_blk_name(b)
        if (reach.get(bn) is None):
            return xa_be_wasm_seed_guards(blks, al_wrap((bi + 1)), nb, entry, reach, in_cnt, sg)
        else:
            tm = xa_air_blk_term(b)
            top = ("" if (tm is None) else str(xa_air_term_op(tm)))
            targs = (None if (tm is None) else xa_air_term_args(tm))
            sg1 = (
                (
                    lambda tn:
                        (
                            lambda fn:
                                (
                                    lambda ic:
                                        (
                                            (
                                                lambda gv:
                                                    (sg if (gv is None) else map_put(sg, tn, gv))
                                            )(xa_be_wasm_blk_tag2_var(xa_air_blk_insts(b), 0, xa_air_v_ninsts(xa_air_blk_insts(b)), xa_air_v_op_arg1(head(targs)), {}, {}, {}))
                                            if ((not al_equal(tn, entry)) and
                                                (not al_equal(tn, bn)) and
                                                (not al_equal(tn, fn)) and
                                                al_num_eq(ic, 1))
                                            else sg
                                        )
                                )((lambda v: (0 if (v is None) else v))(in_cnt.get(tn)))
                        )(nth(1, nth(2, targs)))
                )(nth(1, nth(1, targs)))
                if (al_equal(top, "br") and
                    (xa_list_len(targs) >= 3) and
                    al_eq(xa_air_v_op_tag(head(targs)), sym("var")) and
                    al_eq(head(nth(1, targs)), sym("blk-ref")) and
                    al_eq(head(nth(2, targs)), sym("blk-ref")))
                else sg
            )
            return xa_be_wasm_seed_guards(blks, al_wrap((bi + 1)), nb, entry, reach, in_cnt, sg1)

# Intersect key sets of map `m1` (keys `ks`) and map `m2` into `acc`.
# local
def xa_be_wasm_map_inter(ks, m2, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        return xa_be_wasm_map_inter(tail(ks), m2, (acc if (m2.get(k) is None) else map_put(acc, k, True)))

# Intersect predecessor guard maps across `preds` in `eff` (missing entry = `'top`).
# local
def xa_be_wasm_pred_inter(preds, eff, acc):
    if (preds is None):
        return acc
    else:
        pv = eff.get(head(preds))
        if (pv is None):
            return xa_be_wasm_pred_inter(tail(preds), eff, acc)
        elif al_eq(acc, sym("top")):
            return xa_be_wasm_pred_inter(tail(preds), eff, pv)
        else:
            return xa_be_wasm_pred_inter(tail(preds), eff, xa_be_wasm_map_inter(map_keys(acc), pv, {}))

# One forward must-analysis pass computing per-block guard-proven string vars `eff` (intersection of preds union seed).
# local
def xa_be_wasm_eff_pass(blks, bi, nb, entry, reach, rpreds, sg, eff, changed):
    if (bi >= nb):
        return cons(eff, changed)
    else:
        bn = xa_air_blk_name(xa_air_v_blk_at(blks, bi))
        if (al_equal(bn, entry) or (reach.get(bn) is None)):
            return xa_be_wasm_eff_pass(blks, al_wrap((bi + 1)), nb, entry, reach, rpreds, sg, eff, changed)
        else:
            inter = xa_be_wasm_pred_inter(rpreds.get(bn), eff, sym("top"))
            if al_eq(inter, sym("top")):
                return xa_be_wasm_eff_pass(blks, al_wrap((bi + 1)), nb, entry, reach, rpreds, sg, eff, changed)
            else:
                gv = sg.get(bn)
                nxt = (inter if (gv is None) else map_put(inter, gv, True))
                old = eff.get(bn)
                diff = (al_bool((old is None)) or al_bool((not al_truthy(xa_be_wasm_map_eq_p(old, nxt)))))
                return xa_be_wasm_eff_pass(blks, al_wrap((bi + 1)), nb, entry, reach, rpreds, sg, (map_put(eff, bn, nxt) if al_truthy(diff) else eff), (changed if al_truthy(changed) else diff))

# Iterate forward must-analysis to fixed point, returning `eff` mapping each reachable block to its guarded string vars.
# local
def xa_be_wasm_eff_loop(blks, nb, entry, reach, rpreds, sg, eff):
    pr = xa_be_wasm_eff_pass(blks, 0, nb, entry, reach, rpreds, sg, eff, None)
    if al_truthy(tail(pr)):
        return xa_be_wasm_eff_loop(blks, nb, entry, reach, rpreds, sg, head(pr))
    else:
        return head(pr)

# Compute flow-sensitive per-block guarded string-var maps `eff` (empty map when no tag-2 guards exist).
# local
def xa_be_wasm_compute_eff(blks, nb, entry, reach, rpreds, sg):
    if al_num_eq(al_len(sg), 0):
        return {}
    else:
        return xa_be_wasm_eff_loop(blks, nb, entry, reach, rpreds, sg, map_put({}, entry, {}))

# Look up guard-proven string map for block `bn` (nil when absent or unreachable).
# local
def xa_be_wasm_blk_gm(bn, eff):
    v = eff.get(bn)
    if mapp(v):
        return v
    else:
        return None

# True when SSA var `v` is proven a string either unconditionally (`sm`) or on entry to the current block (`gm`).
# local
def xa_be_wasm_is_str_var_p(v, sm, gm):
    return (
        al_bool((not (sm.get(v) is None))) or
        (al_bool((not (gm is None))) and al_bool((not (gm.get(v) is None))))
    )

# True when every reachable incoming `(pred . args)` edge in `iedges` passes a string-proven var at index `k`.
# local
def xa_be_wasm_all_inc_str_p(iedges, k, sm, eff):
    if (iedges is None):
        return True
    elif al_truthy((
        lambda ie:
            (
                lambda op:
                    (
                        (
                            xa_be_wasm_is_str_var_p(xa_air_v_op_arg1(op), sm, xa_be_wasm_blk_gm(head(ie), eff))
                            if al_eq(xa_air_v_op_tag(op), sym("var"))
                            else None
                        )
                        if pairp(op)
                        else None
                    )
            )(nth(k, tail(ie)))
    )(head(iedges))):
        return xa_be_wasm_all_inc_str_p(tail(iedges), k, sm, eff)
    else:
        return None

# Check block parameters `ps` from index `k` against reachable incoming `iedges` and add all-string params to `sm`.
# local
def xa_be_wasm_bparam_loop(ps, k, iedges, sm, eff):
    if (ps is None):
        return sm
    else:
        pn = xa_air_v_param_name(head(ps))
        return xa_be_wasm_bparam_loop(tail(ps), al_wrap((k + 1)), iedges, (
            map_put(sm, pn, True)
            if ((sm.get(pn) is None) and al_truthy(xa_be_wasm_all_inc_str_p(iedges, k, sm, eff)))
            else sm
        ), eff)

# One pass marking block parameters of reachable non-entry, non-handler blocks whose every incoming edge carries a proven string.
# local
def xa_be_wasm_bparam_pass(blks, bi, nb, reach, in_cnt, rincs, eff, sm):
    if (bi >= nb):
        return sm
    else:
        b = xa_air_v_blk_at(blks, bi)
        bn = xa_air_blk_name(b)
        ps = xa_air_blk_params(b)
        ic = in_cnt.get(bn)
        iedges = (
            None
            if (al_num_eq(bi, 0) or
                (ps is None) or
                (reach.get(bn) is None) or
                (ic is None) or
                al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "handler")))
            else (
                lambda es:
                    (es if ((not (es is None)) and al_num_eq(xa_list_len(es), ic)) else None)
            )(rincs.get(bn))
        )
        return xa_be_wasm_bparam_pass(blks, al_wrap((bi + 1)), nb, reach, in_cnt, rincs, eff, (sm if (iedges is None) else xa_be_wasm_bparam_loop(ps, 0, iedges, sm, eff)))

# Propagate string-proven block parameters across reachable blocks to fixed point.
# local
def xa_be_wasm_bparam_strs(blks, nb, reach, in_cnt, rincs, eff, sm):
    sm1 = xa_be_wasm_bparam_pass(blks, 0, nb, reach, in_cnt, rincs, eff, sm)
    if (al_len(sm1) > al_len(sm)):
        return xa_be_wasm_bparam_strs(blks, nb, reach, in_cnt, rincs, eff, sm1)
    else:
        return sm1

# True when every operand in `ops` is a var proven string in `(sm, gm)`.
# local
def xa_be_wasm_all_str_ops_p(ops, sm, gm):
    if (ops is None):
        return True
    elif (al_eq(xa_air_v_op_tag(head(ops)), sym("var")) and
        al_truthy(xa_be_wasm_is_str_var_p(xa_air_v_op_arg1(head(ops)), sm, gm))):
        return xa_be_wasm_all_str_ops_p(tail(ops), sm, gm)
    else:
        return None

# Emit prefix `rt_wasm_print_str_sp` calls for `ops[0..len-2]` onto reversed `acc`, returning `(cons last-op acc)`.
# local
def xa_be_wasm_emit_print_sp_pfx(fd, ops, src, attrs, acc):
    if (tail(ops) is None):
        return cons(head(ops), acc)
    else:
        return xa_be_wasm_emit_print_sp_pfx(fd, tail(ops), src, attrs, cons(
            xa_air_mk_inst(
                None,
                "call.rt",
                [[sym("imm-sym"), "rt_wasm_print_str_sp"], [sym("imm-i"), fd], head(ops)],
                None,
                src,
                attrs
            ),
            acc
        ))

# Detect a tag-0 fixnum guard `((l.and (l.val.bits x) 7) == 0)` or `(!= 0)` in block `insts` for `cond-nm`.
# Returns `(cons var eq-p)` (`eq-p` true when `cond-nm` true implies fixnum, false when `cond-nm` false implies fixnum).
# local
def xa_be_wasm_blk_tag0_var(insts, i, n, cond_nm, bm, am, em):
    if (i >= n):
        return em.get(cond_nm)
    else:
        ins = xa_air_v_inst_at(insts, i)
        ds = xa_air_inst_dsts(ins)
        dn = (xa_air_v_dst_name(head(ds)) if (pairp(ds) and (tail(ds) is None)) else None)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        bm1 = (
            map_put(bm, dn, xa_air_v_op_arg1(head(args)))
            if (al_truthy(dn) and
                al_equal(op, "l.val.bits") and
                pairp(args) and
                al_eq(xa_air_v_op_tag(head(args)), sym("var")))
            else bm
        )
        am1 = (
            map_put(am, dn, bm1.get(xa_air_v_op_arg1(head(args))))
            if (al_truthy(dn) and
                al_equal(op, "l.and") and
                pairp(tail(args)) and
                al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(1, args)), 7) and
                al_truthy(bm1.get(xa_air_v_op_arg1(head(args)))))
            else am
        )
        em1 = (
            map_put(em, dn, cons(am1.get(xa_air_v_op_arg1(head(args))), al_equal(op, "l.eq")))
            if (al_truthy(dn) and
                (al_equal(op, "l.eq") or al_equal(op, "l.ne")) and
                pairp(tail(args)) and
                al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(1, args)), 0) and
                al_truthy(am1.get(xa_air_v_op_arg1(head(args)))))
            else em
        )
        return xa_be_wasm_blk_tag0_var(insts, al_wrap((i + 1)), n, cond_nm, bm1, am1, em1)

# Attach tag-0 fixnum guard vars strictly to single-predecessor guarded targets (`in-cnt[t] == 1`).
# local
def xa_be_wasm_seed_fix_guards(blks, bi, nb, entry, reach, in_cnt, fg):
    if (bi >= nb):
        return fg
    else:
        b = xa_air_v_blk_at(blks, bi)
        bn = xa_air_blk_name(b)
        if (reach.get(bn) is None):
            return xa_be_wasm_seed_fix_guards(blks, al_wrap((bi + 1)), nb, entry, reach, in_cnt, fg)
        else:
            tm = xa_air_blk_term(b)
            top = ("" if (tm is None) else str(xa_air_term_op(tm)))
            targs = (None if (tm is None) else xa_air_term_args(tm))
            fg1 = (
                (
                    lambda gv:
                        (
                            fg
                            if (gv is None)
                            else (
                                lambda tgt:
                                    (
                                        lambda oth:
                                            (
                                                lambda ic:
                                                    (
                                                        map_put(fg, tgt, head(gv))
                                                        if ((not al_equal(tgt, entry)) and
                                                            (not al_equal(tgt, bn)) and
                                                            (not al_equal(tgt, oth)) and
                                                            al_num_eq(ic, 1))
                                                        else fg
                                                    )
                                            )((lambda v: (0 if (v is None) else v))(in_cnt.get(tgt)))
                                    )(nth(1, (nth(2, targs) if al_truthy(tail(gv)) else nth(1, targs))))
                            )(nth(1, (nth(1, targs) if al_truthy(tail(gv)) else nth(2, targs))))
                        )
                )(xa_be_wasm_blk_tag0_var(xa_air_blk_insts(b), 0, xa_air_v_ninsts(xa_air_blk_insts(b)), xa_air_v_op_arg1(head(targs)), {}, {}, {}))
                if (al_equal(top, "br") and
                    (xa_list_len(targs) >= 3) and
                    al_eq(xa_air_v_op_tag(head(targs)), sym("var")) and
                    al_eq(head(nth(1, targs)), sym("blk-ref")) and
                    al_eq(head(nth(2, targs)), sym("blk-ref")))
                else fg
            )
            return xa_be_wasm_seed_fix_guards(blks, al_wrap((bi + 1)), nb, entry, reach, in_cnt, fg1)

# Rewrite string-proven `rt_b_print`/`rt_b_print_err` and string/fixnum `rt_b_str` calls in block instructions `i..n-1`.
# local
def xa_be_wasm_spec_insts(insts, i, n, sm, gm, fm, fgm, acc):
    if (i >= n):
        return acc
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        nm = (xa_air_v_callee_name(args) if al_equal(op, "call.rt") else None)
        cargs = (None if (nm is None) else tail(args))
        src = xa_air_inst_src(ins)
        at = xa_air_inst_attrs(ins)
        if (al_equal(nm, "rt_b_str") and
            al_num_eq(xa_list_len(cargs), 1) and
            al_truthy(xa_be_wasm_all_str_ops_p(cargs, sm, gm))):
            return xa_be_wasm_spec_insts(insts, al_wrap((i + 1)), n, sm, gm, fm, fgm, cons(xa_air_mk_inst(xa_air_inst_dsts(ins), "h.refine", cargs, xa_air_inst_facts(ins), src, at), acc))
        elif (al_equal(nm, "rt_b_str") and
            al_num_eq(xa_list_len(cargs), 1) and
            al_eq(xa_air_v_op_tag(head(cargs)), sym("var")) and
            (al_truthy(fm.get(xa_air_v_op_arg1(head(cargs)))) or
                ((not (fgm is None)) and al_truthy(fgm.get(xa_air_v_op_arg1(head(cargs))))))):
            return xa_be_wasm_spec_insts(insts, al_wrap((i + 1)), n, sm, gm, fm, fgm, cons(
                xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    "call.rt",
                    cons([sym("imm-sym"), "rt_b_number_to_string"], cargs),
                    xa_air_inst_facts(ins),
                    src,
                    at
                ),
                acc
            ))
        elif ((al_equal(nm, "rt_b_print") or al_equal(nm, "rt_b_print_err")) and
            al_truthy(xa_be_wasm_all_str_ops_p(cargs, sm, gm))):
            fd = (1 if al_equal(nm, "rt_b_print") else 2)
            if (cargs is None):
                return xa_be_wasm_spec_insts(insts, al_wrap((i + 1)), n, sm, gm, fm, fgm, cons(
                    xa_air_mk_inst(
                        xa_air_inst_dsts(ins),
                        "call.rt",
                        [[sym("imm-sym"), "rt_wasm_print_nl_fd"], [sym("imm-i"), fd]],
                        xa_air_inst_facts(ins),
                        src,
                        at
                    ),
                    acc
                ))
            else:
                pr = xa_be_wasm_emit_print_sp_pfx(fd, cargs, src, at, acc)
                return xa_be_wasm_spec_insts(insts, al_wrap((i + 1)), n, sm, gm, fm, fgm, cons(
                    xa_air_mk_inst(
                        xa_air_inst_dsts(ins),
                        "call.rt",
                        [[sym("imm-sym"), "rt_wasm_print_str_fd"], [sym("imm-i"), fd], head(pr)],
                        xa_air_inst_facts(ins),
                        src,
                        at
                    ),
                    tail(pr)
                ))
        else:
            return xa_be_wasm_spec_insts(insts, al_wrap((i + 1)), n, sm, gm, fm, fgm, cons(ins, acc))

# Rewrite all blocks of one function for flow-sensitive string-print and string/fixnum-`str` specialization.
# local
def xa_be_wasm_spec_blks(blks, bi, nb, reach, eff, feff, sm, fm, acc):
    if (bi >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        b = xa_air_v_blk_at(blks, bi)
        bn = xa_air_blk_name(b)
        gm = (None if (reach.get(bn) is None) else xa_be_wasm_blk_gm(bn, eff))
        fgm = (None if (reach.get(bn) is None) else xa_be_wasm_blk_gm(bn, feff))
        insts = xa_air_blk_insts(b)
        irev = xa_be_wasm_spec_insts(insts, 0, xa_air_v_ninsts(insts), sm, gm, fm, fgm, None)
        tm = xa_air_blk_term(b)
        top = ("" if (tm is None) else str(xa_air_term_op(tm)))
        targs = (None if (tm is None) else xa_air_term_args(tm))
        tnm = (xa_air_v_callee_name(targs) if al_equal(top, "tailcall.rt") else None)
        tcargs = (None if (tnm is None) else tail(targs))
        tat = (None if (tm is None) else xa_air_term_attrs(tm))
        tsrc = (None if (tm is None) else xa_air_term_src(tm))
        pair = (cons(irev, xa_air_mk_term("trap", [[sym("imm-sym"), "user_str"], nth(1, targs)], tsrc, tat)) if (al_equal(top, "trap") and
            al_num_eq(xa_list_len(targs), 2) and
            al_equal(str(xa_air_v_op_arg1(head(targs))), "user") and
            al_truthy(xa_be_wasm_all_str_ops_p(tail(targs), sm, gm))) else (cons(
            irev,
            xa_air_mk_term("tailcall.rt", cons([sym("imm-sym"), "rt_b_number_to_string"], tcargs), tsrc, tat)
        ) if (al_equal(tnm, "rt_b_str") and
            al_num_eq(xa_list_len(tcargs), 1) and
            al_eq(xa_air_v_op_tag(head(tcargs)), sym("var")) and
            (al_truthy(fm.get(xa_air_v_op_arg1(head(tcargs)))) or
                ((not (fgm is None)) and al_truthy(fgm.get(xa_air_v_op_arg1(head(tcargs))))))) else ((
            lambda fd:
                (
                    cons(
                        irev,
                        xa_air_mk_term(
                            "tailcall.rt",
                            [[sym("imm-sym"), "rt_wasm_print_nl_fd"], [sym("imm-i"), fd]],
                            tsrc,
                            tat
                        )
                    )
                    if (tcargs is None)
                    else (
                        lambda pr:
                            cons(
                                tail(pr),
                                xa_air_mk_term(
                                    "tailcall.rt",
                                    [[sym("imm-sym"), "rt_wasm_print_str_fd"], [sym("imm-i"), fd], head(pr)],
                                    tsrc,
                                    tat
                                )
                            )
                    )(xa_be_wasm_emit_print_sp_pfx(fd, tcargs, tsrc, None, irev))
                )
        )((1 if al_equal(tnm, "rt_b_print") else 2)) if ((al_equal(tnm, "rt_b_print") or al_equal(tnm, "rt_b_print_err")) and
            al_truthy(xa_be_wasm_all_str_ops_p(tcargs, sm, gm))) else cons(irev, tm))))
        return xa_be_wasm_spec_blks(blks, al_wrap((bi + 1)), nb, reach, eff, feff, sm, fm, cons(
            xa_air_mk_blk(
                xa_air_blk_id(b),
                bn,
                xa_air_blk_params(b),
                xa_air_list_to_vec(reverse(head(pair))),
                tail(pair),
                xa_air_blk_attrs(b)
            ),
            acc
        ))

# Seed `sm` and `fm` from proven closed-world parameter facts (`(kind string)` and `"fix"`) on `ps`.
# local
def xa_be_wasm_sf_seed_params(ps, sm, fm):
    if (ps is None):
        return cons(sm, fm)
    else:
        p = head(ps)
        pn = xa_air_v_param_name(p)
        fs = xa_air_v_param_facts(p)
        kf = xa_air_v_get_fact(fs, "kind")
        is_s = (pairp(kf) and al_equal(str(tail(kf)), "string"))
        is_f = xa_air_v_has_fact_p(fs, "fix")
        return xa_be_wasm_sf_seed_params(tail(ps), (map_put(sm, pn, True) if al_truthy(is_s) else sm), (map_put(fm, pn, True) if al_truthy(is_f) else fm))

# Apply flow-sensitive string-print and string/fixnum-`str` specialization across function list `fns`.
# local
def xa_be_wasm_spec_print_fns(fns, dm, acc):
    if (fns is None):
        return reverse(acc)
    else:
        fn = head(fns)
        blks = xa_air_fn_blocks(fn)
        nb = xa_air_v_nblks(blks)
        return xa_be_wasm_spec_print_fns(tail(fns), dm, cons(
            (
                fn
                if ((nb <= 0) or (not al_truthy(xa_be_wasm_fn_has_ps_p(blks, 0, nb))))
                else (
                    lambda entry:
                        (
                            lambda p0:
                                (
                                    lambda p1:
                                        (
                                            lambda st:
                                                (
                                                    lambda reach:
                                                        (
                                                            lambda rcfg:
                                                                (
                                                                    lambda sg:
                                                                        (
                                                                            lambda eff:
                                                                                (
                                                                                    lambda fg:
                                                                                        (
                                                                                            lambda feff:
                                                                                                (
                                                                                                    lambda sm:
                                                                                                        xa_air_mk_fn(
                                                                                                            xa_air_fn_name(fn),
                                                                                                            xa_air_fn_params(fn),
                                                                                                            xa_air_fn_rets(fn),
                                                                                                            xa_air_fn_effects(fn),
                                                                                                            xa_air_fn_caps(fn),
                                                                                                            xa_be_wasm_spec_blks(blks, 0, nb, reach, eff, feff, sm, nth(1, st), None),
                                                                                                            xa_air_fn_valtbl(fn),
                                                                                                            xa_air_fn_valord(fn),
                                                                                                            xa_air_fn_blkidx(fn),
                                                                                                            xa_air_fn_attrs(fn)
                                                                                                        )
                                                                                                )(xa_be_wasm_bparam_strs(blks, nb, reach, nth(0, rcfg), nth(2, rcfg), eff, nth(0, st)))
                                                                                        )(xa_be_wasm_compute_eff(blks, nb, entry, reach, nth(1, rcfg), fg))
                                                                                )(xa_be_wasm_seed_fix_guards(blks, 0, nb, entry, reach, nth(0, rcfg), {}))
                                                                        )(xa_be_wasm_compute_eff(blks, nb, entry, reach, nth(1, rcfg), sg))
                                                                )(xa_be_wasm_seed_guards(blks, 0, nb, entry, reach, nth(0, rcfg), {}))
                                                        )(xa_be_wasm_build_reach_cfg(blks, 0, nb, reach, nth(3, st), {}, {}, {}))
                                                )(xa_be_wasm_cfg_reach([entry], {}, nth(3, st)))
                                        )(xa_be_wasm_sf_blks(blks, 0, nb, dm, head(p1), tail(p1), {}, {}))
                                )(xa_be_wasm_sf_seed_params(xa_air_blk_params(xa_air_v_blk_at(blks, 0)), head(p0), tail(p0)))
                        )(xa_be_wasm_sf_seed_params(xa_air_fn_params(fn), {}, {}))
                )(xa_air_blk_name(xa_air_v_blk_at(blks, 0)))
            ),
            acc
        ))

# Specialize statically-proven all-string `rt_b_print`/`rt_b_print_err` and fixnum `rt_b_str` calls in user `lmod`.
def xa_be_wasm_spec_print_mod(lmod, dm):
    return xa_air_mk_mod(
        xa_air_mod_name(lmod),
        xa_air_mod_data(lmod),
        xa_be_wasm_spec_print_fns(xa_air_mod_funcs(lmod), dm, None),
        xa_air_mod_attrs(lmod)
    )

# True when `fn` mentions any `rt_b_f64` direct call or tail call.
# local
def xa_be_wasm_fn_has_f64_p(blks, bi, nb):
    if (bi >= nb):
        return None
    else:
        b = xa_air_v_blk_at(blks, bi)
        tm = xa_air_blk_term(b)
        tn = (
            xa_air_v_callee_name(xa_air_term_args(tm))
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "tailcall.rt"))
            else None
        )
        if (al_equal(tn, "rt_b_f64") or
            al_truthy(xa_be_wasm_insts_has_f64_p(xa_air_blk_insts(b), 0, xa_air_v_ninsts(xa_air_blk_insts(b))))):
            return True
        else:
            return xa_be_wasm_fn_has_f64_p(blks, al_wrap((bi + 1)), nb)

# Helper for `xa-be-wasm-fn-has-f64-p` over block instructions `i..n-1`.
# local
def xa_be_wasm_insts_has_f64_p(insts, i, n):
    if (i >= n):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        cn = (
            xa_air_v_callee_name(xa_air_inst_args(ins))
            if al_equal(str(xa_air_inst_op(ins)), "call.rt")
            else None
        )
        if al_equal(cn, "rt_b_f64"):
            return True
        else:
            return xa_be_wasm_insts_has_f64_p(insts, al_wrap((i + 1)), n)

# True when a normalized or raw type descriptor denotes a non-string numeric type (`i64`/`int`/`f64`/`num`).
# local
def xa_be_wasm_num_ty_p(t0):
    if al_equal(t0, 1):
        return True
    elif stringp(t0):
        return xa_str_in(string_downcase(t0), "i64", "int", "integer", "f64", "float", "num", "fix", "fixnum")
    elif (symbolp(t0) and (not (t0 is None))):
        return xa_str_in(string_downcase(str(t0)), "i64", "int", "integer", "f64", "float", "num", "fix", "fixnum")
    else:
        return None

# Collect AIR parameter names declared as `(vec T)` with numeric `T` under `--strict-types`.
# local
def xa_be_wasm_num_vec_params_loop(aps, rts, acc):
    if ((aps is None) or (rts is None)):
        return acc
    else:
        ap = xa_air_v_param_name(head(aps))
        rt = head(rts)
        is_nv = (
            (
                (
                    (
                        (xa_be_wasm_num_ty_p(nth(1, rt)) if al_equal(string_downcase(str(head(rt))), "vec") else None)
                        if symbolp(head(rt))
                        else None
                    )
                    if (tail(tail(rt)) is None)
                    else None
                )
                if pairp(tail(rt))
                else None
            )
            if pairp(rt)
            else None
        )
        return xa_be_wasm_num_vec_params_loop(tail(aps), tail(rts), (map_put(acc, ap, True) if al_truthy(is_nv) else acc))

# Return map of parameter names in `fn` statically declared `(vec <num>)` under `--strict-types`.
# local
def xa_be_wasm_num_vec_params(fn, cmod):
    tt = (None if (cmod is None) else xa_cmod_typtbl(cmod))
    st0 = (None if (tt is None) else head(tail(tt)))
    grec = (
        xa_sb_get_val((" ?gfn:" + string_downcase(xa_air_fn_name(fn))), st0)
        if ((not (st0 is None)) and al_truthy(xa_cmod_strict_types_p(cmod)))
        else None
    )
    if (pairp(grec) and pairp(head(grec))):
        return xa_be_wasm_num_vec_params_loop(xa_air_fn_params(fn), head(grec), {})
    else:
        return {}

# Look up ADT variant field-type list for tagged fixnum `tag-w` (`tagk = tag-w >> 3`) in `st0`, else nil.
# local
def xa_be_wasm_adt_ftypes(tag_w, st0):
    if ((st0 is None) or (not al_num_eq((tag_w & 7), 0))):
        return None
    else:
        tagk = (tag_w >> 3)
        dstr = xa_sb_get_val(("datatag:" + str(tagk)), st0)
        if (dstr is None):
            return None
        else:
            dhit = xa_sb_get_val(("data:" + al_sub(dstr, 7, al_len(dstr))), st0)
            if (dhit is None):
                return None
            else:
                idx = al_wrap((tagk - head(dhit)))
                vmeta = nth(1, dhit)
                if ((idx >= 0) and (idx < xa_list_len(vmeta))):
                    return nth(3, nth(idx, vmeta))
                else:
                    return None

# Collect `(val -> src-vec)` map for `l.load (imm-type "val") src 11` (plain-vec slot 0) and `l.load (imm-type "val") src 3`
# (record slot 0; excludes `(len v)` which is `l.load (imm-type "i64") src 3`), plus `(val -> imm-i)` map.
# local
def xa_be_wasm_collect_tag_loads_insts(insts, i, n, lm, km):
    if (i >= n):
        return cons(lm, km)
    else:
        ins = xa_air_v_inst_at(insts, i)
        ds = xa_air_inst_dsts(ins)
        if ((ds is None) or pairp(tail(ds))):
            return xa_be_wasm_collect_tag_loads_insts(insts, al_wrap((i + 1)), n, lm, km)
        else:
            dn = xa_air_v_dst_name(head(ds))
            op = str(xa_air_inst_op(ins))
            args = xa_air_inst_args(ins)
            lm1 = (
                map_put(lm, dn, xa_air_v_op_arg1(nth(1, args)))
                if (al_equal(op, "l.load") and
                    (xa_list_len(args) >= 3) and
                    al_eq(xa_air_v_op_tag(nth(0, args)), sym("imm-type")) and
                    al_equal(xa_air_v_op_arg1(nth(0, args)), "val") and
                    al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
                    al_eq(xa_air_v_op_tag(nth(2, args)), sym("imm-i")) and
                    al_truthy((lambda off: (al_equal(off, 11) or al_equal(off, 3)))(xa_air_v_op_arg1(nth(2, args)))))
                else lm
            )
            km1 = (
                map_put(km, dn, xa_air_v_op_arg1(head(args)))
                if (al_equal(op, "h.const") and
                    pairp(args) and
                    al_eq(xa_air_v_op_tag(head(args)), sym("imm-i")) and
                    numberp(xa_air_v_op_arg1(head(args))) and
                    (not f64p(xa_air_v_op_arg1(head(args)))))
                else km
            )
            return xa_be_wasm_collect_tag_loads_insts(insts, al_wrap((i + 1)), n, lm1, km1)

# Collect slot-0 load map `lm` and integer constant map `km` across all reachable blocks.
# local
def xa_be_wasm_collect_tag_loads_blks(blks, bi, nb, reach, lm, km):
    if (bi >= nb):
        return cons(lm, km)
    else:
        b = xa_air_v_blk_at(blks, bi)
        pr = (
            cons(lm, km)
            if (reach.get(xa_air_blk_name(b)) is None)
            else xa_be_wasm_collect_tag_loads_insts(xa_air_blk_insts(b), 0, xa_air_v_ninsts(xa_air_blk_insts(b)), lm, km)
        )
        return xa_be_wasm_collect_tag_loads_blks(blks, al_wrap((bi + 1)), nb, reach, head(pr), tail(pr))

# Return common source var `src` if every incoming edge in `iedges` passes a slot-0 load of `src` at index `k`, else nil.
# local
def xa_be_wasm_common_tag_src(iedges, k, lm, acc):
    if (iedges is None):
        return acc
    else:
        op = nth(k, tail(head(iedges)))
        src = (
            lm.get(xa_air_v_op_arg1(op))
            if (pairp(op) and al_eq(xa_air_v_op_tag(op), sym("var")))
            else None
        )
        if (src is None):
            return None
        elif (acc is None):
            return xa_be_wasm_common_tag_src(tail(iedges), k, lm, src)
        elif al_equal(acc, src):
            return xa_be_wasm_common_tag_src(tail(iedges), k, lm, acc)
        else:
            return None

# Extend slot-0 load map `lm` with block parameters of non-handler blocks whose every incoming edge carries a slot-0 load of the same var.
# local
def xa_be_wasm_bparam_tag_loads(blks, bi, nb, reach, in_cnt, rincs, lm):
    if (bi >= nb):
        return lm
    else:
        b = xa_air_v_blk_at(blks, bi)
        bn = xa_air_blk_name(b)
        ps = xa_air_blk_params(b)
        ic = in_cnt.get(bn)
        iedges = (
            None
            if (al_num_eq(bi, 0) or
                (ps is None) or
                (reach.get(bn) is None) or
                (ic is None) or
                al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "handler")))
            else (
                lambda es:
                    (es if ((not (es is None)) and al_num_eq(xa_list_len(es), ic)) else None)
            )(rincs.get(bn))
        )
        lm1 = (
            (
                lambda src:
                    (lm if (src is None) else map_put(lm, xa_air_v_param_name(head(ps)), src))
            )(xa_be_wasm_common_tag_src(iedges, 0, lm, None))
            if ((not (iedges is None)) and (tail(ps) is None))
            else lm
        )
        return xa_be_wasm_bparam_tag_loads(blks, al_wrap((bi + 1)), nb, reach, in_cnt, rincs, lm1)

# Scan block instructions for tag-0 fixnum guard (`(l.eq (l.and (l.val.bits v) 7) 0)`) or ADT variant tag check
# (`(l.eq (l.val.bits tag_v) tag-w)` where `tag_v` is a slot-0 load of `sv` in `lm`), returning `(cons 'fix v)` or
# `(cons 'adt (cons sv ftypes))` or nil.
# local
def xa_be_wasm_blk_num_guard(insts, i, n, cond_nm, st0, lm, bm, am, em):
    if (i >= n):
        return em.get(cond_nm)
    else:
        ins = xa_air_v_inst_at(insts, i)
        ds = xa_air_inst_dsts(ins)
        dn = (xa_air_v_dst_name(head(ds)) if (pairp(ds) and (tail(ds) is None)) else None)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        bm1 = (
            map_put(bm, dn, xa_air_v_op_arg1(head(args)))
            if (al_truthy(dn) and
                al_equal(op, "l.val.bits") and
                pairp(args) and
                al_eq(xa_air_v_op_tag(head(args)), sym("var")))
            else bm
        )
        am1 = (
            map_put(am, dn, bm1.get(xa_air_v_op_arg1(head(args))))
            if (al_truthy(dn) and
                al_equal(op, "l.and") and
                pairp(tail(args)) and
                al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
                al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) and
                al_equal(xa_air_v_op_arg1(nth(1, args)), 7) and
                al_truthy(bm1.get(xa_air_v_op_arg1(head(args)))))
            else am
        )
        em1 = (map_put(em, dn, cons(sym("fix"), am1.get(xa_air_v_op_arg1(head(args))))) if (al_truthy(dn) and
            al_equal(op, "l.eq") and
            pairp(tail(args)) and
            al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) and
            al_equal(xa_air_v_op_arg1(nth(1, args)), 0) and
            al_truthy(am1.get(xa_air_v_op_arg1(head(args))))) else ((
            lambda bv:
                (
                    lambda sv:
                        (
                            lambda fts:
                                (em if (fts is None) else map_put(em, dn, cons(sym("adt"), cons(sv, fts))))
                        )(xa_be_wasm_adt_ftypes(xa_air_v_op_arg1(nth(1, args)), st0))
                )(lm.get(bv))
        )(bm1.get(xa_air_v_op_arg1(head(args)))) if (al_truthy(dn) and
            (not (st0 is None)) and
            al_equal(op, "l.eq") and
            pairp(tail(args)) and
            al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")) and
            al_truthy((
                lambda bv:
                    (al_bool((not (bv is None))) and al_bool((not (lm.get(bv) is None))))
            )(bm1.get(xa_air_v_op_arg1(head(args)))))) else em))
        return xa_be_wasm_blk_num_guard(insts, al_wrap((i + 1)), n, cond_nm, st0, lm, bm1, am1, em1)

# Scan block instructions for a `call.rt rt_b_fx_eq/lt/gt/le/ge` whose argument `v` is proven fixnum on normal return.
# local
def xa_be_wasm_blk_fxcall_var(insts, i, n):
    if (i >= n):
        return None
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        cn = (xa_air_v_callee_name(args) if al_equal(op, "call.rt") else None)
        if ((not (cn is None)) and
            al_truthy(xa_str_in(cn, "rt_b_fx_eq", "rt_b_fx_lt", "rt_b_fx_gt", "rt_b_fx_le", "rt_b_fx_ge")) and
            (xa_list_len(args) >= 2) and
            al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))):
            return xa_air_v_op_arg1(nth(1, args))
        else:
            return xa_be_wasm_blk_fxcall_var(insts, al_wrap((i + 1)), n)

# Seed single-predecessor successor `sn` with fixnum var `fxv` if not entry/self and not already guarded.
# local
def xa_be_wasm_seed_succ_fx(fg, sn, entry, bn, in_cnt, fxv):
    if ((fxv is None) or al_equal(sn, entry) or al_equal(sn, bn) or (not (fg.get(sn) is None))):
        return fg
    else:
        ic = (lambda v: (0 if (v is None) else v))(in_cnt.get(sn))
        if al_num_eq(ic, 1):
            return map_put(fg, sn, fxv)
        else:
            return fg

# Seed single-predecessor true-branch targets with tag-0 fixnum guards (`fg`) and ADT variant guards (`ag`),
# plus single-predecessor successors of blocks calling trapping `rt_b_fx_*` comparisons (never the block entry itself).
# local
def xa_be_wasm_seed_num_guards(blks, bi, nb, entry, reach, in_cnt, st0, lm, fg, ag):
    if (bi >= nb):
        return cons(fg, ag)
    else:
        b = xa_air_v_blk_at(blks, bi)
        bn = xa_air_blk_name(b)
        if (reach.get(bn) is None):
            return xa_be_wasm_seed_num_guards(blks, al_wrap((bi + 1)), nb, entry, reach, in_cnt, st0, lm, fg, ag)
        else:
            insts = xa_air_blk_insts(b)
            ni = xa_air_v_ninsts(insts)
            fxv = xa_be_wasm_blk_fxcall_var(insts, 0, ni)
            tm = xa_air_blk_term(b)
            top = ("" if (tm is None) else str(xa_air_term_op(tm)))
            targs = (None if (tm is None) else xa_air_term_args(tm))
            res = ((
                lambda tn:
                    (
                        lambda fn:
                            (
                                lambda ic:
                                    (
                                        lambda pr0:
                                            (
                                                lambda fg1:
                                                    (lambda fg2: cons(fg2, tail(pr0)))(xa_be_wasm_seed_succ_fx(fg1, fn, entry, bn, in_cnt, fxv))
                                            )(xa_be_wasm_seed_succ_fx(head(pr0), tn, entry, bn, in_cnt, fxv))
                                    )((
                                            (
                                                lambda g:
                                                    (cons(fg, ag) if (g is None) else (cons(map_put(fg, tn, tail(g)), ag) if al_eq(head(g), sym("fix")) else cons(fg, map_put(ag, tn, tail(g)))))
                                            )(xa_be_wasm_blk_num_guard(insts, 0, ni, xa_air_v_op_arg1(head(targs)), st0, lm, {}, {}, {}))
                                            if ((not al_equal(tn, entry)) and
                                                (not al_equal(tn, bn)) and
                                                (not al_equal(tn, fn)) and
                                                al_num_eq(ic, 1))
                                            else cons(fg, ag)
                                        ))
                            )((lambda v: (0 if (v is None) else v))(in_cnt.get(tn)))
                    )(nth(1, nth(2, targs)))
            )(nth(1, nth(1, targs))) if (al_equal(top, "br") and
                (xa_list_len(targs) >= 3) and
                al_eq(xa_air_v_op_tag(head(targs)), sym("var")) and
                al_eq(head(nth(1, targs)), sym("blk-ref")) and
                al_eq(head(nth(2, targs)), sym("blk-ref"))) else (cons(xa_be_wasm_seed_succ_fx(fg, nth(1, head(targs)), entry, bn, in_cnt, fxv), ag) if (al_equal(top, "jmp") and pairp(targs) and al_eq(head(head(targs)), sym("blk-ref"))) else cons(fg, ag)))
            return xa_be_wasm_seed_num_guards(blks, al_wrap((bi + 1)), nb, entry, reach, in_cnt, st0, lm, head(res), tail(res))

# Collect numeric-proven SSA defs in block `bn` (given `nvp`, `km`, and dominating ADT variant guard map `agm`) into `nm`.
# local
def xa_be_wasm_nm_insts(insts, i, n, nvp, km, agm, nm):
    if (i >= n):
        return cons(nm, nvp)
    else:
        ins = xa_air_v_inst_at(insts, i)
        ds = xa_air_inst_dsts(ins)
        if ((ds is None) or pairp(tail(ds))):
            return xa_be_wasm_nm_insts(insts, al_wrap((i + 1)), n, nvp, km, agm, nm)
        else:
            dn = xa_air_v_dst_name(head(ds))
            op = str(xa_air_inst_op(ins))
            args = xa_air_inst_args(ins)
            nvp1 = (
                map_put(nvp, dn, True)
                if (al_equal(op, "h.refine") and
                    pairp(args) and
                    al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
                    (not (nvp.get(xa_air_v_op_arg1(head(args))) is None)))
                else nvp
            )
            fk = xa_air_h2l_extract_fact_kind(xa_air_inst_facts(ins))
            is_n = (
                True
                if al_equal(fk, "fix")
                else (
                    True
                    if al_equal(fk, "bigint")
                    else (
                        True
                        if al_equal(fk, "f64")
                        else (
                            True
                            if al_equal(op, "l.fix.word")
                            else al_or(
                                (
                                    (
                                        (
                                            (
                                                (
                                                    lambda srcv, off:
                                                        (
                                                            True
                                                            if ((not (nvp1.get(srcv) is None)) and (off >= 3))
                                                            else (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                lambda fts:
                                                                                    (
                                                                                        lambda k:
                                                                                            ((xa_be_wasm_num_ty_p(nth(k, fts)) if (k < xa_list_len(fts)) else None) if (k >= 0) else None)
                                                                                    )((al_wrap((off - 19)) >> 3))
                                                                            )(agm.get(srcv))
                                                                            if al_num_eq((al_wrap((off - 19)) & 7), 0)
                                                                            else None
                                                                        )
                                                                        if (off >= 19)
                                                                        else None
                                                                    )
                                                                    if (not (agm.get(srcv) is None))
                                                                    else None
                                                                )
                                                                if (not (agm is None))
                                                                else None
                                                            )
                                                        )
                                                )(xa_air_v_op_arg1(nth(1, args)), xa_air_v_op_arg1(nth(2, args)))
                                                if al_eq(xa_air_v_op_tag(nth(2, args)), sym("imm-i"))
                                                else None
                                            )
                                            if al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))
                                            else None
                                        )
                                        if (xa_list_len(args) >= 3)
                                        else None
                                    )
                                    if al_equal(op, "l.load")
                                    else None
                                ),
                                lambda: (
                                    True
                                    if (al_equal(op, "l.loadx") and
                                        (xa_list_len(args) >= 2) and
                                        al_eq(xa_air_v_op_tag(nth(1, args)), sym("var")) and
                                        (not (nvp1.get(xa_air_v_op_arg1(nth(1, args))) is None)))
                                    else (
                                        (
                                            (
                                                (
                                                    (
                                                        lambda srcv:
                                                            (
                                                                True
                                                                if (not (nvp1.get(srcv) is None))
                                                                else (
                                                                    (
                                                                        (
                                                                            (
                                                                                lambda iv:
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                lambda fts, k:
                                                                                                    (xa_be_wasm_num_ty_p(nth(k, fts)) if (k < xa_list_len(fts)) else None)
                                                                                            )(agm.get(srcv), al_wrap((iv - 1)))
                                                                                            if (iv >= 1)
                                                                                            else None
                                                                                        )
                                                                                        if numberp(iv)
                                                                                        else None
                                                                                    )
                                                                            )(km.get(xa_air_v_op_arg1(nth(2, args))))
                                                                            if al_eq(xa_air_v_op_tag(nth(2, args)), sym("var"))
                                                                            else None
                                                                        )
                                                                        if (not (agm.get(srcv) is None))
                                                                        else None
                                                                    )
                                                                    if (not (agm is None))
                                                                    else None
                                                                )
                                                            )
                                                    )(xa_air_v_op_arg1(nth(1, args)))
                                                    if al_eq(xa_air_v_op_tag(nth(1, args)), sym("var"))
                                                    else None
                                                )
                                                if al_equal(xa_air_v_callee_name(args), "rt_b_vec_ref")
                                                else None
                                            )
                                            if (xa_list_len(args) >= 3)
                                            else None
                                        )
                                        if al_equal(op, "call.rt")
                                        else None
                                    )
                                )
                            )
                        )
                    )
                )
            )
            return xa_be_wasm_nm_insts(insts, al_wrap((i + 1)), n, nvp1, km, agm, (map_put(nm, dn, True) if al_truthy(is_n) else nm))

# True when every key in `ks` maps to an `equal` value in `m1` and `m2` (value-aware map equality for ADT fact maps).
# local
def xa_be_wasm_ag_map_vals_eq_p(ks, m1, m2):
    if (ks is None):
        return True
    elif al_equal(m1.get(head(ks)), m2.get(head(ks))):
        return xa_be_wasm_ag_map_vals_eq_p(tail(ks), m1, m2)
    else:
        return None

# True when two ADT variant maps have identical keys and equal field-type lists.
# local
def xa_be_wasm_ag_map_eq_p(m1, m2):
    return (
        xa_be_wasm_ag_map_vals_eq_p(map_keys(m1), m1, m2)
        if al_num_eq(al_len(m1), al_len(m2))
        else None
    )

# Intersect two dominating ADT variant maps `m1` and `m2`, retaining a key ONLY when both agree on the exact field-type list.
# local
def xa_be_wasm_ag_inter(ks, m1, m2, acc):
    if (ks is None):
        return acc
    else:
        k = head(ks)
        v1 = m1.get(k)
        v2 = m2.get(k)
        return xa_be_wasm_ag_inter(tail(ks), m1, m2, (map_put(acc, k, v1) if ((not (v2 is None)) and al_equal(v1, v2)) else acc))

# Intersect predecessor ADT maps across `preds` in `eff` (missing entry = `'top`).
# local
def xa_be_wasm_ag_pred_inter(preds, eff, acc):
    if (preds is None):
        return acc
    else:
        pv = eff.get(head(preds))
        if (pv is None):
            return xa_be_wasm_ag_pred_inter(tail(preds), eff, acc)
        elif al_eq(acc, sym("top")):
            return xa_be_wasm_ag_pred_inter(tail(preds), eff, pv)
        else:
            return xa_be_wasm_ag_pred_inter(tail(preds), eff, xa_be_wasm_ag_inter(map_keys(acc), acc, pv, {}))

# One forward pass for per-block dominating ADT variant maps.
# local
def xa_be_wasm_ag_pass(blks, bi, nb, entry, reach, rpreds, ag, eff, changed):
    if (bi >= nb):
        return cons(eff, changed)
    else:
        bn = xa_air_blk_name(xa_air_v_blk_at(blks, bi))
        if (al_equal(bn, entry) or (reach.get(bn) is None)):
            return xa_be_wasm_ag_pass(blks, al_wrap((bi + 1)), nb, entry, reach, rpreds, ag, eff, changed)
        else:
            inter = xa_be_wasm_ag_pred_inter(rpreds.get(bn), eff, sym("top"))
            if al_eq(inter, sym("top")):
                return xa_be_wasm_ag_pass(blks, al_wrap((bi + 1)), nb, entry, reach, rpreds, ag, eff, changed)
            else:
                gv = ag.get(bn)
                nxt = (inter if (gv is None) else map_put(inter, head(gv), tail(gv)))
                old = eff.get(bn)
                diff = (al_bool((old is None)) or al_bool((not al_truthy(xa_be_wasm_ag_map_eq_p(old, nxt)))))
                return xa_be_wasm_ag_pass(blks, al_wrap((bi + 1)), nb, entry, reach, rpreds, ag, (map_put(eff, bn, nxt) if al_truthy(diff) else eff), (changed if al_truthy(changed) else diff))

# Iterate ADT variant must-analysis to fixed point.
# local
def xa_be_wasm_ag_loop(blks, nb, entry, reach, rpreds, ag, eff):
    pr = xa_be_wasm_ag_pass(blks, 0, nb, entry, reach, rpreds, ag, eff, None)
    if al_truthy(tail(pr)):
        return xa_be_wasm_ag_loop(blks, nb, entry, reach, rpreds, ag, head(pr))
    else:
        return head(pr)

# Collect numeric-proven SSA defs across all reachable blocks into `nm`.
# local
def xa_be_wasm_nm_blks(blks, bi, nb, reach, nvp, km, ag_eff, nm):
    if (bi >= nb):
        return nm
    else:
        b = xa_air_v_blk_at(blks, bi)
        bn = xa_air_blk_name(b)
        pr = (
            cons(nm, nvp)
            if (reach.get(bn) is None)
            else xa_be_wasm_nm_insts(xa_air_blk_insts(b), 0, xa_air_v_ninsts(xa_air_blk_insts(b)), nvp, km, xa_be_wasm_blk_gm(bn, ag_eff), nm)
        )
        return xa_be_wasm_nm_blks(blks, al_wrap((bi + 1)), nb, reach, tail(pr), km, ag_eff, head(pr))

# Rewrite `call.rt rt_b_f64 v` -> `call.rt rt_wasm_f64_from_num v` in instructions `i..n-1` when `v` is proven numeric.
# Adds trapping `rt_b_fx_*` fixnum facts to `fgm` strictly AFTER visiting the call so earlier `(f64 x)` never sees them.
# Returns `(cons rev-insts fgm-out)`.
# local
def xa_be_wasm_spec_f64_insts(insts, i, n, nm, fgm, acc):
    if (i >= n):
        return cons(acc, fgm)
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        args = xa_air_inst_args(ins)
        cn = (xa_air_v_callee_name(args) if al_equal(op, "call.rt") else None)
        cargs = (None if (cn is None) else tail(args))
        fgm1 = (
            map_put(({} if (fgm is None) else fgm), xa_air_v_op_arg1(head(cargs)), True)
            if ((not (cn is None)) and
                al_truthy(xa_str_in(cn, "rt_b_fx_eq", "rt_b_fx_lt", "rt_b_fx_gt", "rt_b_fx_le", "rt_b_fx_ge")) and
                pairp(cargs) and
                al_eq(xa_air_v_op_tag(head(cargs)), sym("var")))
            else fgm
        )
        if (al_equal(cn, "rt_b_f64") and
            al_num_eq(xa_list_len(cargs), 1) and
            al_eq(xa_air_v_op_tag(head(cargs)), sym("var")) and
            al_truthy(xa_be_wasm_is_str_var_p(xa_air_v_op_arg1(head(cargs)), nm, fgm))):
            return xa_be_wasm_spec_f64_insts(insts, al_wrap((i + 1)), n, nm, fgm1, cons(
                xa_air_mk_inst(
                    xa_air_inst_dsts(ins),
                    "call.rt",
                    cons([sym("imm-sym"), "rt_wasm_f64_from_num"], cargs),
                    xa_air_inst_facts(ins),
                    xa_air_inst_src(ins),
                    xa_air_inst_attrs(ins)
                ),
                acc
            ))
        else:
            return xa_be_wasm_spec_f64_insts(insts, al_wrap((i + 1)), n, nm, fgm1, cons(ins, acc))

# Rewrite all blocks of one function for numeric `(f64 x)` specialization.
# local
def xa_be_wasm_spec_f64_blks(blks, bi, nb, reach, fg_eff, nm, acc):
    if (bi >= nb):
        return xa_air_list_to_vec(reverse(acc))
    else:
        b = xa_air_v_blk_at(blks, bi)
        bn = xa_air_blk_name(b)
        fgm = (None if (reach.get(bn) is None) else xa_be_wasm_blk_gm(bn, fg_eff))
        insts = xa_air_blk_insts(b)
        pr = xa_be_wasm_spec_f64_insts(insts, 0, xa_air_v_ninsts(insts), nm, fgm, None)
        irev = head(pr)
        fgm_out = tail(pr)
        tm = xa_air_blk_term(b)
        top = ("" if (tm is None) else str(xa_air_term_op(tm)))
        targs = (None if (tm is None) else xa_air_term_args(tm))
        tnm = (xa_air_v_callee_name(targs) if al_equal(top, "tailcall.rt") else None)
        tcargs = (None if (tnm is None) else tail(targs))
        tm1 = (
            xa_air_mk_term(
                "tailcall.rt",
                cons([sym("imm-sym"), "rt_wasm_f64_from_num"], tcargs),
                xa_air_term_src(tm),
                xa_air_term_attrs(tm)
            )
            if (al_equal(tnm, "rt_b_f64") and
                al_num_eq(xa_list_len(tcargs), 1) and
                al_eq(xa_air_v_op_tag(head(tcargs)), sym("var")) and
                al_truthy(xa_be_wasm_is_str_var_p(xa_air_v_op_arg1(head(tcargs)), nm, fgm_out)))
            else tm
        )
        return xa_be_wasm_spec_f64_blks(blks, al_wrap((bi + 1)), nb, reach, fg_eff, nm, cons(
            xa_air_mk_blk(
                xa_air_blk_id(b),
                bn,
                xa_air_blk_params(b),
                xa_air_list_to_vec(reverse(irev)),
                tm1,
                xa_air_blk_attrs(b)
            ),
            acc
        ))

# True when every reachable incoming `(pred . args)` edge passes a var in `nvp` (or `pn` itself on a back-edge).
# local
def xa_be_wasm_all_inc_nvp_p(iedges, k, pn, nvp):
    if (iedges is None):
        return True
    elif al_truthy((
        lambda op:
            (
                (
                    (lambda vn: (al_equal(vn, pn) or al_bool((not (nvp.get(vn) is None)))))(xa_air_v_op_arg1(op))
                    if al_eq(xa_air_v_op_tag(op), sym("var"))
                    else None
                )
                if pairp(op)
                else None
            )
    )(nth(k, tail(head(iedges))))):
        return xa_be_wasm_all_inc_nvp_p(tail(iedges), k, pn, nvp)
    else:
        return None

# Check block parameters `ps` from index `k` against incoming edges and add invariant `nvp` params (handles self-loops).
# local
def xa_be_wasm_bparam_nvp_loop(ps, k, iedges, nvp):
    if (ps is None):
        return nvp
    else:
        pn = xa_air_v_param_name(head(ps))
        return xa_be_wasm_bparam_nvp_loop(tail(ps), al_wrap((k + 1)), iedges, (
            map_put(nvp, pn, True)
            if ((nvp.get(pn) is None) and al_truthy(xa_be_wasm_all_inc_nvp_p(iedges, k, pn, nvp)))
            else nvp
        ))

# One pass propagating loop-invariant `(vec <num>)` block params across reachable non-handler blocks.
# local
def xa_be_wasm_bparam_nvp_pass(blks, bi, nb, reach, in_cnt, rincs, nvp):
    if (bi >= nb):
        return nvp
    else:
        b = xa_air_v_blk_at(blks, bi)
        bn = xa_air_blk_name(b)
        ps = xa_air_blk_params(b)
        ic = in_cnt.get(bn)
        iedges = (
            None
            if (al_num_eq(bi, 0) or
                (ps is None) or
                (reach.get(bn) is None) or
                (ic is None) or
                al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(b), "handler")))
            else (
                lambda es:
                    (es if ((not (es is None)) and al_num_eq(xa_list_len(es), ic)) else None)
            )(rincs.get(bn))
        )
        return xa_be_wasm_bparam_nvp_pass(blks, al_wrap((bi + 1)), nb, reach, in_cnt, rincs, (nvp if (iedges is None) else xa_be_wasm_bparam_nvp_loop(ps, 0, iedges, nvp)))

# Propagate `(vec <num>)` block params to fixed point (including tail-recursive loop headers).
# local
def xa_be_wasm_bparam_nvps(blks, nb, reach, in_cnt, rincs, nvp):
    nvp1 = xa_be_wasm_bparam_nvp_pass(blks, 0, nb, reach, in_cnt, rincs, nvp)
    if (al_len(nvp1) > al_len(nvp)):
        return xa_be_wasm_bparam_nvps(blks, nb, reach, in_cnt, rincs, nvp1)
    else:
        return nvp1

# Apply flow-sensitive numeric `(f64 x)` specialization across function list `fns`.
# local
def xa_be_wasm_spec_f64_fns(fns, cmod, st0, acc):
    if (fns is None):
        return reverse(acc)
    else:
        fn = head(fns)
        blks = xa_air_fn_blocks(fn)
        nb = xa_air_v_nblks(blks)
        return xa_be_wasm_spec_f64_fns(tail(fns), cmod, st0, cons(
            (
                fn
                if ((nb <= 0) or (not al_truthy(xa_be_wasm_fn_has_f64_p(blks, 0, nb))))
                else (
                    lambda entry:
                        (
                            lambda st:
                                (
                                    lambda reach:
                                        (
                                            lambda rcfg:
                                                (
                                                    lambda tl:
                                                        (
                                                            lambda lm:
                                                                (
                                                                    lambda km:
                                                                        (
                                                                            lambda gs:
                                                                                (
                                                                                    lambda fg_eff:
                                                                                        (
                                                                                            lambda ag_eff:
                                                                                                (
                                                                                                    lambda nvp0:
                                                                                                        (
                                                                                                            lambda nvp:
                                                                                                                (
                                                                                                                    lambda nm0:
                                                                                                                        (
                                                                                                                            lambda nm:
                                                                                                                                xa_air_mk_fn(
                                                                                                                                    xa_air_fn_name(fn),
                                                                                                                                    xa_air_fn_params(fn),
                                                                                                                                    xa_air_fn_rets(fn),
                                                                                                                                    xa_air_fn_effects(fn),
                                                                                                                                    xa_air_fn_caps(fn),
                                                                                                                                    xa_be_wasm_spec_f64_blks(blks, 0, nb, reach, fg_eff, nm, None),
                                                                                                                                    xa_air_fn_valtbl(fn),
                                                                                                                                    xa_air_fn_valord(fn),
                                                                                                                                    xa_air_fn_blkidx(fn),
                                                                                                                                    xa_air_fn_attrs(fn)
                                                                                                                                )
                                                                                                                        )(xa_be_wasm_bparam_strs(blks, nb, reach, nth(0, rcfg), nth(2, rcfg), fg_eff, nm0))
                                                                                                                )(xa_be_wasm_nm_blks(blks, 0, nb, reach, nvp, km, ag_eff, nth(1, st)))
                                                                                                        )((
                                                                                                                nvp0
                                                                                                                if al_num_eq(al_len(nvp0), 0)
                                                                                                                else xa_be_wasm_bparam_nvps(blks, nb, reach, nth(0, rcfg), nth(2, rcfg), nvp0)
                                                                                                            ))
                                                                                                )(xa_be_wasm_num_vec_params(fn, cmod))
                                                                                        )((
                                                                                                {}
                                                                                                if al_num_eq(al_len(tail(gs)), 0)
                                                                                                else xa_be_wasm_ag_loop(blks, nb, entry, reach, nth(1, rcfg), tail(gs), map_put({}, entry, {}))
                                                                                            ))
                                                                                )(xa_be_wasm_compute_eff(blks, nb, entry, reach, nth(1, rcfg), head(gs)))
                                                                        )(xa_be_wasm_seed_num_guards(blks, 0, nb, entry, reach, nth(0, rcfg), st0, lm, {}, {}))
                                                                )(tail(tl))
                                                        )(xa_be_wasm_bparam_tag_loads(blks, 0, nb, reach, nth(0, rcfg), nth(2, rcfg), head(tl)))
                                                )(xa_be_wasm_collect_tag_loads_blks(blks, 0, nb, reach, {}, {}))
                                        )(xa_be_wasm_build_reach_cfg(blks, 0, nb, reach, nth(3, st), {}, {}, {}))
                                )(xa_be_wasm_cfg_reach([entry], {}, nth(3, st)))
                        )(xa_be_wasm_sf_blks(blks, 0, nb, None, {}, {}, {}, {}))
                )(xa_air_blk_name(xa_air_v_blk_at(blks, 0)))
            ),
            acc
        ))

# Scan `insts[i..n-1]` collecting non-negative `h.const (i k)` defs in `icm` and `sub == 104` checks in `s104m`.
# local
def xa_be_wasm_dm_scan_insts(insts, i, n, icm, s104m):
    if (i >= n):
        return cons(icm, s104m)
    else:
        ins = xa_air_v_inst_at(insts, i)
        op = str(xa_air_inst_op(ins))
        dn = xa_be_wasm_gd_dst(ins)
        a = xa_air_inst_args(ins)
        icm1 = (
            map_put(icm, dn, xa_air_v_op_arg1(head(a)))
            if (al_truthy(dn) and
                al_equal(op, "h.const") and
                al_num_eq(xa_list_len(a), 1) and
                al_eq(xa_air_v_op_tag(head(a)), sym("imm-i")) and
                numberp(xa_air_v_op_arg1(head(a))) and
                (xa_air_v_op_arg1(head(a)) >= 0))
            else icm
        )
        s104m1 = (
            (
                lambda p1:
                    (
                        lambda p0:
                            (
                                lambda a1:
                                    (
                                        lambda a0:
                                            (
                                                map_put(s104m, dn, xa_air_v_op_arg1(nth(1, a0)))
                                                if (al_equal(str(xa_air_inst_op(p1)), "l.and") and
                                                    al_equal(xa_be_wasm_gd_dst(p1), xa_air_v_op_arg1(nth(0, a))) and
                                                    al_equal(xa_air_v_op_arg1(nth(1, a1)), 248) and
                                                    al_equal(str(xa_air_inst_op(p0)), "l.load") and
                                                    al_equal(xa_be_wasm_gd_dst(p0), xa_air_v_op_arg1(nth(0, a1))) and
                                                    al_equal(xa_air_v_op_arg1(nth(0, a0)), "i64") and
                                                    al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) and
                                                    al_equal(xa_air_v_op_arg1(nth(2, a0)), -5))
                                                else s104m
                                            )
                                    )(xa_air_inst_args(p0))
                            )(xa_air_inst_args(p1))
                    )(xa_air_v_inst_at(insts, al_wrap((i - 2))))
            )(xa_air_v_inst_at(insts, al_wrap((i - 1))))
            if ((i >= 2) and
                al_truthy(dn) and
                al_equal(op, "l.eq") and
                al_num_eq(xa_list_len(a), 2) and
                al_eq(xa_air_v_op_tag(nth(0, a)), sym("var")) and
                al_equal(xa_air_v_op_arg1(nth(1, a)), 104))
            else s104m
        )
        return xa_be_wasm_dm_scan_insts(insts, al_wrap((i + 1)), n, icm1, s104m1)

# Collect `(icm . s104m)` across blocks `blks[bi..nb-1]`.
# local
def xa_be_wasm_dm_scan_blks(blks, bi, nb, icm, s104m):
    if (bi >= nb):
        return cons(icm, s104m)
    else:
        is_ = xa_air_blk_insts(xa_air_v_blk_at(blks, bi))
        r = xa_be_wasm_dm_scan_insts(is_, 0, xa_air_v_ninsts(is_), icm, s104m)
        return xa_be_wasm_dm_scan_blks(blks, al_wrap((bi + 1)), nb, head(r), tail(r))

# Match `b_104` / `b_raw` blocks of a `vec-len` diamond for `v` -> `j`; return `t` when both arms match with no escaping defs.
# local
def xa_be_wasm_dm_veclen_arms_p(b104, braw, v, hv, j, uc):
    if ((b104 is None) or
        (braw is None) or
        pairp(xa_air_blk_params(b104)) or
        pairp(xa_air_blk_params(braw)) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b104)), 3)) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(braw)), 3))):
        return None
    else:
        is1 = xa_air_blk_insts(b104)
        tm1 = xa_air_blk_term(b104)
        is2 = xa_air_blk_insts(braw)
        tm2 = xa_air_blk_term(braw)
        p0 = xa_air_v_inst_at(is1, 0)
        p1 = xa_air_v_inst_at(is1, 1)
        p2 = xa_air_v_inst_at(is1, 2)
        q0 = xa_air_v_inst_at(is2, 0)
        q1 = xa_air_v_inst_at(is2, 1)
        q2 = xa_air_v_inst_at(is2, 2)
        d0 = xa_be_wasm_gd_dst(p0)
        d1 = xa_be_wasm_gd_dst(p1)
        d2 = xa_be_wasm_gd_dst(p2)
        e0 = xa_be_wasm_gd_dst(q0)
        e1 = xa_be_wasm_gd_dst(q1)
        e2 = xa_be_wasm_gd_dst(q2)
        return (
            (
                (
                    (
                        (
                            (
                                (
                                    al_equal(uc.get(d0), 1) and
                                    (
                                        al_equal(uc.get(d1), 1) and
                                        (
                                            al_equal(uc.get(d2), 1) and
                                            (
                                                al_equal(uc.get(e0), 1) and
                                                (
                                                    al_equal(uc.get(e1), 1) and
                                                    (
                                                        al_equal(uc.get(e2), 1) and
                                                        (
                                                            al_equal(str(xa_air_inst_op(p0)), "l.load") and
                                                            (
                                                                al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(p0))), "i64") and
                                                                (
                                                                    al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(p0))), v) and
                                                                    (
                                                                        al_equal(xa_air_v_op_arg1(nth(2, xa_air_inst_args(p0))), 3) and
                                                                        (
                                                                            al_equal(str(xa_air_inst_op(p1)), "l.shl") and
                                                                            (
                                                                                al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(p1))), d0) and
                                                                                (
                                                                                    al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(p1))), 3) and
                                                                                    (
                                                                                        al_equal(str(xa_air_inst_op(p2)), "l.fix.word") and
                                                                                        (
                                                                                            al_equal(xa_air_v_op_arg1(head(xa_air_inst_args(p2))), d1) and
                                                                                            (
                                                                                                al_equal(str(xa_air_term_op(tm1)), "jump") and
                                                                                                (
                                                                                                    al_equal(nth(1, head(xa_air_term_args(tm1))), j) and
                                                                                                    (
                                                                                                        al_equal(xa_air_v_op_arg1(head(nth(2, head(xa_air_term_args(tm1))))), d2) and
                                                                                                        (
                                                                                                            al_equal(str(xa_air_inst_op(q0)), "l.shr") and
                                                                                                            (
                                                                                                                al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(q0))), hv) and
                                                                                                                (
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(q0))), 8) and
                                                                                                                    (
                                                                                                                        al_equal(str(xa_air_inst_op(q1)), "l.sub") and
                                                                                                                        (
                                                                                                                            al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(q1))), e0) and
                                                                                                                            (
                                                                                                                                al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(q1))), 8) and
                                                                                                                                (
                                                                                                                                    al_equal(str(xa_air_inst_op(q2)), "l.fix.word") and
                                                                                                                                    (
                                                                                                                                        al_equal(xa_air_v_op_arg1(head(xa_air_inst_args(q2))), e1) and
                                                                                                                                        (
                                                                                                                                            al_equal(str(xa_air_term_op(tm2)), "jump") and
                                                                                                                                            (
                                                                                                                                                al_equal(nth(1, head(xa_air_term_args(tm2))), j) and
                                                                                                                                                al_equal(xa_air_v_op_arg1(head(nth(2, head(xa_air_term_args(tm2))))), e2)
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                                if al_truthy(e2)
                                else None
                            )
                            if al_truthy(e1)
                            else None
                        )
                        if al_truthy(e0)
                        else None
                    )
                    if al_truthy(d2)
                    else None
                )
                if al_truthy(d1)
                else None
            )
            if al_truthy(d0)
            else None
        )

# Verify `bw -> bcap -> bst -> jump j sb` body of a `strbuf-push-{byte,u16,u32,u64}` diamond; return `bcap-nm` or nil.
# local
def xa_be_wasm_dm_sbpush_body(bw_nm, bc_nm, sb, j, bmap, uc):
    bw = bmap.get(bw_nm)
    wni = (
        -1
        if ((bw is None) or pairp(xa_air_blk_params(bw)))
        else xa_air_v_ninsts(xa_air_blk_insts(bw))
    )
    if ((al_num_eq(wni, 3) or al_num_eq(wni, 4)) and
        al_equal(str(xa_air_term_op(xa_air_blk_term(bw))), "br") and
        al_equal(nth(1, nth(2, xa_air_term_args(xa_air_blk_term(bw)))), bc_nm)):
        wis = xa_air_blk_insts(bw)
        w2 = xa_air_v_inst_at(wis, al_wrap((wni - 2)))
        bcap_nm = nth(1, nth(1, xa_air_term_args(xa_air_blk_term(bw))))
        bc = bmap.get(bcap_nm)
        cni = (
            -1
            if ((bc is None) or pairp(xa_air_blk_params(bc)))
            else xa_air_v_ninsts(xa_air_blk_insts(bc))
        )
        if (al_equal(str(xa_air_inst_op(w2)), "call.rt") and
            al_equal(str(xa_air_v_op_arg1(head(xa_air_inst_args(w2)))), "rt_w1d_vec_writable") and
            al_equal(uc.get(xa_be_wasm_gd_dst(xa_air_v_inst_at(wis, 0))), 1) and
            al_equal(uc.get(xa_be_wasm_gd_dst(w2)), 1) and
            al_equal(uc.get(xa_be_wasm_gd_dst(xa_air_v_inst_at(wis, al_wrap((wni - 1))))), 1) and
            (al_num_eq(wni, 3) or al_equal(uc.get(xa_be_wasm_gd_dst(xa_air_v_inst_at(wis, 1))), 1)) and
            (al_num_eq(cni, 3) or al_num_eq(cni, 4)) and
            al_equal(str(xa_air_term_op(xa_air_blk_term(bc))), "br") and
            al_equal(nth(1, nth(2, xa_air_term_args(xa_air_blk_term(bc)))), bc_nm)):
            cis = xa_air_blk_insts(bc)
            u0 = uc.get(xa_be_wasm_gd_dst(xa_air_v_inst_at(cis, 0)))
            bst = bmap.get(nth(1, nth(1, xa_air_term_args(xa_air_blk_term(bc)))))
            if ((al_equal(u0, 2) or al_equal(u0, 3)) and
                al_equal(uc.get(xa_be_wasm_gd_dst(xa_air_v_inst_at(cis, 1))), 1) and
                al_equal(uc.get(xa_be_wasm_gd_dst(xa_air_v_inst_at(cis, al_wrap((cni - 1))))), 1) and
                (al_num_eq(cni, 3) or al_equal(uc.get(xa_be_wasm_gd_dst(xa_air_v_inst_at(cis, 2))), 1)) and
                (not (bst is None)) and
                (xa_air_blk_params(bst) is None) and
                al_equal(str(xa_air_term_op(xa_air_blk_term(bst))), "jump") and
                al_equal(nth(1, head(xa_air_term_args(xa_air_blk_term(bst)))), j) and
                al_equal(xa_air_v_op_arg1(head(nth(2, head(xa_air_term_args(xa_air_blk_term(bst)))))), sb)):
                return bcap_nm
            else:
                return None
        else:
            return None
    else:
        return None

# True when `rnm` is one of the 4 FBIP strbuf scalar push runtime helpers.
# local
def xa_be_wasm_dm_sbpush_rt_p(rnm):
    return (
        al_equal(rnm, "rt_fbip_strbuf_push_byte") or
        (
            al_equal(rnm, "rt_fbip_strbuf_push_u16") or
            (al_equal(rnm, "rt_fbip_strbuf_push_u32") or al_equal(rnm, "rt_fbip_strbuf_push_u64"))
        )
    )

# Match direct `(l.tc.load sandbox; l.ne 2; br bw bc)` or `pwf` `(l.eq pwf 0; br pwfb bcap)` strbuf-push diamond.
# local
def xa_be_wasm_dm_match_sbpush(insts, ni, t1, f1, bmap, uc):
    rtj = xa_be_wasm_dm_rt_jump(bmap.get(f1))
    rnm = ("" if (rtj is None) else nth(0, rtj))
    if ((ni >= 2) and
        (not (rtj is None)) and
        al_truthy(xa_be_wasm_dm_sbpush_rt_p(rnm)) and
        al_num_eq(xa_list_len(nth(1, rtj)), 2) and
        al_eq(xa_air_v_op_tag(head(nth(1, rtj))), sym("var")) and
        al_truthy((
            lambda i0:
                (
                    lambda i1:
                        (
                            lambda sv:
                                (
                                    lambda cv:
                                        (
                                            (
                                                (
                                                    al_equal(uc.get(sv), 1) and
                                                    (
                                                        al_equal(uc.get(cv), 1) and
                                                        (
                                                            al_equal(str(xa_air_inst_op(i0)), "l.tc.load") and
                                                            (
                                                                al_equal(str(xa_air_v_op_arg1(nth(1, xa_air_inst_args(i0)))), "sandbox") and
                                                                (
                                                                    al_equal(str(xa_air_inst_op(i1)), "l.ne") and
                                                                    (
                                                                        al_equal(xa_air_v_op_arg1(nth(0, xa_air_inst_args(i1))), sv) and
                                                                        (
                                                                            al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(i1))), 2) and
                                                                            al_bool((not (xa_be_wasm_dm_sbpush_body(t1, f1, xa_air_v_op_arg1(head(nth(1, rtj))), nth(2, rtj), bmap, uc) is None)))
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                                if al_truthy(cv)
                                                else None
                                            )
                                            if al_truthy(sv)
                                            else None
                                        )
                                )(xa_be_wasm_gd_dst(i1))
                        )(xa_be_wasm_gd_dst(i0))
                )(xa_air_v_inst_at(insts, al_wrap((ni - 1))))
        )(xa_air_v_inst_at(insts, al_wrap((ni - 2)))))):
        return cons(2, rtj)
    elif ((ni >= 1) and
        al_truthy((
            lambda i0:
                (
                    lambda pv:
                        (
                            lambda pwfb:
                                (
                                    (
                                        al_equal(uc.get(pv), 1) and
                                        (
                                            al_equal(str(xa_air_inst_op(i0)), "l.eq") and
                                            (
                                                al_equal(xa_air_v_op_arg1(nth(1, xa_air_inst_args(i0))), 0) and
                                                (
                                                    al_bool((not (pwfb is None))) and
                                                    (
                                                        al_bool((xa_air_blk_params(pwfb) is None)) and
                                                        (
                                                            al_bool(al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(pwfb)), 2)) and
                                                            al_equal(str(xa_air_term_op(xa_air_blk_term(pwfb))), "br")
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                    if al_truthy(pv)
                                    else None
                                )
                        )(bmap.get(t1))
                )(xa_be_wasm_gd_dst(i0))
        )(xa_air_v_inst_at(insts, al_wrap((ni - 1)))))):
        pwfb = bmap.get(t1)
        pta = xa_air_term_args(xa_air_blk_term(pwfb))
        p0 = xa_air_v_inst_at(xa_air_blk_insts(pwfb), 0)
        p1 = xa_air_v_inst_at(xa_air_blk_insts(pwfb), 1)
        rtj2 = xa_be_wasm_dm_rt_jump(bmap.get(nth(1, nth(2, pta))))
        if ((not (rtj2 is None)) and
            al_truthy(xa_be_wasm_dm_sbpush_rt_p(nth(0, rtj2))) and
            al_num_eq(xa_list_len(nth(1, rtj2)), 2) and
            al_eq(xa_air_v_op_tag(head(nth(1, rtj2))), sym("var")) and
            al_equal(str(xa_air_inst_op(p0)), "l.tc.load") and
            al_equal(str(xa_air_v_op_arg1(nth(1, xa_air_inst_args(p0)))), "sandbox") and
            al_equal(str(xa_air_inst_op(p1)), "l.ne") and
            al_equal(xa_be_wasm_dm_sbpush_body(nth(1, nth(1, pta)), nth(1, nth(2, pta)), xa_air_v_op_arg1(head(nth(1, rtj2))), nth(2, rtj2), bmap, uc), f1)):
            return cons(1, rtj2)
        else:
            return None
    else:
        return None

# Match full `tag==5 -> sub==104[/120/152] -> [bounds] -> load` vs `cold rt_b_vec_ref` / `rt_b_vec_len`; return `(list rnm args j nil)` or nil.
# local
def xa_be_wasm_dm_match_tag5_vec(v, bsub_nm, bc_nm, bmap, uc, icm):
    rtj = xa_be_wasm_dm_rt_jump(bmap.get(bc_nm))
    rnm = ("" if (rtj is None) else nth(0, rtj))
    ra = (None if (rtj is None) else nth(1, rtj))
    j = (None if (rtj is None) else nth(2, rtj))
    bsub = bmap.get(bsub_nm)
    if ((rtj is None) or
        (not (nth(3, rtj) is None)) or
        (bsub is None) or
        pairp(xa_air_blk_params(bsub)) or
        (not al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(bsub)), 3)) or
        (not al_equal(str(xa_air_term_op(xa_air_blk_term(bsub))), "br")) or
        (not pairp(ra)) or
        (not al_equal(xa_air_v_op_arg1(head(ra)), v))):
        return None
    else:
        is_ = xa_air_blk_insts(bsub)
        ta = xa_air_term_args(xa_air_blk_term(bsub))
        i0 = xa_air_v_inst_at(is_, 0)
        i1 = xa_air_v_inst_at(is_, 1)
        i2 = xa_air_v_inst_at(is_, 2)
        hv = xa_be_wasm_gd_dst(i0)
        sv = xa_be_wasm_gd_dst(i1)
        c1 = xa_be_wasm_gd_dst(i2)
        a0 = xa_air_inst_args(i0)
        a1 = xa_air_inst_args(i1)
        a2 = xa_air_inst_args(i2)
        ok_hdr = (
            (
                (
                    (
                        al_equal(uc.get(c1), 1) and
                        (
                            al_equal(str(xa_air_inst_op(i0)), "l.load") and
                            (
                                al_equal(xa_air_v_op_arg1(nth(0, a0)), "i64") and
                                (
                                    al_equal(xa_air_v_op_arg1(nth(1, a0)), v) and
                                    (
                                        al_equal(xa_air_v_op_arg1(nth(2, a0)), -5) and
                                        (
                                            al_equal(str(xa_air_inst_op(i1)), "l.and") and
                                            (
                                                al_equal(xa_air_v_op_arg1(nth(0, a1)), hv) and
                                                (
                                                    al_equal(xa_air_v_op_arg1(nth(1, a1)), 248) and
                                                    (
                                                        al_equal(str(xa_air_inst_op(i2)), "l.eq") and
                                                        (
                                                            al_equal(xa_air_v_op_arg1(nth(0, a2)), sv) and
                                                            (al_equal(xa_air_v_op_arg1(nth(1, a2)), 104) and al_equal(xa_air_v_op_arg1(nth(0, ta)), c1))
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                    if al_truthy(c1)
                    else None
                )
                if al_truthy(sv)
                else None
            )
            if al_truthy(hv)
            else None
        )
        t1 = (nth(1, nth(1, ta)) if al_truthy(ok_hdr) else None)
        f1 = (nth(1, nth(2, ta)) if al_truthy(ok_hdr) else None)
        if (not al_truthy(ok_hdr)):
            return None
        elif (al_equal(rnm, "rt_b_vec_len") and
            al_num_eq(xa_list_len(ra), 1) and
            al_equal(uc.get(hv), 2) and
            al_equal(uc.get(sv), 3)):
            b120 = bmap.get(f1)
            if ((not (b120 is None)) and
                al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b120)), 1) and
                al_equal(str(xa_air_term_op(xa_air_blk_term(b120))), "br")):
                ta2 = xa_air_term_args(xa_air_blk_term(b120))
                braw_nm = nth(1, nth(1, ta2))
                b152 = bmap.get(nth(1, nth(2, ta2)))
                if ((not (b152 is None)) and
                    al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b152)), 1) and
                    al_equal(str(xa_air_term_op(xa_air_blk_term(b152))), "br") and
                    al_equal(nth(1, nth(1, xa_air_term_args(xa_air_blk_term(b152)))), braw_nm) and
                    al_equal(nth(1, nth(2, xa_air_term_args(xa_air_blk_term(b152)))), bc_nm) and
                    al_truthy(xa_be_wasm_dm_veclen_arms_p(bmap.get(t1), bmap.get(braw_nm), v, hv, j, uc))):
                    return rtj
                else:
                    return None
            else:
                return None
        elif (al_equal(rnm, "rt_b_vec_ref") and
            al_num_eq(xa_list_len(ra), 2) and
            al_eq(xa_air_v_op_tag(nth(1, ra)), sym("var"))):
            k = icm.get(xa_air_v_op_arg1(nth(1, ra)))
            bt = bmap.get(t1)
            lj0 = (None if (k is None) else xa_be_wasm_dm_load_jump(bt))
            bd_ok = (
                (
                    (
                        (
                            (
                                (
                                    (
                                        lambda bta:
                                            (
                                                lambda lj1:
                                                    (
                                                        lambda eb:
                                                            (
                                                                al_bool((not (lj1 is None))) and
                                                                (
                                                                    al_equal(nth(0, lj1), v) and
                                                                    (
                                                                        al_equal(nth(1, lj1), al_wrap((11 + al_wrap((8 * k))))) and
                                                                        (
                                                                            al_equal(nth(2, lj1), j) and
                                                                            (
                                                                                al_bool((not (eb is None))) and
                                                                                (
                                                                                    al_bool(al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(eb)), 0)) and
                                                                                    (
                                                                                        al_equal(str(xa_air_term_op(xa_air_blk_term(eb))), "trap") and
                                                                                        al_equal(str(xa_air_v_op_arg1(head(xa_air_term_args(xa_air_blk_term(eb))))), "bounds")
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                    )(bmap.get(nth(1, nth(2, bta))))
                                            )(xa_be_wasm_dm_load_jump(bmap.get(nth(1, nth(1, bta)))))
                                    )(xa_air_term_args(xa_air_blk_term(bt)))
                                    if al_equal(str(xa_air_term_op(xa_air_blk_term(bt))), "br")
                                    else None
                                )
                                if al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(bt)), 2)
                                else None
                            )
                            if (xa_air_blk_params(bt) is None)
                            else None
                        )
                        if (not (bt is None))
                        else None
                    )
                    if (lj0 is None)
                    else None
                )
                if (not (k is None))
                else None
            )
            t_ok = (
                bd_ok
                if al_truthy(bd_ok)
                else (
                    al_bool((not (lj0 is None))) and
                    (
                        al_equal(nth(0, lj0), v) and
                        (al_equal(nth(1, lj0), al_wrap((11 + al_wrap((8 * k))))) and al_equal(nth(2, lj0), j))
                    )
                )
            )
            if ((k is None) or (not al_truthy(t_ok))):
                return None
            elif (al_equal(f1, bc_nm) and al_equal(uc.get(hv), 1) and al_equal(uc.get(sv), 1)):
                if al_num_eq(k, 1):
                    return ["rt_wasm_vref1", [head(ra)], j, None]
                else:
                    return rtj
            elif (al_num_eq(k, 0) and al_equal(uc.get(hv), 1) and al_equal(uc.get(sv), 3)):
                b120 = bmap.get(f1)
                if ((not (b120 is None)) and
                    al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b120)), 1) and
                    al_equal(str(xa_air_term_op(xa_air_blk_term(b120))), "br")):
                    ta2 = xa_air_term_args(xa_air_blk_term(b120))
                    braw_nm = nth(1, nth(1, ta2))
                    b152 = bmap.get(nth(1, nth(2, ta2)))
                    ljr = xa_be_wasm_dm_load_jump(bmap.get(braw_nm))
                    if ((not (ljr is None)) and
                        al_equal(nth(0, ljr), v) and
                        al_equal(nth(1, ljr), 3) and
                        al_equal(nth(2, ljr), j) and
                        (not (b152 is None)) and
                        al_num_eq(xa_air_v_ninsts(xa_air_blk_insts(b152)), 1) and
                        al_equal(str(xa_air_term_op(xa_air_blk_term(b152))), "br") and
                        al_equal(nth(1, nth(1, xa_air_term_args(xa_air_blk_term(b152)))), braw_nm) and
                        al_equal(nth(1, nth(2, xa_air_term_args(xa_air_blk_term(b152)))), bc_nm)):
                        return rtj
                    else:
                        return None
                else:
                    return None
            else:
                return None
        else:
            return None

# Construct rewritten block ending with `(= (rv val) (call.rt (sym rnm) args...))` and `(jump (blk-ref j (rv . extra)))`.
# local
def xa_be_wasm_dm_mk_blk(b, p0, rv, rnm, args, j, ex, tsrc):
    p1 = cons(
        xa_air_mk_inst([[rv, "val"]], "call.rt", cons([sym("imm-sym"), rnm], args), None, tsrc, None),
        p0
    )
    return xa_air_mk_blk(
        xa_air_blk_id(b),
        xa_air_blk_name(b),
        xa_air_blk_params(b),
        xa_air_list_to_vec(reverse(p1)),
        xa_air_mk_term("jump", [[sym("blk-ref"), j, cons([sym("var"), rv], ex)]], tsrc, None),
        xa_air_blk_attrs(b)
    )

# Pass 1 of diamond outlining: collapse fast `vref`/`vref0`, full `vec-ref`/`vec-len`, and `strbuf-push-*` diamonds.
# local
def xa_be_wasm_dm_pass1(blks, bi, nb, bmap, uc, icm, s104m, vt, nid, acc):
    if (bi >= nb):
        return [xa_air_list_to_vec(reverse(acc)), vt, nid]
    else:
        b = xa_air_v_blk_at(blks, bi)
        insts = xa_air_blk_insts(b)
        ni = xa_air_v_ninsts(insts)
        tm = xa_air_blk_term(b)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        br_ok = (
            al_bool(al_num_eq(xa_list_len(ta), 3)) and
            (
                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) and
                (al_bool((nth(2, nth(1, ta)) is None)) and al_bool((nth(2, nth(2, ta)) is None)))
            )
        )
        cn = (xa_air_v_op_arg1(nth(0, ta)) if al_truthy(br_ok) else None)
        t1 = (nth(1, nth(1, ta)) if al_truthy(br_ok) else None)
        f1 = (nth(1, nth(2, ta)) if al_truthy(br_ok) else None)
        tsrc = (None if (tm is None) else xa_air_term_src(tm))
        sbm = (xa_be_wasm_dm_match_sbpush(insts, ni, t1, f1, bmap, uc) if al_truthy(br_ok) else None)
        tt = (xa_be_wasm_gd_tag_tail(insts, ni) if (al_truthy(br_ok) and (sbm is None)) else None)
        t5m = (
            xa_be_wasm_dm_match_tag5_vec(nth(0, tt), t1, f1, bmap, uc, icm)
            if ((not (tt is None)) and al_equal(nth(3, tt), cn) and al_num_eq(nth(4, tt), 5))
            else None
        )
        lj1 = (
            xa_be_wasm_dm_load_jump(bmap.get(t1))
            if (al_truthy(br_ok) and (sbm is None) and (t5m is None))
            else None
        )
        rtj = (xa_be_wasm_dm_rt_jump(bmap.get(f1)) if (not (lj1 is None)) else None)
        lj2 = (xa_be_wasm_dm_load_jump(bmap.get(f1)) if ((not (lj1 is None)) and (rtj is None)) else None)
        rv = ("__wdm_" + str(nid))
        if (not (sbm is None)):
            return xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, map_put(vt, rv, [rv, "val", None]), al_wrap((nid + 1)), cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - nth(0, sbm))), None), rv, nth(1, sbm), nth(2, sbm), nth(3, sbm), nth(4, sbm), tsrc),
                acc
            ))
        elif (not (t5m is None)):
            p0 = xa_be_wasm_gd_keep_tail(
                insts,
                ni,
                nth(1, tt),
                nth(2, tt),
                nth(3, tt),
                uc,
                xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - 3)), None)
            )
            return xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, map_put(vt, rv, [rv, "val", None]), al_wrap((nid + 1)), cons(xa_be_wasm_dm_mk_blk(b, p0, rv, nth(0, t5m), nth(1, t5m), nth(2, t5m), None, tsrc), acc))
        elif ((not (lj1 is None)) and
            (not (rtj is None)) and
            (nth(3, rtj) is None) and
            al_equal(nth(0, rtj), "rt_b_vec_ref") and
            al_num_eq(xa_list_len(nth(1, rtj)), 2) and
            al_equal(xa_air_v_op_arg1(head(nth(1, rtj))), nth(0, lj1)) and
            al_equal(nth(2, rtj), nth(2, lj1)) and
            al_eq(xa_air_v_op_tag(nth(1, nth(1, rtj))), sym("var")) and
            al_truthy((
                lambda k:
                    (
                        al_bool((not (k is None))) and
                        (al_bool((k >= 1)) and al_equal(nth(1, lj1), al_wrap((11 + al_wrap((8 * k))))))
                    )
            )(icm.get(xa_air_v_op_arg1(nth(1, nth(1, rtj))))))):
            k = icm.get(xa_air_v_op_arg1(nth(1, nth(1, rtj))))
            return xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, map_put(vt, rv, [rv, "val", None]), al_wrap((nid + 1)), cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, ni, None), rv, ("rt_wasm_vref1" if al_num_eq(k, 1) else "rt_b_vec_ref"), ([head(nth(1, rtj))] if al_num_eq(k, 1) else nth(1, rtj)), nth(2, lj1), None, tsrc),
                acc
            ))
        elif ((not (lj1 is None)) and
            (not (lj2 is None)) and
            al_equal(nth(0, lj1), s104m.get(cn)) and
            al_equal(nth(0, lj2), nth(0, lj1)) and
            al_equal(nth(2, lj1), nth(2, lj2)) and
            al_equal(nth(1, lj1), 11) and
            al_equal(nth(1, lj2), 3)):
            return xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, map_put(vt, rv, [rv, "val", None]), al_wrap((nid + 1)), cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, ni, None), rv, "rt_wasm_vref0", [[sym("var"), nth(0, lj1)]], nth(2, lj1), None, tsrc),
                acc
            ))
        else:
            return xa_be_wasm_dm_pass1(blks, al_wrap((bi + 1)), nb, bmap, uc, icm, s104m, vt, nid, cons(b, acc))

# Pass 2 of diamond outlining: collapse known-vec `sub == 104` `vec-len` diamonds once `is104` has no remaining external uses.
# local
def xa_be_wasm_dm_pass2(blks, bi, nb, bmap, uc, vt, nid, acc):
    if (bi >= nb):
        return [xa_air_list_to_vec(reverse(acc)), vt, nid]
    else:
        b = xa_air_v_blk_at(blks, bi)
        insts = xa_air_blk_insts(b)
        ni = xa_air_v_ninsts(insts)
        tm = xa_air_blk_term(b)
        ta = (
            xa_air_term_args(tm)
            if ((not (tm is None)) and al_equal(str(xa_air_term_op(tm)), "br"))
            else None
        )
        hit = (
            (
                lambda i0:
                    (
                        lambda i1:
                            (
                                lambda i2:
                                    (
                                        lambda hv:
                                            (
                                                lambda sv:
                                                    (
                                                        lambda c1:
                                                            (
                                                                lambda a0:
                                                                    (
                                                                        lambda a1:
                                                                            (
                                                                                lambda a2:
                                                                                    (
                                                                                        lambda b104:
                                                                                            (
                                                                                                lambda braw:
                                                                                                    (
                                                                                                        lambda j:
                                                                                                            (
                                                                                                                cons(xa_air_v_op_arg1(nth(1, a0)), j)
                                                                                                                if (al_truthy(hv) and
                                                                                                                    al_truthy(sv) and
                                                                                                                    al_truthy(c1) and
                                                                                                                    al_truthy(j) and
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(0, ta)), c1) and
                                                                                                                    al_equal(uc.get(hv), 2) and
                                                                                                                    al_equal(uc.get(sv), 1) and
                                                                                                                    al_equal(uc.get(c1), 1) and
                                                                                                                    al_equal(str(xa_air_inst_op(i0)), "l.load") and
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(0, a0)), "i64") and
                                                                                                                    al_eq(xa_air_v_op_tag(nth(1, a0)), sym("var")) and
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(2, a0)), -5) and
                                                                                                                    al_equal(str(xa_air_inst_op(i1)), "l.and") and
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(0, a1)), hv) and
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(1, a1)), 248) and
                                                                                                                    al_equal(str(xa_air_inst_op(i2)), "l.eq") and
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(0, a2)), sv) and
                                                                                                                    al_equal(xa_air_v_op_arg1(nth(1, a2)), 104) and
                                                                                                                    al_truthy(xa_be_wasm_dm_veclen_arms_p(b104, braw, xa_air_v_op_arg1(nth(1, a0)), hv, j, uc)))
                                                                                                                else None
                                                                                                            )
                                                                                                    )((
                                                                                                            nth(1, head(xa_air_term_args(xa_air_blk_term(b104))))
                                                                                                            if ((not (b104 is None)) and
                                                                                                                (not (xa_air_blk_term(b104) is None)) and
                                                                                                                al_equal(str(xa_air_term_op(xa_air_blk_term(b104))), "jump"))
                                                                                                            else None
                                                                                                        ))
                                                                                            )(bmap.get(nth(1, nth(2, ta))))
                                                                                    )(bmap.get(nth(1, nth(1, ta))))
                                                                            )(xa_air_inst_args(i2))
                                                                    )(xa_air_inst_args(i1))
                                                            )(xa_air_inst_args(i0))
                                                    )(xa_be_wasm_gd_dst(i2))
                                            )(xa_be_wasm_gd_dst(i1))
                                    )(xa_be_wasm_gd_dst(i0))
                            )(xa_air_v_inst_at(insts, al_wrap((ni - 1))))
                    )(xa_air_v_inst_at(insts, al_wrap((ni - 2))))
            )(xa_air_v_inst_at(insts, al_wrap((ni - 3))))
            if ((ni >= 3) and
                al_num_eq(xa_list_len(ta), 3) and
                al_eq(xa_air_v_op_tag(nth(0, ta)), sym("var")) and
                (nth(2, nth(1, ta)) is None) and
                (nth(2, nth(2, ta)) is None))
            else None
        )
        if (not (hit is None)):
            rv = ("__wdm_" + str(nid))
            return xa_be_wasm_dm_pass2(blks, al_wrap((bi + 1)), nb, bmap, uc, map_put(vt, rv, [rv, "val", None]), al_wrap((nid + 1)), cons(
                xa_be_wasm_dm_mk_blk(b, xa_be_wasm_gd_prefix_rev(insts, 0, al_wrap((ni - 3)), None), rv, "rt_b_vec_len", [[sym("var"), head(hit)]], tail(hit), None, xa_air_term_src(tm)),
                acc
            ))
        else:
            return xa_be_wasm_dm_pass2(blks, al_wrap((bi + 1)), nb, bmap, uc, vt, nid, cons(b, acc))

# Apply compact Wasm32 fast/slow diamond outlining across all functions in `fns`.
# local
def xa_be_wasm_diet_diamonds_fns(fns, acc):
    if (fns is None):
        return reverse(acc)
    else:
        fn = head(fns)
        blks0 = xa_air_fn_blocks(fn)
        nb = xa_air_v_nblks(blks0)
        return xa_be_wasm_diet_diamonds_fns(tail(fns), cons(
            (
                fn
                if (nb <= 1)
                else (
                    lambda sc0:
                        (
                            lambda dm0:
                                (
                                    lambda vt0:
                                        (
                                            lambda r1:
                                                (
                                                    lambda sc1:
                                                        (
                                                            lambda r2:
                                                                xa_air_mk_fn(
                                                                    xa_air_fn_name(fn),
                                                                    xa_air_fn_params(fn),
                                                                    xa_air_fn_rets(fn),
                                                                    xa_air_fn_effects(fn),
                                                                    xa_air_fn_caps(fn),
                                                                    nth(0, r2),
                                                                    nth(1, r2),
                                                                    xa_air_fn_valord(fn),
                                                                    xa_air_fn_blkidx(fn),
                                                                    xa_air_fn_attrs(fn)
                                                                )
                                                        )(xa_be_wasm_dm_pass2(nth(0, r1), 0, nb, head(sc1), tail(sc1), nth(1, r1), nth(2, r1), None))
                                                )(xa_be_wasm_gd_scan_blks(nth(0, r1), 0, nb, {}, {}))
                                        )(xa_be_wasm_dm_pass1(blks0, 0, nb, head(sc0), tail(sc0), head(dm0), tail(dm0), vt0, 0, None))
                                )((lambda v: ({} if (v is None) else v))(xa_air_fn_valtbl(fn)))
                        )(xa_be_wasm_dm_scan_blks(blks0, 0, nb, {}, {}))
                )(xa_be_wasm_gd_scan_blks(blks0, 0, nb, {}, {}))
            ),
            acc
        ))

# Apply flow-sensitive numeric `(f64 x)` specialization (and `--wasm-compact` diamond/guard/alloc outlining) across `lmod`.
def xa_be_wasm_spec_f64_mod(lmod, cmod, td):
    tt = (None if (cmod is None) else xa_cmod_typtbl(cmod))
    st0 = (head(tail(tt)) if ((not (tt is None)) and al_truthy(xa_cmod_strict_types_p(cmod))) else None)
    m1 = xa_air_mk_mod(
        xa_air_mod_name(lmod),
        xa_air_mod_data(lmod),
        xa_be_wasm_spec_f64_fns(xa_air_mod_funcs(lmod), cmod, st0, None),
        xa_air_mod_attrs(lmod)
    )
    wo = (None if (td is None) else nth(8, td))
    if ((not (wo is None)) and (not (wo.get("compact") is None))):
        m2 = xa_air_mk_mod(
            xa_air_mod_name(m1),
            xa_air_mod_data(m1),
            xa_be_wasm_diet_diamonds_fns(xa_air_mod_funcs(m1), None),
            xa_air_mod_attrs(m1)
        )
        return xa_be_wasm_diet_guards_mod(m2, xa_air_build_data_map_loop(xa_air_mod_data(m2), {}))
    else:
        return m1

