# [Alien pure view (python) | 39 fns, 0 structs | 3 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
class AlienError(RuntimeError): pass
def raise_err(message): raise AlienError(message)
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None

# Build an Alien-S condition expression testing whether C env var `dlbl` equals single ASCII char `ch`.
# local
def xa_air_rt_w1d_zc_env_ch(pv, ch):
    return [
        sym("and"),
        [sym("!="), pv, 0],
        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), pv], 0]], ch],
        [sym("=="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), pv], 1]], 0]
    ]

# Build an Alien-S `getenv` pointer expression for data label `dlbl` (string payload at +14).
# local
def xa_air_rt_w1d_zc_getenv(dlbl):
    return [sym("call-ext-raw"), "getenv", 0, [sym("+"), [sym("val->i64"), [sym("data"), dlbl]], 14]]

# Lazy thread-safe no-TC hardware capability probes for AEAD (`rt_w1d_aead_hw_flags`) and SHA (`rt_w1d_sha256_hw_flag`).
# local
def xa_air_rt_w1d_zc_hw_probes():
    env_no_aead = xa_air_rt_w1d_zc_getenv("rt_d_aead_no_hw")
    env_no_sha = xa_air_rt_w1d_zc_getenv("rt_d_pal_no_sha_ni")
    env_a64_s2 = xa_air_rt_w1d_zc_getenv("rt_d_a64_sha2")
    sha_off_binds = [
        [sym("p_ns"), sym("i64"), env_no_sha],
        [sym("p_s2"), sym("i64"), env_a64_s2],
        [sym("off1"), sym("i64"), [sym("if"), xa_air_rt_w1d_zc_env_ch(sym("p_ns"), 49), 1, 0]],
        [sym("off2"), sym("i64"), [sym("if"), xa_air_rt_w1d_zc_env_ch(sym("p_s2"), 48), 1, 0]]
    ]
    return [
        [
            sym("routine"),
            "rt_w1d_aead_hw_flags",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_aead_hw_flags"]]]],
                    [sym("f"), sym("i64"), [sym("load-acq"), sym("i64"), sym("p"), 0]]
                ],
                [sym("if"), [sym("!="), sym("f"), 0], [sym("ret"), sym("f")]],
                [
                    sym("let"),
                    [[sym("v"), sym("i64"), 1]],
                    [
                        sym("impl"),
                        [sym("wasm32"), [sym("set!"), sym("v"), 1]],
                        [sym("windows"), [sym("set!"), sym("v"), 1]],
                        [sym("x86-64-none"), [sym("set!"), sym("v"), [sym("call"), "rt_aead_hw_probe", 0]]],
                        [sym("freestanding"), [sym("set!"), sym("v"), 1]],
                        [sym("static"), [sym("set!"), sym("v"), [sym("call"), "rt_aead_hw_probe", 0]]],
                        [
                            sym("apple"),
                            [
                                sym("let"),
                                [[sym("p_no"), sym("i64"), env_no_aead]],
                                [
                                    sym("if"),
                                    xa_air_rt_w1d_zc_env_ch(sym("p_no"), 49),
                                    [sym("set!"), sym("v"), 1],
                                    [sym("set!"), sym("v"), [sym("if"), [sym("=="), [sym("arch-id")], 1], 67, 1]]
                                ]
                            ]
                        ],
                        [
                            sym("aarch64"),
                            [
                                sym("let"),
                                [
                                    [
                                        sym("envp"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("envp"), 0],
                                    [sym("set!"), sym("v"), [sym("call"), "rt_aead_hw_probe", 0]],
                                    [
                                        sym("let"),
                                        [[sym("p_no"), sym("i64"), env_no_aead]],
                                        [
                                            sym("if"),
                                            xa_air_rt_w1d_zc_env_ch(sym("p_no"), 49),
                                            [sym("set!"), sym("v"), 1],
                                            [
                                                sym("let"),
                                                [[sym("hw"), sym("i64"), [sym("call-ext-raw"), "getauxval", 0, 16]]],
                                                [
                                                    sym("set!"),
                                                    sym("v"),
                                                    [sym("call"), "rt_aead_hw_probe", [sym("or"), [sym("shl"), sym("hw"), 1], 1]]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("x86-64"),
                            [
                                sym("let"),
                                [
                                    [
                                        sym("envp"),
                                        sym("i64"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("envp"), 0],
                                    [sym("set!"), sym("v"), [sym("call"), "rt_aead_hw_probe", 0]],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("p_no"), sym("i64"), env_no_aead],
                                            [
                                                sym("c0"),
                                                sym("i64"),
                                                [
                                                    sym("if"),
                                                    [sym("!="), sym("p_no"), 0],
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p_no")], 0]],
                                                    0
                                                ]
                                            ],
                                            [
                                                sym("c1"),
                                                sym("i64"),
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym(">="), sym("c0"), 49], [sym("<="), sym("c0"), 52]],
                                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), [sym("i64->ptr"), sym("p_no")], 1]],
                                                    1
                                                ]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("and"), [sym("=="), sym("c0"), 49], [sym("=="), sym("c1"), 0]],
                                            [sym("set!"), sym("v"), 1],
                                            [
                                                sym("let"),
                                                [[sym("hw"), sym("i64"), [sym("call"), "rt_aead_hw_probe", 0]]],
                                                [
                                                    sym("if"),
                                                    [sym("and"), [sym("=="), sym("c0"), 50], [sym("=="), sym("c1"), 0]],
                                                    [sym("set!"), sym("v"), [sym("and"), sym("hw"), -217]],
                                                    [
                                                        sym("if"),
                                                        [sym("and"), [sym("=="), sym("c0"), 51], [sym("=="), sym("c1"), 0]],
                                                        [sym("set!"), sym("v"), [sym("and"), sym("hw"), -193]],
                                                        [
                                                            sym("if"),
                                                            [sym("and"), [sym("=="), sym("c0"), 52], [sym("=="), sym("c1"), 0]],
                                                            [sym("set!"), sym("v"), [sym("and"), sym("hw"), -129]],
                                                            [sym("set!"), sym("v"), sym("hw")]
                                                        ]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("portable"), [sym("set!"), sym("v"), [sym("call"), "rt_aead_hw_probe", 0]]]
                    ],
                    [sym("store-rel"), sym("i64"), sym("p"), 0, sym("v")],
                    [sym("ret"), sym("v")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_sha256_hw_flag",
            None,
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("impl"),
                [
                    sym("static"),
                    [sym("ret"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0]]
                ],
                [sym("wasm32"), [sym("ret"), 0]],
                [sym("windows"), [sym("ret"), 0]],
                [sym("freestanding"), [sym("ret"), 0]],
                [
                    sym("apple"),
                    [
                        sym("let"),
                        [
                            [sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_hw_probed"]]]],
                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("load-acq"), sym("i64"), sym("pp"), 0], 0],
                            [sym("ret"), [sym("load-acq"), sym("i64"), sym("sp"), 0]]
                        ],
                        [
                            sym("let*"),
                            xa_append_fast(
                                sha_off_binds,
                                [
                                    [
                                        sym("v"),
                                        sym("i64"),
                                        [sym("if"), [sym("or"), [sym("!="), sym("off1"), 0], [sym("!="), sym("off2"), 0]], 0, 1]
                                    ]
                                ]
                            ),
                            [sym("store-rel"), sym("i64"), sym("sp"), 0, sym("v")],
                            [sym("store-rel"), sym("i64"), sym("pp"), 0, 1],
                            [sym("ret"), sym("v")]
                        ]
                    ]
                ],
                [
                    sym("aarch64"),
                    [
                        sym("let"),
                        [
                            [sym("pp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_hw_probed"]]]],
                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]]]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("load-acq"), sym("i64"), sym("pp"), 0], 0],
                            [sym("ret"), [sym("load-acq"), sym("i64"), sym("sp"), 0]]
                        ],
                        [
                            sym("let"),
                            [
                                [
                                    sym("envp"),
                                    sym("i64"),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_cli_envp"]], 0]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("envp"), 0],
                                [
                                    sym("let"),
                                    [[sym("cur"), sym("i64"), [sym("load-acq"), sym("i64"), sym("sp"), 0]]],
                                    [sym("store-rel"), sym("i64"), sym("pp"), 0, 1],
                                    [sym("ret"), sym("cur")]
                                ]
                            ],
                            [
                                sym("let*"),
                                xa_append_fast(sha_off_binds, [[sym("v"), sym("i64"), 0]]),
                                [
                                    sym("if"),
                                    [sym("and"), [sym("=="), sym("off1"), 0], [sym("=="), sym("off2"), 0]],
                                    [
                                        sym("let"),
                                        [[sym("hw"), sym("i64"), [sym("call-ext-raw"), "getauxval", 0, 16]]],
                                        [
                                            sym("if"),
                                            [sym("!="), [sym("and"), sym("hw"), 64], 0],
                                            [sym("set!"), sym("v"), [sym("if"), [sym("!="), [sym("and"), sym("hw"), 32], 0], 1, 2]]
                                        ]
                                    ]
                                ],
                                [sym("store-rel"), sym("i64"), sym("sp"), 0, sym("v")],
                                [sym("store-rel"), sym("i64"), sym("pp"), 0, 1],
                                [sym("ret"), sym("v")]
                            ]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("ret"),
                        [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_sha_ni"]], 0]
                    ]
                ]
            ]
        ]
    ]

# Apple arm64 AEAD HW leaf stubs: mandatory ARMv8.0-Crypto AES/PMULL/NEON leaves use `a64-aead-hw` replacement.
def xa_air_rt_w1d_aead_apple_stubs():
    return xa_air_rt_w1d_aead_stubs_for(sym("apple"))

# Build `rt_zc_aead_check_seal` (`open-p = nil`) or `rt_zc_aead_check_open` (`open-p = t`), reading `args[0..95]` once.
# local
def xa_air_rt_w1d_zc_aead_check_one(open_p):
    binds = xa_append_fast(
        [
            [sym("kp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 0]],
            [sym("klen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 8]],
            [sym("np"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 16]],
            [sym("nlen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 24]],
            [sym("ap"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 32]],
            [sym("alen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 40]],
            [sym("sp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 48]],
            [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 56]]
        ],
        (
            [
                [sym("tp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 64]],
                [sym("tlen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 72]],
                [sym("dp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 80]],
                [sym("dcap"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 88]]
            ]
            if al_truthy(open_p)
            else [
                [sym("dp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 64]],
                [sym("dcap"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 72]],
                [sym("tp"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 80]],
                [sym("tlen"), sym("i64"), [sym("load"), sym("i64"), sym("args"), 88]]
            ]
        )
    )
    ovls = xa_append_fast(
        [
            [sym("!="), [sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("kp"), sym("klen")], 0],
            [sym("!="), [sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("np"), 12], 0],
            [sym("!="), [sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("ap"), sym("alen")], 0],
            [sym("!="), [sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("tp"), 16], 0]
        ],
        (
            None
            if al_truthy(open_p)
            else [
                [sym("!="), [sym("call"), "rt_zc_overlaps", sym("tp"), 16, sym("sp"), sym("slen")], 0],
                [sym("!="), [sym("call"), "rt_zc_overlaps", sym("tp"), 16, sym("kp"), sym("klen")], 0],
                [sym("!="), [sym("call"), "rt_zc_overlaps", sym("tp"), 16, sym("np"), 12], 0],
                [sym("!="), [sym("call"), "rt_zc_overlaps", sym("tp"), 16, sym("ap"), sym("alen")], 0]
            ]
        )
    )
    return [
        sym("routine"),
        ("rt_zc_aead_check_open" if al_truthy(open_p) else "rt_zc_aead_check_seal"),
        [[sym("args"), sym("ptr")], [sym("req_klen"), sym("i64")], [sym("ctx"), sym("ptr")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [sym("if"), [sym("=="), [sym("ptr->i64"), sym("args")], 0], [sym("ret"), -1]],
        [
            sym("let*"),
            binds,
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), sym("klen"), sym("req_klen")],
                    [sym("!="), sym("nlen"), 12],
                    [sym("!="), sym("tlen"), 16]
                ],
                [sym("ret"), -1]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 32, 1], 0],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("np"), sym("nlen"), 12, 1], 0],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("ap"), sym("alen"), 1073741824, 0], 0],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("sp"), sym("slen"), 1073741824, 0], 0],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("dp"), sym("dcap"), 1073741824, 0], 0],
                    [sym("<"), sym("dcap"), sym("slen")],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("tp"), sym("tlen"), 16, 1], 0]
                ],
                [sym("ret"), -1]
            ],
            [
                sym("if"),
                [
                    sym("!="),
                    [sym("call"), "rt_zc_partial_overlaps", sym("dp"), sym("slen"), sym("sp"), sym("slen")],
                    0
                ],
                [sym("ret"), -1]
            ],
            [sym("if"), cons(sym("or"), ovls), [sym("ret"), -1]],
            [sym("store"), sym("i64"), sym("ctx"), 0, sym("kp")],
            [sym("store"), sym("i64"), sym("ctx"), 8, sym("np")],
            [sym("store"), sym("i64"), sym("ctx"), 16, sym("ap")],
            [sym("store"), sym("i64"), sym("ctx"), 24, sym("alen")],
            [sym("store"), sym("i64"), sym("ctx"), 32, sym("sp")],
            [sym("store"), sym("i64"), sym("ctx"), 40, sym("slen")],
            [sym("store"), sym("i64"), sym("ctx"), 48, sym("dp")],
            [sym("store"), sym("i64"), sym("ctx"), 56, sym("tp")],
            [sym("ret"), 0]
        ]
    ]

# Validation, TBI-normalized overlap, and DSE-immune zeroing helpers for borrowed-buffer zero-copy crypto kernels.
# local
def xa_air_rt_w1d_zc_helpers():
    return xa_append_fast(
        [
            [
                sym("routine"),
                "rt_zc_span_bad",
                [[sym("$x7"), sym("p"), sym("n"), sym("max_n"), sym("req_nonnull")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [sym("$x14"), [sym("or"), [sym("<"), sym("n"), 0], [sym(">"), sym("n"), sym("max_n")]], 1],
                [
                    sym("impl"),
                    [
                        sym("aarch64"),
                        [
                            sym("$x9"),
                            [sym("pn"), [sym("and"), sym("p"), 72057594037927935]],
                            [
                                sym("$x14"),
                                [
                                    sym("and"),
                                    [sym("=="), sym("pn"), 0],
                                    [sym("or"), [sym("!="), sym("req_nonnull"), 0], [sym(">"), sym("n"), 0]]
                                ],
                                1
                            ],
                            [
                                sym("$x14"),
                                [
                                    sym("and"),
                                    [sym(">"), sym("n"), 0],
                                    [
                                        sym("or"),
                                        [sym("u<"), [sym("+"), sym("pn"), sym("n")], sym("pn")],
                                        [sym("u>"), [sym("+"), sym("pn"), sym("n")], 72057594037927935]
                                    ]
                                ],
                                1
                            ]
                        ]
                    ],
                    [
                        sym("portable"),
                        [
                            sym("$x14"),
                            [
                                sym("and"),
                                [sym("=="), sym("p"), 0],
                                [sym("or"), [sym("!="), sym("req_nonnull"), 0], [sym(">"), sym("n"), 0]]
                            ],
                            1
                        ],
                        [
                            sym("$x14"),
                            [sym("and"), [sym(">"), sym("n"), 0], [sym("u<"), [sym("+"), sym("p"), sym("n")], sym("p")]],
                            1
                        ]
                    ]
                ],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_zc_overlaps",
                [[sym("$x7"), sym("a"), sym("alen"), sym("b"), sym("blen")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [
                    sym("impl"),
                    [
                        sym("aarch64"),
                        [
                            sym("$x9"),
                            [
                                sym("an"),
                                [sym("and"), sym("a"), 72057594037927935],
                                sym("bn"),
                                [sym("and"), sym("b"), 72057594037927935]
                            ],
                            [
                                sym("$x14"),
                                [
                                    sym("and"),
                                    [sym(">"), sym("alen"), 0],
                                    [sym(">"), sym("blen"), 0],
                                    [sym("u<"), sym("an"), [sym("+"), sym("bn"), sym("blen")]],
                                    [sym("u<"), sym("bn"), [sym("+"), sym("an"), sym("alen")]]
                                ],
                                1
                            ]
                        ]
                    ],
                    [
                        sym("portable"),
                        [
                            sym("$x14"),
                            [
                                sym("and"),
                                [sym(">"), sym("alen"), 0],
                                [sym(">"), sym("blen"), 0],
                                [sym("u<"), sym("a"), [sym("+"), sym("b"), sym("blen")]],
                                [sym("u<"), sym("b"), [sym("+"), sym("a"), sym("alen")]]
                            ],
                            1
                        ]
                    ]
                ],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_zc_partial_overlaps",
                [[sym("$x7"), sym("a"), sym("alen"), sym("b"), sym("blen")]],
                sym("->"),
                [sym("i64")],
                [sym("attrs"), sym("noguard"), sym("no-tc")],
                [
                    sym("impl"),
                    [
                        sym("aarch64"),
                        [
                            sym("$x9"),
                            [
                                sym("an"),
                                [sym("and"), sym("a"), 72057594037927935],
                                sym("bn"),
                                [sym("and"), sym("b"), 72057594037927935]
                            ],
                            [
                                sym("$x14"),
                                [
                                    sym("and"),
                                    [sym("!="), sym("an"), sym("bn")],
                                    [sym(">"), sym("alen"), 0],
                                    [sym(">"), sym("blen"), 0],
                                    [sym("u<"), sym("an"), [sym("+"), sym("bn"), sym("blen")]],
                                    [sym("u<"), sym("bn"), [sym("+"), sym("an"), sym("alen")]]
                                ],
                                1
                            ]
                        ]
                    ],
                    [
                        sym("portable"),
                        [
                            sym("$x14"),
                            [
                                sym("and"),
                                [sym("!="), sym("a"), sym("b")],
                                [sym(">"), sym("alen"), 0],
                                [sym(">"), sym("blen"), 0],
                                [sym("u<"), sym("a"), [sym("+"), sym("b"), sym("blen")]],
                                [sym("u<"), sym("b"), [sym("+"), sym("a"), sym("alen")]]
                            ],
                            1
                        ]
                    ]
                ],
                [sym("ret"), 0]
            ],
            [
                sym("routine"),
                "rt_zc_zero_bytes",
                [[sym("$x7"), sym("p"), sym("n")]],
                sym("->"),
                None,
                [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline")],
                [sym("if"), [sym("<="), sym("n"), 0], [sym("ret")]],
                [
                    sym("impl"),
                    [sym("aarch64"), [sym("$x13"), [sym("and"), sym("p"), 72057594037927935], [sym("ret")]]],
                    [sym("portable"), [sym("$x13"), sym("p"), [sym("ret")]]]
                ],
                [
                    sym("$x9"),
                    [sym("i"), 0],
                    [
                        sym("while"),
                        [
                            sym("and"),
                            [sym("<"), sym("i"), sym("n")],
                            [sym("!="), [sym("and"), [sym("+"), sym("p"), sym("i")], 7], 0]
                        ],
                        [
                            sym("store-rel"),
                            sym("i8"),
                            [sym("i64->ptr"), [sym("+"), sym("p"), sym("i")]],
                            0,
                            [sym("trunc"), sym("i8"), 0]
                        ],
                        [sym("$x23"), sym("i"), 1]
                    ],
                    [
                        sym("while"),
                        [sym("<="), [sym("+"), sym("i"), 8], sym("n")],
                        [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("i")]], 0, 0],
                        [sym("$x23"), sym("i"), 8]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("n")],
                        [
                            sym("store-rel"),
                            sym("i8"),
                            [sym("i64->ptr"), [sym("+"), sym("p"), sym("i")]],
                            0,
                            [sym("trunc"), sym("i8"), 0]
                        ],
                        [sym("$x23"), sym("i"), 1]
                    ]
                ],
                [sym("fence")]
            ]
        ],
        [xa_air_rt_w1d_zc_aead_check_one(None), xa_air_rt_w1d_zc_aead_check_one(True)]
    )

# Build `rt_zc_aes_gcm_open_k` (`nc = nil`) or `rt_zc_aes_gcm_open_noclobb_k` (`nc = t`) from one AST template.
# local
def xa_air_rt_w1d_zc_gcm_open_k_one(nm, nc):
    return [
        sym("routine"),
        nm,
        [[sym("args"), sym("ptr")], [sym("klen"), sym("i64")], [sym("nr"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [
            sym("let"),
            [[sym("ctx"), sym("ptr"), [sym("alloca"), 112]]],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_zc_aead_check_open", sym("args"), sym("klen"), sym("ctx")], 0],
                [sym("ret"), -1]
            ],
            [
                sym("let"),
                [
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 40]],
                    [sym("dp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 48]],
                    [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]]
                ],
                [sym("store"), sym("i64"), sym("ctx"), 64, (2 if al_truthy(nc) else 1)],
                [sym("store"), sym("i64"), sym("ctx"), 72, sym("fl")],
                [sym("store"), sym("i64"), sym("ctx"), 80, 12],
                [sym("store"), sym("i64"), sym("ctx"), 88, 0],
                [sym("store"), sym("i64"), sym("ctx"), 96, 0],
                [sym("store"), sym("i64"), sym("ctx"), 104, 0],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("fl"), 2], 0],
                    (
                        [
                            sym("let"),
                            [
                                [
                                    sym("ok"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("nr"), 14],
                                        [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("ctx")]],
                                        [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("ctx")]]
                                    ]
                                ]
                            ],
                            [sym("ret"), [sym("select"), [sym("=="), sym("ok"), 1], sym("slen"), -2]]
                        ]
                        if al_truthy(nc)
                        else [
                            sym("let"),
                            [
                                [
                                    sym("ok"),
                                    sym("i64"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("nr"), 14],
                                        [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("ctx")]],
                                        [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("ctx")]]
                                    ]
                                ]
                            ],
                            [sym("if"), [sym("=="), sym("ok"), 1], [sym("ret"), sym("slen")]],
                            [
                                sym("if"),
                                [sym(">"), sym("slen"), 0],
                                [sym("call-void"), "rt_zc_zero_bytes", sym("dp"), sym("slen")]
                            ],
                            [sym("ret"), -2]
                        ]
                    ),
                    [
                        sym("ret"),
                        [
                            sym("select"),
                            [sym("=="), [sym("call"), "rt_w1d_aes_gcm_sw", sym("ctx"), sym("nr")], 1],
                            sym("slen"),
                            -2
                        ]
                    ]
                ]
            ]
        ]
    ]

# Build `rt_zc_chacha20_poly1305_open_ctx` (`nc = nil`) or `rt_zc_chacha20_poly1305_open_noclobb_ctx` (`nc = t`).
# local
def xa_air_rt_w1d_zc_cc_open_one(nm, nc):
    return [
        sym("routine"),
        nm,
        [[sym("args"), sym("ptr")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [
            sym("let"),
            [[sym("ctx"), sym("ptr"), [sym("alloca"), 88]]],
            [
                sym("if"),
                [sym("!="), [sym("call"), "rt_zc_aead_check_open", sym("args"), 32, sym("ctx")], 0],
                [sym("ret"), -1]
            ],
            [
                sym("let"),
                [
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 40]],
                    [sym("dp"), sym("i64"), [sym("load"), sym("i64"), sym("ctx"), 48]],
                    [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("fl"), 68], 0],
                    (
                        [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("ctx"), 80, sym("fl")],
                            [
                                sym("ret"),
                                [sym("select"), [sym("=="), [sym("call"), "rt_zc_cc_aead_hw", sym("ctx"), 1], 1], sym("slen"), -2]
                            ]
                        ]
                        if al_truthy(nc)
                        else [
                            sym("progn"),
                            [sym("store"), sym("i64"), sym("ctx"), 80, sym("fl")],
                            [
                                sym("if"),
                                [sym("=="), [sym("call"), "rt_zc_cc_aead_hw", sym("ctx"), 1], 1],
                                [sym("ret"), sym("slen")]
                            ],
                            [
                                sym("if"),
                                [sym(">"), sym("slen"), 0],
                                [sym("call-void"), "rt_zc_zero_bytes", sym("dp"), sym("slen")]
                            ],
                            [sym("ret"), -2]
                        ]
                    )
                ],
                [
                    sym("let"),
                    [
                        [
                            sym("rc"),
                            sym("i64"),
                            [
                                sym("call"),
                                "rt_zc_cc_open_sw_inner",
                                sym("ctx"),
                                sym("slen"),
                                sym("dp"),
                                (1 if al_truthy(nc) else 0)
                            ]
                        ]
                    ],
                    [sym("call-void"), "rt_w1d_aes_scrub_stack"],
                    [sym("ret"), sym("rc")]
                ]
            ]
        ]
    ]

# Build a 1-arg `((args ptr)) -> (i64)` tailcall wrapper `(tailcall tgt args a b)`.
# local
def xa_air_rt_w1d_zc_tc_args(nm, tgt, a, b):
    return [
        sym("routine"),
        nm,
        [[sym("args"), sym("ptr")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [sym("tailcall"), tgt, sym("args"), a, b]
    ]

# Build a 1-arg `((ctxp i64)) -> (i64)` wipe wrapper `(tailcall "rt_zc_ctx_wipe_k" ctxp csz)`.
# local
def xa_air_rt_w1d_zc_tc_wipe(nm, csz):
    return [
        sym("routine"),
        nm,
        [[sym("ctxp"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [sym("tailcall"), "rt_zc_ctx_wipe_k", sym("ctxp"), csz]
    ]

# Build a 6-arg one-shot AES-128/256-ECB block wrapper enforcing `klen == want_klen` with zero TC arg spills.
# local
def xa_air_rt_w1d_zc_ecb_blk_one(nm, want_klen):
    return [
        sym("routine"),
        nm,
        [
            [sym("kp"), sym("i64")],
            [sym("klen"), sym("i64")],
            [sym("ip"), sym("i64")],
            [sym("ilen"), sym("i64")],
            [sym("op"), sym("i64")],
            [sym("ocap"), sym("i64")]
        ],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [sym("if"), [sym("!="), sym("klen"), want_klen], [sym("ret"), -1]],
        [
            sym("tailcall"),
            "rt_zc_aes_ecb_block_k",
            sym("kp"),
            want_klen,
            sym("ip"),
            sym("ilen"),
            sym("op"),
            sym("ocap")
        ]
    ]

# Borrowed-buffer zero-copy AES-128/256-GCM, ChaCha20-Poly1305, SHA-256, HMAC-SHA256, and one-shot AES-ECB kernels.
# local
def xa_air_rt_w1d_zc_kernels():
    return xa_append_fast([
        [
            sym("routine"),
            "rt_zc_aes_gcm_seal_k",
            [[sym("args"), sym("ptr")], [sym("$x7"), sym("klen"), sym("nr")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [[sym("ctx"), sym("ptr"), [sym("alloca"), 112]]],
                [
                    sym("$x14"),
                    [sym("!="), [sym("call"), "rt_zc_aead_check_seal", sym("args"), sym("klen"), sym("ctx")], 0],
                    -1
                ],
                [
                    sym("$x9"),
                    [sym("slen"), [sym("load"), sym("i64"), sym("ctx"), 40]],
                    [sym("$x3"), sym("ctx"), 64, 0, 80, 12, 88, 0, 96, 0, 104, 0],
                    [
                        sym("ret"),
                        [
                            sym("select"),
                            [sym("=="), [sym("call"), "rt_w1d_aes_gcm_dispatch", sym("ctx"), sym("nr")], 1],
                            sym("slen"),
                            -1
                        ]
                    ]
                ]
            ]
        ],
        xa_air_rt_w1d_zc_gcm_open_k_one("rt_zc_aes_gcm_open_k", None),
        xa_air_rt_w1d_zc_gcm_open_k_one("rt_zc_aes_gcm_open_noclobb_k", True),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_seal_ctx", "rt_zc_aes_gcm_seal_k", 16, 10),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_open_ctx", "rt_zc_aes_gcm_open_k", 16, 10),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_open_noclobb_ctx", "rt_zc_aes_gcm_open_noclobb_k", 16, 10),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_seal_ctx", "rt_zc_aes_gcm_seal_k", 32, 14),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_open_ctx", "rt_zc_aes_gcm_open_k", 32, 14),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_open_noclobb_ctx", "rt_zc_aes_gcm_open_noclobb_k", 32, 14),
        [
            sym("routine"),
            "rt_zc_cc_aead_hw",
            [[sym("ctx"), sym("ptr")], [sym("isdec"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("$x3"), sym("ctx"), 64, sym("isdec"), 72, 0],
            [
                sym("$x9"),
                [
                    sym("fl"),
                    [sym("load"), sym("i64"), sym("ctx"), 80],
                    sym("ilen"),
                    [sym("load"), sym("i64"), sym("ctx"), 40],
                    sym("rc"),
                    -1
                ],
                [
                    sym("$x15"),
                    [sym("and"), [sym("!="), [sym("and"), sym("fl"), 16], 0], [sym(">"), sym("ilen"), 512]],
                    sym("rc"),
                    [sym("call"), "rt_aead_chacha20_avx512", [sym("ptr->i64"), sym("ctx")]]
                ],
                [
                    sym("$x15"),
                    [sym("<"), sym("rc"), 0],
                    sym("rc"),
                    [sym("call"), "rt_aead_chacha20_avx2", [sym("ptr->i64"), sym("ctx")]]
                ],
                [sym("ret"), sym("rc")]
            ]
        ],
        [
            sym("routine"),
            "rt_zc_cc_seal_sw_inner",
            [[sym("ctx"), sym("ptr")], [sym("slen"), sym("i64")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline")],
            [
                sym("let"),
                [
                    [sym("otk"), sym("ptr"), [sym("alloca"), 64]],
                    [
                        sym("$x2"),
                        sym("kp"),
                        [sym("load"), sym("i64"), sym("ctx"), 0],
                        sym("np"),
                        [sym("load"), sym("i64"), sym("ctx"), 8],
                        sym("dp"),
                        [sym("load"), sym("i64"), sym("ctx"), 48]
                    ]
                ],
                [sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0, sym("otk")],
                [
                    sym("if"),
                    [sym(">"), sym("slen"), 0],
                    [
                        sym("call-void"),
                        "rt_w1d_chacha20_xor_sw",
                        sym("kp"),
                        sym("np"),
                        1,
                        [sym("load"), sym("i64"), sym("ctx"), 32],
                        sym("slen"),
                        sym("dp")
                    ]
                ],
                [
                    sym("call-void"),
                    "rt_w1d_poly1305_aead",
                    sym("otk"),
                    [sym("load"), sym("i64"), sym("ctx"), 16],
                    [sym("load"), sym("i64"), sym("ctx"), 24],
                    sym("dp"),
                    sym("slen"),
                    [sym("load"), sym("i64"), sym("ctx"), 56]
                ],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("otk"), 64],
                [sym("ret"), sym("slen")]
            ]
        ],
        [
            sym("routine"),
            "rt_zc_cc_open_sw_inner",
            [[sym("ctx"), sym("ptr")], [sym("$x7"), sym("slen"), sym("dp"), sym("nc")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc"), sym("noinline")],
            [
                sym("let"),
                [
                    [sym("otk"), sym("ptr"), [sym("alloca"), 64]],
                    [sym("ctag"), sym("ptr"), [sym("alloca"), 16]],
                    [
                        sym("$x2"),
                        sym("kp"),
                        [sym("load"), sym("i64"), sym("ctx"), 0],
                        sym("np"),
                        [sym("load"), sym("i64"), sym("ctx"), 8],
                        sym("sp"),
                        [sym("load"), sym("i64"), sym("ctx"), 32]
                    ]
                ],
                [sym("call-void"), "rt_w1d_chacha20_block_sw", sym("kp"), sym("np"), 0, sym("otk")],
                [
                    sym("call-void"),
                    "rt_w1d_poly1305_aead",
                    sym("otk"),
                    [sym("load"), sym("i64"), sym("ctx"), 16],
                    [sym("load"), sym("i64"), sym("ctx"), 24],
                    sym("sp"),
                    sym("slen"),
                    [sym("ptr->i64"), sym("ctag")]
                ],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("otk"), 64],
                [
                    sym("$x8"),
                    [
                        sym("ok"),
                        [
                            sym("call"),
                            "rt_w1d_aead_tag_eq",
                            [sym("ptr->i64"), sym("ctag")],
                            [sym("load"), sym("i64"), sym("ctx"), 56]
                        ],
                        sym("mode"),
                        [sym("$x12"), sym("nc"), [sym("-"), 1, [sym("shl"), sym("ok"), 1]], [sym("-"), 0, sym("ok")]]
                    ],
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ctag"), 16],
                    [
                        sym("if"),
                        [sym(">"), sym("slen"), 0],
                        [
                            sym("call-void"),
                            "rt_w1d_chacha20_xor_open_sw",
                            sym("kp"),
                            sym("np"),
                            sym("sp"),
                            sym("slen"),
                            sym("dp"),
                            sym("mode")
                        ]
                    ],
                    [sym("ret"), [sym("select"), [sym("=="), sym("ok"), 1], sym("slen"), -2]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_zc_chacha20_poly1305_seal_ctx",
            [[sym("args"), sym("ptr")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let"),
                [[sym("ctx"), sym("ptr"), [sym("alloca"), 88]]],
                [
                    sym("$x14"),
                    [sym("!="), [sym("call"), "rt_zc_aead_check_seal", sym("args"), 32, sym("ctx")], 0],
                    -1
                ],
                [
                    sym("$x9"),
                    [
                        sym("slen"),
                        [sym("load"), sym("i64"), sym("ctx"), 40],
                        sym("fl"),
                        [sym("call"), "rt_w1d_aead_hw_flags"]
                    ],
                    [
                        sym("$x11"),
                        [sym("!="), [sym("and"), sym("fl"), 68], 0],
                        [sym("store"), sym("i64"), sym("ctx"), 80, sym("fl")],
                        [
                            sym("ret"),
                            [sym("select"), [sym("=="), [sym("call"), "rt_zc_cc_aead_hw", sym("ctx"), 0], 1], sym("slen"), -1]
                        ]
                    ],
                    [
                        sym("$x9"),
                        [sym("rc"), [sym("call"), "rt_zc_cc_seal_sw_inner", sym("ctx"), sym("slen")]],
                        [sym("call-void"), "rt_w1d_aes_scrub_stack"],
                        [sym("ret"), sym("rc")]
                    ]
                ]
            ]
        ],
        xa_air_rt_w1d_zc_cc_open_one("rt_zc_chacha20_poly1305_open_ctx", None),
        xa_air_rt_w1d_zc_cc_open_one("rt_zc_chacha20_poly1305_open_noclobb_ctx", True),
        [
            sym("routine"),
            "rt_zc_sha256_raw",
            [[sym("$x7"), sym("mp"), sym("mlen"), sym("op"), sym("ocap")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("$x14"),
                [
                    sym("or"),
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("mp"), sym("mlen"), 1073741824, 0], 0],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("op"), sym("ocap"), 1073741824, 1], 0],
                    [sym("<"), sym("ocap"), 32],
                    [sym("!="), [sym("call"), "rt_zc_partial_overlaps", sym("op"), 32, sym("mp"), sym("mlen")], 0]
                ],
                -1
            ],
            [sym("call-void"), "rt_sha256_raw", sym("mp"), sym("mlen"), sym("op")],
            [sym("ret"), 32]
        ],
        [
            sym("routine"),
            "rt_zc_hmac_sha256_raw",
            [[sym("$x7"), sym("kp"), sym("klen"), sym("mp"), sym("mlen"), sym("op"), sym("ocap")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("$x14"),
                [
                    sym("or"),
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 1073741824, 0], 0],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("mp"), sym("mlen"), 1073741824, 0], 0],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("op"), sym("ocap"), 1073741824, 1], 0],
                    [sym("<"), sym("ocap"), 32],
                    [sym("!="), [sym("call"), "rt_zc_partial_overlaps", sym("op"), 32, sym("mp"), sym("mlen")], 0],
                    [sym("!="), [sym("call"), "rt_zc_overlaps", sym("op"), 32, sym("kp"), sym("klen")], 0]
                ],
                -1
            ],
            [sym("call-void"), "rt_hmac_sha256_raw", sym("kp"), sym("klen"), sym("mp"), sym("mlen"), sym("op")],
            [sym("ret"), 32]
        ],
        [
            sym("routine"),
            "rt_zc_hmac_sha256_trunc_raw",
            [[sym("$x7"), sym("kp"), sym("klen"), sym("mp"), sym("mlen"), sym("op"), sym("olen")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("$x14"),
                [
                    sym("or"),
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 1073741824, 0], 0],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("mp"), sym("mlen"), 1073741824, 0], 0],
                    [sym("<"), sym("olen"), 1],
                    [sym(">"), sym("olen"), 32],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("op"), sym("olen"), 32, 1], 0],
                    [
                        sym("!="),
                        [sym("call"), "rt_zc_partial_overlaps", sym("op"), sym("olen"), sym("mp"), sym("mlen")],
                        0
                    ],
                    [sym("!="), [sym("call"), "rt_zc_overlaps", sym("op"), sym("olen"), sym("kp"), sym("klen")], 0]
                ],
                -1
            ],
            [
                sym("if"),
                [sym("=="), sym("olen"), 32],
                [sym("call-void"), "rt_hmac_sha256_raw", sym("kp"), sym("klen"), sym("mp"), sym("mlen"), sym("op")],
                [
                    sym("let"),
                    [[sym("tmp"), sym("ptr"), [sym("alloca"), 32]], [sym("i"), sym("i64"), 0]],
                    [
                        sym("call-void"),
                        "rt_hmac_sha256_raw",
                        sym("kp"),
                        sym("klen"),
                        sym("mp"),
                        sym("mlen"),
                        [sym("ptr->i64"), sym("tmp")]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("olen")],
                        [
                            sym("store"),
                            sym("i8"),
                            [sym("i64->ptr"), [sym("+"), sym("op"), sym("i")]],
                            0,
                            [sym("load"), sym("i8"), sym("tmp"), [sym("and"), sym("i"), 31]]
                        ],
                        [sym("$x23"), sym("i"), 1]
                    ],
                    [sym("store-rel"), sym("i64"), sym("tmp"), 0, 0],
                    [sym("store-rel"), sym("i64"), sym("tmp"), 8, 0],
                    [sym("store-rel"), sym("i64"), sym("tmp"), 16, 0],
                    [sym("store-rel"), sym("i64"), sym("tmp"), 24, 0],
                    [sym("fence")]
                ]
            ],
            [
                sym("if"),
                [sym("=="), [sym("call"), "rt_w1d_sha256_hw_flag"], 0],
                [sym("call-void"), "rt_w1d_aes_scrub_stack"]
            ],
            [sym("ret"), sym("olen")]
        ],
        [
            sym("routine"),
            "rt_zc_aes_ecb_block_k",
            [[sym("$x7"), sym("kp"), sym("klen"), sym("ip"), sym("ilen"), sym("op"), sym("ocap")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("$x14"),
                [
                    sym("or"),
                    [sym("!="), sym("ilen"), 16],
                    [sym("<"), sym("ocap"), 16],
                    [sym(">"), sym("ocap"), 1073741824],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 32, 1], 0],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("ip"), 16, 16, 1], 0],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("op"), sym("ocap"), 1073741824, 1], 0],
                    [sym("!="), [sym("call"), "rt_zc_partial_overlaps", sym("op"), 16, sym("ip"), 16], 0],
                    [sym("!="), [sym("call"), "rt_zc_overlaps", sym("op"), 16, sym("kp"), sym("klen")], 0]
                ],
                -1
            ],
            [
                sym("$x9"),
                [sym("fl"), [sym("call"), "rt_w1d_aead_hw_flags"]],
                [
                    sym("$x12"),
                    [sym("and"), sym("fl"), 2],
                    [
                        sym("let"),
                        [[sym("ectx"), sym("ptr"), [sym("alloca"), 40]]],
                        [sym("$x3"), sym("ectx"), 0, sym("kp"), 8, sym("ip"), 16, sym("op"), 24, 0, 32, 0],
                        [
                            sym("if"),
                            [sym("=="), sym("klen"), 16],
                            [sym("call"), "rt_aead_aes128_ecb_hw", [sym("ptr->i64"), sym("ectx")]],
                            [sym("call"), "rt_aead_aes256_ecb_hw", [sym("ptr->i64"), sym("ectx")]]
                        ],
                        [sym("ret"), 16]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("rk"), sym("ptr"), [sym("alloca"), 240]]],
                    [
                        sym("if"),
                        [sym("=="), sym("klen"), 16],
                        [sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), sym("rk")],
                        [sym("call-void"), "rt_w1d_aes256_expand_sw", sym("kp"), sym("rk")]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1d_aes_enc_sw",
                        sym("rk"),
                        [sym("if"), [sym("=="), sym("klen"), 16], 10, 14],
                        sym("ip"),
                        sym("op")
                    ],
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("rk"), 240],
                    [sym("call-void"), "rt_w1d_aes_scrub_stack"],
                    [sym("ret"), 16]
                ]
            ]
        ]
    ], [
        xa_air_rt_w1d_zc_ecb_blk_one("rt_zc_aes128_ecb_block_raw", 16),
        xa_air_rt_w1d_zc_ecb_blk_one("rt_zc_aes256_ecb_block_raw", 32)
    ])

# Build `rt_b_bytes_chacha20_block` (`xor-p = nil`) or `rt_b_bytes_chacha20_xor` (`xor-p = t`) onto header `hdr`.
# local
def xa_air_rt_w1d_zc_cc_b_one(hdr, xor_p):
    body = (
        [
            sym("let"),
            [
                [sym("ctr"), sym("i64"), [sym("sar"), sym("wc"), 3]],
                [sym("dlen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wd"), 2]], 8]]
            ],
            [
                sym("if"),
                [sym("or"), [sym("<"), sym("ctr"), 0], [sym(">"), sym("ctr"), 4294967295]],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_cc_bad_ctr"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym(">"), sym("dlen"), 0],
                    [
                        sym(">"),
                        [sym("+"), sym("ctr"), [sym("+"), [sym("shr"), [sym("-"), sym("dlen"), 1], 6], 1]],
                        4294967296
                    ]
                ],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_cc_ctr_ovf"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("dlen"), 4]]]
            ],
            [sym("if"), [sym("=="), sym("dlen"), 0], [sym("ret"), [sym("call"), "rt_str_alloc", 0]]],
            [
                sym("let*"),
                [
                    [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("dlen")]],
                    [sym("kp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2], 16]],
                    [sym("np"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2], 16]],
                    [sym("dp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("data")], 2], 16]],
                    [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                    [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("fl"), 102], 0],
                    [
                        sym("let"),
                        [[sym("ctx"), sym("ptr"), [sym("alloca"), 56]]],
                        [sym("store"), sym("i64"), sym("ctx"), 0, sym("kp")],
                        [sym("store"), sym("i64"), sym("ctx"), 8, sym("np")],
                        [sym("store"), sym("i64"), sym("ctx"), 16, sym("ctr")],
                        [sym("store"), sym("i64"), sym("ctx"), 24, sym("dp")],
                        [sym("store"), sym("i64"), sym("ctx"), 32, sym("dlen")],
                        [sym("store"), sym("i64"), sym("ctx"), 40, sym("op")],
                        [sym("store"), sym("i64"), sym("ctx"), 48, sym("fl")],
                        [sym("call"), "rt_aead_chacha20_xor_hw", [sym("ptr->i64"), sym("ctx")]]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("call-void"),
                            "rt_w1d_chacha20_xor_sw",
                            sym("kp"),
                            sym("np"),
                            sym("ctr"),
                            sym("dp"),
                            sym("dlen"),
                            sym("op")
                        ],
                        [sym("call-void"), "rt_w1d_aes_scrub_stack"]
                    ]
                ],
                [sym("ret"), sym("out")]
            ]
        ]
        if al_truthy(xor_p)
        else [
            sym("let"),
            [[sym("ctr"), sym("i64"), [sym("sar"), sym("wc"), 3]]],
            [
                sym("if"),
                [sym("or"), [sym("<"), sym("ctr"), 0], [sym(">"), sym("ctr"), 4294967295]],
                [
                    sym("progn"),
                    [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_cc_bad_ctr"]],
                    [sym("ret"), [None]]
                ]
            ],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("call-void"), "rt_w1d_sb_charge", 4]
            ],
            [
                sym("let*"),
                [
                    [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", 64]],
                    [sym("kp"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("key")], 2], 16]],
                    [sym("np"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("nonce")], 2], 16]],
                    [sym("op"), sym("i64"), [sym("+"), [sym("-"), [sym("val->i64"), sym("out")], 2], 16]],
                    [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]]
                ],
                [
                    sym("call-void"),
                    "rt_w1d_chacha20_block_hw",
                    sym("kp"),
                    sym("np"),
                    sym("ctr"),
                    sym("op"),
                    sym("fl")
                ],
                [sym("ret"), sym("out")]
            ]
        ]
    )
    return xa_append_fast(
        hdr,
        [
            (
                [
                    [sym("key"), sym("val")],
                    [sym("ctrv"), sym("val")],
                    [sym("nonce"), sym("val")],
                    [sym("data"), sym("val")]
                ]
                if al_truthy(xor_p)
                else [[sym("key"), sym("val")], [sym("ctrv"), sym("val")], [sym("nonce"), sym("val")]]
            ),
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                (
                    [
                        [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
                        [sym("wc"), sym("i64"), [sym("val->i64"), sym("ctrv")]],
                        [sym("wn"), sym("i64"), [sym("val->i64"), sym("nonce")]],
                        [sym("wd"), sym("i64"), [sym("val->i64"), sym("data")]]
                    ]
                    if al_truthy(xor_p)
                    else [
                        [sym("wk"), sym("i64"), [sym("val->i64"), sym("key")]],
                        [sym("wc"), sym("i64"), [sym("val->i64"), sym("ctrv")]],
                        [sym("wn"), sym("i64"), [sym("val->i64"), sym("nonce")]]
                    ]
                ),
                (
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("wk"), 7], 2],
                            [sym("or"), [sym("!="), [sym("and"), sym("wn"), 7], 2], [sym("!="), [sym("and"), sym("wd"), 7], 2]]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                    ]
                    if al_truthy(xor_p)
                    else [
                        sym("if"),
                        [sym("or"), [sym("!="), [sym("and"), sym("wk"), 7], 2], [sym("!="), [sym("and"), sym("wn"), 7], 2]],
                        [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                    ]
                ),
                [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("wc"), 7], 6],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_cc_bad_ctr"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wc"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wk"), 2]], 8], 32],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_cc_bad_key"]],
                        [sym("ret"), [None]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wn"), 2]], 8], 12],
                    [
                        sym("progn"),
                        [sym("call-void"), "rt_fatal_str", [sym("data"), "rt_d_cc_bad_nonce"]],
                        [sym("ret"), [None]]
                    ]
                ],
                body
            ]
        ]
    )

# Standalone SIMD ChaCha20 1-block dispatcher and pure `bytes-chacha20-{block,xor}` builtins.
# local
def xa_air_rt_w1d_zc_cc_builtins():
    return [
        [
            sym("routine"),
            "rt_w1d_chacha20_block_hw",
            [[sym("$x7"), sym("kp"), sym("np"), sym("ctr"), sym("outp"), sym("fl")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("$x12"),
                [sym("and"), sym("fl"), 102],
                [
                    sym("let"),
                    [[sym("ctx"), sym("ptr"), [sym("alloca"), 40]]],
                    [sym("$x3"), sym("ctx"), 0, sym("kp"), 8, sym("np"), 16, sym("ctr"), 24, sym("outp"), 32, sym("fl")],
                    [sym("call"), "rt_aead_chacha20_block_hw", [sym("ptr->i64"), sym("ctx")]],
                    [sym("ret")]
                ]
            ],
            [
                sym("call-void"),
                "rt_w1d_chacha20_block_sw",
                sym("kp"),
                sym("np"),
                sym("ctr"),
                [sym("i64->ptr"), sym("outp")]
            ],
            [sym("call-void"), "rt_w1d_aes_scrub_stack"]
        ],
        xa_air_rt_w1d_zc_cc_b_one([sym("routine"), "rt_b_bytes_chacha20_block"], None),
        xa_air_rt_w1d_zc_cc_b_one([sym("routine"), "rt_b_bytes_chacha20_xor"], True)
    ]

# Zero-copy TC-free ChaCha20 block, QUIC HP mask, and multi-block XOR kernels (TBI/56-bit wrap & overlap safe).
# local
def xa_air_rt_w1d_zc_cc_stream_kernels():
    return [
        [
            sym("routine"),
            "rt_zc_chacha20_block_raw",
            [[sym("args"), sym("ptr")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("$x14"), [sym("=="), [sym("ptr->i64"), sym("args")], 0], -1],
            [
                sym("$x8"),
                [
                    sym("kp"),
                    [sym("load"), sym("i64"), sym("args"), 0],
                    sym("klen"),
                    [sym("load"), sym("i64"), sym("args"), 8],
                    sym("ctr"),
                    [sym("load"), sym("i64"), sym("args"), 16],
                    sym("np"),
                    [sym("load"), sym("i64"), sym("args"), 24],
                    sym("nlen"),
                    [sym("load"), sym("i64"), sym("args"), 32],
                    sym("op"),
                    [sym("load"), sym("i64"), sym("args"), 40],
                    sym("ocap"),
                    [sym("load"), sym("i64"), sym("args"), 48]
                ],
                [
                    sym("$x14"),
                    [
                        sym("or"),
                        [sym("!="), sym("klen"), 32],
                        [sym("!="), sym("nlen"), 12],
                        [sym("<"), sym("ctr"), 0],
                        [sym(">"), sym("ctr"), 4294967295],
                        [sym("<"), sym("ocap"), 64],
                        [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), 32, 32, 1], 0],
                        [sym("!="), [sym("call"), "rt_zc_span_bad", sym("np"), 12, 12, 1], 0],
                        [sym("!="), [sym("call"), "rt_zc_span_bad", sym("op"), sym("ocap"), 1073741824, 1], 0],
                        [sym("!="), [sym("call"), "rt_zc_overlaps", sym("op"), 64, sym("kp"), 32], 0],
                        [sym("!="), [sym("call"), "rt_zc_overlaps", sym("op"), 64, sym("np"), 12], 0]
                    ],
                    -1
                ],
                [
                    sym("$x9"),
                    [sym("fl"), [sym("call"), "rt_w1d_aead_hw_flags"]],
                    [
                        sym("$x12"),
                        [sym("and"), sym("fl"), 102],
                        [
                            sym("let"),
                            [[sym("ctx"), sym("ptr"), [sym("alloca"), 40]]],
                            [sym("$x3"), sym("ctx"), 0, sym("kp"), 8, sym("np"), 16, sym("ctr"), 24, sym("op"), 32, sym("fl")],
                            [sym("call"), "rt_aead_chacha20_block_hw", [sym("ptr->i64"), sym("ctx")]]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("call-void"),
                                "rt_w1d_chacha20_block_sw",
                                sym("kp"),
                                sym("np"),
                                sym("ctr"),
                                [sym("i64->ptr"), sym("op")]
                            ],
                            [sym("call-void"), "rt_w1d_aes_scrub_stack"]
                        ]
                    ],
                    [sym("ret"), 64]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_zc_chacha20_hp_mask_raw",
            [[sym("$x7"), sym("kp"), sym("klen"), sym("sp"), sym("slen"), sym("mp"), sym("mcap")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("$x14"),
                [
                    sym("or"),
                    [sym("!="), sym("klen"), 32],
                    [sym("!="), sym("slen"), 16],
                    [sym("<"), sym("mcap"), 5],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), 32, 32, 1], 0],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("sp"), 16, 16, 1], 0],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("mp"), sym("mcap"), 1073741824, 1], 0],
                    [sym("!="), [sym("call"), "rt_zc_overlaps", sym("mp"), 5, sym("kp"), 32], 0],
                    [sym("!="), [sym("call"), "rt_zc_overlaps", sym("mp"), 5, sym("sp"), 16], 0]
                ],
                -1
            ],
            [
                sym("let*"),
                [
                    [
                        sym("ctr"),
                        sym("i64"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), [sym("i64->ptr"), sym("sp")], 0]]
                    ],
                    [sym("blk"), sym("ptr"), [sym("alloca"), 64]],
                    [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]]
                ],
                [
                    sym("$x12"),
                    [sym("and"), sym("fl"), 102],
                    [
                        sym("let"),
                        [[sym("ctx"), sym("ptr"), [sym("alloca"), 40]]],
                        [
                            sym("$x3"),
                            sym("ctx"),
                            0,
                            sym("kp"),
                            8,
                            [sym("+"), sym("sp"), 4],
                            16,
                            sym("ctr"),
                            24,
                            [sym("ptr->i64"), sym("blk")],
                            32,
                            sym("fl")
                        ],
                        [sym("call"), "rt_aead_chacha20_block_hw", [sym("ptr->i64"), sym("ctx")]]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("call-void"),
                            "rt_w1d_chacha20_block_sw",
                            sym("kp"),
                            [sym("+"), sym("sp"), 4],
                            sym("ctr"),
                            sym("blk")
                        ],
                        [sym("call-void"), "rt_w1d_aes_scrub_stack"]
                    ]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    [sym("i64->ptr"), sym("mp")],
                    0,
                    [sym("load"), sym("i32"), sym("blk"), 0]
                ],
                [sym("store"), sym("i8"), [sym("i64->ptr"), sym("mp")], 4, [sym("load"), sym("i8"), sym("blk"), 4]],
                [sym("store-rel"), sym("i64"), sym("blk"), 0, 0],
                [sym("store-rel"), sym("i64"), sym("blk"), 8, 0],
                [sym("store-rel"), sym("i64"), sym("blk"), 16, 0],
                [sym("store-rel"), sym("i64"), sym("blk"), 24, 0],
                [sym("store-rel"), sym("i64"), sym("blk"), 32, 0],
                [sym("store-rel"), sym("i64"), sym("blk"), 40, 0],
                [sym("store-rel"), sym("i64"), sym("blk"), 48, 0],
                [sym("store-rel"), sym("i64"), sym("blk"), 56, 0],
                [sym("fence")],
                [sym("ret"), 5]
            ]
        ],
        [
            sym("routine"),
            "rt_zc_chacha20_xor_raw",
            [[sym("args"), sym("ptr")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("$x14"), [sym("=="), [sym("ptr->i64"), sym("args")], 0], -1],
            [
                sym("$x8"),
                [
                    sym("kp"),
                    [sym("load"), sym("i64"), sym("args"), 0],
                    sym("klen"),
                    [sym("load"), sym("i64"), sym("args"), 8],
                    sym("ctr"),
                    [sym("load"), sym("i64"), sym("args"), 16],
                    sym("np"),
                    [sym("load"), sym("i64"), sym("args"), 24],
                    sym("nlen"),
                    [sym("load"), sym("i64"), sym("args"), 32],
                    sym("sp"),
                    [sym("load"), sym("i64"), sym("args"), 40],
                    sym("slen"),
                    [sym("load"), sym("i64"), sym("args"), 48],
                    sym("dp"),
                    [sym("load"), sym("i64"), sym("args"), 56],
                    sym("dcap"),
                    [sym("load"), sym("i64"), sym("args"), 64]
                ],
                [
                    sym("$x14"),
                    [
                        sym("or"),
                        [sym("!="), sym("klen"), 32],
                        [sym("!="), sym("nlen"), 12],
                        [sym("<"), sym("ctr"), 0],
                        [sym(">"), sym("ctr"), 4294967295],
                        [sym("<"), sym("dcap"), sym("slen")],
                        [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), 32, 32, 1], 0],
                        [sym("!="), [sym("call"), "rt_zc_span_bad", sym("np"), 12, 12, 1], 0],
                        [sym("!="), [sym("call"), "rt_zc_span_bad", sym("sp"), sym("slen"), 1073741824, 0], 0],
                        [sym("!="), [sym("call"), "rt_zc_span_bad", sym("dp"), sym("dcap"), 1073741824, 0], 0]
                    ],
                    -1
                ],
                [sym("$x14"), [sym("=="), sym("slen"), 0], 0],
                [
                    sym("$x14"),
                    [
                        sym(">"),
                        [sym("+"), sym("ctr"), [sym("+"), [sym("shr"), [sym("-"), sym("slen"), 1], 6], 1]],
                        4294967296
                    ],
                    -1
                ],
                [
                    sym("$x14"),
                    [
                        sym("or"),
                        [
                            sym("!="),
                            [sym("call"), "rt_zc_partial_overlaps", sym("dp"), sym("slen"), sym("sp"), sym("slen")],
                            0
                        ],
                        [sym("!="), [sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("kp"), 32], 0],
                        [sym("!="), [sym("call"), "rt_zc_overlaps", sym("dp"), sym("slen"), sym("np"), 12], 0]
                    ],
                    -1
                ],
                [
                    sym("$x9"),
                    [sym("fl"), [sym("call"), "rt_w1d_aead_hw_flags"]],
                    [
                        sym("$x12"),
                        [sym("and"), sym("fl"), 102],
                        [
                            sym("let"),
                            [[sym("ctx"), sym("ptr"), [sym("alloca"), 56]]],
                            [
                                sym("$x3"),
                                sym("ctx"),
                                0,
                                sym("kp"),
                                8,
                                sym("np"),
                                16,
                                sym("ctr"),
                                24,
                                sym("sp"),
                                32,
                                sym("slen"),
                                40,
                                sym("dp"),
                                48,
                                sym("fl")
                            ],
                            [sym("call"), "rt_aead_chacha20_xor_hw", [sym("ptr->i64"), sym("ctx")]]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("call-void"),
                                "rt_w1d_chacha20_xor_sw",
                                sym("kp"),
                                sym("np"),
                                sym("ctr"),
                                sym("sp"),
                                sym("slen"),
                                sym("dp")
                            ],
                            [sym("call-void"), "rt_w1d_aes_scrub_stack"]
                        ]
                    ],
                    [sym("ret"), sym("slen")]
                ]
            ]
        ]
    ]

# Build one boxed `!ffi` 12-arg AEAD fallback wrapper by attaching body for `(ctx-nm, open-p)` onto header `hdr`.
# local
def xa_air_rt_w1d_zc_ffi_aead_one(hdr, ctx_nm, open_p):
    ps = (
        [
            [sym("kp"), sym("val")],
            [sym("kl"), sym("val")],
            [sym("np"), sym("val")],
            [sym("nl"), sym("val")],
            [sym("ap"), sym("val")],
            [sym("al"), sym("val")],
            [sym("sp"), sym("val")],
            [sym("sl"), sym("val")],
            [sym("tp"), sym("val")],
            [sym("tl"), sym("val")],
            [sym("dp"), sym("val")],
            [sym("dc"), sym("val")]
        ]
        if al_truthy(open_p)
        else [
            [sym("kp"), sym("val")],
            [sym("kl"), sym("val")],
            [sym("np"), sym("val")],
            [sym("nl"), sym("val")],
            [sym("ap"), sym("val")],
            [sym("al"), sym("val")],
            [sym("sp"), sym("val")],
            [sym("sl"), sym("val")],
            [sym("dp"), sym("val")],
            [sym("dc"), sym("val")],
            [sym("tp"), sym("val")],
            [sym("tl"), sym("val")]
        ]
    )
    p64 = (
        [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 64, sym("tp"), sym("tl")], 0]
        if al_truthy(open_p)
        else [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 64, sym("dp"), sym("dc")], 0]
    )
    p80 = (
        [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 80, sym("dp"), sym("dc")], 0]
        if al_truthy(open_p)
        else [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 80, sym("tp"), sym("tl")], 0]
    )
    return xa_append_fast(
        hdr,
        [
            ps,
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("tailcall"), "rt_ffi_sb_cap_val"]
            ],
            [
                sym("let"),
                [[sym("args"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 96]]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 0, sym("kp"), sym("kl")], 0],
                        [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 16, sym("np"), sym("nl")], 0],
                        [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 32, sym("ap"), sym("al")], 0],
                        [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 48, sym("sp"), sym("sl")], 0],
                        p64,
                        p80
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), -1, 3]]]
                ],
                [
                    sym("let"),
                    [[sym("rc"), sym("i64"), [sym("call"), ctx_nm, [sym("i64->ptr"), sym("args")]]]],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("rc"), 3]]]
                ]
            ]
        ]
    )

# Boxed `!ffi` fallback helpers and all 11 one-shot zero-copy wrappers (Tier-1 sandbox enforcement + Wasm32 [4096, top] bounds).
# local
def xa_air_rt_w1d_zc_ffi_wrappers():
    return xa_append_fast(
        [
            [
                sym("routine"),
                "rt_ffi_zc_wasm_span_ok",
                [[sym("$x7"), sym("p"), sym("n")]],
                sym("i64"),
                [
                    sym("impl"),
                    [
                        sym("wasm32"),
                        [sym("$x14"), [sym("or"), [sym("<"), sym("n"), 0], [sym(">"), sym("n"), 1073741824]], 0],
                        [
                            sym("$x9"),
                            [sym("top"), [sym("shl"), [sym("call"), "rt_wasm_memory_size"], 16]],
                            [
                                sym("$x14"),
                                [sym("=="), sym("n"), 0],
                                [
                                    sym("if"),
                                    [
                                        sym("or"),
                                        [sym("=="), sym("p"), 0],
                                        [sym("and"), [sym("u>="), sym("p"), 4096], [sym("u<="), sym("p"), sym("top")]]
                                    ],
                                    1,
                                    0
                                ]
                            ],
                            [
                                sym("$x14"),
                                [
                                    sym("or"),
                                    [sym("u<"), sym("p"), 4096],
                                    [sym("u>"), sym("p"), sym("top")],
                                    [sym("u>"), sym("n"), [sym("-"), sym("top"), sym("p")]]
                                ],
                                0
                            ],
                            [sym("ret"), 1]
                        ]
                    ],
                    [sym("portable"), [sym("ret"), 1]]
                ]
            ],
            [
                sym("routine"),
                "rt_ffi_zc_pack2",
                [[sym("$x7"), sym("args"), sym("off")], [sym("pv"), sym("val")], [sym("nv"), sym("val")]],
                sym("i64"),
                [
                    sym("let*"),
                    [
                        [
                            sym("$x2"),
                            sym("p"),
                            [sym("call"), "rt_ffi_val_to_u64", sym("pv")],
                            sym("n"),
                            [sym("call"), "rt_ffi_val_to_i64", sym("nv")]
                        ],
                        [sym("ap"), sym("ptr"), [sym("i64->ptr"), sym("args")]]
                    ],
                    [sym("$x3"), sym("ap"), sym("off"), sym("p"), [sym("+"), sym("off"), 8], sym("n")],
                    [sym("tailcall"), "rt_ffi_zc_wasm_span_ok", sym("p"), sym("n")]
                ]
            ],
            [
                sym("routine"),
                "rt_ffi_zc_sha256",
                [[sym("mp"), sym("val")], [sym("ml"), sym("val")], [sym("op"), sym("val")], [sym("oc"), sym("val")]],
                sym("val"),
                [sym("$x16"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2], "rt_ffi_sb_cap_val"],
                [
                    sym("$x8"),
                    [
                        sym("m"),
                        [sym("call"), "rt_ffi_val_to_u64", sym("mp")],
                        sym("mn"),
                        [sym("call"), "rt_ffi_val_to_i64", sym("ml")],
                        sym("o"),
                        [sym("call"), "rt_ffi_val_to_u64", sym("op")],
                        sym("on"),
                        [sym("call"), "rt_ffi_val_to_i64", sym("oc")]
                    ],
                    [
                        sym("impl"),
                        [
                            sym("wasm32"),
                            [
                                sym("$x14"),
                                [
                                    sym("or"),
                                    [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("m"), sym("mn")], 0],
                                    [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("o"), sym("on")], 0]
                                ],
                                [sym("fix-word"), [sym("shl"), -1, 3]]
                            ]
                        ],
                        [sym("portable"), [sym("progn")]]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("fix-word"),
                            [sym("shl"), [sym("call"), "rt_zc_sha256_raw", sym("m"), sym("mn"), sym("o"), sym("on")], 3]
                        ]
                    ]
                ]
            ]
        ],
        [
            xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_hmac_sha256", "rt_zc_hmac_sha256_raw"),
            xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_chacha20_hp_mask", "rt_zc_chacha20_hp_mask_raw"),
            [
                sym("routine"),
                "rt_ffi_zc_chacha20_block",
                [
                    [sym("kp"), sym("val")],
                    [sym("kl"), sym("val")],
                    [sym("ctrv"), sym("val")],
                    [sym("np"), sym("val")],
                    [sym("nl"), sym("val")],
                    [sym("op"), sym("val")],
                    [sym("oc"), sym("val")]
                ],
                sym("val"),
                [sym("$x16"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2], "rt_ffi_sb_cap_val"],
                [
                    sym("$x8"),
                    [
                        sym("args"),
                        [sym("ptr->i64"), [sym("alloca"), 56]],
                        sym("ctr"),
                        [sym("call"), "rt_ffi_val_to_i64", sym("ctrv")]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("args")], 16, sym("ctr")],
                    [
                        sym("$x14"),
                        [
                            sym("or"),
                            [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 0, sym("kp"), sym("kl")], 0],
                            [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 24, sym("np"), sym("nl")], 0],
                            [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 40, sym("op"), sym("oc")], 0]
                        ],
                        [sym("fix-word"), [sym("shl"), -1, 3]]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("fix-word"),
                            [sym("shl"), [sym("call"), "rt_zc_chacha20_block_raw", [sym("i64->ptr"), sym("args")]], 3]
                        ]
                    ]
                ]
            ],
            [
                sym("routine"),
                "rt_ffi_zc_chacha20_xor",
                [
                    [sym("kp"), sym("val")],
                    [sym("kl"), sym("val")],
                    [sym("ctrv"), sym("val")],
                    [sym("np"), sym("val")],
                    [sym("nl"), sym("val")],
                    [sym("sp"), sym("val")],
                    [sym("sl"), sym("val")],
                    [sym("dp"), sym("val")],
                    [sym("dc"), sym("val")]
                ],
                sym("val"),
                [sym("$x16"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2], "rt_ffi_sb_cap_val"],
                [
                    sym("$x8"),
                    [
                        sym("args"),
                        [sym("ptr->i64"), [sym("alloca"), 72]],
                        sym("ctr"),
                        [sym("call"), "rt_ffi_val_to_i64", sym("ctrv")]
                    ],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("args")], 16, sym("ctr")],
                    [
                        sym("$x14"),
                        [
                            sym("or"),
                            [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 0, sym("kp"), sym("kl")], 0],
                            [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 24, sym("np"), sym("nl")], 0],
                            [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 40, sym("sp"), sym("sl")], 0],
                            [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 56, sym("dp"), sym("dc")], 0]
                        ],
                        [sym("fix-word"), [sym("shl"), -1, 3]]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("fix-word"),
                            [sym("shl"), [sym("call"), "rt_zc_chacha20_xor_raw", [sym("i64->ptr"), sym("args")]], 3]
                        ]
                    ]
                ]
            ],
            xa_air_rt_w1d_zc_ffi_aead_one([sym("routine"), "rt_ffi_zc_aes128_gcm_seal"], "rt_zc_aes128_gcm_seal_ctx", None),
            xa_air_rt_w1d_zc_ffi_aead_one([sym("routine"), "rt_ffi_zc_aes128_gcm_open"], "rt_zc_aes128_gcm_open_ctx", True),
            xa_air_rt_w1d_zc_ffi_aead_one([sym("routine"), "rt_ffi_zc_aes128_gcm_open_noclobb"], "rt_zc_aes128_gcm_open_noclobb_ctx", True),
            xa_air_rt_w1d_zc_ffi_aead_one([sym("routine"), "rt_ffi_zc_aes256_gcm_seal"], "rt_zc_aes256_gcm_seal_ctx", None),
            xa_air_rt_w1d_zc_ffi_aead_one([sym("routine"), "rt_ffi_zc_aes256_gcm_open"], "rt_zc_aes256_gcm_open_ctx", True),
            xa_air_rt_w1d_zc_ffi_aead_one([sym("routine"), "rt_ffi_zc_aes256_gcm_open_noclobb"], "rt_zc_aes256_gcm_open_noclobb_ctx", True),
            xa_air_rt_w1d_zc_ffi_aead_one([sym("routine"), "rt_ffi_zc_chacha20_poly1305_seal"], "rt_zc_chacha20_poly1305_seal_ctx", None),
            xa_air_rt_w1d_zc_ffi_aead_one([sym("routine"), "rt_ffi_zc_chacha20_poly1305_open"], "rt_zc_chacha20_poly1305_open_ctx", True),
            xa_air_rt_w1d_zc_ffi_aead_one([sym("routine"), "rt_ffi_zc_chacha20_poly1305_open_noclobb"], "rt_zc_chacha20_poly1305_open_noclobb_ctx", True)
        ]
    )

# Pre-expanded caller-owned AES-128 & AES-256 ECB context kernels (zero heap alloc, zero locks, zero TC).
# Header layout [0..63]: magic=0x414C4E4354583130 (+0), alg_id (+8: 1=ECB128,2=ECB256,3=GCM128,4=GCM256),
# hw_flags (+16), mode_tag (+24: 1=HW, 2=SW), reserved (+32..63); expanded schedule starts at +64.
# local
def xa_air_rt_w1d_zc_ecb_ctx_kernels():
    return xa_std_parse_lisp("(routine \"rt_zc_aes_ecb_ctx_init_k\" (($x7 ctxp kp klen want_klen alg ctx_sz)) -> (i64) (attrs noguard no-tc) ($x14 (or (!= klen want_klen) (!= (and ctxp 7) 0) (!= (call \"rt_zc_span_bad\" ctxp ctx_sz ctx_sz 1) 0) (!= (call \"rt_zc_span_bad\" kp klen 32 1) 0) (!= (call \"rt_zc_overlaps\" ctxp ctx_sz kp klen) 0)) -1) (call-void \"rt_zc_zero_bytes\" ctxp ctx_sz) (let ((fl i64 (call \"rt_w1d_aead_hw_flags\")) (cp ptr (i64->ptr ctxp)) (mode_tag i64 2)) ($x12 (and fl 2) (let ((ectx ptr (alloca 40))) ($x3 ectx 0 kp 8 0 16 0 24 ctxp 32 3) (if (== alg 1) (call \"rt_aead_aes128_ecb_hw\" (ptr->i64 ectx)) (call \"rt_aead_aes256_ecb_hw\" (ptr->i64 ectx))) (set! mode_tag 1)) (progn (if (== alg 1) (call-void \"rt_w1d_aes128_expand_sw\" kp (ptr+ cp 64)) (call-void \"rt_w1d_aes256_expand_sw\" kp (ptr+ cp 64))) (call-void \"rt_w1d_aes_scrub_stack\"))) ($x3 cp 8 alg 16 fl 24 mode_tag) (store-rel i64 cp 0 4705288259029381424) (fence) (ret 0))) (routine \"rt_zc_aes_ecb_ctx_enc_k\" (($x7 ctxp ip ilen op ocap mode)) -> (i64) (attrs noguard no-tc) ($x8 (alg (shr mode 8) want_out (and mode 255) ctx_sz (if (== alg 1) 256 320) tbi -1) (impl (aarch64 (set! tbi 72057594037927935)) (portable (progn))) ($x9 (cn (and ctxp tbi) in (and ip tbi) on (and op tbi)) ($x14 (or (!= ilen 16) (< ocap want_out) (> ocap 1073741824) (== cn 0) (!= (and cn 7) 0) (== in 0) (== on 0) (u< (+ in 16) in) (u> (+ in 16) tbi) (u< (+ on ocap) on) (u> (+ on ocap) tbi) (u< (+ cn ctx_sz) cn) (u> (+ cn ctx_sz) tbi) (and (!= on in) (u< on (+ in 16)) (u< in (+ on want_out))) (and (u< on (+ cn ctx_sz)) (u< cn (+ on want_out)))) -1)) (let* (($x2 f0 (load-acq i64 (i64->ptr (val->i64 (data \"rt_d_aead_hw_flags\"))) 0) fl ($x12 f0 f0 (call \"rt_w1d_aead_hw_flags\"))) (cp ptr (i64->ptr ctxp)) (want_mode i64 ($x12 (and fl 2) 1 2))) ($x14 (or (!= (load i64 cp 0) 4705288259029381424) (!= (load i64 cp 8) alg) (!= (load i64 cp 16) fl) (!= (load i64 cp 24) want_mode)) -1) ($x12 (and fl 2) (let ((ectx ptr (alloca 40))) ($x3 ectx 0 0 8 ip 16 op 24 ctxp 32 (if (== want_out 5) 6 2)) (if (== alg 1) (call \"rt_aead_aes128_ecb_hw\" (ptr->i64 ectx)) (call \"rt_aead_aes256_ecb_hw\" (ptr->i64 ectx))) (ret want_out))) (if (== want_out 16) (progn (call-void \"rt_w1d_aes_enc_sw\" (ptr+ cp 64) (if (== alg 1) 10 14) ip op) (call-void \"rt_w1d_aes_scrub_stack\") (ret 16)) (let ((tmp ptr (alloca 16))) (call-void \"rt_w1d_aes_enc_sw\" (ptr+ cp 64) (if (== alg 1) 10 14) ip (ptr->i64 tmp)) (call-void \"rt_w1d_aes_scrub_stack\") (store i32 (i64->ptr op) 0 (load i32 tmp 0)) (store i8 (i64->ptr op) 4 (load i8 tmp 4)) (call-void \"rt_w1d_aead_zero_buf\" tmp 16) (ret 5)))))) (routine \"rt_zc_ctx_wipe_k\" (($x7 ctxp ctx_sz)) -> (i64) (attrs noguard no-tc) ($x14 (or (!= (and ctxp 7) 0) (!= (call \"rt_zc_span_bad\" ctxp ctx_sz ctx_sz 1) 0)) -1) (call-void \"rt_zc_zero_bytes\" ctxp ctx_sz) (ret 0)) (routine \"rt_zc_aes128_ecb_ctx_init\" (($x7 ctxp kp klen)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_init_k\" ctxp kp klen 16 1 256)) (routine \"rt_zc_aes128_ecb_ctx_encrypt_block\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 272)) (routine \"rt_zc_aes128_ecb_ctx_hp_mask\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 261)) (routine \"rt_zc_aes128_ecb_ctx_wipe\" ((ctxp i64)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_ctx_wipe_k\" ctxp 256)) (routine \"rt_zc_aes256_ecb_ctx_init\" (($x7 ctxp kp klen)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_init_k\" ctxp kp klen 32 2 320)) (routine \"rt_zc_aes256_ecb_ctx_encrypt_block\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 528)) (routine \"rt_zc_aes256_ecb_ctx_hp_mask\" (($x7 ctxp ip ilen op ocap)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_aes_ecb_ctx_enc_k\" ctxp ip ilen op ocap 517)) (routine \"rt_zc_aes256_ecb_ctx_wipe\" ((ctxp i64)) -> (i64) (attrs noguard no-tc) (tailcall \"rt_zc_ctx_wipe_k\" ctxp 320))")

# Pre-expanded caller-owned AES-128 & AES-256 GCM context SW executor and unified argument validator (zero TC).
# local
def xa_air_rt_w1d_zc_gcm_ctx_helpers():
    return xa_std_parse_lisp("(routine \"rt_zc_aes_gcm_sw_pre\" ((ctxp i64) (gctx ptr) (nr i64)) -> (i64) (attrs noguard no-tc) (let* ((cp ptr (i64->ptr ctxp)) (ok i64 (call \"rt_w1d_aes_gcm_sw_core\" (ptr+ cp 384) (ptr+ cp 320) gctx nr))) (call-void \"rt_w1d_aes_scrub_stack\") (ret ok))) (routine \"rt_zc_gcm_ctx_check\" ((args ptr) ($x7 alg fl) (gctx ptr) (is_open i64)) -> (i64) (attrs noguard no-tc) ($x14 (== (ptr->i64 args) 0) -1) ($x8 (ctxp (load i64 args 0) np (load i64 args 8) nlen (load i64 args 16) ap (load i64 args 24) alen (load i64 args 32) sp (load i64 args 40) slen (load i64 args 48) w7 (load i64 args 56) w8 (load i64 args 64) w9 (load i64 args 72) w10 (load i64 args 80) dp ($x12 is_open w9 w7) dcap ($x12 is_open w10 w8) tp ($x12 is_open w7 w9) tcap ($x12 is_open w8 w10) tbi -1) ($x12 is_open ($x14 (!= tcap 16) -1) ($x14 (or (< tcap 16) (> tcap 1073741824)) -1)) (impl (aarch64 (set! tbi 72057594037927935)) (portable (progn))) ($x9 (cn (and ctxp tbi) nn (and np tbi) an (and ap tbi) sn (and sp tbi) dn (and dp tbi) tn (and tp tbi)) ($x14 (or (== cn 0) (!= (and cn 7) 0) (u< (+ cn 2048) cn) (u> (+ cn 2048) tbi) (!= nlen 12) (< alen 0) (> alen 1073741824) (< slen 0) (> slen 1073741824) (< dcap slen) (> dcap 1073741824) (== nn 0) (== tn 0) (and (== an 0) (> alen 0)) (and (== sn 0) (> slen 0)) (and (== dn 0) (> dcap 0)) (u< (+ nn 12) nn) (u> (+ nn 12) tbi) (u< (+ tn tcap) tn) (u> (+ tn tcap) tbi) (and (> alen 0) (or (u< (+ an alen) an) (u> (+ an alen) tbi))) (and (> slen 0) (or (u< (+ sn slen) sn) (u> (+ sn slen) tbi))) (and (> dcap 0) (or (u< (+ dn dcap) dn) (u> (+ dn dcap) tbi)))) -1) (let ((cp ptr (i64->ptr ctxp)) (want_mode i64 ($x12 (and fl 2) 1 2))) ($x14 (or (!= (load i64 cp 0) 4705288259029381424) (!= (load i64 cp 8) alg) (!= (load i64 cp 16) fl) (!= (load i64 cp 24) want_mode)) -1)) ($x14 (and (> slen 0) (or (and (!= dn sn) (u< dn (+ sn slen)) (u< sn (+ dn slen))) (and (u< dn (+ cn 2048)) (u< cn (+ dn slen))) (and (u< dn (+ nn 12)) (u< nn (+ dn slen))) (and (> alen 0) (u< dn (+ an alen)) (u< an (+ dn slen))) (and (u< dn (+ tn 16)) (u< tn (+ dn slen))))) -1) ($x14 (and (== is_open 0) (or (and (u< tn (+ cn 2048)) (u< cn (+ tn 16))) (and (> slen 0) (u< tn (+ sn slen)) (u< sn (+ tn 16))) (and (u< tn (+ nn 12)) (u< nn (+ tn 16))) (and (> alen 0) (u< tn (+ an alen)) (u< an (+ tn 16))))) -1)) ($x3 gctx 0 0 8 np 16 ap 24 alen 32 sp 40 slen 48 dp 56 tp 64 is_open 72 fl 80 12 88 ctxp 96 2 104 0) (ret 0)))")

# Build `rt_zc_aes_gcm_ctx_open_k` (`nc = nil`) or `rt_zc_aes_gcm_ctx_open_noclobb_k` (`nc = t`) from one AST template.
# local
def xa_air_rt_w1d_zc_gcm_ctx_open_k_one(nm, nc):
    return [
        sym("routine"),
        nm,
        [[sym("args"), sym("ptr")], [sym("alg"), sym("i64")], [sym("nr"), sym("i64")]],
        sym("->"),
        [sym("i64")],
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [
            sym("let*"),
            [
                [
                    sym("f0"),
                    sym("i64"),
                    [
                        sym("load-acq"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_aead_hw_flags"]]],
                        0
                    ]
                ],
                [
                    sym("fl"),
                    sym("i64"),
                    [sym("if"), [sym("!="), sym("f0"), 0], sym("f0"), [sym("call"), "rt_w1d_aead_hw_flags"]]
                ],
                [sym("gctx"), sym("ptr"), [sym("alloca"), 112]]
            ],
            [
                sym("if"),
                [
                    sym("!="),
                    [
                        sym("call"),
                        "rt_zc_gcm_ctx_check",
                        sym("args"),
                        sym("alg"),
                        sym("fl"),
                        sym("gctx"),
                        (2 if al_truthy(nc) else 1)
                    ],
                    0
                ],
                [sym("ret"), -1]
            ],
            [
                sym("let"),
                [
                    [sym("slen"), sym("i64"), [sym("load"), sym("i64"), sym("gctx"), 40]],
                    [sym("dp"), sym("i64"), [sym("load"), sym("i64"), sym("gctx"), 48]],
                    [sym("ok"), sym("i64"), 0]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("fl"), 2], 0],
                    [
                        sym("progn"),
                        [
                            sym("impl"),
                            [
                                sym("x86-64"),
                                [
                                    sym("if"),
                                    [sym("<"), sym("slen"), 256],
                                    [
                                        sym("set!"),
                                        sym("ok"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("nr"), 10],
                                            [sym("call"), "rt_aead_aes128_gcm_fast_hw", [sym("ptr->i64"), sym("gctx")]],
                                            [sym("call"), "rt_aead_aes256_gcm_fast_hw", [sym("ptr->i64"), sym("gctx")]]
                                        ]
                                    ],
                                    [
                                        sym("set!"),
                                        sym("ok"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("nr"), 10],
                                            [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("gctx")]],
                                            [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("gctx")]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("portable"),
                                [
                                    sym("set!"),
                                    sym("ok"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("nr"), 10],
                                        [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("gctx")]],
                                        [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("gctx")]]
                                    ]
                                ]
                            ]
                        ],
                        (
                            [sym("ret"), [sym("select"), [sym("=="), sym("ok"), 1], sym("slen"), -2]]
                            if al_truthy(nc)
                            else [
                                sym("progn"),
                                [sym("if"), [sym("=="), sym("ok"), 1], [sym("ret"), sym("slen")]],
                                [
                                    sym("if"),
                                    [sym(">"), sym("slen"), 0],
                                    [sym("call-void"), "rt_zc_zero_bytes", sym("dp"), sym("slen")]
                                ],
                                [sym("ret"), -2]
                            ]
                        )
                    ],
                    [
                        sym("progn"),
                        [
                            sym("set!"),
                            sym("ok"),
                            [
                                sym("call"),
                                "rt_zc_aes_gcm_sw_pre",
                                [sym("load"), sym("i64"), sym("gctx"), 88],
                                sym("gctx"),
                                sym("nr")
                            ]
                        ],
                        [sym("ret"), [sym("select"), [sym("=="), sym("ok"), 1], sym("slen"), -2]]
                    ]
                ]
            ]
        ]
    ]

# Pre-expanded caller-owned AES-128 & AES-256 GCM context init/seal/open/wipe entry kernels.
# local
def xa_air_rt_w1d_zc_gcm_ctx_kernels():
    return [
        [
            sym("routine"),
            "rt_zc_aes_gcm_ctx_init_k",
            [[sym("$x7"), sym("ctxp"), sym("kp"), sym("klen"), sym("want_klen"), sym("alg"), sym("nr")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("$x14"),
                [
                    sym("or"),
                    [sym("!="), sym("klen"), sym("want_klen")],
                    [sym("!="), [sym("and"), sym("ctxp"), 7], 0],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("ctxp"), 2048, 2048, 1], 0],
                    [sym("!="), [sym("call"), "rt_zc_span_bad", sym("kp"), sym("klen"), 32, 1], 0],
                    [sym("!="), [sym("call"), "rt_zc_overlaps", sym("ctxp"), 2048, sym("kp"), sym("klen")], 0]
                ],
                -1
            ],
            [sym("call-void"), "rt_zc_zero_bytes", sym("ctxp"), 2048],
            [
                sym("let"),
                [
                    [sym("fl"), sym("i64"), [sym("call"), "rt_w1d_aead_hw_flags"]],
                    [sym("cp"), sym("ptr"), [sym("i64->ptr"), sym("ctxp")]],
                    [sym("mode_tag"), sym("i64"), 2]
                ],
                [
                    sym("$x12"),
                    [sym("and"), sym("fl"), 2],
                    [
                        sym("let"),
                        [[sym("gctx"), sym("ptr"), [sym("alloca"), 112]]],
                        [
                            sym("$x3"),
                            sym("gctx"),
                            0,
                            sym("kp"),
                            8,
                            0,
                            16,
                            0,
                            24,
                            0,
                            32,
                            0,
                            40,
                            0,
                            48,
                            0,
                            56,
                            0,
                            64,
                            0,
                            72,
                            sym("fl"),
                            80,
                            12,
                            88,
                            sym("ctxp"),
                            96,
                            3,
                            104,
                            0
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("nr"), 14],
                            [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("gctx")]],
                            [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("gctx")]]
                        ],
                        [sym("set!"), sym("mode_tag"), 1]
                    ],
                    [
                        sym("let"),
                        [[sym("pl"), sym("ptr"), [sym("alloca"), 64]], [sym("hraw"), sym("ptr"), [sym("alloca"), 16]]],
                        [
                            sym("if"),
                            [sym("=="), sym("nr"), 14],
                            [sym("call-void"), "rt_w1d_aes256_expand_sw", sym("kp"), [sym("ptr+"), sym("cp"), 64]],
                            [sym("call-void"), "rt_w1d_aes128_expand_sw", sym("kp"), [sym("ptr+"), sym("cp"), 64]]
                        ],
                        [
                            sym("call-void"),
                            "rt_w1d_aes_pack_rk",
                            [sym("ptr+"), sym("cp"), 64],
                            sym("nr"),
                            [sym("ptr+"), sym("cp"), 384]
                        ],
                        [sym("$x3"), sym("hraw"), 0, 0, 8, 0],
                        [sym("call-void"), "rt_w1d_aes_pack1", [sym("ptr->i64"), sym("hraw")], sym("pl"), 0],
                        [sym("call-void"), "rt_w1d_aes_enc_planes", [sym("ptr+"), sym("cp"), 384], sym("nr"), sym("pl")],
                        [sym("call-void"), "rt_w1d_aes_unpack1", sym("pl"), 0, [sym("ptr->i64"), sym("hraw")]],
                        [
                            sym("$x3"),
                            sym("cp"),
                            320,
                            [sym("bswap64"), [sym("load"), sym("i64"), sym("hraw"), 0]],
                            328,
                            [sym("bswap64"), [sym("load"), sym("i64"), sym("hraw"), 8]]
                        ],
                        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("pl"), 64],
                        [sym("call-void"), "rt_w1d_aead_zero_buf", sym("hraw"), 16],
                        [sym("call-void"), "rt_w1d_aes_scrub_stack"]
                    ]
                ],
                [sym("$x3"), sym("cp"), 8, sym("alg"), 16, sym("fl"), 24, sym("mode_tag")],
                [sym("store-rel"), sym("i64"), sym("cp"), 0, 4705288259029381424],
                [sym("fence")],
                [sym("ret"), 0]
            ]
        ],
        [
            sym("routine"),
            "rt_zc_aes_gcm_ctx_seal_k",
            [[sym("args"), sym("ptr")], [sym("$x7"), sym("alg"), sym("nr")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("f0"),
                        [
                            sym("load-acq"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_aead_hw_flags"]]],
                            0
                        ],
                        sym("fl"),
                        [sym("$x12"), sym("f0"), sym("f0"), [sym("call"), "rt_w1d_aead_hw_flags"]]
                    ],
                    [sym("gctx"), sym("ptr"), [sym("alloca"), 112]]
                ],
                [
                    sym("$x14"),
                    [
                        sym("!="),
                        [sym("call"), "rt_zc_gcm_ctx_check", sym("args"), sym("alg"), sym("fl"), sym("gctx"), 0],
                        0
                    ],
                    -1
                ],
                [
                    sym("$x9"),
                    [sym("slen"), [sym("load"), sym("i64"), sym("gctx"), 40], sym("ok"), 0],
                    [
                        sym("$x12"),
                        [sym("and"), sym("fl"), 2],
                        [
                            sym("impl"),
                            [
                                sym("x86-64"),
                                [
                                    sym("if"),
                                    [sym("<"), sym("slen"), 256],
                                    [
                                        sym("set!"),
                                        sym("ok"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("nr"), 10],
                                            [sym("call"), "rt_aead_aes128_gcm_fast_hw", [sym("ptr->i64"), sym("gctx")]],
                                            [sym("call"), "rt_aead_aes256_gcm_fast_hw", [sym("ptr->i64"), sym("gctx")]]
                                        ]
                                    ],
                                    [
                                        sym("set!"),
                                        sym("ok"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("nr"), 10],
                                            [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("gctx")]],
                                            [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("gctx")]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("portable"),
                                [
                                    sym("set!"),
                                    sym("ok"),
                                    [
                                        sym("if"),
                                        [sym("=="), sym("nr"), 10],
                                        [sym("call"), "rt_aead_aes128_gcm_hw", [sym("ptr->i64"), sym("gctx")]],
                                        [sym("call"), "rt_aead_aes256_gcm_hw", [sym("ptr->i64"), sym("gctx")]]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("ok"),
                            [
                                sym("call"),
                                "rt_zc_aes_gcm_sw_pre",
                                [sym("load"), sym("i64"), sym("gctx"), 88],
                                sym("gctx"),
                                sym("nr")
                            ]
                        ]
                    ],
                    [sym("ret"), [sym("select"), [sym("=="), sym("ok"), 1], sym("slen"), -1]]
                ]
            ]
        ],
        xa_air_rt_w1d_zc_gcm_ctx_open_k_one("rt_zc_aes_gcm_ctx_open_k", None),
        xa_air_rt_w1d_zc_gcm_ctx_open_k_one("rt_zc_aes_gcm_ctx_open_noclobb_k", True),
        [
            sym("routine"),
            "rt_zc_aes128_gcm_ctx_init",
            [[sym("$x7"), sym("ctxp"), sym("kp"), sym("klen")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("tailcall"), "rt_zc_aes_gcm_ctx_init_k", sym("ctxp"), sym("kp"), sym("klen"), 16, 3, 10]
        ],
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_ctx_seal_ctx", "rt_zc_aes_gcm_ctx_seal_k", 3, 10),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_ctx_open_ctx", "rt_zc_aes_gcm_ctx_open_k", 3, 10),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes128_gcm_ctx_open_noclobb_ctx", "rt_zc_aes_gcm_ctx_open_noclobb_k", 3, 10),
        xa_air_rt_w1d_zc_tc_wipe("rt_zc_aes128_gcm_ctx_wipe", 2048),
        [
            sym("routine"),
            "rt_zc_aes256_gcm_ctx_init",
            [[sym("$x7"), sym("ctxp"), sym("kp"), sym("klen")]],
            sym("->"),
            [sym("i64")],
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [sym("tailcall"), "rt_zc_aes_gcm_ctx_init_k", sym("ctxp"), sym("kp"), sym("klen"), 32, 4, 14]
        ],
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_ctx_seal_ctx", "rt_zc_aes_gcm_ctx_seal_k", 4, 14),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_ctx_open_ctx", "rt_zc_aes_gcm_ctx_open_k", 4, 14),
        xa_air_rt_w1d_zc_tc_args("rt_zc_aes256_gcm_ctx_open_noclobb_ctx", "rt_zc_aes_gcm_ctx_open_noclobb_k", 4, 14),
        xa_air_rt_w1d_zc_tc_wipe("rt_zc_aes256_gcm_ctx_wipe", 2048)
    ]

# Build `rt_zc_hmac_sha256_hkdf_step` (`buf-p = nil`, raw `infop i64`) or `rt_zc_hmac_sha256_hkdf_step_buf` (`buf-p = t`, stack `hbuf ptr`).
# local
def xa_air_rt_w1d_zc_hkdf_step_one(nm, buf_p):
    return [
        sym("routine"),
        nm,
        (
            [
                [sym("mid64"), sym("ptr")],
                [sym("prevp"), sym("i64")],
                [sym("hbuf"), sym("ptr")],
                [sym("ilen"), sym("i64")],
                [sym("ctr"), sym("i64")],
                [sym("out32"), sym("ptr")]
            ]
            if al_truthy(buf_p)
            else [
                [sym("mid64"), sym("ptr")],
                [sym("prevp"), sym("i64")],
                [sym("infop"), sym("i64")],
                [sym("ilen"), sym("i64")],
                [sym("ctr"), sym("i64")],
                [sym("out32"), sym("ptr")]
            ]
        ),
        sym("->"),
        None,
        [sym("attrs"), sym("noguard"), sym("no-tc")],
        [
            sym("let*"),
            [
                [sym("st"), sym("ptr"), [sym("alloca"), 32]],
                [sym("blk"), sym("ptr"), [sym("alloca"), 64]],
                [sym("shani"), sym("i64"), [sym("call"), "rt_w1d_sha256_hw_flag"]],
                [
                    sym("tot"),
                    sym("i64"),
                    [sym("+"), [sym("+"), [sym("if"), [sym(">"), sym("ctr"), 1], 32, 0], sym("ilen")], 1]
                ],
                [sym("bfill"), sym("i64"), 0],
                [sym("pos"), sym("i64"), 0]
            ],
            [
                sym("vstore"),
                [sym("vec"), sym("i8"), 16],
                sym("st"),
                0,
                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("mid64"), 0]
            ],
            [
                sym("vstore"),
                [sym("vec"), sym("i8"), 16],
                sym("st"),
                16,
                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("mid64"), 16]
            ],
            [
                sym("if"),
                [sym(">"), sym("ctr"), 1],
                [
                    sym("let"),
                    [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("prevp")]]],
                    [
                        sym("vstore"),
                        [sym("vec"), sym("i8"), 16],
                        sym("blk"),
                        0,
                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("pp"), 0]
                    ],
                    [
                        sym("vstore"),
                        [sym("vec"), sym("i8"), 16],
                        sym("blk"),
                        16,
                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("pp"), 16]
                    ],
                    [sym("set!"), sym("bfill"), 32]
                ]
            ],
            (
                [
                    sym("while"),
                    [sym("<"), sym("pos"), sym("ilen")],
                    [
                        sym("store"),
                        sym("i8"),
                        sym("blk"),
                        [sym("and"), sym("bfill"), 63],
                        [sym("load"), sym("i8"), sym("hbuf"), [sym("and"), sym("pos"), 1023]]
                    ],
                    [sym("set!"), sym("bfill"), [sym("+"), sym("bfill"), 1]],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]],
                    [
                        sym("if"),
                        [sym("=="), sym("bfill"), 64],
                        [
                            sym("progn"),
                            [
                                sym("if"),
                                [sym("!="), sym("shani"), 0],
                                [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], 1],
                                [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("st"), [sym("ptr->i64"), sym("blk")], 1]
                            ],
                            [sym("set!"), sym("bfill"), 0]
                        ]
                    ]
                ]
                if al_truthy(buf_p)
                else [
                    sym("progn"),
                    [
                        sym("if"),
                        [sym("and"), [sym(">"), sym("bfill"), 0], [sym(">="), sym("ilen"), 32]],
                        [
                            sym("let"),
                            [[sym("ip"), sym("ptr"), [sym("i64->ptr"), sym("infop")]], [sym("i"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), 32],
                                [
                                    sym("store"),
                                    sym("i8"),
                                    sym("blk"),
                                    [sym("and"), [sym("+"), 32, sym("i")], 63],
                                    [sym("load"), sym("i8"), sym("ip"), sym("i")]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("shani"), 0],
                                [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], 1],
                                [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("st"), [sym("ptr->i64"), sym("blk")], 1]
                            ],
                            [sym("set!"), sym("pos"), 32],
                            [sym("set!"), sym("bfill"), 0]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("rem0"), sym("i64"), [sym("-"), sym("ilen"), sym("pos")]]],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("=="), sym("bfill"), 0],
                                [sym(">="), sym("rem0"), 64],
                                [sym("u<="), sym("rem0"), 1073741824]
                            ],
                            [
                                sym("let"),
                                [[sym("nblks"), sym("i64"), [sym("shr"), sym("rem0"), 6]]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("shani"), 0],
                                    [
                                        sym("call-void"),
                                        "rt_sha256_blocks_shani",
                                        sym("st"),
                                        [sym("+"), sym("infop"), sym("pos")],
                                        sym("nblks")
                                    ],
                                    [
                                        sym("call-void"),
                                        "rt_w1d_sha256_blocks_scalar",
                                        sym("st"),
                                        [sym("+"), sym("infop"), sym("pos")],
                                        sym("nblks")
                                    ]
                                ],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), [sym("shl"), sym("nblks"), 6]]]
                            ]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("rem"), sym("i64"), [sym("-"), sym("ilen"), sym("pos")]],
                            [sym("ip"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("infop"), sym("pos")]]],
                            [sym("i"), sym("i64"), 0]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("rem")],
                            [
                                sym("store"),
                                sym("i8"),
                                sym("blk"),
                                [sym("and"), [sym("+"), sym("bfill"), sym("i")], 63],
                                [sym("load"), sym("i8"), sym("ip"), sym("i")]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [sym("set!"), sym("bfill"), [sym("+"), sym("bfill"), sym("rem")]]
                    ]
                ]
            ),
            [
                sym("store"),
                sym("i8"),
                sym("blk"),
                [sym("and"), sym("bfill"), 63],
                [sym("trunc"), sym("i8"), sym("ctr")]
            ],
            [sym("set!"), sym("bfill"), [sym("+"), sym("bfill"), 1]],
            [
                sym("call-void"),
                "rt_zc_hmac_hkdf_fin",
                sym("st"),
                sym("blk"),
                sym("mid64"),
                sym("bfill"),
                sym("tot"),
                sym("out32")
            ],
            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("st"), 32],
            [sym("call-void"), "rt_w1d_aead_zero_buf", sym("blk"), 64]
        ]
    ]

# Shared HMAC-SHA256 ipad/opad, HKDF step finalizer, midstate, and step helpers.
# local
def xa_air_rt_w1d_zc_hkdf_midstate():
    return [
        [
            sym("routine"),
            "rt_zc_hmac_hkdf_fin",
            [
                [sym("st"), sym("ptr")],
                [sym("blk"), sym("ptr")],
                [sym("mid64"), sym("ptr")],
                [sym("$x7"), sym("bfill"), sym("tot")],
                [sym("out32"), sym("ptr")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("$x9"),
                [sym("shani"), [sym("call"), "rt_w1d_sha256_hw_flag"]],
                [
                    sym("$x11"),
                    [sym("=="), sym("bfill"), 64],
                    [
                        sym("$x12"),
                        sym("shani"),
                        [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], 1],
                        [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("st"), [sym("ptr->i64"), sym("blk")], 1]
                    ],
                    [sym("set!"), sym("bfill"), 0]
                ],
                [sym("$x4"), sym("blk"), [sym("and"), sym("bfill"), 63], 128],
                [
                    sym("$x9"),
                    [sym("z"), [sym("+"), sym("bfill"), 1]],
                    [
                        sym("while"),
                        [sym("<"), sym("z"), 64],
                        [sym("$x4"), sym("blk"), [sym("and"), sym("z"), 63], 0],
                        [sym("$x23"), sym("z"), 1]
                    ]
                ],
                [
                    sym("$x11"),
                    [sym(">="), sym("bfill"), 56],
                    [
                        sym("$x12"),
                        sym("shani"),
                        [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], 1],
                        [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("st"), [sym("ptr->i64"), sym("blk")], 1]
                    ],
                    [sym("$x3"), sym("blk"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0]
                ],
                [
                    sym("store"),
                    sym("i64"),
                    sym("blk"),
                    56,
                    [sym("bswap64"), [sym("shl"), [sym("+"), 64, sym("tot")], 3]]
                ],
                [
                    sym("$x12"),
                    sym("shani"),
                    [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], 1],
                    [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("st"), [sym("ptr->i64"), sym("blk")], 1]
                ],
                [
                    sym("$x9"),
                    [sym("i"), 0],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), 32],
                        [
                            sym("store"),
                            sym("i32"),
                            sym("blk"),
                            [sym("and"), sym("i"), 28],
                            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), [sym("and"), sym("i"), 28]]]
                        ],
                        [sym("$x23"), sym("i"), 4]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]]],
                    [
                        sym("vstore"),
                        [sym("vec"), sym("i8"), 16],
                        sym("blk"),
                        32,
                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("hcp"), 32]
                    ],
                    [
                        sym("vstore"),
                        [sym("vec"), sym("i8"), 16],
                        sym("blk"),
                        48,
                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("hcp"), 48]
                    ]
                ],
                [
                    sym("vstore"),
                    [sym("vec"), sym("i8"), 16],
                    sym("st"),
                    0,
                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("mid64"), 32]
                ],
                [
                    sym("vstore"),
                    [sym("vec"), sym("i8"), 16],
                    sym("st"),
                    16,
                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("mid64"), 48]
                ],
                [
                    sym("$x12"),
                    sym("shani"),
                    [sym("call-void"), "rt_sha256_blocks_shani", sym("st"), [sym("ptr->i64"), sym("blk")], 1],
                    [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("st"), [sym("ptr->i64"), sym("blk")], 1]
                ],
                [
                    sym("$x9"),
                    [sym("i"), 0],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), 32],
                        [
                            sym("store"),
                            sym("i32"),
                            sym("out32"),
                            [sym("and"), sym("i"), 28],
                            [sym("bswap32"), [sym("load"), sym("i32"), sym("st"), [sym("and"), sym("i"), 28]]]
                        ],
                        [sym("$x23"), sym("i"), 4]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_hmac_init_pads",
            [[sym("$x7"), sym("kp"), sym("klen")], [sym("ipad"), sym("ptr")], [sym("opad"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("if"),
                [sym("or"), [sym("=="), sym("klen"), 32], [sym(">"), sym("klen"), 64]],
                [
                    sym("let"),
                    [
                        [
                            sym("src"),
                            sym("ptr"),
                            [sym("if"), [sym("=="), sym("klen"), 32], [sym("i64->ptr"), sym("kp")], sym("ipad")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym(">"), sym("klen"), 64],
                        [sym("call-void"), "rt_sha256_raw", sym("kp"), sym("klen"), [sym("ptr->i64"), sym("ipad")]]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("$x2"),
                                sym("k0"),
                                [sym("load"), sym("i64"), sym("src"), 0],
                                sym("k1"),
                                [sym("load"), sym("i64"), sym("src"), 8],
                                sym("k2"),
                                [sym("load"), sym("i64"), sym("src"), 16],
                                sym("k3"),
                                [sym("load"), sym("i64"), sym("src"), 24]
                            ],
                            [sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]],
                            [
                                sym("ip16"),
                                [sym("vec"), sym("i8"), 16],
                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("hcp"), 0]
                            ],
                            [
                                sym("op16"),
                                [sym("vec"), sym("i8"), 16],
                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("hcp"), 16]
                            ]
                        ],
                        [
                            sym("$x3"),
                            sym("ipad"),
                            0,
                            [sym("xor"), sym("k0"), 3906369333256140342],
                            8,
                            [sym("xor"), sym("k1"), 3906369333256140342],
                            16,
                            [sym("xor"), sym("k2"), 3906369333256140342],
                            24,
                            [sym("xor"), sym("k3"), 3906369333256140342]
                        ],
                        [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("ipad"), 32, sym("ip16")],
                        [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("ipad"), 48, sym("ip16")],
                        [
                            sym("$x3"),
                            sym("opad"),
                            0,
                            [sym("xor"), sym("k0"), 6655295901103053916],
                            8,
                            [sym("xor"), sym("k1"), 6655295901103053916],
                            16,
                            [sym("xor"), sym("k2"), 6655295901103053916],
                            24,
                            [sym("xor"), sym("k3"), 6655295901103053916]
                        ],
                        [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("opad"), 32, sym("op16")],
                        [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("opad"), 48, sym("op16")]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("kptr"), sym("ptr"), [sym("i64->ptr"), sym("kp")]],
                        [sym("$x2"), sym("k8"), [sym("and"), sym("klen"), -8], sym("i"), 0, sym("j"), 0]
                    ],
                    [sym("$x3"), sym("ipad"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0, 56, 0],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("k8")],
                        [
                            sym("store"),
                            sym("i64"),
                            sym("ipad"),
                            [sym("and"), sym("i"), 56],
                            [sym("load"), sym("i64"), sym("kptr"), sym("i")]
                        ],
                        [sym("$x23"), sym("i"), 8]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("klen")],
                        [
                            sym("store"),
                            sym("i8"),
                            sym("ipad"),
                            [sym("and"), sym("i"), 63],
                            [sym("load"), sym("i8"), sym("kptr"), sym("i")]
                        ],
                        [sym("$x23"), sym("i"), 1]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), 8],
                        [
                            sym("$x9"),
                            [sym("kw"), [sym("loadx"), sym("i64"), sym("ipad"), sym("j"), 8, 0]],
                            [
                                sym("storex"),
                                sym("i64"),
                                sym("ipad"),
                                sym("j"),
                                8,
                                0,
                                [sym("xor"), sym("kw"), 3906369333256140342]
                            ],
                            [
                                sym("storex"),
                                sym("i64"),
                                sym("opad"),
                                sym("j"),
                                8,
                                0,
                                [sym("xor"), sym("kw"), 6655295901103053916]
                            ]
                        ],
                        [sym("$x23"), sym("j"), 1]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_hmac_sha256_midstate_raw",
            [[sym("$x7"), sym("kp"), sym("klen")], [sym("mid64"), sym("ptr")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let*"),
                [
                    [sym("scratch"), sym("ptr"), [sym("alloca"), 128]],
                    [sym("opad"), sym("ptr"), [sym("ptr+"), sym("scratch"), 64]],
                    [sym("shani"), sym("i64"), [sym("call"), "rt_w1d_sha256_hw_flag"]]
                ],
                [sym("call-void"), "rt_w1d_hmac_init_pads", sym("kp"), sym("klen"), sym("scratch"), sym("opad")],
                [
                    sym("let*"),
                    [
                        [sym("h0p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]]]],
                        [
                            sym("h0a"),
                            [sym("vec"), sym("i8"), 16],
                            [sym("vload"), [sym("vec"), sym("i8"), 16], sym("h0p"), 0]
                        ],
                        [
                            sym("h0b"),
                            [sym("vec"), sym("i8"), 16],
                            [sym("vload"), [sym("vec"), sym("i8"), 16], sym("h0p"), 16]
                        ],
                        [sym("ost"), sym("ptr"), [sym("alloca"), 32]]
                    ],
                    [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("mid64"), 0, sym("h0a")],
                    [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("mid64"), 16, sym("h0b")],
                    [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("ost"), 0, sym("h0a")],
                    [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("ost"), 16, sym("h0b")],
                    [
                        sym("$x12"),
                        sym("shani"),
                        [
                            sym("progn"),
                            [sym("call-void"), "rt_sha256_blocks_shani", sym("mid64"), [sym("ptr->i64"), sym("scratch")], 1],
                            [
                                sym("call-void"),
                                "rt_sha256_blocks_shani",
                                sym("ost"),
                                [sym("+"), [sym("ptr->i64"), sym("scratch")], 64],
                                1
                            ]
                        ],
                        [
                            sym("progn"),
                            [
                                sym("call-void"),
                                "rt_w1d_sha256_blocks_scalar",
                                sym("mid64"),
                                [sym("ptr->i64"), sym("scratch")],
                                1
                            ],
                            [
                                sym("call-void"),
                                "rt_w1d_sha256_blocks_scalar",
                                sym("ost"),
                                [sym("+"), [sym("ptr->i64"), sym("scratch")], 64],
                                1
                            ]
                        ]
                    ],
                    [
                        sym("vstore"),
                        [sym("vec"), sym("i8"), 16],
                        sym("mid64"),
                        32,
                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("ost"), 0]
                    ],
                    [
                        sym("vstore"),
                        [sym("vec"), sym("i8"), 16],
                        sym("mid64"),
                        48,
                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("ost"), 16]
                    ],
                    [sym("call-void"), "rt_w1d_aead_zero_buf", sym("ost"), 32]
                ],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("scratch"), 128]
            ]
        ],
        xa_air_rt_w1d_zc_hkdf_step_one("rt_zc_hmac_sha256_hkdf_step", None),
        xa_air_rt_w1d_zc_hkdf_step_one("rt_zc_hmac_sha256_hkdf_step_buf", True)
    ]

# Fused short-message 1-block HMAC helper for zero-copy HKDF-SHA256 (`ilen <= 54`).
# local
def xa_air_rt_w1d_zc_hkdf_1blk():
    return [
        [
            sym("routine"),
            "rt_zc_hmac_sha256_1blk_raw",
            [[sym("$x7"), sym("kp"), sym("klen"), sym("infop"), sym("ilen"), sym("out32")]],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard"), sym("no-tc")],
            [
                sym("let*"),
                [
                    [sym("scratch"), sym("ptr"), [sym("alloca"), 288]],
                    [sym("ipad"), sym("ptr"), [sym("ptr+"), sym("scratch"), 32]],
                    [sym("mblk"), sym("ptr"), [sym("ptr+"), sym("scratch"), 96]],
                    [sym("opad"), sym("ptr"), [sym("ptr+"), sym("scratch"), 160]],
                    [sym("shani"), sym("i64"), [sym("call"), "rt_w1d_sha256_hw_flag"]]
                ],
                [sym("call-void"), "rt_w1d_hmac_init_pads", sym("kp"), sym("klen"), sym("ipad"), sym("opad")],
                [sym("$x3"), sym("mblk"), 0, 0, 8, 0, 16, 0, 24, 0, 32, 0, 40, 0, 48, 0],
                [
                    sym("let"),
                    [[sym("ip"), sym("ptr"), [sym("i64->ptr"), sym("infop")]], [sym("i"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("ilen")],
                        [
                            sym("store"),
                            sym("i8"),
                            sym("mblk"),
                            [sym("and"), sym("i"), 63],
                            [sym("load"), sym("i8"), sym("ip"), [sym("and"), sym("i"), 63]]
                        ],
                        [sym("$x23"), sym("i"), 1]
                    ]
                ],
                [sym("$x4"), sym("mblk"), [sym("and"), sym("ilen"), 63], 1],
                [sym("$x4"), sym("mblk"), [sym("and"), [sym("+"), sym("ilen"), 1], 63], 128],
                [
                    sym("store"),
                    sym("i64"),
                    sym("mblk"),
                    56,
                    [sym("bswap64"), [sym("shl"), [sym("+"), 65, sym("ilen")], 3]]
                ],
                [
                    sym("let*"),
                    [
                        [sym("h0p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_h0"]]]],
                        [
                            sym("h0a"),
                            [sym("vec"), sym("i8"), 16],
                            [sym("vload"), [sym("vec"), sym("i8"), 16], sym("h0p"), 0]
                        ],
                        [
                            sym("h0b"),
                            [sym("vec"), sym("i8"), 16],
                            [sym("vload"), [sym("vec"), sym("i8"), 16], sym("h0p"), 16]
                        ],
                        [sym("hcp"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_hmac_consts"]]]]
                    ],
                    [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("scratch"), 0, sym("h0a")],
                    [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("scratch"), 16, sym("h0b")],
                    [
                        sym("$x12"),
                        sym("shani"),
                        [sym("call-void"), "rt_sha256_blocks_shani", sym("scratch"), [sym("ptr->i64"), sym("ipad")], 2],
                        [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("scratch"), [sym("ptr->i64"), sym("ipad")], 2]
                    ],
                    [
                        sym("$x9"),
                        [sym("i"), 0],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), 32],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("scratch"),
                                [sym("+"), 224, [sym("and"), sym("i"), 28]],
                                [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), [sym("and"), sym("i"), 28]]]
                            ],
                            [sym("$x23"), sym("i"), 4]
                        ]
                    ],
                    [
                        sym("vstore"),
                        [sym("vec"), sym("i8"), 16],
                        sym("scratch"),
                        256,
                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("hcp"), 32]
                    ],
                    [
                        sym("vstore"),
                        [sym("vec"), sym("i8"), 16],
                        sym("scratch"),
                        272,
                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("hcp"), 48]
                    ],
                    [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("scratch"), 0, sym("h0a")],
                    [sym("vstore"), [sym("vec"), sym("i8"), 16], sym("scratch"), 16, sym("h0b")],
                    [
                        sym("$x12"),
                        sym("shani"),
                        [sym("call-void"), "rt_sha256_blocks_shani", sym("scratch"), [sym("ptr->i64"), sym("opad")], 2],
                        [sym("call-void"), "rt_w1d_sha256_blocks_scalar", sym("scratch"), [sym("ptr->i64"), sym("opad")], 2]
                    ]
                ],
                [
                    sym("let"),
                    [[sym("dp"), sym("ptr"), [sym("i64->ptr"), sym("out32")]], [sym("i"), sym("i64"), 0]],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), 32],
                        [
                            sym("store"),
                            sym("i32"),
                            sym("dp"),
                            [sym("and"), sym("i"), 28],
                            [sym("bswap32"), [sym("load"), sym("i32"), sym("scratch"), [sym("and"), sym("i"), 28]]]
                        ],
                        [sym("$x23"), sym("i"), 4]
                    ]
                ],
                [sym("call-void"), "rt_w1d_aead_zero_buf", sym("scratch"), 288]
            ]
        ]
    ]

# Public no-TC HKDF-SHA256 Extract, Expand, and RFC 8446 §7.1 TLS 1.3 HKDF-Expand-Label kernels.
# local
def xa_air_rt_w1d_zc_hkdf_kernels():
    return xa_std_parse_lisp("(routine \"rt_zc_hkdf_copy_blk\" ((tprev ptr) ($x7 op pos olen)) -> (i64) (attrs noguard no-tc) ($x9 (rem (- olen pos)) (if (>= rem 32) (let ((dp ptr (i64->ptr (+ op pos)))) ($x3 dp 0 (load i64 tprev 0) 8 (load i64 tprev 8) 16 (load i64 tprev 16) 24 (load i64 tprev 24)) (ret (+ pos 32))) ($x9 (k 0) (while (< k rem) (store i8 (i64->ptr (+ op (+ pos k))) 0 (load i8 tprev (and k 31))) ($x23 k 1)) (ret olen))))) (routine \"rt_zc_hkdf_sha256_extract_raw\" (($x7 sp slen ip ilen op ocap)) -> (i64) (attrs noguard no-tc) ($x14 (or (!= (call \"rt_zc_span_bad\" sp slen 1073741824 0) 0) (!= (call \"rt_zc_span_bad\" ip ilen 1073741824 0) 0) (!= (call \"rt_zc_span_bad\" op ocap 1073741824 1) 0) (< ocap 32) (!= (call \"rt_zc_overlaps\" op 32 sp slen) 0) (!= (call \"rt_zc_overlaps\" op 32 ip ilen) 0)) -1) (if (== slen 0) (let ((z32 ptr (alloca 32))) ($x3 z32 0 0 8 0 16 0 24 0) (call-void \"rt_hmac_sha256_raw\" (ptr->i64 z32) 32 ip ilen op)) (call-void \"rt_hmac_sha256_raw\" sp slen ip ilen op)) (if (== (call \"rt_w1d_sha256_hw_flag\") 0) (call-void \"rt_w1d_aes_scrub_stack\")) (ret 32)) (routine \"rt_zc_hkdf_sha256_expand_raw\" (($x7 prkp plen infop ilen op olen)) -> (i64) (attrs noguard no-tc) ($x14 (or (< plen 32) (!= (call \"rt_zc_span_bad\" prkp plen 1073741824 1) 0) (!= (call \"rt_zc_span_bad\" infop ilen 1073741824 0) 0) (!= (call \"rt_zc_span_bad\" op olen 8160 0) 0) (!= (call \"rt_zc_overlaps\" op olen prkp plen) 0) (!= (call \"rt_zc_overlaps\" op olen infop ilen) 0)) -1) ($x14 (== olen 0) 0) (if (and (<= olen 32) (<= ilen 54)) (if (== olen 32) (call-void \"rt_zc_hmac_sha256_1blk_raw\" prkp plen infop ilen op) (let ((t1 ptr (alloca 32))) (call-void \"rt_zc_hmac_sha256_1blk_raw\" prkp plen infop ilen (ptr->i64 t1)) (call \"rt_zc_hkdf_copy_blk\" t1 op 0 olen) (call-void \"rt_w1d_aead_zero_buf\" t1 32))) (let ((mid64 ptr (alloca 64)) (tprev ptr (alloca 32)) ($x2 pos 0 ctr 1)) (call-void \"rt_w1d_hmac_sha256_midstate_raw\" prkp plen mid64) (while (< pos olen) (call-void \"rt_zc_hmac_sha256_hkdf_step\" mid64 (ptr->i64 tprev) infop ilen ctr tprev) (set! pos (call \"rt_zc_hkdf_copy_blk\" tprev op pos olen)) ($x23 ctr 1)) (call-void \"rt_w1d_aead_zero_buf\" tprev 32) (call-void \"rt_w1d_aead_zero_buf\" mid64 64))) (if (== (call \"rt_w1d_sha256_hw_flag\") 0) (call-void \"rt_w1d_aes_scrub_stack\")) (ret olen)) (routine \"rt_zc_hkdf_sha256_expand_label_raw\" ((args ptr)) -> (i64) (attrs noguard no-tc) ($x14 (== (ptr->i64 args) 0) -1) ($x8 (sp (load i64 args 0) slen (load i64 args 8) lp (load i64 args 16) llen (load i64 args 24) cp (load i64 args 32) clen (load i64 args 40) op (load i64 args 48) olen (load i64 args 56)) ($x14 (or (< slen 32) (< llen 1) (!= (call \"rt_zc_span_bad\" sp slen 1073741824 1) 0) (!= (call \"rt_zc_span_bad\" lp llen 249 1) 0) (!= (call \"rt_zc_span_bad\" cp clen 255 0) 0) (!= (call \"rt_zc_span_bad\" op olen 8160 0) 0) (!= (call \"rt_zc_overlaps\" op olen sp slen) 0) (!= (call \"rt_zc_overlaps\" op olen lp llen) 0) (!= (call \"rt_zc_overlaps\" op olen cp clen) 0)) -1) ($x14 (== olen 0) 0) (let ((info_len i64 (+ (+ 10 llen) clen)) (hbuf ptr (alloca 1024)) ($x2 i 0 j 0)) ($x4 hbuf 0 (and (shr olen 8) 255)) ($x4 hbuf 1 (and olen 255)) ($x4 hbuf 2 (+ 6 llen)) ($x4 hbuf 3 116) ($x4 hbuf 4 108) ($x4 hbuf 5 115) ($x4 hbuf 6 49) ($x4 hbuf 7 51) ($x4 hbuf 8 32) (while (< i llen) (store i8 hbuf (and (+ 9 i) 1023) (load i8 (i64->ptr lp) i)) ($x23 i 1)) ($x4 hbuf (and (+ 9 llen) 1023) clen) (while (< j clen) (store i8 hbuf (and (+ (+ 10 llen) j) 1023) (load i8 (i64->ptr cp) j)) ($x23 j 1)) (if (and (<= olen 32) (<= info_len 54)) (progn (if (== olen 32) (call-void \"rt_zc_hmac_sha256_1blk_raw\" sp slen (ptr->i64 hbuf) info_len op) (let ((t1 ptr (alloca 32))) (call-void \"rt_zc_hmac_sha256_1blk_raw\" sp slen (ptr->i64 hbuf) info_len (ptr->i64 t1)) (call \"rt_zc_hkdf_copy_blk\" t1 op 0 olen) (call-void \"rt_w1d_aead_zero_buf\" t1 32))) (call-void \"rt_w1d_aead_zero_buf\" hbuf 64)) (let ((mid64 ptr (alloca 64)) (tprev ptr (alloca 32)) ($x2 pos 0 ctr 1)) (call-void \"rt_w1d_hmac_sha256_midstate_raw\" sp slen mid64) (while (< pos olen) (call-void \"rt_zc_hmac_sha256_hkdf_step_buf\" mid64 (ptr->i64 tprev) hbuf info_len ctr tprev) (set! pos (call \"rt_zc_hkdf_copy_blk\" tprev op pos olen)) ($x23 ctr 1)) (call-void \"rt_w1d_aead_zero_buf\" tprev 32) (call-void \"rt_w1d_aead_zero_buf\" mid64 64) (call-void \"rt_w1d_aead_zero_buf\" hbuf (if (<= info_len 64) 64 528)))) (if (== (call \"rt_w1d_sha256_hw_flag\") 0) (call-void \"rt_w1d_aes_scrub_stack\")) (ret olen))))")

# Compact AST builders for boxed `!ffi` zero-copy context and 6-arg wrappers (Wasm32-only span check saves x64 tmpl).
# local
def xa_air_rt_w1d_zc_ffi_ctx_init_one(nm, rnm, csz):
    return [
        sym("routine"),
        nm,
        [[sym("cv"), sym("val")], [sym("kv"), sym("val")], [sym("kl"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
            [sym("tailcall"), "rt_ffi_sb_cap_val"]
        ],
        [
            sym("let*"),
            [
                [sym("c"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("cv")]],
                [sym("k"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("kv")]],
                [sym("kn"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("kl")]]
            ],
            [
                sym("impl"),
                [
                    sym("wasm32"),
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("c"), csz], 0],
                            [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("k"), sym("kn")], 0]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), -1, 3]]]
                    ]
                ],
                [sym("portable"), [sym("progn")]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("call"), rnm, sym("c"), sym("k"), sym("kn")], 3]]]
        ]
    ]

# Build a 1-arg boxed `!ffi` context wipe wrapper (`csz` = 256/320/2048).
# local
def xa_air_rt_w1d_zc_ffi_ctx_wipe_one(nm, rnm, csz):
    return [
        sym("routine"),
        nm,
        [[sym("cv"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
            [sym("tailcall"), "rt_ffi_sb_cap_val"]
        ],
        [
            sym("let"),
            [[sym("c"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("cv")]]],
            [
                sym("impl"),
                [
                    sym("wasm32"),
                    [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("c"), csz], 0],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), -1, 3]]]
                    ]
                ],
                [sym("portable"), [sym("progn")]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("call"), rnm, sym("c")], 3]]]
        ]
    ]

# Build a 5-arg boxed `!ffi` ECB context encrypt/hp-mask wrapper (`csz` = 256/320).
# local
def xa_air_rt_w1d_zc_ffi_ctx_ecb_one(nm, rnm, csz):
    return [
        sym("routine"),
        nm,
        [
            [sym("cv"), sym("val")],
            [sym("iv"), sym("val")],
            [sym("il"), sym("val")],
            [sym("ov"), sym("val")],
            [sym("oc"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
            [sym("tailcall"), "rt_ffi_sb_cap_val"]
        ],
        [
            sym("let*"),
            [
                [sym("c"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("cv")]],
                [sym("ip"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("iv")]],
                [sym("in"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("il")]],
                [sym("op"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("ov")]],
                [sym("on"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("oc")]]
            ],
            [
                sym("impl"),
                [
                    sym("wasm32"),
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("c"), csz], 0],
                            [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("ip"), sym("in")], 0],
                            [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("op"), sym("on")], 0]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), -1, 3]]]
                    ]
                ],
                [sym("portable"), [sym("progn")]]
            ],
            [
                sym("ret"),
                [
                    sym("fix-word"),
                    [sym("shl"), [sym("call"), rnm, sym("c"), sym("ip"), sym("in"), sym("op"), sym("on")], 3]
                ]
            ]
        ]
    ]

# Build an 11-arg boxed `!ffi` GCM context seal/open/open-noclobb wrapper.
# local
def xa_air_rt_w1d_zc_ffi_ctx_gcm_one(nm, rnm, open_p):
    ps = (
        [
            [sym("cv"), sym("val")],
            [sym("np"), sym("val")],
            [sym("nl"), sym("val")],
            [sym("ap"), sym("val")],
            [sym("al"), sym("val")],
            [sym("sp"), sym("val")],
            [sym("sl"), sym("val")],
            [sym("tp"), sym("val")],
            [sym("tl"), sym("val")],
            [sym("dp"), sym("val")],
            [sym("dc"), sym("val")]
        ]
        if al_truthy(open_p)
        else [
            [sym("cv"), sym("val")],
            [sym("np"), sym("val")],
            [sym("nl"), sym("val")],
            [sym("ap"), sym("val")],
            [sym("al"), sym("val")],
            [sym("sp"), sym("val")],
            [sym("sl"), sym("val")],
            [sym("dp"), sym("val")],
            [sym("dc"), sym("val")],
            [sym("tp"), sym("val")],
            [sym("tc"), sym("val")]
        ]
    )
    p56 = (
        [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 56, sym("tp"), sym("tl")], 0]
        if al_truthy(open_p)
        else [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 56, sym("dp"), sym("dc")], 0]
    )
    p72 = (
        [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 72, sym("dp"), sym("dc")], 0]
        if al_truthy(open_p)
        else [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 72, sym("tp"), sym("tc")], 0]
    )
    return [
        sym("routine"),
        nm,
        ps,
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
            [sym("tailcall"), "rt_ffi_sb_cap_val"]
        ],
        [
            sym("let*"),
            [
                [sym("args"), sym("i64"), [sym("ptr->i64"), [sym("alloca"), 96]]],
                [sym("c"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("cv")]],
                [sym("p0"), sym("ptr"), [sym("i64->ptr"), sym("args")]]
            ],
            [sym("store"), sym("i64"), sym("p0"), 0, sym("c")],
            [sym("store"), sym("i64"), sym("p0"), 88, 0],
            [
                sym("impl"),
                [
                    sym("wasm32"),
                    [
                        sym("if"),
                        [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("c"), 2048], 0],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), -1, 3]]]
                    ]
                ],
                [sym("portable"), [sym("progn")]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 8, sym("np"), sym("nl")], 0],
                    [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 24, sym("ap"), sym("al")], 0],
                    [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 40, sym("sp"), sym("sl")], 0],
                    p56,
                    p72
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), -1, 3]]]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("call"), rnm, [sym("i64->ptr"), sym("args")]], 3]]]
        ]
    ]

# Build a 6-arg `(ptr, len) x 3` boxed `!ffi` wrapper (HMAC, HMAC-trunc, ChaCha HP, AES-ECB block, HKDF extract/expand).
# local
def xa_air_rt_w1d_zc_ffi_6arg_one(nm, rnm):
    return [
        sym("routine"),
        nm,
        [
            [sym("a0"), sym("val")],
            [sym("l0"), sym("val")],
            [sym("a1"), sym("val")],
            [sym("l1"), sym("val")],
            [sym("a2"), sym("val")],
            [sym("l2"), sym("val")]
        ],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
            [sym("tailcall"), "rt_ffi_sb_cap_val"]
        ],
        [
            sym("let*"),
            [
                [sym("p0"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("a0")]],
                [sym("n0"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("l0")]],
                [sym("p1"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("a1")]],
                [sym("n1"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("l1")]],
                [sym("p2"), sym("i64"), [sym("call"), "rt_ffi_val_to_u64", sym("a2")]],
                [sym("n2"), sym("i64"), [sym("call"), "rt_ffi_val_to_i64", sym("l2")]]
            ],
            [
                sym("impl"),
                [
                    sym("wasm32"),
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("p0"), sym("n0")], 0],
                            [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("p1"), sym("n1")], 0],
                            [sym("=="), [sym("call"), "rt_ffi_zc_wasm_span_ok", sym("p2"), sym("n2")], 0]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), -1, 3]]]
                    ]
                ],
                [sym("portable"), [sym("progn")]]
            ],
            [
                sym("ret"),
                [
                    sym("fix-word"),
                    [
                        sym("shl"),
                        [sym("call"), rnm, sym("p0"), sym("n0"), sym("p1"), sym("n1"), sym("p2"), sym("n2")],
                        3
                    ]
                ]
            ]
        ]
    ]

# Boxed !ffi fallback wrappers for pre-expanded AES-128/256 ECB & GCM ctx, HKDF-SHA256, HMAC-trunc, and one-shot ECB.
# local
def xa_air_rt_w1d_zc_ffi_ctx_hkdf_wrappers():
    return [
        xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_hmac_sha256_trunc", "rt_zc_hmac_sha256_trunc_raw"),
        xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_aes128_ecb_block", "rt_zc_aes128_ecb_block_raw"),
        xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_aes256_ecb_block", "rt_zc_aes256_ecb_block_raw"),
        xa_air_rt_w1d_zc_ffi_ctx_init_one("rt_ffi_zc_aes128_ecb_ctx_init", "rt_zc_aes128_ecb_ctx_init", 256),
        xa_air_rt_w1d_zc_ffi_ctx_ecb_one("rt_ffi_zc_aes128_ecb_ctx_encrypt_block", "rt_zc_aes128_ecb_ctx_encrypt_block", 256),
        xa_air_rt_w1d_zc_ffi_ctx_ecb_one("rt_ffi_zc_aes128_ecb_ctx_hp_mask", "rt_zc_aes128_ecb_ctx_hp_mask", 256),
        xa_air_rt_w1d_zc_ffi_ctx_wipe_one("rt_ffi_zc_aes128_ecb_ctx_wipe", "rt_zc_aes128_ecb_ctx_wipe", 256),
        xa_air_rt_w1d_zc_ffi_ctx_init_one("rt_ffi_zc_aes256_ecb_ctx_init", "rt_zc_aes256_ecb_ctx_init", 320),
        xa_air_rt_w1d_zc_ffi_ctx_ecb_one("rt_ffi_zc_aes256_ecb_ctx_encrypt_block", "rt_zc_aes256_ecb_ctx_encrypt_block", 320),
        xa_air_rt_w1d_zc_ffi_ctx_ecb_one("rt_ffi_zc_aes256_ecb_ctx_hp_mask", "rt_zc_aes256_ecb_ctx_hp_mask", 320),
        xa_air_rt_w1d_zc_ffi_ctx_wipe_one("rt_ffi_zc_aes256_ecb_ctx_wipe", "rt_zc_aes256_ecb_ctx_wipe", 320),
        xa_air_rt_w1d_zc_ffi_ctx_init_one("rt_ffi_zc_aes128_gcm_ctx_init", "rt_zc_aes128_gcm_ctx_init", 2048),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one("rt_ffi_zc_aes128_gcm_ctx_seal", "rt_zc_aes128_gcm_ctx_seal_ctx", None),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one("rt_ffi_zc_aes128_gcm_ctx_open", "rt_zc_aes128_gcm_ctx_open_ctx", True),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one("rt_ffi_zc_aes128_gcm_ctx_open_noclobb", "rt_zc_aes128_gcm_ctx_open_noclobb_ctx", True),
        xa_air_rt_w1d_zc_ffi_ctx_wipe_one("rt_ffi_zc_aes128_gcm_ctx_wipe", "rt_zc_aes128_gcm_ctx_wipe", 2048),
        xa_air_rt_w1d_zc_ffi_ctx_init_one("rt_ffi_zc_aes256_gcm_ctx_init", "rt_zc_aes256_gcm_ctx_init", 2048),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one("rt_ffi_zc_aes256_gcm_ctx_seal", "rt_zc_aes256_gcm_ctx_seal_ctx", None),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one("rt_ffi_zc_aes256_gcm_ctx_open", "rt_zc_aes256_gcm_ctx_open_ctx", True),
        xa_air_rt_w1d_zc_ffi_ctx_gcm_one("rt_ffi_zc_aes256_gcm_ctx_open_noclobb", "rt_zc_aes256_gcm_ctx_open_noclobb_ctx", True),
        xa_air_rt_w1d_zc_ffi_ctx_wipe_one("rt_ffi_zc_aes256_gcm_ctx_wipe", "rt_zc_aes256_gcm_ctx_wipe", 2048),
        xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_hkdf_sha256_extract", "rt_zc_hkdf_sha256_extract_raw"),
        xa_air_rt_w1d_zc_ffi_6arg_one("rt_ffi_zc_hkdf_sha256_expand", "rt_zc_hkdf_sha256_expand_raw"),
        [
            sym("routine"),
            "rt_ffi_zc_hkdf_sha256_expand_label",
            [
                [sym("sp"), sym("val")],
                [sym("sl"), sym("val")],
                [sym("lp"), sym("val")],
                [sym("ll"), sym("val")],
                [sym("cp"), sym("val")],
                [sym("cl"), sym("val")],
                [sym("op"), sym("val")],
                [sym("ol"), sym("val")]
            ],
            sym("val"),
            [sym("$x16"), [sym("=="), [sym("tc-load"), sym("sandbox")], 2], "rt_ffi_sb_cap_val"],
            [
                sym("$x9"),
                [sym("args"), [sym("ptr->i64"), [sym("alloca"), 64]]],
                [
                    sym("$x14"),
                    [
                        sym("or"),
                        [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 0, sym("sp"), sym("sl")], 0],
                        [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 16, sym("lp"), sym("ll")], 0],
                        [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 32, sym("cp"), sym("cl")], 0],
                        [sym("=="), [sym("call"), "rt_ffi_zc_pack2", sym("args"), 48, sym("op"), sym("ol")], 0]
                    ],
                    [sym("fix-word"), [sym("shl"), -1, 3]]
                ],
                [
                    sym("ret"),
                    [
                        sym("fix-word"),
                        [sym("shl"), [sym("call"), "rt_zc_hkdf_sha256_expand_label_raw", [sym("i64->ptr"), sym("args")]], 3]
                    ]
                ]
            ]
        ]
    ]

# Unexpanded compact Wave 1 Data zero-copy borrowed-buffer crypto and lazy HW probe routines.
# local
def xa_air_rt_w1d_zc_crypto_raw():
    return xa_air_rt_w1d_concat(
        [
            xa_air_rt_w1d_zc_hw_probes(),
            xa_air_rt_w1d_zc_helpers(),
            xa_air_rt_w1d_zc_kernels(),
            xa_air_rt_w1d_zc_cc_builtins(),
            xa_air_rt_w1d_zc_cc_stream_kernels(),
            xa_air_rt_w1d_zc_ecb_ctx_kernels(),
            xa_air_rt_w1d_zc_gcm_ctx_helpers(),
            xa_air_rt_w1d_zc_gcm_ctx_kernels(),
            xa_air_rt_w1d_zc_hkdf_midstate(),
            xa_air_rt_w1d_zc_hkdf_1blk(),
            xa_air_rt_w1d_zc_hkdf_kernels(),
            xa_air_rt_w1d_zc_ffi_wrappers(),
            xa_air_rt_w1d_zc_ffi_ctx_hkdf_wrappers()
        ]
    )

# Exported Wave 1 Data zero-copy borrowed-buffer crypto and lazy HW probe routines (eagerly expanded).
def xa_air_rt_w1d_zc_crypto_routines():
    return xa_air_rt_w1n_expand_list(xa_air_rt_w1d_zc_crypto_raw(), None, xa_air_rt_w1n_stmpl(), None)

# Lazy Wave 1 Data zero-copy borrowed-buffer crypto routines (expanded on demand when reachable).
def xa_air_rt_w1d_zc_crypto_routines_lazy():
    return xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_zc_crypto_raw(), sym("w2p"), None, None)

# Runtime symbols rooted and exported by the zero-copy crypto verification `.o` / MIR dump CLIs.
# local
def xa_air_rt_w1d_zc_test_roots():
    return [
        "rt_zc_aes128_gcm_seal_ctx",
        "rt_zc_aes128_gcm_open_ctx",
        "rt_zc_aes128_gcm_open_noclobb_ctx",
        "rt_zc_aes256_gcm_seal_ctx",
        "rt_zc_aes256_gcm_open_ctx",
        "rt_zc_aes256_gcm_open_noclobb_ctx",
        "rt_zc_chacha20_poly1305_seal_ctx",
        "rt_zc_chacha20_poly1305_open_ctx",
        "rt_zc_chacha20_poly1305_open_noclobb_ctx",
        "rt_zc_sha256_raw",
        "rt_zc_hmac_sha256_raw",
        "rt_zc_hmac_sha256_trunc_raw",
        "rt_zc_aes128_ecb_block_raw",
        "rt_zc_aes256_ecb_block_raw",
        "rt_zc_chacha20_block_raw",
        "rt_zc_chacha20_hp_mask_raw",
        "rt_zc_chacha20_xor_raw",
        "rt_zc_aes128_ecb_ctx_init",
        "rt_zc_aes128_ecb_ctx_encrypt_block",
        "rt_zc_aes128_ecb_ctx_hp_mask",
        "rt_zc_aes128_ecb_ctx_wipe",
        "rt_zc_aes256_ecb_ctx_init",
        "rt_zc_aes256_ecb_ctx_encrypt_block",
        "rt_zc_aes256_ecb_ctx_hp_mask",
        "rt_zc_aes256_ecb_ctx_wipe",
        "rt_zc_aes128_gcm_ctx_init",
        "rt_zc_aes128_gcm_ctx_seal_ctx",
        "rt_zc_aes128_gcm_ctx_open_ctx",
        "rt_zc_aes128_gcm_ctx_open_noclobb_ctx",
        "rt_zc_aes128_gcm_ctx_wipe",
        "rt_zc_aes256_gcm_ctx_init",
        "rt_zc_aes256_gcm_ctx_seal_ctx",
        "rt_zc_aes256_gcm_ctx_open_ctx",
        "rt_zc_aes256_gcm_ctx_open_noclobb_ctx",
        "rt_zc_aes256_gcm_ctx_wipe",
        "rt_zc_hkdf_sha256_extract_raw",
        "rt_zc_hkdf_sha256_expand_raw",
        "rt_zc_hkdf_sha256_expand_label_raw",
        "rt_zc_zero_bytes",
        "rt_w1d_aead_hw_flags",
        "rt_w1d_sha256_hw_flag",
        "rt_w1d_aead_tag_eq"
    ]

# Filter out HW leaf stub functions from `fns` so CT dumps keep HW leaves external for audited leaf summaries.
# local
def xa_air_rt_w1d_zc_filter_stubs(fns, acc):
    if (fns is None):
        return reverse(acc)
    else:
        afn = head(fns)
        nm = str(xa_air_fn_name(afn))
        stub = al_or(
            xa_air_v_has_attr_p(xa_air_fn_attrs(afn), "a64-aead-hw"),
            lambda: al_bool((not (member(
                nm,
                [
                    "rt_aead_hw_probe",
                    "rt_aead_aes128_ecb_hw",
                    "rt_aead_aes256_ecb_hw",
                    "rt_aead_aes128_gcm_hw",
                    "rt_aead_aes256_gcm_hw",
                    "rt_aead_aes128_gcm_fast_hw",
                    "rt_aead_aes256_gcm_fast_hw",
                    "rt_aead_chacha20_avx2",
                    "rt_aead_chacha20_avx512",
                    "rt_aead_chacha20_block_hw",
                    "rt_aead_chacha20_xor_hw",
                    "rt_sha256_blocks_shani"
                ]
            ) is None)))
        )
        return xa_air_rt_w1d_zc_filter_stubs(tail(fns), (acc if al_truthy(stub) else cons(afn, acc)))

# Parse CLI args, shake `rt_zc_*` call tree (optionally filtering HW stubs), optimize, and preintern data.
# local
# !caps: (!io !fs-rw)
def xa_air_rt_w1d_zc_prep(drop_stubs_p):
    args = xa_obj_cli_after_dd(sys_argv())
    tname = head(args)
    o2_p = al_equal(head(tail(args)), "-O2")
    out_path = nth(2, args)
    td = xa_tgt_lookup(tname)
    _tchk = (raise_err(("zc-cli: unknown target " + tname)) if (td is None) else True)
    forms = xa_air_rt_full_merged_forms_for(td)
    maps = xa_air_rt_raw_build_maps_and_lbls(forms, {}, {}, xa_air_rt_default_sigs(), None, {})
    lmap = xa_air_rt_add_tramp_lbls(nth(4, maps))
    vis = xa_air_rt_raw_worklist_indexed(
        xa_air_rt_w1d_zc_test_roots(),
        {},
        nth(1, maps),
        nth(0, maps),
        td,
        xa_air_rt_bclo_table(),
        None
    )
    dr = xa_air_rt_split_mod_items(xa_air_rt_raw_filter_forms(forms, vis, None), None, None)
    fns0 = xa_air_l_fix_effects_opts(xa_air_rt_lower_routines(tail(dr), td, nth(2, maps)), True)
    fns1 = (xa_air_rt_w1d_zc_filter_stubs(fns0, None) if al_truthy(drop_stubs_p) else fns0)
    lmod0 = xa_air_mk_mod("xa_rt_zc_test", xa_air_rt_raw_live_data(head(dr), vis, None), fns1, ["privileged"])
    lmodr = (xa_air_opt_l_mod(lmod0) if al_truthy(o2_p) else xa_air_ok(lmod0))
    lmod = (
        raise_err(("zc-cli opt: " + str(tail(lmodr))))
        if al_truthy(xa_air_err_p(lmodr))
        else tail(lmodr)
    )
    cmod0 = (xa_cmod_set_o2(xa_cmod_new(), [True, None, None, None]) if al_truthy(o2_p) else xa_cmod_new())
    return [td, o2_p, out_path, lmod, lmap, xa_air_preintern_data_loop(xa_air_mod_data(lmod), cmod0)]

# Compiler CLI entry (`--call xa-air-rt-w1d-zc-emit-test-obj-cli -- <target> <-O1|-O2> <out.o>`) for runtime tests.
# !caps: (!io !fs-rw)
def xa_air_rt_w1d_zc_emit_test_obj_cli():
    pr = xa_air_rt_w1d_zc_prep(None)
    td = nth(0, pr)
    o2_p = nth(1, pr)
    out_path = nth(2, pr)
    lmod = nth(3, pr)
    lmap = nth(4, pr)
    cmod1 = nth(5, pr)
    if al_truthy(xa_tgt_x64_p(td)):
        cr = xa_be_x64_compile_mod_full_opts(lmod, lmap, cmod1, al_bool((not al_truthy(o2_p))), True, True, True)
        _chk = (raise_err(("zc-emit-x64: " + str(tail(cr)))) if al_truthy(xa_air_err_p(cr)) else True)
        hw = xa_append_fast(
            xa_rt_aead_x64_ir(),
            xa_append_fast(
                reverse(xa_air_m4b_tramp_shani_only_ir(None)),
                reverse(xa_rt_x64_detect_sse41_onto(None))
            )
        )
        code = xa_norm_insts(xa_append_fast(hw, xa_obj_flatten_irs_rev(head(tail(cr)), None)))
        rtd = reverse(
            xa_asm(
                xa_rt_data_q(
                    "rt_has_sse41",
                    0,
                    xa_rt_data_q("rt_has_sha_ni", 0, xa_rt_data_q("rt_cli_envp", 0, None))
                ),
                align16(),
                label("m4b_shani_shuf"),
                xa_rt_act_emit_u32s_onto([66051, 67438087, 134810123, 202182159]),
                align16(),
                label("m4b_shani_k32"),
                xa_rt_act_emit_u32s_onto(xa_rt_act_sha_k_list()),
                align8()
            )
        )
        dat = xa_norm_insts(xa_append_fast(rtd, xa_build_user_data(head(tail(tail(cr))))))
        gdefs = cons("rt_x64_detect_sha_ni", cons("rt_has_sha_ni", xa_air_rt_w1d_zc_test_roots()))
        defs = xa_obj_x64_collect_defs(dat, xa_obj_x64_collect_defs(code, {}))
        xa_obj_write_file(
            out_path,
            xa_obj_elf_emit(
                xa_emit_x64_obj_bundle(
                    code,
                    dat,
                    0,
                    gdefs,
                    xa_obj_x64_collect_exts(code, defs, {}, None),
                    [cons(sym("target"), td)]
                )
            )
        )
    else:
        cr = xa_be_a64_compile_mod_full_opts(lmod, lmap, cmod1, al_bool((not al_truthy(o2_p))), True, True, True)
        _chk = (raise_err(("zc-emit-a64: " + str(tail(cr)))) if al_truthy(xa_air_err_p(cr)) else True)
        code = xa_append_fast(
            xa_be_a64_tramp_sb_raw_ir(None, True, None, None),
            xa_obj_flatten_irs_rev(head(tail(cr)), None)
        )
        udata = xa_be_a64_x86data_to_a64_loop(xa_build_user_data(head(tail(tail(cr)))), None)
        refs = xa_obj_a64_collect_ref_lbls(udata, xa_obj_a64_collect_ref_lbls(code, {}))
        dat = xa_append_fast(
            xa_obj_a64_shake_rt_data_loop(
                xa_be_a64_rt_data_globals_base_tgt(td, None),
                refs,
                None,
                None,
                None,
                None
            ),
            udata
        )
        bundle = xa_be_a64_emit_obj_bundle(
            code,
            dat,
            0,
            cons("rt_has_sha_ni", xa_air_rt_w1d_zc_test_roots()),
            None,
            td,
            [cons(sym("lib-p"), True)]
        )
        xa_obj_write_file(
            out_path,
            (xa_obj_macho_emit(bundle) if al_truthy(xa_tgt_apple_p(td)) else xa_obj_elf_emit(bundle))
        )
    return 0

# Compiler CLI entry (`--call xa-air-rt-w1d-zc-dump-mir-cli -- <target> <-O1|-O2> <out.airdump>`) for `--ct-rt`.
# !caps: (!io !fs-rw !try)
def xa_air_rt_w1d_zc_dump_mir_cli():
    pr = xa_air_rt_w1d_zc_prep(True)
    td = nth(0, pr)
    o2_p = nth(1, pr)
    out_path = nth(2, pr)
    lmod = nth(3, pr)
    lmap = nth(4, pr)
    cmod1 = nth(5, pr)
    vres = xa_air_verify_mod_opts(lmod, True)
    _vchk = (raise_err(("zc-dump verify: " + str(nth(1, vres)))) if (nth(0, vres) is None) else True)
    dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(lmod), {})
    lfuncs = xa_air_mod_funcs(lmod)
    x64_p = xa_tgt_x64_p(td)
    root = (xa_be_x64_mir_dump_root() if al_truthy(x64_p) else xa_be_a64_mir_dump_root())
    mstr = (("\"rt-zc-o2\"" if al_truthy(o2_p) else "\"rt-zc-o1\"") if al_truthy(x64_p) else ("\"rt-zc-a64-o2\"" if al_truthy(o2_p) else "\"rt-zc-a64-o1\""))
    smir = (
        xa_dump_air_mir_fns_loop(lfuncs, lmap, dm, cmod1, None, None, cons("(\n", None))
        if al_truthy(x64_p)
        else xa_dump_air_a64_fns_loop(
            lfuncs,
            lmap,
            dm,
            cmod1,
            xa_air_ra_target_a64(),
            {},
            None,
            cons("(\n", None)
        )
    )
    xa_dump_air_a64_write(
        out_path,
        [xa_cat5("(", root, " ", mstr, "\nnil\n"), xa_air_print_mod(lmod), "\n", smir, ")\n"]
    )
    return 0

