# [Alien pure view (python) | 36 fns, 0 structs | 0 effectful]
from __future__ import annotations
from typing import Annotated
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))

# Statement setting dst to the f64 total of one row's two 8-lane f32 accumulators (lanes 0..7 and 8..15) in the
# canonical order (x86-64 form), emitting `vzeroupper` before 128-bit SSE `vadd`/`fadd` to avoid AVX-SSE stalls.
def xa_air_rt_w1d_f32_red_x64(lo, hi, dst):
    return [
        sym("let*"),
        [
            [sym("sv"), [sym("vec"), sym("f32"), 8], [sym("vadd"), lo, hi]],
            [
                sym("wv"),
                [sym("vec"), sym("f64"), 4],
                [
                    sym("vadd"),
                    [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4],
                        [sym("vget"), [sym("vec"), sym("f32"), 4], sym("sv"), 0]
                    ],
                    [
                        sym("vwiden"),
                        [sym("vec"), sym("f64"), 4],
                        [sym("vget"), [sym("vec"), sym("f32"), 4], sym("sv"), 1]
                    ]
                ]
            ],
            [sym("lo2"), [sym("vec"), sym("f64"), 2], [sym("vget"), [sym("vec"), sym("f64"), 2], sym("wv"), 0]],
            [sym("hi2"), [sym("vec"), sym("f64"), 2], [sym("vget"), [sym("vec"), sym("f64"), 2], sym("wv"), 1]]
        ],
        [sym("vzeroupper")],
        [
            sym("let"),
            [[sym("hv"), [sym("vec"), sym("f64"), 2], [sym("vadd"), sym("lo2"), sym("hi2")]]],
            [
                sym("set!"),
                dst,
                [sym("fadd"), [sym("vget"), sym("f64"), sym("hv"), 0], [sym("vget"), sym("f64"), sym("hv"), 1]]
            ]
        ]
    ]

# Numeric AIR routine/sub-form templates for w1_data_bytes (part 1).
# local
def xa_air_rt_w1d_bntmpl_1():
    return [
        [
            0,
            [sym("__nm__"), sym("__sz__"), sym("__body__")],
            [
                sym("routine"),
                sym("__nm__"),
                [[sym("s"), sym("val")], [sym("off"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("$x9"),
                    [sym("ws"), [sym("val->i64"), sym("s")], sym("wo"), [sym("val->i64"), sym("off")]],
                    [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                    [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                    [
                        sym("$x9"),
                        [
                            sym("o"),
                            [sym("sar"), sym("wo"), 3],
                            sym("slen"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("<"), sym("o"), 0], [sym(">"), sym("o"), [sym("-"), sym("slen"), sym("__sz__")]]],
                            [sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        sym("__body__")
                    ]
                ]
            ]
        ],
        [
            1,
            [sym("__nm__"), sym("__sz__"), sym("__a__"), sym("__b__"), sym("__body__")],
            [
                sym("routine"),
                sym("__nm__"),
                [[sym("x"), sym("val")]],
                sym("->"),
                [sym("val")],
                [
                    sym("let*"),
                    [
                        [
                            sym("$x2"),
                            sym("w"),
                            [sym("val->i64"), sym("x")],
                            sym("v"),
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("w"), 7], 0],
                                [sym("sar"), sym("w"), 3],
                                [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
                            ],
                            sym("p"),
                            [sym("call"), "rt_alloc", sym("__sz__")]
                        ],
                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                    ],
                    [sym("$x3"), sym("pp"), 0, sym("__a__"), 8, sym("__b__")],
                    [-70, sym("__body__")],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 2]]]
                ]
            ]
        ],
        [
            2,
            [sym("__nm__"), sym("__sz__"), sym("__fn__"), sym("__a__"), sym("__b__"), sym("__body__")],
            [
                sym("routine"),
                sym("__nm__"),
                [[sym("x"), sym("val")]],
                sym("val"),
                [
                    sym("let"),
                    [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
                    [sym("$x16"), [sym("!="), [sym("and"), sym("w"), 7], 0], sym("__fn__"), sym("x")],
                    [
                        sym("$x8"),
                        [
                            sym("cur"),
                            [sym("hp-get")],
                            sym("lim"),
                            [sym("hl-get")],
                            sym("nxt"),
                            [sym("+"), sym("cur"), sym("__sz__")]
                        ],
                        [
                            sym("$x16"),
                            [sym("or"), [sym("u<"), sym("nxt"), sym("cur")], [sym("u>"), sym("nxt"), sym("lim")]],
                            sym("__fn__"),
                            sym("x")
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                            [sym("$x3"), sym("pp"), 0, sym("__a__"), 8, sym("__b__")],
                            [-70, sym("__body__")],
                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            3,
            [sym("__nm__"), sym("__w__")],
            [
                sym("routine"),
                sym("__nm__"),
                [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
                sym("val"),
                [sym("tailcall"), "rt_w1d_strbuf_push_word", sym("sb"), sym("x"), sym("__w__"), 0]
            ]
        ],
        [
            4,
            [sym("__nm__"), sym("__w__")],
            [
                sym("routine"),
                sym("__nm__"),
                [[sym("sb"), sym("val")], [sym("x"), sym("val")]],
                sym("val"),
                [sym("tailcall"), "rt_w1d_strbuf_push_word_fbip", sym("sb"), sym("x"), sym("__w__")]
            ]
        ],
        [
            5,
            [sym("__nm__"), sym("__p1__"), sym("__body__")],
            [
                sym("routine"),
                sym("__nm__"),
                [[sym("sb"), sym("val")], [sym("__p1__"), sym("val")]],
                sym("val"),
                sym("__body__")
            ]
        ],
        [
            6,
            [sym("__nm__"), sym("__a__")],
            [
                sym("routine"),
                sym("__nm__"),
                [[sym("s"), sym("val")]],
                sym("val"),
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("val->i64"), sym("s")], 7], 2],
                    [sym("tailcall"), "rt_w1d_err_not_str_val"]
                ],
                [sym("tailcall"), "rt_w1d_ascii_case", sym("s"), sym("__a__")]
            ]
        ],
        [
            7,
            [sym("__nm__"), sym("__mode__")],
            [
                sym("routine"),
                sym("__nm__"),
                [
                    [sym("s"), sym("val")],
                    [sym("start"), sym("val")],
                    [sym("end"), sym("val")],
                    [sym("seed"), sym("val")]
                ],
                sym("val"),
                [
                    sym("tailcall"),
                    "rt_w1d_xxh_entry",
                    sym("s"),
                    sym("start"),
                    sym("end"),
                    sym("seed"),
                    sym("__mode__")
                ]
            ]
        ],
        [
            8,
            [sym("__nm__"), sym("__sub__"), sym("__sh__"), sym("__max__")],
            [
                sym("routine"),
                sym("__nm__"),
                [[sym("src"), sym("val")], [sym("boff_v"), sym("val")], [sym("cnt_v"), sym("val")]],
                sym("val"),
                [
                    sym("tailcall"),
                    "rt_w1d_bytes_to_pvec",
                    sym("src"),
                    sym("boff_v"),
                    sym("cnt_v"),
                    sym("__sub__"),
                    sym("__sh__"),
                    sym("__max__")
                ]
            ]
        ],
        [
            9,
            [sym("__nm__"), sym("__mode__"), sym("__body__")],
            [
                sym("routine"),
                sym("__nm__"),
                [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("end"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("$x9"),
                    [
                        sym("ws"),
                        [sym("val->i64"), sym("s")],
                        sym("a"),
                        [sym("val->i64"), sym("start")],
                        sym("b"),
                        [sym("val->i64"), sym("end")]
                    ],
                    [
                        sym("$x16"),
                        [
                            sym("or"),
                            [
                                sym("!="),
                                [sym("and"), [sym("or"), [sym("xor"), sym("ws"), 2], [sym("or"), sym("a"), sym("b")]], 7],
                                0
                            ],
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                        ],
                        "rt_w1d_bounded_scan",
                        sym("s"),
                        sym("start"),
                        sym("end"),
                        sym("__mode__"),
                        0
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("n"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6],
                            sym("lo"),
                            [sym("sar"), sym("a"), 3],
                            sym("hi"),
                            [sym("sar"), sym("b"), 3]
                        ],
                        [
                            sym("if"),
                            [sym("or"), [sym("u>"), sym("hi"), sym("n")], [sym("u>"), sym("lo"), sym("hi")]],
                            [
                                sym("progn"),
                                [sym("if"), [sym("<"), sym("hi"), 0], [sym("set!"), sym("hi"), 0]],
                                [sym("if"), [sym(">"), sym("hi"), sym("n")], [sym("set!"), sym("hi"), sym("n")]],
                                [sym("if"), [sym("<"), sym("lo"), 0], [sym("set!"), sym("lo"), 0]],
                                [sym("if"), [sym(">"), sym("lo"), sym("hi")], [sym("set!"), sym("lo"), sym("hi")]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("lo"), sym("hi")],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3]]]
                        ],
                        [-70, sym("__body__")]
                    ]
                ]
            ]
        ],
        [
            10,
            [sym("__nm__"), sym("__params__"), sym("__avx__"), sym("__a__"), sym("__b__")],
            [
                sym("routine"),
                sym("__nm__"),
                sym("__params__"),
                sym("->"),
                None,
                [sym("attrs"), sym("noguard")],
                [
                    sym("impl"),
                    [
                        sym("x86-64"),
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                0
                            ],
                            sym("__avx__")
                        ]
                    ],
                    [sym("aarch64"), sym("__avx__")]
                ],
                [
                    sym("$x9"),
                    [sym("bi"), 0, sym("nb8"), [sym("and"), sym("nb"), -8]],
                    [
                        sym("while"),
                        [sym("<"), sym("bi"), sym("nb8")],
                        [
                            sym("$x9"),
                            [sym("mw"), [sym("$x6"), [sym("+"), [sym("ptr->i64"), sym("mp")], sym("bi")], 0]],
                            [
                                sym("$x13"),
                                sym("mw"),
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), [sym("ptr->i64"), sym("dp")], sym("bi")]],
                                    0,
                                    0
                                ],
                                [
                                    sym("$x9"),
                                    [sym("base"), [sym("+"), sym("lo"), [sym("shl"), sym("bi"), 3]], sym("ow"), 0],
                                    [
                                        sym("while"),
                                        [sym("!="), sym("mw"), 0],
                                        [
                                            sym("$x8"),
                                            [sym("tz"), [sym("ctz"), sym("mw")], sym("idx"), [sym("+"), sym("base"), sym("tz")]],
                                            [sym("if"), [sym("u>="), sym("idx"), sym("vn")], [sym("tailcall"), "rt_prim_oob"]],
                                            sym("__a__"),
                                            [sym("set!"), sym("mw"), [sym("and"), sym("mw"), [sym("-"), sym("mw"), 1]]]
                                        ]
                                    ],
                                    [
                                        sym("store"),
                                        sym("i64"),
                                        [sym("i64->ptr"), [sym("+"), [sym("ptr->i64"), sym("dp")], sym("bi")]],
                                        0,
                                        sym("ow")
                                    ]
                                ]
                            ]
                        ],
                        [sym("$x23"), sym("bi"), 8]
                    ],
                    [38, sym("__b__")]
                ]
            ]
        ]
    ]

# Numeric AIR routine/sub-form templates for w1_data_bytes (part 2).
# local
def xa_air_rt_w1d_bntmpl_2():
    return [
        [
            11,
            [sym("__nm__"), sym("__c0__"), sym("__c1__"), sym("__c2__"), sym("__a__"), sym("__sc__")],
            [
                sym("routine"),
                sym("__nm__"),
                [
                    [sym("vp"), sym("ptr")],
                    [sym("mp"), sym("ptr")],
                    [sym("dp"), sym("ptr")],
                    [sym("lo"), sym("i64")],
                    [sym("vn"), sym("i64")],
                    [sym("nb"), sym("i64")],
                    [sym("th"), sym("f64")]
                ],
                sym("->"),
                None,
                [sym("attrs"), sym("noguard")],
                [
                    sym("impl"),
                    [
                        sym("x86-64"),
                        [
                            37,
                            [[sym("vth"), [sym("vec"), sym("f64"), 4], [sym("vbcast"), [sym("vec"), sym("f64"), 4], sym("th")]]],
                            [
                                [sym("m0"), sym("i64"), [sym("vmask"), sym("__c0__")]],
                                [sym("m1"), sym("i64"), [sym("vmask"), sym("__c1__")]]
                            ],
                            [
                                sym("set!"),
                                sym("ob"),
                                [
                                    sym("$x20"),
                                    sym("ob"),
                                    [
                                        sym("select"),
                                        [sym("__sc__"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0], sym("th")],
                                        1,
                                        0
                                    ],
                                    sym("tz")
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("aarch64"),
                        [
                            36,
                            [[sym("vth"), [sym("vec"), sym("f64"), 2], [sym("vbcast"), [sym("vec"), sym("f64"), 2], sym("th")]]],
                            [
                                [sym("m0"), sym("i64"), [sym("vmask"), sym("__c0__")]],
                                [sym("m1"), sym("i64"), [sym("vmask"), sym("__c1__")]],
                                [sym("m2"), sym("i64"), [sym("vmask"), sym("__c2__")]],
                                [sym("m3"), sym("i64"), [sym("vmask"), sym("__a__")]]
                            ],
                            [
                                sym("set!"),
                                sym("ob"),
                                [
                                    sym("$x20"),
                                    sym("ob"),
                                    [
                                        sym("select"),
                                        [sym("__sc__"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0], sym("th")],
                                        1,
                                        0
                                    ],
                                    sym("tz")
                                ]
                            ]
                        ]
                    ],
                    [sym("portable"), [sym("ret")]]
                ]
            ]
        ],
        [
            12,
            [sym("__nm__"), sym("__params__"), sym("__a__"), sym("__b__"), sym("__st__")],
            [
                sym("routine"),
                sym("__nm__"),
                sym("__params__"),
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
                [sym("$x13"), sym("__a__"), [sym("ret"), [None]]],
                [
                    sym("$x8"),
                    [
                        sym("n"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]], 3],
                        sym("cnt"),
                        [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3],
                        sym("totb"),
                        [sym("+"), 16, [sym("shl"), sym("n"), 3]],
                        sym("p"),
                        [sym("call"), "rt_alloc", sym("totb")]
                    ],
                    [
                        sym("$x3"),
                        [sym("i64->ptr"), sym("p")],
                        0,
                        [sym("or"), [sym("shl"), sym("totb"), 8], 56],
                        8,
                        sym("n")
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("cnt"), sym("n")],
                        [
                            sym("memcpy"),
                            [sym("i64->ptr"), [sym("+"), [sym("+"), sym("p"), 16], [sym("shl"), sym("cnt"), 3]]],
                            [
                                sym("i64->ptr"),
                                [sym("+"), [sym("+"), [sym("val->i64"), sym("out")], 11], [sym("shl"), sym("cnt"), 3]]
                            ],
                            [sym("shl"), [sym("-"), sym("n"), sym("cnt")], 3]
                        ]
                    ],
                    [
                        sym("call-void"),
                        "rt_w1d_f32_dots",
                        [sym("+"), [sym("val->i64"), sym("q")], 11],
                        [sym("+"), [sym("val->i64"), sym("fl")], 11],
                        [sym("sar"), [sym("val->i64"), sym("dim_v")], 3],
                        [sym("sar"), [sym("val->i64"), sym("rs_v")], 3],
                        sym("__b__"),
                        sym("__st__"),
                        sym("cnt"),
                        [sym("+"), sym("p"), 16]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                ]
            ]
        ],
        [
            13,
            [sym("__nm__"), sym("__params__"), sym("__a__"), sym("__b__"), sym("__st__"), sym("__fn__")],
            [
                sym("routine"),
                sym("__nm__"),
                sym("__params__"),
                sym("->"),
                [sym("val")],
                [
                    sym("let"),
                    [[sym("wo"), sym("i64"), [sym("val->i64"), sym("out")]]],
                    [sym("if"), [sym("=="), [sym("call"), "rt_w1d_f64v_inplace", sym("out")], 0], sym("__fn__")],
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
                    [sym("$x13"), sym("__a__"), [sym("ret"), [None]]],
                    [
                        sym("call-void"),
                        "rt_w1d_f32_dots",
                        [sym("+"), [sym("val->i64"), sym("q")], 11],
                        [sym("+"), [sym("val->i64"), sym("fl")], 11],
                        [sym("sar"), [sym("val->i64"), sym("dim_v")], 3],
                        [sym("sar"), [sym("val->i64"), sym("rs_v")], 3],
                        sym("__b__"),
                        sym("__st__"),
                        [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3],
                        [sym("+"), sym("wo"), 11]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ],
        [
            14,
            [sym("__nm__"), sym("__a__"), sym("__b__"), sym("__c0__"), sym("__body__")],
            [
                sym("routine"),
                sym("__nm__"),
                [[sym("s"), sym("val")], [sym("start"), sym("val")]],
                sym("->"),
                [sym("val")],
                [sym("attrs"), sym("noguard")],
                [
                    sym("$x9"),
                    [sym("ws"), [sym("val->i64"), sym("s")], sym("wstart"), [sym("val->i64"), sym("start")]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("ws"), 7], 2],
                        [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("wstart"), 7], 0],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("$x9"),
                        [
                            sym("pos"),
                            [sym("sar"), sym("wstart"), 3],
                            sym("slen"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8]
                        ],
                        [sym("if"), [sym("<"), sym("pos"), 0], [sym("set!"), sym("pos"), 0]],
                        [
                            sym("$x11"),
                            [sym(">="), sym("pos"), sym("slen")],
                            sym("__a__"),
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                        ],
                        [
                            sym("let"),
                            sym("__b__"),
                            [25, sym("__c0__"), [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]],
                            [-70, sym("__body__")]
                        ]
                    ]
                ]
            ]
        ],
        [
            17,
            [sym("__nm__"), sym("__body__")],
            [
                sym("routine"),
                sym("__nm__"),
                [[sym("sb"), sym("val")]],
                sym("val"),
                [
                    sym("let"),
                    [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
                    [sym("$x16"), [sym("!="), [sym("and"), sym("w"), 7], 5], "rt_w1d_strbuf_err", sym("sb")],
                    [-70, sym("__body__")]
                ]
            ]
        ],
        [
            20,
            [sym("__n__")],
            [
                sym("if"),
                [sym(">="), sym("__n__"), 16],
                [
                    sym("progn"),
                    [
                        sym("vstore"),
                        [sym("vec"), sym("i8"), 16],
                        sym("dst"),
                        0,
                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("src"), 0]
                    ],
                    [
                        sym("vstore"),
                        [sym("vec"), sym("i8"), 16],
                        sym("dst"),
                        [sym("-"), sym("__n__"), 16],
                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("src"), [sym("-"), sym("__n__"), 16]]
                    ]
                ],
                [21, sym("__n__")]
            ]
        ],
        [
            21,
            [sym("__n__")],
            [
                sym("if"),
                [sym(">="), sym("__n__"), 8],
                [
                    sym("progn"),
                    [
                        sym("$x3"),
                        sym("dst"),
                        0,
                        [sym("load"), sym("i64"), sym("src"), 0],
                        [sym("-"), sym("__n__"), 8],
                        [sym("load"), sym("i64"), sym("src"), [sym("-"), sym("__n__"), 8]]
                    ]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("__n__"), 4],
                    [
                        sym("progn"),
                        [sym("store"), sym("i32"), sym("dst"), 0, [sym("load"), sym("i32"), sym("src"), 0]],
                        [
                            sym("store"),
                            sym("i32"),
                            sym("dst"),
                            [sym("-"), sym("__n__"), 4],
                            [sym("load"), sym("i32"), sym("src"), [sym("-"), sym("__n__"), 4]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym(">="), sym("__n__"), 2],
                        [
                            sym("progn"),
                            [sym("store"), sym("i16"), sym("dst"), 0, [sym("load"), sym("i16"), sym("src"), 0]],
                            [
                                sym("store"),
                                sym("i8"),
                                sym("dst"),
                                [sym("-"), sym("__n__"), 1],
                                [sym("load"), sym("i8"), sym("src"), [sym("-"), sym("__n__"), 1]]
                            ]
                        ],
                        [sym("store"), sym("i8"), sym("dst"), 0, [sym("load"), sym("i8"), sym("src"), 0]]
                    ]
                ]
            ]
        ],
        [
            22,
            [sym("__lo__"), sym("__src__")],
            [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("wb")]]],
                [
                    sym("$x16"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                    "rt_w1d_strbuf_copy_span",
                    sym("sb"),
                    sym("s"),
                    sym("__lo__"),
                    sym("count"),
                    1
                ],
                [sym("$x13"), sym("count"), [sym("ret"), sym("sb")]],
                [
                    sym("$x9"),
                    [sym("obj"), [sym("-"), sym("wb"), 5], sym("ns"), [sym("tc-load"), sym("nursery-start")]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u<"), sym("obj"), [sym("tc-load"), sym("arena-base")]],
                            [
                                sym("u>="),
                                [sym("-"), sym("obj"), sym("ns")],
                                [sym("-"), [sym("tc-load"), sym("nursery-end")], sym("ns")]
                            ]
                        ],
                        [
                            sym("$x16"),
                            [sym("not"), [27, [sym("tc-load"), sym("arena-base")], [sym("tc-load"), sym("sandbox")]]],
                            "rt_w1d_strbuf_copy_span",
                            sym("sb"),
                            sym("s"),
                            sym("__lo__"),
                            sym("count"),
                            1
                        ]
                    ]
                ],
                [
                    sym("$x9"),
                    [
                        sym("n"),
                        [sym("load"), sym("i64"), sym("p"), 3],
                        sym("cap"),
                        [sym("load"), sym("i64"), sym("p"), 11]
                    ],
                    [
                        sym("$x16"),
                        [sym("u>"), [sym("+"), sym("n"), sym("count")], sym("cap")],
                        "rt_w1d_strbuf_copy_span",
                        sym("sb"),
                        sym("s"),
                        sym("__lo__"),
                        sym("count"),
                        1
                    ],
                    [
                        sym("$x16"),
                        [sym(">"), sym("count"), 32],
                        "rt_w1d_strbuf_copy_long",
                        sym("sb"),
                        sym("__src__"),
                        [sym("+"), sym("wb"), [sym("+"), sym("n"), 19]],
                        sym("count"),
                        [sym("+"), sym("n"), sym("count")]
                    ],
                    [
                        sym("let"),
                        [
                            [sym("src"), sym("ptr"), [sym("i64->ptr"), sym("__src__")]],
                            [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19]]]
                        ],
                        [20, sym("count")],
                        [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                        [sym("ret"), sym("sb")]
                    ]
                ]
            ]
        ]
    ]

# Numeric AIR routine/sub-form templates for w1_data_bytes (part 3).
# local
def xa_air_rt_w1d_bntmpl_3():
    return [
        [
            24,
            [sym("__op__")],
            [
                sym("while"),
                [sym("<"), sym("pos"), sym("lim4")],
                [
                    -65,
                    sym("c0"),
                    sym("pos"),
                    sym("__op__"),
                    sym("c1"),
                    [sym("+"), sym("pos"), 1],
                    sym("__op__"),
                    sym("c2"),
                    [sym("+"), sym("pos"), 2],
                    sym("__op__"),
                    sym("c3"),
                    [sym("+"), sym("pos"), 3],
                    sym("__op__")
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 4]]
            ]
        ],
        [
            25,
            [sym("__cond__"), sym("__ret__")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("$x8"),
                    [
                        sym("tc"),
                        [sym("tc-load"), sym("base")],
                        sym("f"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328]], 0],
                        sym("start_pos"),
                        sym("pos"),
                        sym("lim"),
                        sym("slen")
                    ],
                    [sym("$x11"), [sym("<="), sym("f"), 0], [sym("call-void"), "rt_w1d_sb_charge", 1], sym("__ret__")],
                    [
                        sym("$x15"),
                        [
                            sym("and"),
                            [sym("<="), sym("f"), 1048576],
                            [sym("<"), [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6]], sym("slen")]
                        ],
                        sym("lim"),
                        [sym("+"), sym("start_pos"), [sym("shl"), sym("f"), 6]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("pos"), sym("lim")],
                        sym("__cond__"),
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("lim"), sym("slen")],
                        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("f"), 1]],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("shr"), [sym("-"), sym("slen"), sym("start_pos")], 6]]
                        ]
                    ],
                    sym("__ret__")
                ]
            ]
        ],
        [
            27,
            [sym("__a__"), sym("__b__")],
            [
                sym("and"),
                [sym("=="), sym("__a__"), 0],
                [sym("=="), [sym("tc-load"), sym("arena-depth")], 0],
                [sym("or"), [sym("=="), sym("__b__"), 0], [sym("=="), sym("__b__"), 3]],
                [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
                [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
            ]
        ],
        [
            31,
            [sym("__v__")],
            [
                sym("vor"),
                [sym("vgt"), sym("v32"), sym("__v__")],
                [sym("vor"), [sym("veq"), sym("__v__"), sym("qv")], [sym("veq"), sym("__v__"), sym("sv")]]
            ]
        ],
        [
            32,
            [sym("__a__"), sym("__b__")],
            [
                sym("$x12"),
                sym("__a__"),
                [
                    sym("let*"),
                    [
                        [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]],
                        [sym("__b__"), sym("i64"), [sym("+"), sym("pos"), [sym("ctz"), sym("__a__")]]]
                    ],
                    [
                        sym("$x12"),
                        [sym("$x5"), sym("lut"), [sym("$x5"), sym("sp"), sym("__b__")]],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("__b__"), 3]]]
                    ],
                    [sym("set!"), sym("__a__"), [sym("and"), sym("__a__"), [sym("-"), sym("__a__"), 1]]],
                    [
                        sym("while"),
                        [sym("!="), sym("__a__"), 0],
                        [
                            sym("$x9"),
                            [sym("idx"), [sym("+"), sym("pos"), [sym("ctz"), sym("__a__")]]],
                            [
                                sym("if"),
                                [
                                    sym("!="),
                                    [
                                        sym("zext"),
                                        sym("i64"),
                                        [
                                            sym("load"),
                                            sym("i8"),
                                            sym("lut"),
                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("idx")]]
                                        ]
                                    ],
                                    0
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx"), 3]]]
                            ],
                            [sym("set!"), sym("__a__"), [sym("and"), sym("__a__"), [sym("-"), sym("__a__"), 1]]]
                        ]
                    ]
                ]
            ]
        ],
        [
            36,
            [sym("__a__"), sym("__b__"), sym("__body__")],
            [
                sym("let*"),
                [
                    [-70, sym("__a__")],
                    [
                        sym("$x2"),
                        sym("safe_b"),
                        [sym("shr"), [sym("-"), sym("vn"), sym("lo")], 3],
                        sym("lim_b"),
                        [sym("select"), [sym("<"), sym("nb"), sym("safe_b")], sym("nb"), sym("safe_b")],
                        sym("bi"),
                        0
                    ],
                    [sym("cur"), sym("ptr"), [sym("ptr+"), sym("vp"), [sym("shl"), sym("lo"), 3]]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("bi"), sym("lim_b")],
                    [
                        sym("let*"),
                        [
                            [
                                sym("mb"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("loadx"), sym("i8"), sym("mp"), sym("bi"), 1, 0]]
                            ],
                            [sym("x0"), [sym("vec"), sym("f64"), 2], [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cur"), 0]],
                            [
                                sym("x1"),
                                [sym("vec"), sym("f64"), 2],
                                [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cur"), 16]
                            ],
                            [
                                sym("x2"),
                                [sym("vec"), sym("f64"), 2],
                                [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cur"), 32]
                            ],
                            [
                                sym("x3"),
                                [sym("vec"), sym("f64"), 2],
                                [sym("vload"), [sym("vec"), sym("f64"), 2], sym("cur"), 48]
                            ],
                            [-70, sym("__b__")]
                        ],
                        [
                            sym("storex"),
                            sym("i8"),
                            sym("dp"),
                            sym("bi"),
                            1,
                            0,
                            [
                                sym("trunc"),
                                sym("i8"),
                                [
                                    sym("and"),
                                    sym("mb"),
                                    [
                                        sym("or"),
                                        [sym("$x20"), sym("m0"), sym("m1"), 2],
                                        [sym("$x20"), [sym("shl"), sym("m2"), 4], sym("m3"), 6]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 64]],
                        [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1]]
                    ]
                ],
                [38, sym("__body__")]
            ]
        ],
        [
            37,
            [sym("__a__"), sym("__b__"), sym("__body__")],
            [
                sym("let*"),
                [
                    [-70, sym("__a__")],
                    [
                        sym("$x2"),
                        sym("safe_b"),
                        [sym("shr"), [sym("-"), sym("vn"), sym("lo")], 3],
                        sym("lim_b"),
                        [sym("select"), [sym("<"), sym("nb"), sym("safe_b")], sym("nb"), sym("safe_b")],
                        sym("bi"),
                        0
                    ],
                    [sym("cur"), sym("ptr"), [sym("ptr+"), sym("vp"), [sym("shl"), sym("lo"), 3]]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("bi"), sym("lim_b")],
                    [
                        sym("let*"),
                        [
                            [
                                sym("mb"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("loadx"), sym("i8"), sym("mp"), sym("bi"), 1, 0]]
                            ],
                            [sym("x0"), [sym("vec"), sym("f64"), 4], [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cur"), 0]],
                            [
                                sym("x1"),
                                [sym("vec"), sym("f64"), 4],
                                [sym("vload"), [sym("vec"), sym("f64"), 4], sym("cur"), 32]
                            ],
                            [-70, sym("__b__")]
                        ],
                        [
                            sym("storex"),
                            sym("i8"),
                            sym("dp"),
                            sym("bi"),
                            1,
                            0,
                            [
                                sym("trunc"),
                                sym("i8"),
                                [sym("and"), sym("mb"), [sym("or"), sym("m0"), [sym("shl"), sym("m1"), 4]]]
                            ]
                        ],
                        [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 64]],
                        [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1]]
                    ]
                ],
                [sym("vzeroupper")],
                [38, sym("__body__")]
            ]
        ],
        [
            38,
            [sym("__body__")],
            [
                sym("while"),
                [sym("<"), sym("bi"), sym("nb")],
                [
                    sym("$x9"),
                    [
                        sym("mb"),
                        [sym("zext"), sym("i64"), [sym("loadx"), sym("i8"), sym("mp"), sym("bi"), 1, 0]],
                        sym("base"),
                        [sym("+"), sym("lo"), [sym("shl"), sym("bi"), 3]],
                        sym("ob"),
                        0
                    ],
                    [
                        sym("while"),
                        [sym("!="), sym("mb"), 0],
                        [
                            sym("$x8"),
                            [sym("tz"), [sym("ctz"), sym("mb")], sym("idx"), [sym("+"), sym("base"), sym("tz")]],
                            [sym("if"), [sym("u>="), sym("idx"), sym("vn")], [sym("tailcall"), "rt_prim_oob"]],
                            sym("__body__"),
                            [sym("set!"), sym("mb"), [sym("and"), sym("mb"), [sym("-"), sym("mb"), 1]]]
                        ]
                    ],
                    [sym("storex"), sym("i8"), sym("dp"), sym("bi"), 1, 0, [sym("trunc"), sym("i8"), sym("ob")]]
                ],
                [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1]]
            ]
        ],
        [
            39,
            [sym("__v__")],
            [
                sym("and"),
                [
                    sym("vmask"),
                    [sym("vor"), [sym("vgt"), sym("__v__"), sym("vmn")], [sym("veq"), sym("__v__"), sym("vmn")]]
                ],
                [
                    sym("vmask"),
                    [sym("vor"), [sym("vgt"), sym("vmx"), sym("__v__")], [sym("veq"), sym("__v__"), sym("vmx")]]
                ]
            ]
        ],
        [
            49,
            [sym("__v__"), sym("__n__")],
            [
                [
                    sym("$x23"),
                    sym("__v__"),
                    [sym("*"), [sym("load"), sym("i64"), sym("q"), sym("__n__")], sym("p2")]
                ],
                [
                    sym("$x9"),
                    [True, [sym("shr"), sym("__v__"), 33]],
                    [sym("set!"), sym("__v__"), [sym("*"), [sym("$x28"), sym("__v__"), 31, True], sym("p1")]]
                ]
            ]
        ],
        [
            50,
            [sym("__v__")],
            [
                [
                    sym("$x10"),
                    sym("__v__"),
                    [sym("*"), sym("__v__"), sym("p2")],
                    sym("h"),
                    [
                        sym("$x22"),
                        [
                            sym("xor"),
                            sym("h"),
                            [sym("*"), [sym("$x28"), sym("__v__"), 31, [sym("shr"), sym("__v__"), 33]], sym("p1")]
                        ],
                        sym("p1"),
                        -8796714831421723037
                    ]
                ]
            ]
        ],
        [
            51,
            [sym("__v__"), sym("__n__")],
            [
                [
                    sym("set!"),
                    sym("__v__"),
                    [
                        sym("*"),
                        [
                            sym("rotr32"),
                            [sym("+"), sym("__v__"), [sym("*"), [sym("$x29"), sym("q"), sym("__n__")], -2048144777]],
                            19
                        ],
                        -1640531535
                    ]
                ]
            ]
        ],
        [
            52,
            [sym("__s__"), sym("__a__"), sym("__b__"), sym("__w__"), sym("__l__"), sym("__r__")],
            [
                [sym("__s__"), [sym("vec"), sym("f32"), 8], [sym("vadd"), sym("__a__"), sym("__b__")]],
                [
                    sym("__w__"),
                    [sym("vec"), sym("f64"), 4],
                    [
                        sym("vadd"),
                        [
                            sym("vwiden"),
                            [sym("vec"), sym("f64"), 4],
                            [sym("vget"), [sym("vec"), sym("f32"), 4], sym("__s__"), 0]
                        ],
                        [
                            sym("vwiden"),
                            [sym("vec"), sym("f64"), 4],
                            [sym("vget"), [sym("vec"), sym("f32"), 4], sym("__s__"), 1]
                        ]
                    ]
                ],
                [
                    sym("__l__"),
                    [sym("vec"), sym("f64"), 2],
                    [sym("vget"), [sym("vec"), sym("f64"), 2], sym("__w__"), 0]
                ],
                [
                    sym("__r__"),
                    [sym("vec"), sym("f64"), 2],
                    [sym("vget"), [sym("vec"), sym("f64"), 2], sym("__w__"), 1]
                ]
            ]
        ],
        [
            53,
            [sym("__a__"), sym("__b__"), sym("__p__")],
            [
                [
                    sym("$x10"),
                    sym("__a__"),
                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f32"), 8], sym("__p__"), 0], sym("q0"), sym("__a__")],
                    sym("__b__"),
                    [
                        sym("vfma"),
                        [sym("vload"), [sym("vec"), sym("f32"), 8], sym("__p__"), 32],
                        sym("q1"),
                        sym("__b__")
                    ]
                ]
            ]
        ],
        [
            55,
            [sym("__a__"), sym("__b__"), sym("__d__")],
            [
                sym("let*"),
                [-52, sym("sv"), sym("__a__"), sym("__b__"), sym("wv"), sym("lo2"), sym("hi2")],
                [sym("vzeroupper")],
                [
                    sym("let"),
                    [[sym("hv"), [sym("vec"), sym("f64"), 2], [sym("vadd"), sym("lo2"), sym("hi2")]]],
                    [
                        sym("set!"),
                        sym("__d__"),
                        [sym("fadd"), [sym("vget"), sym("f64"), sym("hv"), 0], [sym("vget"), sym("f64"), sym("hv"), 1]]
                    ]
                ]
            ]
        ]
    ]

# Numeric AIR routine/sub-form templates for w1_data_bytes (part 4).
# local
def xa_air_rt_w1d_bntmpl_4():
    return [
        [
            56,
            [
                sym("__w__"),
                sym("__a1__"),
                sym("__a2__"),
                sym("__b1__"),
                sym("__b2__"),
                sym("__hit__"),
                sym("__tail__"),
                sym("__ret__"),
                sym("__slow__"),
                sym("__r1__")
            ],
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("z"),
                        [sym("and"), sym("first"), 0],
                        sym("ca"),
                        sym("__a1__"),
                        sym("cb"),
                        sym("__a2__")
                    ],
                    [
                        sym("va"),
                        [sym("vec"), sym("i8"), sym("__w__")],
                        [sym("vbcast"), [sym("vec"), sym("i8"), sym("__w__")], sym("ca")]
                    ],
                    [
                        sym("vb"),
                        [sym("vec"), sym("i8"), sym("__w__")],
                        [sym("vbcast"), [sym("vec"), sym("i8"), sym("__w__")], sym("cb")]
                    ],
                    [sym("$x2"), sym("i"), 0, sym("hit"), 0]
                ],
                [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("i"), sym("__w__")], sym("slen")],
                    [
                        sym("let*"),
                        [
                            [
                                sym("v"),
                                [sym("vec"), sym("i8"), sym("__w__")],
                                [sym("vload"), [sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("i")]
                            ],
                            [sym("m"), [sym("vec"), sym("i8"), sym("__w__")], sym("__b1__")]
                        ],
                        sym("__hit__")
                    ],
                    [sym("$x23"), sym("i"), sym("__w__")]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("hit"), 0], [sym("<"), sym("i"), sym("slen")]],
                    [
                        sym("let*"),
                        [
                            [sym("last"), sym("i64"), [sym("-"), sym("slen"), sym("__w__")]],
                            [
                                sym("v"),
                                [sym("vec"), sym("i8"), sym("__w__")],
                                [sym("vload"), [sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("last")]
                            ],
                            [sym("m"), [sym("vec"), sym("i8"), sym("__w__")], sym("__b1__")]
                        ],
                        sym("__tail__")
                    ]
                ],
                [sym("if"), [sym("=="), sym("hit"), 0], sym("__ret__")],
                [
                    sym("$x8"),
                    [
                        sym("totb"),
                        [sym("and"), [sym("+"), sym("slen"), 24], -8],
                        sym("cur"),
                        [sym("hp-get")],
                        sym("nxt"),
                        [sym("+"), sym("cur"), sym("totb")]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>="), sym("slen"), 262144],
                            [sym("u<"), sym("nxt"), sym("cur")],
                            [sym("u>"), sym("nxt"), [sym("hl-get")]]
                        ],
                        sym("__slow__")
                    ],
                    [sym("hp-set"), sym("nxt")],
                    [
                        sym("let"),
                        [
                            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]],
                            [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16]]],
                            [sym("c"), sym("i64"), 0]
                        ],
                        [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 16], 8, sym("slen")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), sym("totb")]], -8, 0],
                        [
                            sym("while"),
                            [sym("<="), [sym("+"), sym("c"), sym("__w__")], sym("i")],
                            [
                                sym("vstore"),
                                [sym("vec"), sym("i8"), sym("__w__")],
                                sym("op"),
                                sym("c"),
                                [sym("vload"), [sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("c")]
                            ],
                            [sym("$x23"), sym("c"), sym("__w__")]
                        ],
                        [
                            sym("if"),
                            [sym("<"), sym("c"), sym("i")],
                            [
                                sym("$x9"),
                                [sym("k"), [sym("if"), [sym(">="), sym("i"), sym("__w__")], [sym("-"), sym("i"), sym("__w__")], 0]],
                                [
                                    sym("vstore"),
                                    [sym("vec"), sym("i8"), sym("__w__")],
                                    sym("op"),
                                    sym("k"),
                                    [sym("vload"), [sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("k")]
                                ]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("cnot32"), sym("i64"), [sym("or"), 223, sym("z")]],
                                [
                                    sym("vnot32"),
                                    [sym("vec"), sym("i8"), sym("__w__")],
                                    [sym("vbcast"), [sym("vec"), sym("i8"), sym("__w__")], sym("cnot32")]
                                ],
                                [sym("j"), sym("i64"), sym("i")]
                            ],
                            [
                                sym("while"),
                                [sym("<="), [sym("+"), sym("j"), sym("__w__")], sym("slen")],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("v"),
                                            [sym("vec"), sym("i8"), sym("__w__")],
                                            [sym("vload"), [sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("j")]
                                        ],
                                        [sym("m"), [sym("vec"), sym("i8"), sym("__w__")], sym("__b1__")]
                                    ],
                                    [sym("vstore"), [sym("vec"), sym("i8"), sym("__w__")], sym("op"), sym("j"), sym("__b2__")]
                                ],
                                [sym("$x23"), sym("j"), sym("__w__")]
                            ],
                            [
                                sym("if"),
                                [sym("<"), sym("j"), sym("slen")],
                                [
                                    sym("let*"),
                                    [
                                        [sym("k"), sym("i64"), [sym("-"), sym("slen"), sym("__w__")]],
                                        [
                                            sym("v"),
                                            [sym("vec"), sym("i8"), sym("__w__")],
                                            [sym("vload"), [sym("vec"), sym("i8"), sym("__w__")], sym("sp"), sym("k")]
                                        ],
                                        [sym("m"), [sym("vec"), sym("i8"), sym("__w__")], sym("__b1__")]
                                    ],
                                    [sym("vstore"), [sym("vec"), sym("i8"), sym("__w__")], sym("op"), sym("k"), sym("__b2__")]
                                ]
                            ]
                        ],
                        sym("__r1__")
                    ]
                ]
            ]
        ],
        [
            58,
            [sym("__v__"), sym("__a__"), sym("__b__")],
            [
                sym("if"),
                [sym("=="), sym("tg"), 2],
                sym("__a__"),
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("=="), sym("tg"), 5],
                        [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("__v__")], -5], 248], 248]
                    ],
                    sym("__b__"),
                    [sym("tailcall"), "rt_w1d_err_not_str_val"]
                ]
            ]
        ],
        [
            62,
            [sym("__v__"), sym("__n__")],
            [
                [
                    sym("set!"),
                    sym("__v__"),
                    [
                        sym("vfma"),
                        [sym("vload"), [sym("vec"), sym("f32"), 4], sym("pa"), sym("__n__")],
                        [sym("vload"), [sym("vec"), sym("f32"), 4], sym("pq"), sym("__n__")],
                        sym("__v__")
                    ]
                ]
            ]
        ],
        [
            65,
            [sym("__v__"), sym("__a__"), sym("__op__")],
            [
                [
                    sym("$x9"),
                    [sym("__v__"), [sym("$x5"), sym("sp"), sym("__a__")]],
                    [
                        sym("$x14"),
                        [sym("__op__"), [sym("$x5"), sym("lut"), sym("__v__")], 0],
                        [sym("fix-word"), [sym("shl"), sym("__a__"), 3]]
                    ]
                ]
            ]
        ],
        [
            67,
            [sym("__v__"), sym("__a__")],
            [
                [
                    sym("set!"),
                    sym("__v__"),
                    [
                        sym("fadd"),
                        sym("__v__"),
                        [sym("fmul"), sym("qv"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("__a__"), 0]]]
                    ]
                ]
            ]
        ],
        [
            68,
            [sym("__v__"), sym("__ret__")],
            [
                [sym("if"), [sym("u>"), sym("__v__"), 32], sym("__ret__")],
                [
                    sym("if"),
                    [sym("!="), sym("__v__"), 32],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), sym("__v__"), 10],
                            [sym("and"), [sym("!="), sym("__v__"), 9], [sym("!="), sym("__v__"), 13]]
                        ],
                        sym("__ret__")
                    ]
                ]
            ]
        ],
        [
            69,
            [sym("__v__"), sym("__a__")],
            [
                [sym("$x14"), [sym("u>"), sym("__v__"), 32], [sym("fix-word"), [sym("shl"), sym("__a__"), 3]]],
                [
                    sym("$x14"),
                    [
                        sym("and"),
                        [sym("!="), sym("__v__"), 10],
                        [sym("and"), [sym("!="), sym("__v__"), 9], [sym("!="), sym("__v__"), 13]]
                    ],
                    [sym("fix-word"), [sym("shl"), sym("__a__"), 3]]
                ]
            ]
        ],
        [70, [sym("__a__")], sym("__a__")],
        [
            72,
            [sym("__v__"), sym("__a__")],
            [
                [
                    sym("__v__"),
                    sym("i64"),
                    [
                        sym("sext"),
                        sym("i64"),
                        [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("idp")], sym("__a__"), 4, 0]
                    ]
                ]
            ]
        ],
        [
            73,
            [sym("__v__"), sym("__a__")],
            [
                [
                    sym("__v__"),
                    sym("ptr"),
                    [sym("i64->ptr"), [sym("+"), sym("fp"), [sym("*"), sym("__a__"), sym("rb4")]]]
                ]
            ]
        ],
        [
            74,
            [sym("__v__"), sym("__a__")],
            [
                [
                    sym("set!"),
                    sym("__v__"),
                    [
                        sym("fadd"),
                        [sym("vget"), sym("f64"), sym("__a__"), 0],
                        [sym("vget"), sym("f64"), sym("__a__"), 1]
                    ]
                ]
            ]
        ],
        [
            76,
            [sym("__a__"), sym("__p__")],
            [
                [
                    sym("set!"),
                    sym("__a__"),
                    [sym("vfma"), [sym("vload"), [sym("vec"), sym("f32"), 8], sym("__p__"), 0], sym("q0"), sym("__a__")]
                ]
            ]
        ],
        [
            79,
            [sym("__v__"), sym("__a__"), sym("__b__")],
            [sym("or"), [sym("shl"), sym("__v__"), sym("__a__")], [sym("shr"), sym("__v__"), sym("__b__")]]
        ],
        [
            83,
            [sym("__a__"), sym("__b__")],
            [
                sym("fadd"),
                sym("__a__"),
                [
                    sym("fmul"),
                    [sym("loadx"), sym("f64"), sym("ap"), sym("__b__"), 8, 0],
                    [sym("loadx"), sym("f64"), sym("bp"), sym("__b__"), 8, 0]
                ]
            ]
        ],
        [
            84,
            [sym("__p__")],
            [
                [
                    sym("$x3"),
                    [sym("i64->ptr"), sym("__p__")],
                    0,
                    [sym("or"), [sym("shl"), sym("totb"), 8], 56],
                    8,
                    sym("nb")
                ],
                [
                    sym("if"),
                    [sym(">"), sym("nb"), 0],
                    [
                        sym("memset"),
                        [sym("i64->ptr"), [sym("+"), sym("__p__"), 16]],
                        [sym("trunc"), sym("i8"), 0],
                        [sym("shl"), sym("nb"), 3]
                    ]
                ]
            ]
        ],
        [
            85,
            [sym("__a__"), sym("__b__")],
            [
                [
                    sym("storex"),
                    sym("f64"),
                    sym("__a__"),
                    sym("g"),
                    8,
                    0,
                    [
                        sym("fadd"),
                        [sym("loadx"), sym("f64"), sym("__a__"), sym("g"), 8, 0],
                        [sym("loadx"), sym("f64"), sym("__b__"), sym("i"), 8, 0]
                    ]
                ]
            ]
        ],
        [
            91,
            [sym("__v__"), sym("__a__"), sym("__b__")],
            [
                sym("$x9"),
                [sym("__v__"), [sym("$x5"), [sym("i64->ptr"), sym("ws")], [sym("+"), sym("lo"), sym("__a__")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u>"), sym("__v__"), 32],
                        [
                            sym("and"),
                            [sym("!="), sym("__v__"), 32],
                            [sym("!="), sym("__v__"), 10],
                            [sym("!="), sym("__v__"), 9],
                            [sym("!="), sym("__v__"), 13]
                        ]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("__b__"), 3]]]
                ]
            ]
        ]
    ]

# Numeric AIR routine/sub-form templates for w1_data_bytes (part 5).
# local
def xa_air_rt_w1d_bntmpl_5():
    return [[
        104,
        None,
        [
            sym("windows"),
            [
                sym("$x9"),
                [
                    sym("has"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                    sym("rb4"),
                    [sym("shl"), sym("rs"), 2],
                    sym("lim16"),
                    [sym("and"), sym("dim"), -16],
                    sym("i"),
                    0
                ],
                [
                    sym("if"),
                    [sym("=="), sym("has"), 0],
                    [
                        sym("progn"),
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("cnt")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("r"),
                                        sym("i64"),
                                        [
                                            sym("if"),
                                            [sym("=="), sym("idp"), 0],
                                            [sym("+"), sym("start"), sym("i")],
                                            [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("idp")], sym("i"), 4, 0]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("storex"),
                                    sym("f64"),
                                    [sym("i64->ptr"), sym("op")],
                                    sym("i"),
                                    8,
                                    0,
                                    [
                                        sym("call"),
                                        "rt_w1d_f32_dot32_sc",
                                        sym("qp"),
                                        [sym("+"), sym("fp"), [sym("*"), sym("r"), sym("rb4")]],
                                        sym("dim")
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [sym("ret")]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("cnt")],
                    [
                        sym("let*"),
                        [
                            [
                                sym("r0"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("idp"), 0],
                                    [sym("+"), sym("start"), sym("i")],
                                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("idp")], sym("i"), 4, 0]]
                                ]
                            ],
                            [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("fp"), [sym("*"), sym("r0"), sym("rb4")]]]],
                            [sym("pq"), sym("ptr"), [sym("i64->ptr"), sym("qp")]],
                            [sym("a0"), [sym("vec"), sym("f32"), 8], [sym("vzero"), [sym("vec"), sym("f32"), 8]]],
                            [sym("a1"), [sym("vec"), sym("f32"), 8], [sym("vzero"), [sym("vec"), sym("f32"), 8]]],
                            [sym("k"), sym("i64"), 0],
                            [sym("da"), sym("f64"), [sym("f"), 0.0]]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("lim16")],
                            [
                                sym("set!"),
                                sym("a0"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f32"), 8], sym("pa"), 0],
                                    [sym("vload"), [sym("vec"), sym("f32"), 8], sym("pq"), 0],
                                    sym("a0")
                                ]
                            ],
                            [
                                sym("set!"),
                                sym("a1"),
                                [
                                    sym("vfma"),
                                    [sym("vload"), [sym("vec"), sym("f32"), 8], sym("pa"), 32],
                                    [sym("vload"), [sym("vec"), sym("f32"), 8], sym("pq"), 32],
                                    sym("a1")
                                ]
                            ],
                            [sym("set!"), sym("pq"), [sym("ptr+"), sym("pq"), 64]],
                            [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 64]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 16]]
                        ],
                        [
                            sym("if"),
                            [sym("<="), [sym("+"), sym("k"), 8], sym("dim")],
                            [
                                sym("progn"),
                                [
                                    sym("set!"),
                                    sym("a0"),
                                    [
                                        sym("vfma"),
                                        [sym("vload"), [sym("vec"), sym("f32"), 8], sym("pa"), 0],
                                        [sym("vload"), [sym("vec"), sym("f32"), 8], sym("pq"), 0],
                                        sym("a0")
                                    ]
                                ],
                                [sym("set!"), sym("pq"), [sym("ptr+"), sym("pq"), 32]],
                                [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 32]],
                                [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                            ]
                        ],
                        [
                            sym("let*"),
                            [
                                [sym("sv"), [sym("vec"), sym("f32"), 8], [sym("vadd"), sym("a0"), sym("a1")]],
                                [
                                    sym("wv"),
                                    [sym("vec"), sym("f64"), 4],
                                    [
                                        sym("vadd"),
                                        [
                                            sym("vwiden"),
                                            [sym("vec"), sym("f64"), 4],
                                            [sym("vget"), [sym("vec"), sym("f32"), 4], sym("sv"), 0]
                                        ],
                                        [
                                            sym("vwiden"),
                                            [sym("vec"), sym("f64"), 4],
                                            [sym("vget"), [sym("vec"), sym("f32"), 4], sym("sv"), 1]
                                        ]
                                    ]
                                ],
                                [sym("lo2"), [sym("vec"), sym("f64"), 2], [sym("vget"), [sym("vec"), sym("f64"), 2], sym("wv"), 0]],
                                [sym("hi2"), [sym("vec"), sym("f64"), 2], [sym("vget"), [sym("vec"), sym("f64"), 2], sym("wv"), 1]]
                            ],
                            [sym("vzeroupper")],
                            [
                                sym("let"),
                                [[sym("hv"), [sym("vec"), sym("f64"), 2], [sym("vadd"), sym("lo2"), sym("hi2")]]],
                                [
                                    sym("set!"),
                                    sym("da"),
                                    [sym("fadd"), [sym("vget"), sym("f64"), sym("hv"), 0], [sym("vget"), sym("f64"), sym("hv"), 1]]
                                ]
                            ]
                        ],
                        [sym("vzeroupper")],
                        [
                            sym("while"),
                            [sym("<"), sym("k"), sym("dim")],
                            [
                                sym("set!"),
                                sym("da"),
                                [
                                    sym("fadd"),
                                    sym("da"),
                                    [
                                        sym("fmul"),
                                        [sym("f32->f64"), [sym("load"), sym("f32"), sym("pq"), 0]],
                                        [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0]]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("pq"), [sym("ptr+"), sym("pq"), 4]],
                            [sym("set!"), sym("pa"), [sym("ptr+"), sym("pa"), 4]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                        ],
                        [sym("storex"), sym("f64"), [sym("i64->ptr"), sym("op")], sym("i"), 8, 0, sym("da")],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ]
                ],
                [sym("ret")]
            ]
        ]
    ]]

# Compact Group E bytes, vector, and SIMD routines (part 1).
# local
def xa_air_rt_w1d_bgrp_1():
    return [[
        sym("routine"),
        "rt_w1d_bytes_byte_slow",
        [[sym("x"), sym("val")]],
        sym("val"),
        [
            sym("$x8"),
            [
                sym("w"),
                [sym("val->i64"), sym("x")],
                sym("n"),
                [
                    sym("if"),
                    [sym("=="), [sym("and"), sym("w"), 7], 0],
                    [sym("sar"), sym("w"), 3],
                    [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
                ],
                sym("b"),
                [sym("and"), sym("n"), 255]
            ],
            [
                sym("impl"),
                [
                    sym("wasm32"),
                    [
                        sym("ret"),
                        [
                            sym("i64->val"),
                            [
                                sym("or"),
                                [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_byte_strs"]], [sym("*"), sym("b"), 24]],
                                2
                            ]
                        ]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("let"),
                        [
                            [
                                sym("tbl"),
                                sym("i64"),
                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_bss_str_cache"]], 0]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("tbl"), 0], [sym("tailcall"), "rt_w1d_byte_str_init_ng", sym("b")]],
                        [
                            sym("ret"),
                            [
                                sym("i64->val"),
                                [sym("or"), [sym("+"), [sym("+"), sym("tbl"), 2400], [sym("*"), sym("b"), 24]], 2]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_b_bytes_byte",
        [[sym("x"), sym("val")]],
        sym("val"),
        [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
            [sym("$x16"), [sym("!="), [sym("and"), sym("w"), 7], 0], "rt_w1d_bytes_byte_slow", sym("x")],
            [
                sym("$x9"),
                [sym("b"), [sym("and"), [sym("sar"), sym("w"), 3], 255]],
                [
                    sym("impl"),
                    [
                        sym("wasm32"),
                        [
                            sym("ret"),
                            [
                                sym("i64->val"),
                                [
                                    sym("or"),
                                    [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_byte_strs"]], [sym("*"), sym("b"), 24]],
                                    2
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("portable"),
                        [
                            sym("let"),
                            [
                                [
                                    sym("tbl"),
                                    sym("i64"),
                                    [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_bss_str_cache"]], 0]
                                ]
                            ],
                            [sym("if"), [sym("=="), sym("tbl"), 0], [sym("tailcall"), "rt_w1d_byte_str_init_ng", sym("b")]],
                            [
                                sym("ret"),
                                [
                                    sym("i64->val"),
                                    [sym("or"), [sym("+"), [sym("+"), sym("tbl"), 2400], [sym("*"), sym("b"), 24]], 2]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1d_bytes_u32_slow",
        1,
        24,
        6160,
        4,
        [[sym("store"), sym("i64"), sym("pp"), 16, [sym("and"), sym("v"), 4294967295]]]
    ], [
        sym("routine"),
        "rt_b_bytes_u32",
        2,
        24,
        "rt_w1d_bytes_u32_slow",
        6160,
        4,
        [[sym("store"), sym("i64"), sym("pp"), 16, [sym("and"), [sym("sar"), sym("w"), 3], 4294967295]]]
    ], [
        sym("routine"),
        "rt_w1d_bytes_u64_slow",
        1,
        32,
        8208,
        8,
        [[sym("$x3"), sym("pp"), 16, sym("v"), 24, 0]]
    ], [
        sym("routine"),
        "rt_b_bytes_u64",
        2,
        32,
        "rt_w1d_bytes_u64_slow",
        8208,
        8,
        [[sym("$x3"), sym("pp"), 16, [sym("sar"), sym("w"), 3], 24, 0]]
    ], [
        sym("routine"),
        "rt_b_bytes_concat",
        [[sym("lst"), sym("val")]],
        sym("val"),
        [
            sym("$x16"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
            "rt_w1d_string_join_sb",
            sym("lst"),
            [sym("data"), "rt_d_empty"]
        ],
        [sym("tailcall"), "rt_w1d_join_nosep", sym("lst")]
    ], [
        sym("routine"),
        "rt_b_bytes_u32_at",
        0,
        4,
        [
            sym("ret"),
            [
                sym("fix-word"),
                [sym("shl"), [sym("$x29"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14], 3]
            ]
        ]
    ], [
        sym("routine"),
        "rt_b_bytes_u64_at",
        0,
        8,
        [
            sym("$x9"),
            [sym("u"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14]],
            [
                sym("if"),
                [sym("=="), [sym("shr"), sym("u"), 60], 0],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("u"), 3]]]
            ],
            [sym("tailcall"), "rt_w1d_alloc_big2", 1, sym("u")]
        ]
    ], [
        sym("routine"),
        "rt_b_bytes_i64_at",
        0,
        8,
        [
            sym("$x8"),
            [
                sym("v"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14],
                sym("sv"),
                [sym("shl"), sym("v"), 3]
            ],
            [sym("$x14"), [sym("=="), [sym("sar"), sym("sv"), 3], sym("v")], [sym("fix-word"), sym("sv")]],
            [sym("tailcall"), "rt_w1d_i64_to_val", sym("v")]
        ]
    ], [
        sym("routine"),
        "rt_w1d_find_non_ascii_sb",
        [[sym("s"), sym("val")], [sym("pos"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [
            sym("$x9"),
            [sym("mask"), -9187201950435737472],
            [
                sym("while"),
                [sym("<"), sym("pos"), sym("n")],
                [sym("call-void"), "rt_w1d_sb_charge", 1],
                [
                    sym("let"),
                    [
                        [
                            sym("end"),
                            sym("i64"),
                            [sym("if"), [sym("u>"), [sym("-"), sym("n"), sym("pos")], 64], [sym("+"), sym("pos"), 64], sym("n")]
                        ],
                        [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14]]]
                    ],
                    [
                        sym("while"),
                        [sym("u>="), [sym("-"), sym("end"), sym("pos")], 8],
                        [
                            sym("$x12"),
                            [sym("and"), [sym("load"), sym("i64"), sym("p"), sym("pos")], sym("mask")],
                            [sym("break")]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("pos"), sym("end")],
                        [
                            sym("$x14"),
                            [sym("u>="), [sym("$x5"), sym("p"), sym("pos")], 128],
                            [sym("fix-word"), [sym("shl"), sym("pos"), 3]]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                    ]
                ]
            ],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3]]]
        ]
    ], [sym("routine"), "rt_b_bytes_find_non_ascii", [[sym("s"), sym("val")], [sym("start"), sym("val")]], sym("val"), [sym("$x9"), [sym("ws"), [sym("val->i64"), sym("s")], sym("wi"), [sym("val->i64"), sym("start")]], [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]], [sym("if"), [sym("!="), [sym("and"), sym("wi"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]], [sym("$x8"), [
        sym("n"),
        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6],
        sym("pos"),
        [sym("sar"), sym("wi"), 3]
    ], [
        sym("if"),
        [sym("or"), [sym("<"), sym("pos"), 0], [sym(">"), sym("pos"), sym("n")]],
        [sym("tailcall"), "rt_prim_oob_val"]
    ], [
        sym("$x16"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
        "rt_w1d_find_non_ascii_sb",
        sym("s"),
        sym("pos"),
        sym("n")
    ], [
        sym("if"),
        [sym("=="), sym("pos"), sym("n")],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3]]]
    ], [
        sym("let"),
        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14]]]],
        [
            sym("impl"),
            [
                sym("x86-64"),
                [
                    sym("$x16"),
                    [
                        sym("and"),
                        [sym(">="), [sym("-"), sym("n"), sym("pos")], 64],
                        [
                            sym("!="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ]
                    ],
                    "rt_w1x_find_non_ascii_avx",
                    sym("sp"),
                    sym("pos"),
                    sym("n")
                ],
                [
                    sym("progn"),
                    [
                        sym("while"),
                        [sym("<="), [sym("+"), sym("pos"), 32], sym("n")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("v0"),
                                    [sym("vec"), sym("i8"), 16],
                                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                ],
                                [
                                    sym("v1"),
                                    [sym("vec"), sym("i8"), 16],
                                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), [sym("+"), sym("pos"), 16]]
                                ]
                            ],
                            [
                                sym("$x12"),
                                [sym("vmask"), [sym("vor"), sym("v0"), sym("v1")]],
                                [
                                    sym("$x9"),
                                    [sym("m0"), [sym("vmask"), sym("v0")]],
                                    [
                                        sym("if"),
                                        [sym("!="), sym("m0"), 0],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]], 3]]]
                                    ],
                                    [
                                        sym("ret"),
                                        [
                                            sym("fix-word"),
                                            [sym("shl"), [sym("+"), [sym("+"), sym("pos"), 16], [sym("ctz"), [sym("vmask"), sym("v1")]]], 3]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32]]
                    ],
                    [
                        sym("if"),
                        [sym("<="), [sym("+"), sym("pos"), 16], sym("n")],
                        [
                            sym("$x9"),
                            [sym("m"), [sym("vmask"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]]],
                            [
                                sym("if"),
                                [sym("!="), sym("m"), 0],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]], 3]]]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("<"), sym("pos"), sym("n")], [sym(">="), sym("n"), 16]],
                        [
                            sym("$x8"),
                            [
                                sym("last"),
                                [sym("-"), sym("n"), 16],
                                sym("m"),
                                [
                                    sym("shr"),
                                    [sym("vmask"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("last")]],
                                    [sym("-"), sym("pos"), sym("last")]
                                ]
                            ],
                            [
                                sym("if"),
                                [sym("!="), sym("m"), 0],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]], 3]]]
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3]]]
                        ]
                    ]
                ]
            ],
            [
                sym("aarch64"),
                [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("pos"), 32], sym("n")],
                    [
                        sym("let"),
                        [
                            [
                                sym("v0"),
                                [sym("vec"), sym("i8"), 16],
                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                            ],
                            [
                                sym("v1"),
                                [sym("vec"), sym("i8"), 16],
                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), [sym("+"), sym("pos"), 16]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), [sym("vred"), sym("min"), [sym("vor"), sym("v0"), sym("v1")]], 0],
                            [
                                sym("$x9"),
                                [sym("m0"), [sym("vmask"), sym("v0")]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("m0"), 0],
                                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]], 3]]]
                                ],
                                [
                                    sym("ret"),
                                    [
                                        sym("fix-word"),
                                        [sym("shl"), [sym("+"), [sym("+"), sym("pos"), 16], [sym("ctz"), [sym("vmask"), sym("v1")]]], 3]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32]]
                ],
                [
                    sym("if"),
                    [sym("<="), [sym("+"), sym("pos"), 16], sym("n")],
                    [
                        sym("let"),
                        [
                            [
                                sym("v"),
                                [sym("vec"), sym("i8"), 16],
                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                            ]
                        ],
                        [
                            sym("$x14"),
                            [sym("<"), [sym("vred"), sym("min"), sym("v")], 0],
                            [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), [sym("vmask"), sym("v")]]], 3]]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                    ]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("<"), sym("pos"), sym("n")], [sym(">="), sym("n"), 16]],
                    [
                        sym("let*"),
                        [
                            [sym("last"), sym("i64"), [sym("-"), sym("n"), 16]],
                            [
                                sym("v"),
                                [sym("vec"), sym("i8"), 16],
                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("last")]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("<"), [sym("vred"), sym("min"), sym("v")], 0],
                            [
                                sym("$x9"),
                                [sym("m"), [sym("shr"), [sym("vmask"), sym("v")], [sym("-"), sym("pos"), sym("last")]]],
                                [
                                    sym("if"),
                                    [sym("!="), sym("m"), 0],
                                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]], 3]]]
                                ]
                            ]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3]]]
                    ]
                ]
            ]
        ],
        [
            sym("$x9"),
            [sym("mask"), -9187201950435737472],
            [
                sym("while"),
                [sym("<="), [sym("+"), sym("pos"), 8], sym("n")],
                [
                    sym("$x12"),
                    [sym("and"), [sym("load"), sym("i64"), sym("sp"), sym("pos")], sym("mask")],
                    [sym("break")]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8]]
            ]
        ],
        [
            sym("while"),
            [sym("<"), sym("pos"), sym("n")],
            [
                sym("if"),
                [sym("u>="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]], 128],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
            ],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3]]]
    ]]]]]

# Compact Group E bytes, vector, and SIMD routines (part 2).
# local
def xa_air_rt_w1d_bgrp_2():
    return [
        [
            sym("routine"),
            "rt_w1d_bytes_patch_u32_slow",
            [[sym("s"), sym("val")], [sym("o"), sym("i64")], [sym("val_v"), sym("val")]],
            sym("->"),
            [sym("val")],
            [
                sym("let"),
                [
                    [
                        sym("slen"),
                        sym("i64"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("s")]], 6]
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("slen"), 6]]]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("$x2"),
                            sym("wv"),
                            [sym("val->i64"), sym("val_v")],
                            sym("uv"),
                            [
                                sym("if"),
                                [sym("=="), [sym("and"), sym("wv"), 7], 0],
                                [sym("sar"), sym("wv"), 3],
                                [sym("call"), "rt_w1d_val_to_low_u64", sym("val_v")]
                            ]
                        ],
                        [sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("slen")]],
                        [
                            sym("$x2"),
                            sym("oo"),
                            [sym("-"), [sym("val->i64"), sym("out")], 2],
                            sym("os"),
                            [sym("-"), [sym("val->i64"), sym("s")], 2]
                        ]
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("oo"), 16]],
                        [sym("i64->ptr"), [sym("+"), sym("os"), 16]],
                        sym("slen")
                    ],
                    [
                        sym("store"),
                        sym("i32"),
                        [sym("i64->ptr"), [sym("+"), [sym("+"), sym("oo"), 16], sym("o")]],
                        0,
                        [sym("trunc"), sym("i32"), sym("uv")]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_bytes_patch_copy_long",
            [[sym("$x7"), sym("cur"), sym("ws"), sym("slen"), sym("o"), sym("uv")]],
            sym("val"),
            [
                sym("memcpy"),
                [sym("i64->ptr"), [sym("+"), sym("cur"), 16]],
                [sym("i64->ptr"), [sym("+"), sym("ws"), 14]],
                sym("slen")
            ],
            [
                sym("store"),
                sym("i32"),
                [sym("i64->ptr"), [sym("+"), [sym("+"), sym("cur"), 16], sym("o")]],
                0,
                [sym("trunc"), sym("i32"), sym("uv")]
            ],
            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
        ],
        [
            sym("routine"),
            "rt_w1d_bytes_patch_fill",
            [[sym("$x7"), sym("cur"), sym("ws"), sym("slen"), sym("o"), sym("uv")]],
            sym("val"),
            [
                sym("let"),
                [
                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16]]],
                    [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14]]],
                    [sym("rem"), sym("i64"), sym("slen")]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("rem"), 8],
                    [
                        sym("progn"),
                        [
                            sym("store"),
                            sym("i64"),
                            sym("dp"),
                            [sym("-"), sym("rem"), 8],
                            [sym("load"), sym("i64"), sym("sp"), [sym("-"), sym("rem"), 8]]
                        ],
                        [
                            sym("while"),
                            [sym(">"), sym("rem"), 8],
                            [sym("store"), sym("i64"), sym("dp"), 0, [sym("load"), sym("i64"), sym("sp"), 0]],
                            [sym("$x10"), sym("dp"), [sym("ptr+"), sym("dp"), 8], sym("sp"), [sym("ptr+"), sym("sp"), 8]],
                            [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 8]]
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("store"), sym("i32"), sym("dp"), 0, [sym("load"), sym("i32"), sym("sp"), 0]],
                        [
                            sym("store"),
                            sym("i32"),
                            sym("dp"),
                            [sym("-"), sym("rem"), 4],
                            [sym("load"), sym("i32"), sym("sp"), [sym("-"), sym("rem"), 4]]
                        ]
                    ]
                ],
                [
                    sym("store"),
                    sym("i32"),
                    [sym("i64->ptr"), [sym("+"), [sym("+"), sym("cur"), 16], sym("o")]],
                    0,
                    [sym("trunc"), sym("i32"), sym("uv")]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_patch_u32",
            [[sym("s"), sym("val")], [sym("off"), sym("val")], [sym("val_v"), sym("val")]],
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("ws"),
                    [sym("val->i64"), sym("s")],
                    sym("wo"),
                    [sym("val->i64"), sym("off")],
                    sym("wv"),
                    [sym("val->i64"), sym("val_v")]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [sym("if"), [sym("!="), [sym("and"), sym("wo"), 7], 0], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("$x9"),
                    [
                        sym("o"),
                        [sym("sar"), sym("wo"), 3],
                        sym("slen"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("<"), sym("o"), 0], [sym(">"), sym("o"), [sym("-"), sym("slen"), 4]]],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("$x16"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("wv"), 7], 0],
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                        ],
                        "rt_w1d_bytes_patch_u32_slow",
                        [sym("i64->val"), sym("ws")],
                        sym("o"),
                        [sym("i64->val"), sym("wv")]
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("totb"),
                            [sym("and"), [sym("+"), sym("slen"), 24], -8],
                            sym("cur"),
                            [sym("hp-get")],
                            sym("nxt"),
                            [sym("+"), sym("cur"), sym("totb")]
                        ],
                        [
                            sym("$x16"),
                            [sym("or"), [sym("u<"), sym("nxt"), sym("cur")], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
                            "rt_w1d_bytes_patch_u32_slow",
                            [sym("i64->val"), sym("ws")],
                            sym("o"),
                            [sym("i64->val"), sym("wv")]
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [
                            sym("let"),
                            [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                            [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 16], 8, sym("slen")],
                            [sym("$x4"), sym("pp"), [sym("+"), 16, sym("slen")], 0]
                        ],
                        [
                            sym("$x16"),
                            [sym("u>"), sym("slen"), 64],
                            "rt_w1d_bytes_patch_copy_long",
                            sym("cur"),
                            sym("ws"),
                            sym("slen"),
                            sym("o"),
                            [sym("sar"), sym("wv"), 3]
                        ],
                        [
                            sym("tailcall"),
                            "rt_w1d_bytes_patch_fill",
                            sym("cur"),
                            sym("ws"),
                            sym("slen"),
                            sym("o"),
                            [sym("sar"), sym("wv"), 3]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_u16_at",
            0,
            2,
            [
                sym("ret"),
                [
                    sym("fix-word"),
                    [
                        sym("shl"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [sym("load"), sym("i16"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14]
                        ],
                        3
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_u56_at",
            0,
            7,
            [
                sym("ret"),
                [
                    sym("fix-word"),
                    [sym("shl"), [sym("shr"), [sym("$x6"), [sym("+"), sym("ws"), sym("o")], 13], 8], 3]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_u16be_at",
            0,
            2,
            [
                sym("ret"),
                [
                    sym("fix-word"),
                    [
                        sym("shl"),
                        [
                            sym("and"),
                            [
                                sym("zext"),
                                sym("i64"),
                                [sym("bswap32"), [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 12]]
                            ],
                            65535
                        ],
                        3
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_u32be_at",
            0,
            4,
            [
                sym("ret"),
                [
                    sym("fix-word"),
                    [
                        sym("shl"),
                        [
                            sym("zext"),
                            sym("i64"),
                            [sym("bswap32"), [sym("load"), sym("i32"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14]]
                        ],
                        3
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_word_commit",
            [[sym("out"), sym("val")], [sym("$x7"), sym("v"), sym("k"), sym("n")]],
            sym("val"),
            [
                sym("let"),
                [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]]],
                [
                    sym("if"),
                    [sym("=="), sym("k"), 8],
                    [sym("store"), sym("i64"), sym("p"), [sym("+"), sym("n"), 19], sym("v")],
                    [
                        sym("if"),
                        [sym("=="), sym("k"), 7],
                        [
                            sym("progn"),
                            [sym("store"), sym("i32"), sym("p"), [sym("+"), sym("n"), 19], [sym("trunc"), sym("i32"), sym("v")]],
                            [
                                sym("store"),
                                sym("i32"),
                                sym("p"),
                                [sym("+"), sym("n"), 22],
                                [sym("trunc"), sym("i32"), [sym("shr"), sym("v"), 24]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym("=="), sym("k"), 4],
                            [sym("store"), sym("i32"), sym("p"), [sym("+"), sym("n"), 19], [sym("trunc"), sym("i32"), sym("v")]],
                            [sym("store"), sym("i16"), sym("p"), [sym("+"), sym("n"), 19], [sym("trunc"), sym("i16"), sym("v")]]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("k")]],
                [sym("ret"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_push_word",
            [[sym("sb"), sym("val")], [sym("x"), sym("val")], [sym("$x7"), sym("k"), sym("unique")]],
            sym("val"),
            [
                sym("$x9"),
                [sym("v"), [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]],
                [
                    sym("let-mv"),
                    [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
                    [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("k"), sym("unique")],
                    [sym("tailcall"), "rt_w1d_strbuf_word_commit", sym("out"), sym("v"), sym("k"), sym("n")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_push_word_fbip",
            [[sym("sb"), sym("val")], [sym("x"), sym("val")], [sym("k"), sym("i64")]],
            sym("val"),
            [
                sym("$x9"),
                [sym("wx"), [sym("val->i64"), sym("x")], sym("ws"), [sym("val->i64"), sym("sb")]],
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wx"), 7], 0],
                        [sym("!="), [sym("and"), sym("ws"), 7], 5],
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                    ],
                    "rt_w1d_strbuf_push_word",
                    sym("sb"),
                    sym("x"),
                    sym("k"),
                    1
                ],
                [
                    sym("let"),
                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("ws")]]],
                    [
                        sym("$x16"),
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        "rt_w1d_strbuf_push_word",
                        sym("sb"),
                        sym("x"),
                        sym("k"),
                        1
                    ],
                    [
                        sym("let"),
                        [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3]]],
                        [
                            sym("$x16"),
                            [
                                sym("or"),
                                [sym("u>"), [sym("+"), sym("n"), sym("k")], [sym("load"), sym("i64"), sym("p"), 11]],
                                [sym("=="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                            ],
                            "rt_w1d_strbuf_push_word",
                            sym("sb"),
                            sym("x"),
                            sym("k"),
                            1
                        ],
                        [
                            sym("tailcall"),
                            "rt_w1d_strbuf_word_commit",
                            sym("sb"),
                            [sym("sar"), sym("wx"), 3],
                            sym("k"),
                            sym("n")
                        ]
                    ]
                ]
            ]
        ],
        [sym("routine"), "rt_b_strbuf_push_u16", 3, 2],
        [sym("routine"), "rt_fbip_strbuf_push_u16", 4, 2],
        [sym("routine"), "rt_b_strbuf_push_u32", 3, 4],
        [sym("routine"), "rt_fbip_strbuf_push_u32", 4, 4],
        [sym("routine"), "rt_b_strbuf_push_u56", 3, 7],
        [sym("routine"), "rt_fbip_strbuf_push_u56", 4, 7],
        [sym("routine"), "rt_b_strbuf_push_u64", 3, 8],
        [sym("routine"), "rt_fbip_strbuf_push_u64", 4, 8],
        [
            sym("routine"),
            "rt_b_bytes_f64_at",
            0,
            8,
            [sym("$x27"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14]]
        ],
        [
            sym("routine"),
            "rt_b_bytes_f32_at",
            0,
            4,
            [
                sym("$x27"),
                [sym("f32->f64"), [sym("load"), sym("f32"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_f64be_at",
            0,
            8,
            [
                sym("$x27"),
                [
                    sym("bits->f64"),
                    [sym("bswap64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("ws"), sym("o")]], 14]]
                ]
            ]
        ]
    ]

# Compact Group E bytes, vector, and SIMD routines (part 3).
# local
def xa_air_rt_w1d_bgrp_3():
    return [[
        sym("routine"),
        "rt_w1d_ascii_case_slow",
        [[sym("s"), sym("val")], [sym("first"), sym("i64")], [sym("hit_i"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [
            sym("let"),
            [
                [
                    sym("slen"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("s")]], 6]
                ]
            ],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("call-void"), "rt_sb_charge", [sym("+"), 1, [sym("shr"), sym("slen"), 6]]]
            ],
            [
                sym("if"),
                [sym("<"), sym("hit_i"), 0],
                [
                    sym("let"),
                    [
                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14]]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("slen")],
                        [
                            sym("$x11"),
                            [
                                sym("u<"),
                                [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], sym("first")],
                                26
                            ],
                            [sym("set!"), sym("hit_i"), sym("i")],
                            [sym("break")]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("if"), [sym("<"), sym("hit_i"), 0], [sym("ret"), sym("s")]]
                ]
            ],
            [
                sym("let"),
                [[sym("out"), sym("val"), [None]]],
                [
                    sym("if"),
                    [sym("u>="), sym("slen"), 262144],
                    [
                        sym("let*"),
                        [
                            [
                                sym("$x2"),
                                sym("tb"),
                                [sym("and"), [sym("+"), sym("slen"), 24], -8],
                                sym("p"),
                                [sym("call"), "rt_w1s_pfree_large_alloc", sym("tb")]
                            ],
                            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                        ],
                        [sym("$x3"), sym("pp"), 0, [sym("$x28"), sym("tb"), 8, 16], 8, sym("slen")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("p"), sym("tb")]], -8, 0],
                        [sym("set!"), sym("out"), [sym("i64->val"), [sym("or"), sym("p"), 2]]]
                    ],
                    [sym("set!"), sym("out"), [sym("call"), "rt_str_alloc_any", sym("slen")]]
                ],
                [
                    sym("let"),
                    [
                        [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 14]]],
                        [sym("sp2"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14]]],
                        [sym("j"), sym("i64"), sym("hit_i")]
                    ],
                    [sym("if"), [sym(">"), sym("hit_i"), 0], [sym("memcpy"), sym("op"), sym("sp2"), sym("hit_i")]],
                    [
                        sym("impl"),
                        [
                            sym("x86-64"),
                            [
                                sym("let"),
                                [
                                    [
                                        sym("voff"),
                                        [sym("vec"), sym("i8"), 16],
                                        [sym("vbcast"), [sym("vec"), sym("i8"), 16], [sym("-"), 128, sym("first")]]
                                    ],
                                    [sym("vlim"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], -102]],
                                    [sym("vnot32"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], -33]]
                                ],
                                [
                                    sym("while"),
                                    [sym("<="), [sym("+"), sym("j"), 16], sym("slen")],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("v"),
                                                [sym("vec"), sym("i8"), 16],
                                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp2"), sym("j")]
                                            ],
                                            [
                                                sym("m"),
                                                [sym("vec"), sym("i8"), 16],
                                                [sym("vgt"), sym("vlim"), [sym("vadd"), sym("v"), sym("voff")]]
                                            ]
                                        ],
                                        [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16],
                                            sym("op"),
                                            sym("j"),
                                            [sym("vxor"), sym("v"), [sym("vxor"), [sym("vor"), sym("m"), sym("vnot32")], sym("vnot32")]]
                                        ]
                                    ],
                                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 16]]
                                ]
                            ]
                        ],
                        [
                            sym("aarch64"),
                            [
                                sym("let"),
                                [
                                    [
                                        sym("voff"),
                                        [sym("vec"), sym("i8"), 16],
                                        [sym("vbcast"), [sym("vec"), sym("i8"), 16], [sym("-"), 128, sym("first")]]
                                    ],
                                    [sym("vlim"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], -102]],
                                    [sym("vnot32"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], -33]]
                                ],
                                [
                                    sym("while"),
                                    [sym("<="), [sym("+"), sym("j"), 16], sym("slen")],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("v"),
                                                [sym("vec"), sym("i8"), 16],
                                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp2"), sym("j")]
                                            ],
                                            [
                                                sym("m"),
                                                [sym("vec"), sym("i8"), 16],
                                                [sym("vgt"), sym("vlim"), [sym("vadd"), sym("v"), sym("voff")]]
                                            ]
                                        ],
                                        [
                                            sym("vstore"),
                                            [sym("vec"), sym("i8"), 16],
                                            sym("op"),
                                            sym("j"),
                                            [sym("vxor"), sym("v"), [sym("vxor"), [sym("vor"), sym("m"), sym("vnot32")], sym("vnot32")]]
                                        ]
                                    ],
                                    [sym("set!"), sym("j"), [sym("+"), sym("j"), 16]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), sym("slen")],
                        [
                            sym("$x9"),
                            [sym("c"), [sym("$x5"), sym("sp2"), sym("j")]],
                            [
                                sym("$x4"),
                                sym("op"),
                                sym("j"),
                                [
                                    sym("if"),
                                    [sym("u<"), [sym("-"), sym("c"), sym("first")], 26],
                                    [sym("xor"), sym("c"), 32],
                                    sym("c")
                                ]
                            ]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                    ],
                    [sym("ret"), sym("out")]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1x_ascii_case_avx",
        [[sym("s"), sym("val")], [sym("first"), sym("i64")], [sym("slen"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("impl"),
            [
                sym("x86-64"),
                [
                    sym("let"),
                    [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], 14]]]],
                    [
                        56,
                        32,
                        sym("first"),
                        [sym("+"), sym("first"), 25],
                        [sym("vor"), [sym("vgt"), sym("va"), sym("v")], [sym("vgt"), sym("v"), sym("vb")]],
                        [
                            sym("vxor"),
                            sym("v"),
                            [sym("vxor"), [sym("vor"), sym("m"), sym("vnot32")], [sym("veq"), sym("va"), sym("va")]]
                        ],
                        [
                            sym("$x11"),
                            [sym("!="), [sym("vmask"), sym("m")], 4294967295],
                            [sym("set!"), sym("hit"), 1],
                            [sym("break")]
                        ],
                        [
                            sym("if"),
                            [sym("!="), [sym("vmask"), sym("m")], 4294967295],
                            [sym("progn"), [sym("$x10"), sym("i"), sym("last"), sym("hit"), 1]]
                        ],
                        [sym("progn"), [sym("vzeroupper")], [sym("ret"), sym("s")]],
                        [
                            sym("progn"),
                            [sym("vzeroupper")],
                            [sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), sym("i")]
                        ],
                        [sym("progn"), [sym("vzeroupper")], [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]]
                    ]
                ]
            ],
            [sym("portable"), [sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), -1]]
        ]
    ]]

# Compact Group E bytes, vector, and SIMD routines (part 4).
# local
def xa_air_rt_w1d_bgrp_4():
    return [[sym("routine"), "rt_w1d_ascii_case", [[sym("s"), sym("val")], [sym("first"), sym("i64")]], sym("val"), [
        sym("if"),
        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
        [sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), -1]
    ], [
        sym("let*"),
        [
            [
                sym("$x2"),
                sym("ws"),
                [sym("val->i64"), sym("s")],
                sym("slen"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]
            ],
            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14]]]
        ],
        [sym("if"), [sym("=="), sym("slen"), 0], [sym("ret"), sym("s")]],
        [
            sym("impl"),
            [
                sym("x86-64"),
                [
                    sym("$x16"),
                    [
                        sym("and"),
                        [sym(">="), sym("slen"), 64],
                        [
                            sym("!="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ]
                    ],
                    "rt_w1x_ascii_case_avx",
                    sym("s"),
                    sym("first"),
                    sym("slen")
                ],
                [
                    sym("if"),
                    [sym(">="), sym("slen"), 16],
                    [
                        56,
                        16,
                        [sym("-"), 128, sym("first")],
                        [sym("or"), 154, sym("z")],
                        [sym("vgt"), sym("vb"), [sym("vadd"), sym("v"), sym("va")]],
                        [sym("vxor"), sym("v"), [sym("vxor"), [sym("vor"), sym("m"), sym("vnot32")], sym("vnot32")]],
                        [
                            sym("impl"),
                            [
                                sym("aarch64"),
                                [
                                    sym("$x11"),
                                    [sym("<"), [sym("vred"), sym("min"), sym("m")], 0],
                                    [sym("set!"), sym("hit"), 1],
                                    [sym("break")]
                                ]
                            ],
                            [
                                sym("portable"),
                                [
                                    sym("$x12"),
                                    [sym("vmask"), sym("m")],
                                    [sym("progn"), [sym("set!"), sym("hit"), 1], [sym("break")]]
                                ]
                            ]
                        ],
                        [
                            sym("impl"),
                            [
                                sym("aarch64"),
                                [
                                    sym("$x11"),
                                    [sym("<"), [sym("vred"), sym("min"), sym("m")], 0],
                                    [sym("$x10"), sym("i"), sym("last"), sym("hit"), 1]
                                ]
                            ],
                            [
                                sym("portable"),
                                [
                                    sym("$x12"),
                                    [sym("vmask"), sym("m")],
                                    [sym("progn"), [sym("$x10"), sym("i"), sym("last"), sym("hit"), 1]]
                                ]
                            ]
                        ],
                        [sym("ret"), sym("s")],
                        [sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), sym("i")],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                    ]
                ]
            ],
            [
                sym("aarch64"),
                [
                    sym("if"),
                    [sym(">="), sym("slen"), 16],
                    [
                        56,
                        16,
                        [sym("-"), 128, sym("first")],
                        [sym("or"), 154, sym("z")],
                        [sym("vgt"), sym("vb"), [sym("vadd"), sym("v"), sym("va")]],
                        [sym("vxor"), sym("v"), [sym("vxor"), [sym("vor"), sym("m"), sym("vnot32")], sym("vnot32")]],
                        [
                            sym("impl"),
                            [
                                sym("aarch64"),
                                [
                                    sym("$x11"),
                                    [sym("<"), [sym("vred"), sym("min"), sym("m")], 0],
                                    [sym("set!"), sym("hit"), 1],
                                    [sym("break")]
                                ]
                            ],
                            [
                                sym("portable"),
                                [
                                    sym("$x12"),
                                    [sym("vmask"), sym("m")],
                                    [sym("progn"), [sym("set!"), sym("hit"), 1], [sym("break")]]
                                ]
                            ]
                        ],
                        [
                            sym("impl"),
                            [
                                sym("aarch64"),
                                [
                                    sym("$x11"),
                                    [sym("<"), [sym("vred"), sym("min"), sym("m")], 0],
                                    [sym("$x10"), sym("i"), sym("last"), sym("hit"), 1]
                                ]
                            ],
                            [
                                sym("portable"),
                                [
                                    sym("$x12"),
                                    [sym("vmask"), sym("m")],
                                    [sym("progn"), [sym("$x10"), sym("i"), sym("last"), sym("hit"), 1]]
                                ]
                            ]
                        ],
                        [sym("ret"), sym("s")],
                        [sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), sym("i")],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                    ]
                ]
            ]
        ],
        [
            sym("let"),
            [[sym("$x2"), sym("i"), 0, sym("hit"), 0]],
            [
                sym("while"),
                [sym("<"), sym("i"), sym("slen")],
                [
                    sym("$x11"),
                    [
                        sym("u<"),
                        [sym("-"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("i")]], sym("first")],
                        26
                    ],
                    [sym("set!"), sym("hit"), 1],
                    [sym("break")]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
            ],
            [sym("if"), [sym("=="), sym("hit"), 0], [sym("ret"), sym("s")]],
            [
                sym("$x8"),
                [
                    sym("totb"),
                    [sym("and"), [sym("+"), sym("slen"), 24], -8],
                    sym("cur"),
                    [sym("hp-get")],
                    sym("nxt"),
                    [sym("+"), sym("cur"), sym("totb")]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u>="), sym("slen"), 262144],
                        [sym("u<"), sym("nxt"), sym("cur")],
                        [sym("u>"), sym("nxt"), [sym("hl-get")]]
                    ],
                    [sym("tailcall"), "rt_w1d_ascii_case_slow", sym("s"), sym("first"), sym("i")]
                ],
                [sym("hp-set"), sym("nxt")],
                [
                    sym("let"),
                    [
                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]],
                        [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16]]],
                        [sym("j"), sym("i64"), 0]
                    ],
                    [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 16], 8, sym("slen")],
                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("cur"), sym("totb")]], -8, 0],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), sym("i")],
                        [sym("store"), sym("i8"), sym("op"), sym("j"), [sym("load"), sym("i8"), sym("sp"), sym("j")]],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), sym("slen")],
                        [
                            sym("let"),
                            [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("j")]]]],
                            [
                                sym("$x4"),
                                sym("op"),
                                sym("j"),
                                [
                                    sym("if"),
                                    [sym("u<"), [sym("-"), sym("c"), sym("first")], 26],
                                    [sym("xor"), sym("c"), 32],
                                    sym("c")
                                ]
                            ]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                ]
            ]
        ]
    ]], [sym("routine"), "rt_b_bytes_ascii_upcase", 6, 97], [sym("routine"), "rt_b_bytes_ascii_downcase", 6, 65], [
        sym("routine"),
        "rt_w1d_xxh_entry",
        [
            [sym("s"), sym("val")],
            [sym("start"), sym("val")],
            [sym("end"), sym("val")],
            [sym("seed"), sym("val")],
            [sym("mode"), sym("i64")]
        ],
        sym("val"),
        [
            sym("$x9"),
            [
                sym("ws"),
                [sym("val->i64"), sym("s")],
                sym("ta"),
                [sym("and"), [sym("val->i64"), sym("start")], 7],
                sym("tb"),
                [sym("and"), [sym("val->i64"), sym("end")], 7],
                sym("tk"),
                [sym("and"), [sym("val->i64"), sym("seed")], 7]
            ],
            [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
            [
                sym("if"),
                [
                    sym("or"),
                    [
                        sym("or"),
                        [sym("and"), [sym("!="), sym("ta"), 0], [sym("!="), sym("ta"), 6]],
                        [sym("and"), [sym("!="), sym("tb"), 0], [sym("!="), sym("tb"), 6]]
                    ],
                    [sym("and"), [sym("!="), sym("tk"), 0], [sym("!="), sym("tk"), 6]]
                ],
                [sym("tailcall"), "rt_w1d_err_not_num_val"]
            ],
            [sym("$x12"), [sym("or"), sym("ta"), sym("tb")], [sym("tailcall"), "rt_prim_oob_val"]],
            [
                sym("$x9"),
                [
                    sym("lo"),
                    [sym("sar"), [sym("val->i64"), sym("start")], 3],
                    sym("hi"),
                    [sym("sar"), [sym("val->i64"), sym("end")], 3]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("or"), [sym("<"), sym("lo"), 0], [sym("<"), sym("hi"), sym("lo")]],
                        [sym(">"), sym("hi"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("$x9"),
                    [
                        sym("k"),
                        [
                            sym("if"),
                            [sym("=="), sym("tk"), 0],
                            [sym("sar"), [sym("val->i64"), sym("seed")], 3],
                            [sym("call"), "rt_w1d_val_to_low_u64", sym("seed")]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("shr"), [sym("-"), sym("hi"), sym("lo")], 6]]
                        ]
                    ],
                    [
                        sym("let"),
                        [
                            [
                                sym("p"),
                                sym("ptr"),
                                [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("s")], [sym("+"), sym("lo"), 14]]]
                            ]
                        ],
                        [
                            sym("$x14"),
                            [sym("=="), sym("mode"), 0],
                            [
                                sym("fix-word"),
                                [
                                    sym("shl"),
                                    [
                                        sym("call"),
                                        "rt_w1d_xxh32_core",
                                        sym("p"),
                                        [sym("-"), sym("hi"), sym("lo")],
                                        [sym("and"), sym("k"), 4294967295]
                                    ],
                                    3
                                ]
                            ]
                        ],
                        [
                            sym("$x9"),
                            [
                                sym("h"),
                                [
                                    sym("call"),
                                    "rt_w1d_xxh64_core",
                                    sym("p"),
                                    [sym("-"), sym("hi"), sym("lo")],
                                    sym("k"),
                                    -7046029288634856825,
                                    -4417276706812531889
                                ]
                            ],
                            [
                                sym("$x14"),
                                [sym("=="), sym("mode"), 2],
                                [sym("fix-word"), [sym("shl"), [sym("and"), sym("h"), 4294967295], 3]]
                            ],
                            [sym("tailcall"), "rt_w1d_u64_to_val", sym("h")]
                        ]
                    ]
                ]
            ]
        ]
    ], [sym("routine"), "rt_b_bytes_xxh32", 7, 0], [sym("routine"), "rt_b_bytes_xxh64", 7, 1], [sym("routine"), "rt_b_bytes_xxh64_low", 7, 2], [
        sym("routine"),
        "rt_w1d_xxh32_core",
        [[sym("p"), sym("ptr")], [sym("$x7"), sym("n"), sym("k")]],
        sym("i64"),
        [
            sym("let"),
            [
                [sym("h"), sym("i64"), [sym("+"), sym("k"), 374761393]],
                [sym("q"), sym("ptr"), sym("p")],
                [sym("m"), sym("i64"), sym("n")]
            ],
            [
                sym("if"),
                [sym(">="), sym("n"), 16],
                [
                    sym("$x9"),
                    [
                        sym("v1"),
                        [sym("+"), sym("k"), 606290984],
                        sym("v2"),
                        [sym("+"), sym("k"), 2246822519],
                        sym("v3"),
                        sym("k"),
                        sym("v4"),
                        [sym("+"), sym("k"), 1640531535],
                        sym("c"),
                        [sym("shr"), sym("n"), 4]
                    ],
                    [
                        sym("while"),
                        [sym(">"), sym("c"), 0],
                        [-51, sym("v1"), 0, sym("v2"), 4, sym("v3"), 8, sym("v4"), 12],
                        [sym("set!"), sym("q"), [sym("ptr+"), sym("q"), 16]],
                        [sym("$x24"), sym("c"), 1]
                    ],
                    [
                        sym("$x10"),
                        sym("h"),
                        [
                            sym("$x40"),
                            [sym("rotr32"), sym("v1"), 31],
                            [sym("rotr32"), sym("v2"), 25],
                            [sym("+"), [sym("rotr32"), sym("v3"), 20], [sym("rotr32"), sym("v4"), 14]]
                        ],
                        sym("m"),
                        [sym("and"), sym("n"), 15]
                    ]
                ]
            ],
            [sym("$x23"), sym("h"), sym("n")],
            [
                sym("while"),
                [sym(">="), sym("m"), 4],
                [
                    sym("$x10"),
                    sym("h"),
                    [
                        sym("*"),
                        [sym("rotr32"), [sym("+"), sym("h"), [sym("*"), [sym("$x29"), sym("q"), 0], -1028477379]], 15],
                        668265263
                    ],
                    sym("q"),
                    [sym("ptr+"), sym("q"), 4]
                ],
                [sym("$x24"), sym("m"), 4]
            ],
            [
                sym("while"),
                [sym(">"), sym("m"), 0],
                [
                    sym("$x10"),
                    sym("h"),
                    [
                        sym("*"),
                        [sym("rotr32"), [sym("+"), sym("h"), [sym("*"), [sym("$x5"), sym("q"), 0], 374761393]], 21],
                        -1640531535
                    ],
                    sym("q"),
                    [sym("ptr+"), sym("q"), 1]
                ],
                [sym("set!"), sym("m"), [sym("-"), sym("m"), 1]]
            ],
            [
                sym("$x10"),
                sym("h"),
                [sym("and"), sym("h"), 4294967295],
                sym("h"),
                [
                    sym("and"),
                    [sym("*"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 15]], -2048144777],
                    4294967295
                ],
                sym("h"),
                [
                    sym("and"),
                    [sym("*"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 13]], -1028477379],
                    4294967295
                ]
            ],
            [sym("ret"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 16]]]
        ]
    ]]

# Compact Group E bytes, vector, and SIMD routines (part 5).
# local
def xa_air_rt_w1d_bgrp_5():
    return [
        [
            sym("routine"),
            "rt_w1d_xxh64_core",
            [[sym("p"), sym("ptr")], [sym("$x7"), sym("n"), sym("k"), sym("p1"), sym("p2")]],
            sym("i64"),
            [
                sym("let"),
                [
                    [sym("h"), sym("i64"), [sym("+"), sym("k"), 2870177450012600261]],
                    [sym("q"), sym("ptr"), sym("p")],
                    [sym("m"), sym("i64"), sym("n")]
                ],
                [
                    sym("if"),
                    [sym(">="), sym("n"), 32],
                    [
                        sym("$x9"),
                        [
                            sym("v1"),
                            [sym("$x40"), sym("k"), sym("p1"), sym("p2")],
                            sym("v2"),
                            [sym("+"), sym("k"), sym("p2")],
                            sym("v3"),
                            sym("k"),
                            sym("v4"),
                            [sym("-"), sym("k"), sym("p1")],
                            sym("c"),
                            [sym("shr"), sym("n"), 6]
                        ],
                        [
                            sym("while"),
                            [sym(">"), sym("c"), 0],
                            [
                                -49,
                                sym("v1"),
                                0,
                                sym("v2"),
                                8,
                                sym("v3"),
                                16,
                                sym("v4"),
                                24,
                                sym("v1"),
                                32,
                                sym("v2"),
                                40,
                                sym("v3"),
                                48,
                                sym("v4"),
                                56
                            ],
                            [sym("set!"), sym("q"), [sym("ptr+"), sym("q"), 64]],
                            [sym("$x24"), sym("c"), 1]
                        ],
                        [
                            sym("$x12"),
                            [sym("and"), sym("n"), 32],
                            [
                                sym("progn"),
                                [-49, sym("v1"), 0, sym("v2"), 8, sym("v3"), 16, sym("v4"), 24],
                                [sym("set!"), sym("q"), [sym("ptr+"), sym("q"), 32]]
                            ]
                        ],
                        [
                            sym("set!"),
                            sym("h"),
                            [
                                sym("$x40"),
                                [79, sym("v1"), 1, 63],
                                [79, sym("v2"), 7, 57],
                                [sym("+"), [79, sym("v3"), 12, 52], [79, sym("v4"), 18, 46]]
                            ]
                        ],
                        [-50, sym("v1"), sym("v2"), sym("v3"), sym("v4")],
                        [sym("set!"), sym("m"), [sym("and"), sym("n"), 31]]
                    ]
                ],
                [sym("$x23"), sym("h"), sym("n")],
                [
                    sym("while"),
                    [sym(">="), sym("m"), 8],
                    [
                        sym("$x9"),
                        [sym("w"), [sym("*"), [sym("load"), sym("i64"), sym("q"), 0], sym("p2")]],
                        [
                            sym("$x10"),
                            sym("h"),
                            [sym("xor"), sym("h"), [sym("*"), [79, sym("w"), 31, 33], sym("p1")]],
                            sym("h"),
                            [sym("$x22"), [79, sym("h"), 27, 37], sym("p1"), -8796714831421723037]
                        ]
                    ],
                    [sym("set!"), sym("q"), [sym("ptr+"), sym("q"), 8]],
                    [sym("$x24"), sym("m"), 8]
                ],
                [
                    sym("$x11"),
                    [sym(">="), sym("m"), 4],
                    [
                        sym("$x10"),
                        sym("h"),
                        [sym("xor"), sym("h"), [sym("*"), [sym("$x29"), sym("q"), 0], sym("p1")]],
                        sym("h"),
                        [sym("$x22"), [79, sym("h"), 23, 41], sym("p2"), 1609587929392839161],
                        sym("q"),
                        [sym("ptr+"), sym("q"), 4]
                    ],
                    [sym("$x24"), sym("m"), 4]
                ],
                [
                    sym("while"),
                    [sym(">"), sym("m"), 0],
                    [
                        sym("$x10"),
                        sym("h"),
                        [sym("xor"), sym("h"), [sym("*"), [sym("$x5"), sym("q"), 0], 2870177450012600261]],
                        sym("h"),
                        [sym("*"), [79, sym("h"), 11, 53], sym("p1")],
                        sym("q"),
                        [sym("ptr+"), sym("q"), 1]
                    ],
                    [sym("set!"), sym("m"), [sym("-"), sym("m"), 1]]
                ],
                [
                    sym("$x10"),
                    sym("h"),
                    [sym("*"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 33]], sym("p2")],
                    sym("h"),
                    [sym("*"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 29]], 1609587929392839161]
                ],
                [sym("ret"), [sym("xor"), sym("h"), [sym("shr"), sym("h"), 32]]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_push_raw",
            [[sym("sb"), sym("val")], [sym("$x7"), sym("v"), sym("k"), sym("unique")]],
            sym("val"),
            [
                sym("let-mv"),
                [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
                [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("k"), sym("unique")],
                [sym("tailcall"), "rt_w1d_strbuf_word_commit", sym("out"), sym("v"), sym("k"), sym("n")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_push_raw_fbip",
            [[sym("sb"), sym("val")], [sym("$x7"), sym("v"), sym("k")]],
            sym("val"),
            [
                sym("$x9"),
                [sym("ws"), [sym("val->i64"), sym("sb")]],
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("ws"), 7], 5],
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                    ],
                    "rt_w1d_strbuf_push_raw",
                    sym("sb"),
                    sym("v"),
                    sym("k"),
                    1
                ],
                [
                    sym("let"),
                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("ws")]]],
                    [
                        sym("$x16"),
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        "rt_w1d_strbuf_push_raw",
                        sym("sb"),
                        sym("v"),
                        sym("k"),
                        1
                    ],
                    [
                        sym("let"),
                        [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3]]],
                        [
                            sym("$x16"),
                            [
                                sym("or"),
                                [sym("u>"), [sym("+"), sym("n"), sym("k")], [sym("load"), sym("i64"), sym("p"), 11]],
                                [sym("=="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                            ],
                            "rt_w1d_strbuf_push_raw",
                            sym("sb"),
                            sym("v"),
                            sym("k"),
                            1
                        ],
                        [sym("tailcall"), "rt_w1d_strbuf_word_commit", sym("sb"), sym("v"), sym("k"), sym("n")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_f64",
            5,
            sym("x"),
            [
                sym("tailcall"),
                "rt_w1d_strbuf_push_raw",
                sym("sb"),
                [sym("f64->bits"), [sym("call"), "rt_w1d_val_to_f64", sym("x")]],
                8,
                0
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_f64",
            5,
            sym("x"),
            [
                sym("tailcall"),
                "rt_w1d_strbuf_push_raw_fbip",
                sym("sb"),
                [sym("f64->bits"), [sym("call"), "rt_w1d_val_to_f64", sym("x")]],
                8
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_f32_push_bits",
            [[sym("x"), sym("val")]],
            sym("i64"),
            [
                sym("let"),
                [[sym("tg"), sym("i64"), [sym("and"), [sym("val->i64"), sym("x")], 7]]],
                [
                    sym("$x14"),
                    [sym("or"), [sym("=="), sym("tg"), 0], [sym("=="), sym("tg"), 6]],
                    [sym("zext"), sym("i64"), [sym("call"), "rt_w1d_val_to_f32_bits", sym("x")]]
                ],
                [
                    sym("ret"),
                    [
                        sym("zext"),
                        sym("i64"),
                        [sym("f32->bits"), [sym("f64->f32"), [sym("call"), "rt_w1d_val_to_f64", sym("x")]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_f32",
            5,
            sym("x"),
            [
                sym("tailcall"),
                "rt_w1d_strbuf_push_raw",
                sym("sb"),
                [sym("call"), "rt_w1d_f32_push_bits", sym("x")],
                4,
                0
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_f32",
            5,
            sym("x"),
            [
                sym("tailcall"),
                "rt_w1d_strbuf_push_raw_fbip",
                sym("sb"),
                [sym("call"), "rt_w1d_f32_push_bits", sym("x")],
                4
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_find_byte_words",
            [
                [sym("sp"), sym("ptr")],
                [sym("start"), sym("i64")],
                [sym("slen"), sym("i64")],
                [sym("target"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("x86-64"),
                    [
                        sym("$x16"),
                        [
                            sym("and"),
                            [sym(">="), [sym("-"), sym("slen"), sym("start")], 64],
                            [
                                sym("!="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                0
                            ]
                        ],
                        "rt_w1x_find_byte_avx",
                        sym("sp"),
                        sym("start"),
                        sym("slen"),
                        sym("target")
                    ],
                    [sym("tailcall"), "rt_w1x_find_byte_sse", sym("sp"), sym("start"), sym("slen"), sym("target")]
                ],
                [
                    sym("aarch64"),
                    [
                        sym("$x16"),
                        [sym(">="), [sym("-"), sym("slen"), sym("start")], 16],
                        "rt_w1x_find_byte_sse",
                        sym("sp"),
                        sym("start"),
                        sym("slen"),
                        sym("target")
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("pos"),
                            sym("start"),
                            sym("lim"),
                            [sym("-"), sym("slen"), 8],
                            sym("ones"),
                            72340172838076673,
                            sym("highs"),
                            -9187201950435737472,
                            sym("pat"),
                            [sym("*"), sym("target"), sym("ones")]
                        ],
                        [
                            sym("while"),
                            [sym("<="), sym("pos"), sym("lim")],
                            [
                                sym("$x8"),
                                [
                                    sym("x"),
                                    [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("pos")], sym("pat")],
                                    sym("hz"),
                                    [
                                        sym("and"),
                                        [sym("and"), [sym("-"), sym("x"), sym("ones")], [sym("xor"), sym("x"), -1]],
                                        sym("highs")
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("hz"), 0],
                                    [
                                        sym("ret"),
                                        [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("shr"), [sym("ctz"), sym("hz")], 3]], 3]]
                                    ]
                                ],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8]]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("pos"), sym("slen")],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                    sym("target")
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                        ],
                        [sym("ret"), [sym("i64->val"), -8]]
                    ]
                ],
                [
                    sym("portable"),
                    [
                        sym("$x8"),
                        [
                            sym("pos"),
                            sym("start"),
                            sym("lim"),
                            [sym("-"), sym("slen"), 8],
                            sym("ones"),
                            72340172838076673,
                            sym("highs"),
                            -9187201950435737472,
                            sym("pat"),
                            [sym("*"), sym("target"), sym("ones")]
                        ],
                        [
                            sym("while"),
                            [sym("<="), sym("pos"), sym("lim")],
                            [
                                sym("$x8"),
                                [
                                    sym("x"),
                                    [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("pos")], sym("pat")],
                                    sym("hz"),
                                    [
                                        sym("and"),
                                        [sym("and"), [sym("-"), sym("x"), sym("ones")], [sym("xor"), sym("x"), -1]],
                                        sym("highs")
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("hz"), 0],
                                    [
                                        sym("ret"),
                                        [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("shr"), [sym("ctz"), sym("hz")], 3]], 3]]
                                    ]
                                ],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8]]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("pos"), sym("slen")],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                    sym("target")
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                        ],
                        [sym("ret"), [sym("i64->val"), -8]]
                    ]
                ]
            ]
        ]
    ]

# Compact Group E bytes, vector, and SIMD routines (part 6).
# local
def xa_air_rt_w1d_bgrp_6():
    return [[sym("routine"), "rt_w1d_find_byte_short", [[sym("sp"), sym("ptr")], [sym("$x7"), sym("p1"), sym("slen"), sym("target")]], sym("val"), [
        sym("impl"),
        [
            sym("x86-64"),
            [
                sym("if"),
                [sym("<="), [sym("+"), sym("p1"), 16], sym("slen")],
                [
                    sym("let*"),
                    [
                        [
                            sym("vt"),
                            [sym("vec"), sym("i8"), 16],
                            [sym("vbcast"), [sym("vec"), sym("i8"), 16], sym("target")]
                        ],
                        [
                            sym("m0"),
                            sym("i64"),
                            [
                                sym("vmask"),
                                [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("p1")], sym("vt")]
                            ]
                        ]
                    ],
                    [
                        sym("$x14"),
                        [sym("!="), sym("m0"), 0],
                        [sym("fix-word"), [sym("shl"), [sym("+"), sym("p1"), [sym("ctz"), sym("m0")]], 3]]
                    ],
                    [
                        sym("$x9"),
                        [sym("pos"), [sym("+"), sym("p1"), 16], sym("cap"), [sym("+"), sym("p1"), 144]],
                        [sym("$x15"), [sym(">"), sym("cap"), sym("slen")], sym("cap"), sym("slen")],
                        [
                            sym("while"),
                            [sym("<="), [sym("+"), sym("pos"), 32], sym("cap")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("v0"),
                                        [sym("vec"), sym("i8"), 16],
                                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")], sym("vt")]
                                    ],
                                    [
                                        sym("v1"),
                                        [sym("vec"), sym("i8"), 16],
                                        [
                                            sym("veq"),
                                            [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), [sym("+"), sym("pos"), 16]],
                                            sym("vt")
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), [sym("vmask"), [sym("vor"), sym("v0"), sym("v1")]], 0],
                                    [
                                        sym("let"),
                                        [[sym("ma"), sym("i64"), [sym("vmask"), sym("v0")]]],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("ma"), 0],
                                            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("ma")]], 3]]],
                                            [
                                                sym("ret"),
                                                [
                                                    sym("fix-word"),
                                                    [sym("shl"), [sym("+"), [sym("+"), sym("pos"), 16], [sym("ctz"), [sym("vmask"), sym("v1")]]], 3]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32]]
                        ],
                        [
                            sym("if"),
                            [sym("<="), [sym("+"), sym("pos"), 16], sym("cap")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("m1"),
                                        sym("i64"),
                                        [
                                            sym("vmask"),
                                            [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")], sym("vt")]
                                        ]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("!="), sym("m1"), 0],
                                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m1")]], 3]]]
                                ],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                            ]
                        ],
                        [sym("if"), [sym("=="), sym("pos"), sym("slen")], [sym("ret"), [sym("i64->val"), -8]]],
                        [
                            sym("if"),
                            [sym("<"), [sym("-"), sym("slen"), sym("pos")], 16],
                            [
                                sym("$x8"),
                                [
                                    sym("last"),
                                    [sym("-"), sym("slen"), 16],
                                    sym("mt"),
                                    [
                                        sym("shr"),
                                        [
                                            sym("vmask"),
                                            [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("last")], sym("vt")]
                                        ],
                                        [sym("-"), sym("pos"), sym("last")]
                                    ]
                                ],
                                [
                                    sym("ret"),
                                    [
                                        sym("if"),
                                        [sym("!="), sym("mt"), 0],
                                        [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("mt")]], 3]],
                                        [sym("i64->val"), -8]
                                    ]
                                ]
                            ]
                        ],
                        [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("pos"), sym("slen"), sym("target")]
                    ]
                ]
            ],
            [
                sym("if"),
                [sym("<"), [sym("-"), sym("slen"), sym("p1")], 8],
                [
                    sym("$x9"),
                    [sym("pos"), sym("p1")],
                    [
                        sym("while"),
                        [sym("<"), sym("pos"), sym("slen")],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                sym("target")
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                    ],
                    [sym("ret"), [sym("i64->val"), -8]]
                ]
            ],
            [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p1"), sym("slen"), sym("target")]
        ],
        [
            sym("aarch64"),
            [
                sym("if"),
                [sym("<="), [sym("+"), sym("p1"), 16], sym("slen")],
                [
                    sym("let*"),
                    [
                        [
                            sym("vt"),
                            [sym("vec"), sym("i8"), 16],
                            [sym("vbcast"), [sym("vec"), sym("i8"), 16], sym("target")]
                        ],
                        [
                            sym("e0"),
                            [sym("vec"), sym("i8"), 16],
                            [
                                sym("veq"),
                                [sym("vload"), [sym("vec"), sym("i8"), 16], [sym("ptr+"), sym("sp"), sym("p1")], 0],
                                sym("vt")
                            ]
                        ]
                    ],
                    [
                        sym("$x14"),
                        [sym("!="), [sym("vred"), sym("min"), sym("e0")], 0],
                        [sym("fix-word"), [sym("shl"), [sym("+"), sym("p1"), [sym("ctz"), [sym("vmask"), sym("e0")]]], 3]]
                    ],
                    [
                        sym("$x9"),
                        [sym("p2"), [sym("+"), sym("p1"), 16]],
                        [sym("if"), [sym("=="), sym("p2"), sym("slen")], [sym("ret"), [sym("i64->val"), -8]]],
                        [
                            sym("if"),
                            [sym("<="), [sym("+"), sym("p2"), 16], sym("slen")],
                            [
                                sym("let"),
                                [
                                    [
                                        sym("e1"),
                                        [sym("vec"), sym("i8"), 16],
                                        [
                                            sym("veq"),
                                            [sym("vload"), [sym("vec"), sym("i8"), 16], [sym("ptr+"), sym("sp"), sym("p2")], 0],
                                            sym("vt")
                                        ]
                                    ]
                                ],
                                [
                                    sym("$x12"),
                                    [sym("vred"), sym("min"), sym("e1")],
                                    [
                                        sym("ret"),
                                        [sym("fix-word"), [sym("shl"), [sym("+"), sym("p2"), [sym("ctz"), [sym("vmask"), sym("e1")]]], 3]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), [sym("+"), sym("p2"), 16], sym("slen")],
                                    [sym("ret"), [sym("i64->val"), -8]]
                                ],
                                [
                                    sym("tailcall"),
                                    "rt_w1d_find_byte_words",
                                    sym("sp"),
                                    [sym("+"), sym("p2"), 16],
                                    sym("slen"),
                                    sym("target")
                                ]
                            ]
                        ],
                        [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p2"), sym("slen"), sym("target")]
                    ]
                ]
            ],
            [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("p1"), sym("slen"), sym("target")]
        ],
        [
            sym("portable"),
            [
                sym("$x16"),
                [sym(">"), [sym("+"), sym("p1"), 8], sym("slen")],
                "rt_w1d_find_byte_words",
                sym("sp"),
                sym("p1"),
                sym("slen"),
                sym("target")
            ],
            [
                sym("$x8"),
                [
                    sym("ones"),
                    72340172838076673,
                    sym("pat"),
                    [sym("*"), sym("target"), sym("ones")],
                    sym("x0"),
                    [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("p1")], sym("pat")],
                    sym("hz0"),
                    [
                        sym("and"),
                        [sym("and"), [sym("-"), sym("x0"), sym("ones")], [sym("xor"), sym("x0"), -1]],
                        -9187201950435737472
                    ]
                ],
                [
                    sym("$x14"),
                    [sym("!="), sym("hz0"), 0],
                    [sym("fix-word"), [sym("shl"), [sym("+"), sym("p1"), [sym("shr"), [sym("ctz"), sym("hz0")], 3]], 3]]
                ],
                [
                    sym("tailcall"),
                    "rt_w1d_find_byte_words",
                    sym("sp"),
                    [sym("+"), sym("p1"), 8],
                    sym("slen"),
                    sym("target")
                ]
            ]
        ]
    ]], [
        sym("routine"),
        "rt_b_bytes_find_byte",
        [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("byte_v"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("$x9"),
            [
                sym("ws"),
                [sym("val->i64"), sym("s")],
                sym("wstart"),
                [sym("val->i64"), sym("start")],
                sym("wb"),
                [sym("val->i64"), sym("byte_v")]
            ],
            [
                sym("$x16"),
                [
                    sym("or"),
                    [
                        sym("!="),
                        [sym("and"), [sym("or"), [sym("+"), sym("ws"), 6], [sym("or"), sym("wstart"), sym("wb")]], 7],
                        0
                    ],
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                ],
                "rt_w1d_bytes_find_byte_full",
                [sym("i64->val"), sym("ws")],
                [sym("i64->val"), sym("wstart")],
                [sym("i64->val"), sym("wb")]
            ],
            [
                sym("$x9"),
                [
                    sym("pos"),
                    [sym("sar"), sym("wstart"), 3],
                    sym("slen"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("pos"), sym("slen")],
                    [
                        sym("if"),
                        [sym("<"), sym("pos"), 0],
                        [
                            sym("tailcall"),
                            "rt_w1d_bytes_find_byte_full",
                            [sym("i64->val"), sym("ws")],
                            [sym("i64->val"), sym("wstart")],
                            [sym("i64->val"), sym("wb")]
                        ],
                        [sym("ret"), [sym("i64->val"), -8]]
                    ]
                ],
                [
                    sym("tailcall"),
                    "rt_w1d_find_byte_short",
                    [sym("i64->ptr"), [sym("+"), sym("ws"), 14]],
                    sym("pos"),
                    sym("slen"),
                    [sym("and"), [sym("sar"), sym("wb"), 3], 255]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_b_bytes_skip_ws",
        [[sym("s"), sym("val")], [sym("start"), sym("val")]],
        sym("val"),
        [
            sym("$x9"),
            [sym("ws"), [sym("val->i64"), sym("s")], sym("wstart"), [sym("val->i64"), sym("start")]],
            [
                sym("$x16"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), [sym("or"), [sym("+"), sym("ws"), 6], sym("wstart")], 7], 0],
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                ],
                "rt_w1d_bytes_skip_ws_full",
                [sym("i64->val"), sym("ws")],
                [sym("i64->val"), sym("wstart")]
            ],
            [
                sym("$x9"),
                [
                    sym("pos"),
                    [sym("sar"), sym("wstart"), 3],
                    sym("slen"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]
                ],
                [
                    sym("if"),
                    [sym("u>="), sym("pos"), sym("slen")],
                    [
                        sym("if"),
                        [sym("<"), sym("pos"), 0],
                        [
                            sym("tailcall"),
                            "rt_w1d_bytes_skip_ws_full",
                            [sym("i64->val"), sym("ws")],
                            [sym("i64->val"), sym("wstart")]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                    ]
                ],
                [
                    sym("$x9"),
                    [sym("b0"), [sym("$x5"), [sym("i64->ptr"), sym("ws")], [sym("+"), sym("pos"), 14]]],
                    [-68, sym("b0"), [sym("ret"), [sym("i64->val"), sym("wstart")]]]
                ],
                [
                    sym("$x9"),
                    [sym("pos1"), [sym("+"), sym("pos"), 1]],
                    [
                        sym("if"),
                        [sym(">="), sym("pos1"), sym("slen")],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                    ],
                    [
                        sym("$x9"),
                        [sym("b1"), [sym("$x5"), [sym("i64->ptr"), sym("ws")], [sym("+"), sym("pos"), 15]]],
                        [-68, sym("b1"), [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), 8]]]]
                    ],
                    [
                        sym("$x9"),
                        [sym("pos2"), [sym("+"), sym("pos"), 2]],
                        [
                            sym("if"),
                            [sym(">="), sym("pos2"), sym("slen")],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                        ],
                        [
                            sym("impl"),
                            [
                                sym("x86-64"),
                                [
                                    sym("let"),
                                    [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14]]]],
                                    [
                                        sym("if"),
                                        [sym("<="), [sym("+"), sym("pos2"), 16], sym("slen")],
                                        [
                                            sym("let*"),
                                            [
                                                [
                                                    sym("vsp"),
                                                    [sym("vec"), sym("i8"), 16],
                                                    [
                                                        sym("vload"),
                                                        [sym("vec"), sym("i8"), 16],
                                                        [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_ws"]]],
                                                        96
                                                    ]
                                                ],
                                                [
                                                    sym("m"),
                                                    sym("i64"),
                                                    [
                                                        sym("xor"),
                                                        [
                                                            sym("vmask"),
                                                            [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos2")], sym("vsp")]
                                                        ],
                                                        65535
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("$x12"),
                                                sym("m"),
                                                [
                                                    sym("$x8"),
                                                    [
                                                        sym("p0"),
                                                        [sym("+"), sym("pos2"), [sym("ctz"), sym("m")]],
                                                        sym("b"),
                                                        [sym("$x5"), sym("sp"), sym("p0")]
                                                    ],
                                                    [-69, sym("b"), sym("p0")],
                                                    [
                                                        sym("tailcall"),
                                                        "rt_w1d_skip_ws_rest",
                                                        [sym("+"), sym("ws"), 14],
                                                        [sym("+"), sym("p0"), 1],
                                                        sym("slen")
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("tailcall"),
                                                "rt_w1d_skip_ws_rest",
                                                [sym("+"), sym("ws"), 14],
                                                [sym("+"), sym("pos2"), 16],
                                                sym("slen")
                                            ]
                                        ]
                                    ],
                                    [sym("tailcall"), "rt_w1d_skip_ws_rest", [sym("+"), sym("ws"), 14], sym("pos2"), sym("slen")]
                                ]
                            ],
                            [
                                sym("portable"),
                                [sym("tailcall"), "rt_w1d_skip_ws_rest", [sym("+"), sym("ws"), 14], sym("pos2"), sym("slen")]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]]

# Compact Group E bytes, vector, and SIMD routines (part 7).
# local
def xa_air_rt_w1d_bgrp_7():
    return [
        [
            sym("routine"),
            "rt_w1d_skip_ws_rest",
            [[sym("$x7"), sym("sp_i"), sym("pos"), sym("slen")]],
            sym("val"),
            [
                sym("let"),
                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("sp_i")]]],
                [
                    sym("impl"),
                    [
                        sym("x86-64"),
                        [
                            sym("if"),
                            [sym("<="), [sym("+"), sym("pos"), 16], sym("slen")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("vsp"),
                                        [sym("vec"), sym("i8"), 16],
                                        [
                                            sym("vload"),
                                            [sym("vec"), sym("i8"), 16],
                                            [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_ws"]]],
                                            96
                                        ]
                                    ],
                                    [
                                        sym("m0"),
                                        sym("i64"),
                                        [
                                            sym("xor"),
                                            [
                                                sym("vmask"),
                                                [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")], sym("vsp")]
                                            ],
                                            65535
                                        ]
                                    ]
                                ],
                                [
                                    sym("$x12"),
                                    sym("m0"),
                                    [
                                        sym("$x8"),
                                        [
                                            sym("p0"),
                                            [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]],
                                            sym("b0"),
                                            [sym("$x5"), sym("sp"), sym("p0")]
                                        ],
                                        [-69, sym("b0"), sym("p0")],
                                        [sym("set!"), sym("pos"), [sym("+"), sym("p0"), 1]]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                                ],
                                [
                                    sym("if"),
                                    [sym("<="), [sym("+"), sym("pos"), 16], sym("slen")],
                                    [
                                        sym("$x9"),
                                        [sym("nonsp"), 0],
                                        [
                                            sym("while"),
                                            [sym("=="), 1, 1],
                                            [
                                                sym("$x9"),
                                                [
                                                    sym("m"),
                                                    [
                                                        sym("xor"),
                                                        [
                                                            sym("vmask"),
                                                            [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")], sym("vsp")]
                                                        ],
                                                        65535
                                                    ]
                                                ],
                                                [
                                                    sym("$x13"),
                                                    sym("m"),
                                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]],
                                                    [
                                                        sym("progn"),
                                                        [sym("$x23"), sym("pos"), [sym("ctz"), sym("m")]],
                                                        [
                                                            sym("let"),
                                                            [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                                                            [-69, sym("b"), sym("pos")],
                                                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]],
                                                            [sym("$x23"), sym("nonsp"), 1],
                                                            [
                                                                sym("$x16"),
                                                                [
                                                                    sym("and"),
                                                                    [sym(">="), sym("nonsp"), 2],
                                                                    [sym(">="), [sym("-"), sym("slen"), sym("pos")], 32],
                                                                    [sym("!="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0], 0]
                                                                ],
                                                                "rt_w1x_skip_ws_avx",
                                                                sym("sp"),
                                                                sym("pos"),
                                                                sym("slen")
                                                            ]
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [sym("if"), [sym(">"), [sym("+"), sym("pos"), 16], sym("slen")], [sym("break")]]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("pos"), sym("slen")],
                            [
                                sym("let"),
                                [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                                [-68, sym("b"), [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                    ],
                    [
                        sym("aarch64"),
                        [
                            sym("$x16"),
                            [sym(">="), [sym("-"), sym("slen"), sym("pos")], 16],
                            "rt_w1x_skip_ws_avx",
                            sym("sp"),
                            sym("pos"),
                            sym("slen")
                        ]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_ws"]]]],
                        [sym("$x2"), sym("lim8"), [sym("-"), sym("slen"), 7], sym("lim4"), [sym("-"), sym("slen"), 3]]
                    ],
                    [
                        sym("while"),
                        [
                            sym("and"),
                            [sym("<"), sym("pos"), sym("lim8")],
                            [sym("=="), [sym("load"), sym("i64"), sym("sp"), sym("pos")], 2314885530818453536]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8]]
                    ],
                    [24, sym("==")],
                    [
                        sym("while"),
                        [sym("<"), sym("pos"), sym("slen")],
                        [-65, sym("c"), sym("pos"), sym("==")],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_scan_atom",
            [[sym("s"), sym("val")], [sym("start"), sym("val")]],
            sym("val"),
            [
                sym("$x9"),
                [sym("ws"), [sym("val->i64"), sym("s")], sym("wstart"), [sym("val->i64"), sym("start")]],
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), [sym("or"), [sym("+"), sym("ws"), 6], sym("wstart")], 7], 0],
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                    ],
                    "rt_w1d_bytes_scan_atom_full",
                    [sym("i64->val"), sym("ws")],
                    [sym("i64->val"), sym("wstart")]
                ],
                [
                    sym("let"),
                    [
                        [sym("slen"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]],
                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14]]],
                        [sym("w"), sym("i64"), 0]
                    ],
                    [
                        sym("let"),
                        [[sym("pos"), sym("i64"), [sym("sar"), sym("wstart"), 3]]],
                        [
                            sym("if"),
                            [sym("u>="), sym("pos"), sym("slen")],
                            [
                                sym("if"),
                                [sym("<"), sym("wstart"), 0],
                                [
                                    sym("tailcall"),
                                    "rt_w1d_bytes_scan_atom_full",
                                    [sym("i64->val"), sym("ws")],
                                    [sym("i64->val"), sym("wstart")]
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                            ]
                        ],
                        [
                            sym("if"),
                            [sym(">"), [sym("+"), sym("pos"), 8], sym("slen")],
                            [
                                sym("let"),
                                [[sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]],
                                [
                                    sym("while"),
                                    [sym("<"), sym("pos"), sym("slen")],
                                    [
                                        sym("$x12"),
                                        [sym("$x5"), sym("lut"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]],
                                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                                    ],
                                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                            ]
                        ],
                        [sym("set!"), sym("w"), [sym("load"), sym("i64"), sym("sp"), sym("pos")]]
                    ],
                    [
                        sym("$x9"),
                        [sym("m"), [sym("or"), sym("w"), [sym("-"), sym("w"), 3255307777713450285]]],
                        [
                            sym("$x9"),
                            [sym("x1"), [sym("xor"), sym("w"), 4268070197446523707]],
                            [
                                sym("set!"),
                                sym("m"),
                                [
                                    sym("or"),
                                    sym("m"),
                                    [sym("and"), [sym("-"), sym("x1"), 72340172838076673], [sym("xor"), sym("x1"), -1]]
                                ]
                            ]
                        ],
                        [
                            sym("$x9"),
                            [sym("x2"), [sym("xor"), sym("w"), 6944656592455360608]],
                            [
                                sym("set!"),
                                sym("m"),
                                [
                                    sym("and"),
                                    [
                                        sym("or"),
                                        sym("m"),
                                        [sym("and"), [sym("-"), sym("x2"), 72340172838076673], [sym("xor"), sym("x2"), -1]]
                                    ],
                                    -9187201950435737472
                                ]
                            ]
                        ],
                        [
                            sym("$x16"),
                            [sym("=="), sym("m"), 0],
                            "rt_w1d_scan_atom_rest",
                            sym("sp"),
                            [sym("+"), [sym("sar"), sym("wstart"), 3], 8],
                            sym("slen")
                        ],
                        [
                            sym("$x8"),
                            [
                                sym("k8"),
                                [sym("and"), [sym("ctz"), sym("m")], 56],
                                sym("b"),
                                [sym("$x21"), sym("w"), sym("k8"), 255]
                            ],
                            [
                                sym("$x11"),
                                [
                                    sym("or"),
                                    [sym("u>="), sym("b"), 64],
                                    [sym("=="), [sym("$x21"), 576482214255011328, sym("b"), 1], 0]
                                ],
                                [sym("$x14"), [sym("=="), sym("b"), 96], [sym("i64->val"), [sym("+"), sym("wstart"), sym("k8")]]],
                                [sym("set!"), sym("m"), [sym("and"), sym("m"), [sym("-"), sym("m"), 1]]],
                                [
                                    sym("let"),
                                    [[sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]],
                                    [
                                        sym("while"),
                                        [sym("!="), sym("m"), 0],
                                        [
                                            sym("$x9"),
                                            [sym("k2"), [sym("and"), [sym("ctz"), sym("m")], 56]],
                                            [
                                                sym("$x12"),
                                                [sym("$x5"), sym("lut"), [sym("$x21"), sym("w"), sym("k2"), 255]],
                                                [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), sym("k2")]]]
                                            ],
                                            [sym("set!"), sym("m"), [sym("and"), sym("m"), [sym("-"), sym("m"), 1]]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("tailcall"),
                                    "rt_w1d_scan_atom_rest",
                                    sym("sp"),
                                    [sym("+"), [sym("sar"), sym("wstart"), 3], 8],
                                    sym("slen")
                                ]
                            ],
                            [sym("ret"), [sym("i64->val"), [sym("+"), sym("wstart"), sym("k8")]]]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Compact Group E bytes, vector, and SIMD routines (part 8).
# local
def xa_air_rt_w1d_bgrp_8():
    return [[sym("routine"), "rt_w1d_scan_atom_rest", [[sym("sp"), sym("ptr")], [sym("$x7"), sym("pos"), sym("slen")]], sym("val"), [
        sym("impl"),
        [
            sym("x86-64"),
            [
                sym("if"),
                [sym("<="), [sym("+"), sym("pos"), 16], sym("slen")],
                [
                    sym("let*"),
                    [
                        [sym("ak"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_atom_k"]]]],
                        [
                            sym("k211"),
                            [sym("vec"), sym("i8"), 16],
                            [sym("vload"), [sym("vec"), sym("i8"), 16], sym("ak"), 0]
                        ],
                        [
                            sym("k59"),
                            [sym("vec"), sym("i8"), 16],
                            [sym("vload"), [sym("vec"), sym("i8"), 16], sym("ak"), 32]
                        ],
                        [
                            sym("k96"),
                            [sym("vec"), sym("i8"), 16],
                            [sym("vload"), [sym("vec"), sym("i8"), 16], sym("ak"), 64]
                        ],
                        [
                            sym("v0"),
                            [sym("vec"), sym("i8"), 16],
                            [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                        ],
                        [
                            sym("m0"),
                            sym("i64"),
                            [
                                sym("vmask"),
                                [
                                    sym("vor"),
                                    [sym("vor"), [sym("vadd"), sym("v0"), sym("k211")], sym("v0")],
                                    [sym("vor"), [sym("veq"), sym("v0"), sym("k59")], [sym("veq"), sym("v0"), sym("k96")]]
                                ]
                            ]
                        ]
                    ],
                    [32, sym("m0"), sym("idx0")],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]],
                    [
                        sym("if"),
                        [sym("<="), [sym("+"), sym("pos"), 16], sym("slen")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("v1"),
                                    [sym("vec"), sym("i8"), 16],
                                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                ],
                                [
                                    sym("m1"),
                                    sym("i64"),
                                    [
                                        sym("vmask"),
                                        [
                                            sym("vor"),
                                            [sym("vor"), [sym("vadd"), sym("v1"), sym("k211")], sym("v1")],
                                            [sym("vor"), [sym("veq"), sym("v1"), sym("k59")], [sym("veq"), sym("v1"), sym("k96")]]
                                        ]
                                    ]
                                ]
                            ],
                            [32, sym("m1"), sym("idx1")],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                        ]
                    ],
                    [
                        sym("$x16"),
                        [
                            sym("and"),
                            [sym(">="), [sym("-"), sym("slen"), sym("pos")], 32],
                            [
                                sym("!="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                0
                            ]
                        ],
                        "rt_w1x_scan_atom_avx",
                        sym("sp"),
                        sym("pos"),
                        sym("slen")
                    ],
                    [
                        sym("while"),
                        [sym("<="), [sym("+"), sym("pos"), 16], sym("slen")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("v"),
                                    [sym("vec"), sym("i8"), 16],
                                    [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                ],
                                [
                                    sym("m"),
                                    sym("i64"),
                                    [
                                        sym("vmask"),
                                        [
                                            sym("vor"),
                                            [sym("vor"), [sym("vadd"), sym("v"), sym("k211")], sym("v")],
                                            [sym("vor"), [sym("veq"), sym("v"), sym("k59")], [sym("veq"), sym("v"), sym("k96")]]
                                        ]
                                    ]
                                ]
                            ],
                            [
                                sym("$x12"),
                                sym("m"),
                                [
                                    sym("let"),
                                    [[sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]],
                                    [
                                        sym("while"),
                                        [sym("!="), sym("m"), 0],
                                        [
                                            sym("$x9"),
                                            [sym("idx"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]]],
                                            [
                                                sym("if"),
                                                [
                                                    sym("!="),
                                                    [
                                                        sym("zext"),
                                                        sym("i64"),
                                                        [
                                                            sym("load"),
                                                            sym("i8"),
                                                            sym("lut"),
                                                            [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("idx")]]
                                                        ]
                                                    ],
                                                    0
                                                ],
                                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx"), 3]]]
                                            ],
                                            [sym("set!"), sym("m"), [sym("and"), sym("m"), [sym("-"), sym("m"), 1]]]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("aarch64"),
            [
                sym("$x16"),
                [sym("<="), [sym("+"), sym("pos"), 16], sym("slen")],
                "rt_w1x_scan_atom_avx",
                sym("sp"),
                sym("pos"),
                sym("slen")
            ]
        ],
        [
            sym("portable"),
            [
                sym("let"),
                [
                    [sym("c01"), sym("i64"), 72340172838076673],
                    [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]
                ],
                [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("pos"), 8], sym("slen")],
                    [
                        sym("$x8"),
                        [
                            sym("w"),
                            [sym("load"), sym("i64"), sym("sp"), sym("pos")],
                            sym("m"),
                            [sym("or"), sym("w"), [sym("-"), sym("w"), 3255307777713450285]],
                            sym("x"),
                            [sym("xor"), sym("w"), 4268070197446523707]
                        ],
                        [
                            sym("$x10"),
                            sym("m"),
                            [sym("or"), sym("m"), [sym("and"), [sym("-"), sym("x"), sym("c01")], [sym("xor"), sym("x"), -1]]],
                            sym("x"),
                            [sym("xor"), sym("w"), 6944656592455360608],
                            sym("m"),
                            [
                                sym("and"),
                                [sym("or"), sym("m"), [sym("and"), [sym("-"), sym("x"), sym("c01")], [sym("xor"), sym("x"), -1]]],
                                -9187201950435737472
                            ]
                        ],
                        [
                            sym("$x13"),
                            sym("m"),
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8]],
                            [
                                sym("$x9"),
                                [sym("idx"), [sym("+"), sym("pos"), [sym("shr"), [sym("ctz"), sym("m")], 3]]],
                                [
                                    sym("if"),
                                    [
                                        sym("!="),
                                        [
                                            sym("zext"),
                                            sym("i64"),
                                            [
                                                sym("load"),
                                                sym("i8"),
                                                sym("lut"),
                                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("idx")]]
                                            ]
                                        ],
                                        0
                                    ],
                                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx"), 3]]]
                                ],
                                [sym("set!"), sym("pos"), [sym("+"), sym("idx"), 1]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ], [
        sym("let"),
        [[sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]],
        [
            sym("while"),
            [sym("<"), sym("pos"), sym("slen")],
            [
                sym("$x12"),
                [sym("$x5"), sym("lut"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
            ],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
    ]]]

# Compact Group E bytes, vector, and SIMD routines (part 9).
# local
def xa_air_rt_w1d_bgrp_9():
    return [[sym("routine"), "rt_w1d_json_special", [[sym("$x7"), sym("sp_i"), sym("pos"), sym("lim")]], sym("val"), [
        sym("let"),
        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), sym("sp_i")]]],
        [
            sym("impl"),
            [
                sym("x86-64"),
                [
                    sym("$x16"),
                    [
                        sym("and"),
                        [sym(">="), [sym("-"), sym("lim"), sym("pos")], 64],
                        [
                            sym("!="),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                            0
                        ]
                    ],
                    "rt_w1x_json_special_avx",
                    sym("sp"),
                    sym("pos"),
                    sym("lim")
                ],
                [
                    sym("if"),
                    [sym("<="), [sym("+"), sym("pos"), 16], sym("lim")],
                    [
                        sym("let"),
                        [
                            [sym("v32"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], 32]],
                            [sym("qv"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], 34]],
                            [sym("sv"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], 92]]
                        ],
                        [
                            sym("while"),
                            [sym("<="), [sym("+"), sym("pos"), 16], sym("lim")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("w"),
                                        [sym("vec"), sym("i8"), 16],
                                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                    ],
                                    [sym("hit"), sym("i64"), [sym("vmask"), [31, sym("w")]]]
                                ],
                                [
                                    sym("$x14"),
                                    [sym("!="), sym("hit"), 0],
                                    [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("hit")]], 3]]
                                ]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                        ]
                    ]
                ]
            ],
            [
                sym("aarch64"),
                [
                    sym("if"),
                    [sym("<="), [sym("+"), sym("pos"), 16], sym("lim")],
                    [
                        sym("let"),
                        [
                            [sym("v32"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], 32]],
                            [sym("qv"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], 34]],
                            [sym("sv"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], 92]]
                        ],
                        [
                            sym("while"),
                            [sym("<="), [sym("+"), sym("pos"), 32], sym("lim")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("w0"),
                                        [sym("vec"), sym("i8"), 16],
                                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                    ],
                                    [
                                        sym("w1"),
                                        [sym("vec"), sym("i8"), 16],
                                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), [sym("+"), sym("pos"), 16]]
                                    ],
                                    [sym("e0"), [sym("vec"), sym("i8"), 16], [31, sym("w0")]],
                                    [sym("e1"), [sym("vec"), sym("i8"), 16], [31, sym("w1")]]
                                ],
                                [
                                    sym("if"),
                                    [sym("<"), [sym("vred"), sym("min"), [sym("vor"), sym("e0"), sym("e1")]], 0],
                                    [
                                        sym("let"),
                                        [[sym("m0"), sym("i64"), [sym("vmask"), sym("e0")]]],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("m0"), 0],
                                            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m0")]], 3]]]
                                        ],
                                        [
                                            sym("ret"),
                                            [
                                                sym("fix-word"),
                                                [sym("shl"), [sym("+"), [sym("+"), sym("pos"), 16], [sym("ctz"), [sym("vmask"), sym("e1")]]], 3]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32]]
                        ],
                        [
                            sym("if"),
                            [sym("<="), [sym("+"), sym("pos"), 16], sym("lim")],
                            [
                                sym("let*"),
                                [
                                    [
                                        sym("w"),
                                        [sym("vec"), sym("i8"), 16],
                                        [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("pos")]
                                    ],
                                    [sym("acc"), [sym("vec"), sym("i8"), 16], [31, sym("w")]]
                                ],
                                [
                                    sym("$x14"),
                                    [sym("<"), [sym("vred"), sym("min"), sym("acc")], 0],
                                    [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), [sym("vmask"), sym("acc")]]], 3]]
                                ],
                                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16]]
                            ]
                        ]
                    ]
                ]
            ],
            [
                sym("portable"),
                [
                    sym("while"),
                    [sym("<="), [sym("+"), sym("pos"), 8], sym("lim")],
                    [
                        sym("$x8"),
                        [
                            sym("w"),
                            [sym("load"), sym("i64"), sym("sp"), sym("pos")],
                            sym("q"),
                            [sym("xor"), sym("w"), 2459565876494606882],
                            sym("b"),
                            [sym("xor"), sym("w"), 6655295901103053916],
                            sym("low"),
                            [sym("or"), sym("w"), [sym("-"), sym("w"), 2314885530818453536]],
                            sym("m"),
                            [
                                sym("or"),
                                sym("low"),
                                [
                                    sym("or"),
                                    [sym("and"), [sym("-"), sym("q"), 72340172838076673], [sym("xor"), sym("q"), -1]],
                                    [sym("and"), [sym("-"), sym("b"), 72340172838076673], [sym("xor"), sym("b"), -1]]
                                ]
                            ],
                            sym("hit"),
                            [sym("and"), sym("m"), -9187201950435737472]
                        ],
                        [
                            sym("$x14"),
                            [sym("!="), sym("hit"), 0],
                            [
                                sym("fix-word"),
                                [sym("shl"), [sym("+"), sym("pos"), [sym("shr"), [sym("ctz"), sym("hit")], 3]], 3]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8]]
                ]
            ]
        ],
        [
            sym("while"),
            [sym("<"), sym("pos"), sym("lim")],
            [
                sym("let"),
                [[sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("<"), sym("b"), 32],
                        [sym(">="), sym("b"), 128],
                        [sym("=="), sym("b"), 34],
                        [sym("=="), sym("b"), 92]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                ]
            ],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
        ],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("lim"), 3]]]
    ]], [
        sym("routine"),
        "rt_w1x_json_special_avx",
        [[sym("sp"), sym("ptr")], [sym("$x7"), sym("lo"), sym("hi")]],
        sym("val"),
        [
            sym("impl"),
            [
                sym("x86-64"),
                [
                    sym("let*"),
                    [
                        [
                            sym("$x2"),
                            sym("z"),
                            [sym("and"), sym("lo"), 0],
                            sym("c32"),
                            [sym("or"), 32, sym("z")],
                            sym("c34"),
                            [sym("or"), 34, sym("z")],
                            sym("c92"),
                            [sym("or"), 92, sym("z")]
                        ],
                        [sym("v32"), [sym("vec"), sym("i8"), 32], [sym("vbcast"), [sym("vec"), sym("i8"), 32], sym("c32")]],
                        [sym("qv"), [sym("vec"), sym("i8"), 32], [sym("vbcast"), [sym("vec"), sym("i8"), 32], sym("c34")]],
                        [sym("sv"), [sym("vec"), sym("i8"), 32], [sym("vbcast"), [sym("vec"), sym("i8"), 32], sym("c92")]]
                    ],
                    [
                        sym("while"),
                        [sym("<="), [sym("+"), sym("lo"), 64], sym("hi")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("w0"),
                                    [sym("vec"), sym("i8"), 32],
                                    [sym("vload"), [sym("vec"), sym("i8"), 32], sym("sp"), sym("lo")]
                                ],
                                [sym("m0"), sym("i64"), [sym("vmask"), [31, sym("w0")]]],
                                [
                                    sym("w1"),
                                    [sym("vec"), sym("i8"), 32],
                                    [sym("vload"), [sym("vec"), sym("i8"), 32], sym("sp"), [sym("+"), sym("lo"), 32]]
                                ],
                                [
                                    sym("$x2"),
                                    sym("m1"),
                                    [sym("vmask"), [31, sym("w1")]],
                                    sym("m"),
                                    [sym("$x20"), sym("m0"), sym("m1"), 32]
                                ]
                            ],
                            [
                                sym("$x11"),
                                [sym("!="), sym("m"), 0],
                                [sym("vzeroupper")],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("lo"), [sym("ctz"), sym("m")]], 3]]]
                            ]
                        ],
                        [sym("$x23"), sym("lo"), 64]
                    ],
                    [
                        sym("if"),
                        [sym("<="), [sym("+"), sym("lo"), 32], sym("hi")],
                        [
                            sym("let*"),
                            [
                                [
                                    sym("w"),
                                    [sym("vec"), sym("i8"), 32],
                                    [sym("vload"), [sym("vec"), sym("i8"), 32], sym("sp"), sym("lo")]
                                ],
                                [sym("m"), sym("i64"), [sym("vmask"), [31, sym("w")]]]
                            ],
                            [
                                sym("$x11"),
                                [sym("!="), sym("m"), 0],
                                [sym("vzeroupper")],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("lo"), [sym("ctz"), sym("m")]], 3]]]
                            ],
                            [sym("$x23"), sym("lo"), 32]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("<"), sym("lo"), sym("hi")],
                        [
                            sym("let*"),
                            [
                                [sym("last"), sym("i64"), [sym("-"), sym("hi"), 32]],
                                [
                                    sym("w"),
                                    [sym("vec"), sym("i8"), 32],
                                    [sym("vload"), [sym("vec"), sym("i8"), 32], sym("sp"), sym("last")]
                                ],
                                [
                                    sym("m"),
                                    sym("i64"),
                                    [sym("shr"), [sym("vmask"), [31, sym("w")]], [sym("-"), sym("lo"), sym("last")]]
                                ]
                            ],
                            [
                                sym("$x11"),
                                [sym("!="), sym("m"), 0],
                                [sym("vzeroupper")],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("lo"), [sym("ctz"), sym("m")]], 3]]]
                            ]
                        ]
                    ],
                    [sym("vzeroupper")],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3]]]
                ]
            ],
            [
                sym("portable"),
                [sym("tailcall"), "rt_w1d_json_special", [sym("ptr->i64"), sym("sp")], sym("lo"), sym("hi")]
            ]
        ]
    ]]

# Compact Group E bytes, vector, and SIMD routines (part 10).
# local
def xa_air_rt_w1d_bgrp_10():
    return [[
        sym("routine"),
        "rt_b_bytes_find_json_special",
        9,
        1,
        [
            [
                sym("let"),
                [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 14]]]],
                [
                    sym("impl"),
                    [
                        sym("x86-64"),
                        [
                            sym("$x16"),
                            [
                                sym("and"),
                                [sym(">="), [sym("-"), sym("hi"), sym("lo")], 64],
                                [
                                    sym("!="),
                                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                    0
                                ]
                            ],
                            "rt_w1x_json_special_avx",
                            sym("sp"),
                            sym("lo"),
                            sym("hi")
                        ],
                        [
                            sym("if"),
                            [sym(">="), sym("n"), 16],
                            [
                                sym("let"),
                                [
                                    [sym("v32"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], 32]],
                                    [sym("qv"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], 34]],
                                    [sym("sv"), [sym("vec"), sym("i8"), 16], [sym("vbcast"), [sym("vec"), sym("i8"), 16], 92]]
                                ],
                                [
                                    sym("while"),
                                    [sym("<="), [sym("+"), sym("lo"), 32], sym("hi")],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("w0"),
                                                [sym("vec"), sym("i8"), 16],
                                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("lo")]
                                            ],
                                            [sym("m0"), sym("i64"), [sym("vmask"), [31, sym("w0")]]],
                                            [
                                                sym("w1"),
                                                [sym("vec"), sym("i8"), 16],
                                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), [sym("+"), sym("lo"), 16]]
                                            ],
                                            [
                                                sym("$x2"),
                                                sym("m1"),
                                                [sym("vmask"), [31, sym("w1")]],
                                                sym("hit"),
                                                [sym("or"), sym("m0"), [sym("shl"), sym("m1"), 16]]
                                            ]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("hit"), 0],
                                            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("lo"), [sym("ctz"), sym("hit")]], 3]]]
                                        ]
                                    ],
                                    [sym("$x23"), sym("lo"), 32]
                                ],
                                [
                                    sym("if"),
                                    [sym("<="), [sym("+"), sym("lo"), 16], sym("hi")],
                                    [
                                        sym("let*"),
                                        [
                                            [
                                                sym("w"),
                                                [sym("vec"), sym("i8"), 16],
                                                [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("lo")]
                                            ],
                                            [sym("hit"), sym("i64"), [sym("vmask"), [31, sym("w")]]]
                                        ],
                                        [
                                            sym("if"),
                                            [sym("!="), sym("hit"), 0],
                                            [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("lo"), [sym("ctz"), sym("hit")]], 3]]]
                                        ],
                                        [sym("set!"), sym("lo"), [sym("+"), sym("lo"), 16]]
                                    ]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("lo"), sym("hi")],
                                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3]]]
                                ],
                                [
                                    sym("let*"),
                                    [
                                        [
                                            sym("base"),
                                            sym("i64"),
                                            [
                                                sym("select"),
                                                [sym("<="), [sym("+"), sym("lo"), 16], sym("n")],
                                                sym("lo"),
                                                [sym("-"), sym("n"), 16]
                                            ]
                                        ],
                                        [
                                            sym("w"),
                                            [sym("vec"), sym("i8"), 16],
                                            [sym("vload"), [sym("vec"), sym("i8"), 16], sym("sp"), sym("base")]
                                        ],
                                        [
                                            sym("hit"),
                                            sym("i64"),
                                            [sym("shr"), [sym("vmask"), [31, sym("w")]], [sym("-"), sym("lo"), sym("base")]]
                                        ]
                                    ],
                                    [
                                        sym("$x12"),
                                        sym("hit"),
                                        [
                                            sym("$x9"),
                                            [sym("idx"), [sym("+"), sym("lo"), [sym("ctz"), sym("hit")]]],
                                            [
                                                sym("ret"),
                                                [
                                                    sym("fix-word"),
                                                    [sym("shl"), [sym("select"), [sym("<"), sym("idx"), sym("hi")], sym("idx"), sym("hi")], 3]
                                                ]
                                            ]
                                        ]
                                    ],
                                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3]]]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("portable"),
                        [
                            sym("if"),
                            [sym(">="), [sym("-"), sym("hi"), sym("lo")], 16],
                            [sym("tailcall"), "rt_w1d_json_special", [sym("+"), sym("ws"), 14], sym("lo"), sym("hi")]
                        ]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("lo"), sym("hi")],
                    [
                        sym("let"),
                        [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("lo")]]]],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("<"), sym("c"), 32],
                                [sym(">="), sym("c"), 128],
                                [sym("=="), sym("c"), 34],
                                [sym("=="), sym("c"), 92]
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("lo"), 3]]]
                        ]
                    ],
                    [sym("set!"), sym("lo"), [sym("+"), sym("lo"), 1]]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3]]]
            ]
        ]
    ], [
        sym("routine"),
        "rt_b_bytes_skip_json_ws",
        9,
        2,
        [
            [91, sym("b0"), 14, sym("lo")],
            [
                sym("$x9"),
                [sym("p1"), [sym("+"), sym("lo"), 1]],
                [
                    sym("if"),
                    [sym("=="), sym("p1"), sym("hi")],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3]]]
                ],
                [91, sym("b1"), 15, sym("p1")],
                [
                    sym("$x9"),
                    [sym("p2"), [sym("+"), sym("lo"), 2]],
                    [
                        sym("if"),
                        [sym("=="), sym("p2"), sym("hi")],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("hi"), 3]]]
                    ],
                    [sym("tailcall"), "rt_w1d_skip_ws_rest", [sym("+"), sym("ws"), 14], sym("p2"), sym("hi")]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1d_strbuf_alloc",
        [[sym("cap"), sym("i64")], [sym("n"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard")],
        [
            sym("$x16"),
            [sym("!="), [sym("tc-load"), sym("arena-depth")], 0],
            "rt_w1d_strbuf_alloc_arena",
            sym("cap"),
            sym("n")
        ],
        [
            sym("$x8"),
            [
                sym("size"),
                [sym("and"), [sym("+"), sym("cap"), 32], -8],
                sym("cur"),
                [sym("hp-get")],
                sym("nxt"),
                [sym("+"), sym("cur"), sym("size")]
            ],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("u<"), sym("size"), 262144],
                    [sym("u>="), sym("nxt"), sym("cur")],
                    [sym("u<="), sym("nxt"), [sym("hl-get")]]
                ],
                [
                    sym("let"),
                    [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                    [sym("hp-set"), sym("nxt")],
                    [
                        sym("$x3"),
                        sym("pp"),
                        0,
                        [sym("or"), [sym("shl"), sym("size"), 8], 208],
                        8,
                        sym("n"),
                        16,
                        sym("cap")
                    ],
                    [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5]]]
                ]
            ],
            [sym("tailcall"), "rt_w1d_strbuf_alloc_slow", sym("cap"), sym("n"), sym("size")]
        ]
    ], [
        sym("routine"),
        "rt_b_strbufp",
        [[sym("sb"), sym("val")]],
        sym("val"),
        [
            sym("let"),
            [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
            [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 5], [sym("ret"), [None]]],
            [
                sym("ret"),
                [
                    sym("if"),
                    [sym("=="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 208],
                    [sym("true")],
                    [None]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1d_strbuf_err",
        [[sym("sb"), sym("val")]],
        sym("->"),
        [sym("val")],
        [sym("attrs"), sym("noguard"), sym("noreturn")],
        [
            sym("tailcall"),
            "rt_w1d_err_expects_val",
            [sym("data"), "rt_d_ef_strbuf"],
            [sym("val->i64"), sym("sb")]
        ]
    ], [
        sym("routine"),
        "rt_b_strbuf_new",
        [[sym("cap"), sym("val")]],
        sym("val"),
        [
            sym("$x8"),
            [sym("w"), [sym("val->i64"), sym("cap")], sym("n"), [sym("sar"), sym("w"), 3]],
            [
                sym("if"),
                [sym("or"), [sym("!="), [sym("and"), sym("w"), 7], 0], [sym("u>"), sym("n"), 268435456]],
                [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [
                sym("$x9"),
                [sym("size"), [sym("if"), [sym("<"), sym("n"), 32], 32, sym("n")]],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("size"), 6]]]
                ],
                [sym("tailcall"), "rt_w1d_strbuf_alloc", sym("size"), 0]
            ]
        ]
    ], [
        sym("routine"),
        "rt_b_strbuf_len",
        17,
        [
            [
                sym("$x16"),
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 208],
                "rt_w1d_strbuf_err",
                sym("sb")
            ],
            [
                sym("ret"),
                [sym("fix-word"), [sym("shl"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3], 3]]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1d_strbuf_writable",
        [[sym("sb"), sym("val")]],
        sym("i64"),
        [
            sym("$x8"),
            [
                sym("obj"),
                [sym("-"), [sym("val->i64"), sym("sb")], 5],
                sym("ns"),
                [sym("tc-load"), sym("nursery-start")],
                sym("ne"),
                [sym("tc-load"), sym("nursery-end")],
                sym("ab"),
                [sym("tc-load"), sym("arena-base")]
            ],
            [
                sym("if"),
                [
                    sym("and"),
                    [sym("u>="), sym("obj"), sym("ns")],
                    [sym("u>="), sym("obj"), sym("ab")],
                    [sym("u<"), sym("obj"), sym("ne")]
                ],
                [sym("ret"), 1]
            ],
            [
                sym("let"),
                [[sym("mode"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("and"), [sym("!="), sym("mode"), 0], [sym("!="), sym("mode"), 3]],
                        [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-start")]],
                        [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-bump")]]
                    ],
                    [sym("ret"), 0]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym("=="), sym("ab"), 0], [sym("=="), [sym("tc-load"), sym("arena-depth")], 0]],
                    [sym("ret"), 1]
                ],
                [
                    sym("let*"),
                    [
                        [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("obj")]],
                        [
                            sym("$x2"),
                            sym("totb"),
                            [sym("shr"), [sym("load"), sym("i64"), sym("p"), 0], 8],
                            sym("cap"),
                            [sym("load"), sym("i64"), sym("p"), 16],
                            sym("ep"),
                            [sym("tc-load"), sym("arena-epoch")]
                        ]
                    ],
                    [
                        sym("ret"),
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), sym("ep"), 0],
                                [sym("u>="), sym("totb"), [sym("+"), sym("cap"), 33]],
                                [sym("=="), [sym("$x6"), [sym("+"), sym("obj"), [sym("-"), sym("totb"), 8]], 0], sym("ep")]
                            ],
                            1,
                            0
                        ]
                    ]
                ]
            ]
        ]
    ], [
        sym("routine"),
        "rt_w1d_strbuf_room",
        [[sym("sb"), sym("val")], [sym("extra"), sym("i64")]],
        sym("i64"),
        [
            sym("let*"),
            [
                [sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]],
                [sym("p"), sym("ptr"), [sym("i64->ptr"), sym("w")]]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), sym("w"), 7], 5],
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                ],
                [sym("ret"), -1]
            ],
            [
                sym("if"),
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                [sym("ret"), -1]
            ],
            [
                sym("let"),
                [[sym("n"), sym("i64"), [sym("load"), sym("i64"), sym("p"), 3]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("u>"), [sym("+"), sym("n"), sym("extra")], [sym("load"), sym("i64"), sym("p"), 11]],
                        [sym("=="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                    ],
                    [sym("ret"), -1]
                ],
                [sym("ret"), sym("n")]
            ]
        ]
    ]]

# Compact Group E bytes, vector, and SIMD routines (part 11).
# local
def xa_air_rt_w1d_bgrp_11():
    return [
        [
            sym("routine"),
            "rt_w1d_strbuf_reserve",
            [[sym("sb"), sym("val")], [sym("extra"), sym("i64")], [sym("unique"), sym("i64")]],
            sym("->"),
            [sym("val"), sym("i64")],
            [sym("attrs"), sym("noguard")],
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("sb")]]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("w"), 7], 5],
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 208]
                    ],
                    [sym("progn"), [sym("call"), "rt_w1d_strbuf_err", sym("sb")], [sym("ret"), [None], 0]]
                ]
            ],
            [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("sb")]]],
                    [
                        sym("$x2"),
                        sym("n"),
                        [sym("load"), sym("i64"), sym("p"), 3],
                        sym("cap"),
                        [sym("load"), sym("i64"), sym("p"), 11],
                        sym("need"),
                        [sym("+"), sym("n"), sym("extra")]
                    ]
                ],
                [
                    sym("if"),
                    [sym("u>"), sym("need"), 268435456],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None], 0]]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("extra"), 6]]]
                ],
                [sym("if"), [sym("=="), sym("extra"), 0], [sym("ret"), sym("sb"), sym("n")]],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("!="), sym("unique"), 0],
                        [sym("<="), sym("need"), sym("cap")],
                        [sym("!="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                    ],
                    [sym("ret"), sym("sb"), sym("n")]
                ],
                [
                    sym("let"),
                    [[sym("next"), sym("i64"), sym("cap")]],
                    [
                        sym("while"),
                        [sym("<"), sym("next"), sym("need")],
                        [
                            sym("set!"),
                            sym("next"),
                            [sym("if"), [sym(">"), sym("next"), 134217728], 268435456, [sym("shl"), sym("next"), 1]]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("shr"), [sym("+"), sym("next"), sym("n")], 6]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("out"), sym("val"), [sym("call"), "rt_w1d_strbuf_alloc", sym("next"), sym("n")]]],
                        [
                            sym("if"),
                            [sym(">"), sym("n"), 0],
                            [
                                sym("$x9"),
                                [
                                    sym("d"),
                                    [sym("+"), [sym("val->i64"), sym("out")], 19],
                                    sym("s"),
                                    [sym("+"), [sym("val->i64"), sym("sb")], 19]
                                ],
                                [
                                    sym("if"),
                                    [sym("u<="), sym("n"), 64],
                                    [
                                        sym("set!"),
                                        sym("out"),
                                        [sym("call"), "rt_w1f_u8_copy_short", sym("out"), sym("d"), sym("s"), sym("n")]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("u<="), sym("n"), 2048],
                                        [
                                            sym("set!"),
                                            sym("out"),
                                            [sym("call"), "rt_w1f_u8_copy_avx_ret", sym("out"), sym("d"), sym("s"), sym("n")]
                                        ],
                                        [sym("memcpy"), [sym("i64->ptr"), sym("d")], [sym("i64->ptr"), sym("s")], sym("n")]
                                    ]
                                ]
                            ]
                        ],
                        [sym("ret"), sym("out"), sym("n")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_push_byte",
            [[sym("sb"), sym("val")], [sym("b"), sym("val")], [sym("unique"), sym("i64")]],
            sym("val"),
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("b")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 0], [sym("tailcall"), "rt_w1d_err_not_num_val"]],
                [
                    sym("let-mv"),
                    [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
                    [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), 1, sym("unique")],
                    [
                        sym("let"),
                        [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]]],
                        [sym("$x4"), sym("p"), [sym("+"), sym("n"), 19], [sym("sar"), sym("w"), 3]],
                        [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), 1]],
                        [sym("ret"), sym("out")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_byte",
            5,
            sym("b"),
            [sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 0]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_byte",
            5,
            sym("b"),
            [
                sym("let"),
                [[sym("wb"), sym("i64"), [sym("val->i64"), sym("b")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("wb"), 7], 0], [sym("tailcall"), "rt_w1d_err_not_num_val"]],
                [
                    sym("$x8"),
                    [sym("ws"), [sym("val->i64"), sym("sb")], sym("mode"), [sym("tc-load"), sym("sandbox")]],
                    [
                        sym("$x16"),
                        [sym("or"), [sym("!="), [sym("and"), sym("ws"), 7], 5], [sym("=="), sym("mode"), 2]],
                        "rt_w1d_strbuf_push_byte",
                        sym("sb"),
                        sym("b"),
                        1
                    ],
                    [
                        sym("let"),
                        [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("ws")]]],
                        [
                            sym("$x16"),
                            [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                            "rt_w1d_strbuf_push_byte",
                            sym("sb"),
                            sym("b"),
                            1
                        ],
                        [
                            sym("$x9"),
                            [
                                sym("n"),
                                [sym("load"), sym("i64"), sym("p"), 3],
                                sym("cap"),
                                [sym("load"), sym("i64"), sym("p"), 11]
                            ],
                            [sym("$x16"), [sym("u>="), sym("n"), sym("cap")], "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 1],
                            [
                                sym("$x8"),
                                [
                                    sym("obj"),
                                    [sym("-"), sym("ws"), 5],
                                    sym("ns"),
                                    [sym("tc-load"), sym("nursery-start")],
                                    sym("ne"),
                                    [sym("tc-load"), sym("nursery-end")],
                                    sym("ab"),
                                    [sym("tc-load"), sym("arena-base")]
                                ],
                                [
                                    sym("$x11"),
                                    [
                                        sym("or"),
                                        [
                                            sym("and"),
                                            [sym("u>="), sym("obj"), sym("ns")],
                                            [sym("u>="), sym("obj"), sym("ab")],
                                            [sym("u<"), sym("obj"), sym("ne")]
                                        ],
                                        [27, sym("ab"), sym("mode")]
                                    ],
                                    [sym("$x4"), sym("p"), [sym("+"), sym("n"), 19], [sym("sar"), sym("wb"), 3]],
                                    [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), 1]],
                                    [sym("ret"), sym("sb")]
                                ]
                            ],
                            [sym("tailcall"), "rt_w1d_strbuf_push_byte", sym("sb"), sym("b"), 1]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_copy_commit",
            [[sym("out"), sym("val")], [sym("s"), sym("val")], [sym("$x7"), sym("lo"), sym("count"), sym("n")]],
            sym("val"),
            [sym("$x13"), sym("count"), [sym("ret"), sym("out")]],
            [
                sym("$x16"),
                [sym(">"), sym("count"), 32],
                "rt_w1d_strbuf_copy_long",
                sym("out"),
                [sym("+"), [sym("+"), [sym("val->i64"), sym("s")], 14], sym("lo")],
                [sym("+"), [sym("val->i64"), sym("out")], [sym("+"), sym("n"), 19]],
                sym("count"),
                [sym("+"), sym("n"), sym("count")]
            ],
            [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]],
                    [
                        sym("src"),
                        sym("ptr"),
                        [sym("i64->ptr"), [sym("+"), [sym("+"), [sym("val->i64"), sym("s")], 14], sym("lo")]]
                    ],
                    [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19]]]
                ],
                [20, sym("count")],
                [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                [sym("ret"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_copy_span",
            [
                [sym("sb"), sym("val")],
                [sym("s"), sym("val")],
                [sym("$x7"), sym("lo"), sym("count"), sym("unique")]
            ],
            sym("val"),
            [
                sym("$x12"),
                sym("unique"),
                [
                    sym("$x9"),
                    [sym("n"), [sym("call"), "rt_w1d_strbuf_room", sym("sb"), sym("count")]],
                    [
                        sym("$x16"),
                        [sym(">="), sym("n"), 0],
                        "rt_w1d_strbuf_copy_commit",
                        sym("sb"),
                        sym("s"),
                        sym("lo"),
                        sym("count"),
                        sym("n")
                    ]
                ]
            ],
            [
                sym("let-mv"),
                [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
                [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                [
                    sym("tailcall"),
                    "rt_w1d_strbuf_copy_commit",
                    sym("out"),
                    sym("s"),
                    sym("lo"),
                    sym("count"),
                    sym("n")
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_push_str",
            [[sym("sb"), sym("val")], [sym("s"), sym("val")], [sym("unique"), sym("i64")]],
            sym("val"),
            [
                sym("let"),
                [[sym("w"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [
                    sym("tailcall"),
                    "rt_w1d_strbuf_copy_span",
                    sym("sb"),
                    sym("s"),
                    0,
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 6],
                    sym("unique")
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_str",
            5,
            sym("s"),
            [sym("tailcall"), "rt_w1d_strbuf_push_str", sym("sb"), sym("s"), 0]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_str",
            5,
            sym("s"),
            [
                sym("let"),
                [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [
                    sym("$x8"),
                    [
                        sym("count"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6],
                        sym("wb"),
                        [sym("val->i64"), sym("sb")]
                    ],
                    [
                        sym("$x16"),
                        [
                            sym("or"),
                            [sym("!="), [sym("and"), sym("wb"), 7], 5],
                            [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                        ],
                        "rt_w1d_strbuf_copy_span",
                        sym("sb"),
                        sym("s"),
                        0,
                        sym("count"),
                        1
                    ],
                    [22, 0, [sym("+"), sym("ws"), 14]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_push_slice",
            [
                [sym("sb"), sym("val")],
                [sym("s"), sym("val")],
                [sym("start"), sym("val")],
                [sym("end"), sym("val")],
                [sym("unique"), sym("i64")]
            ],
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("w"),
                    [sym("val->i64"), sym("s")],
                    sym("a"),
                    [sym("val->i64"), sym("start")],
                    sym("b"),
                    [sym("val->i64"), sym("end")]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("w"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("a"), sym("b")], 7], 0],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("$x9"),
                    [sym("lo"), [sym("sar"), sym("a"), 3], sym("hi"), [sym("sar"), sym("b"), 3]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>"), sym("lo"), sym("hi")],
                            [sym("u>"), sym("hi"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 6]]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1d_strbuf_copy_span",
                        sym("sb"),
                        sym("s"),
                        sym("lo"),
                        [sym("-"), sym("hi"), sym("lo")],
                        sym("unique")
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_slice",
            [
                [sym("sb"), sym("val")],
                [sym("s"), sym("val")],
                [sym("start"), sym("val")],
                [sym("end"), sym("val")]
            ],
            sym("val"),
            [sym("tailcall"), "rt_w1d_strbuf_push_slice", sym("sb"), sym("s"), sym("start"), sym("end"), 0]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_slice",
            [
                [sym("sb"), sym("val")],
                [sym("s"), sym("val")],
                [sym("start"), sym("val")],
                [sym("end"), sym("val")]
            ],
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("ws"),
                    [sym("val->i64"), sym("s")],
                    sym("a"),
                    [sym("val->i64"), sym("start")],
                    sym("b"),
                    [sym("val->i64"), sym("end")]
                ],
                [sym("if"), [sym("!="), [sym("and"), sym("ws"), 7], 2], [sym("tailcall"), "rt_w1d_err_not_str_val"]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), [sym("or"), sym("a"), sym("b")], 7], 0],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("$x9"),
                    [sym("lo"), [sym("sar"), sym("a"), 3], sym("hi"), [sym("sar"), sym("b"), 3]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>"), sym("lo"), sym("hi")],
                            [sym("u>"), sym("hi"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6]]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("$x8"),
                        [sym("count"), [sym("-"), sym("hi"), sym("lo")], sym("wb"), [sym("val->i64"), sym("sb")]],
                        [
                            sym("$x16"),
                            [
                                sym("or"),
                                [sym("!="), [sym("and"), sym("wb"), 7], 5],
                                [sym("=="), [sym("tc-load"), sym("sandbox")], 2]
                            ],
                            "rt_w1d_strbuf_copy_span",
                            sym("sb"),
                            sym("s"),
                            sym("lo"),
                            sym("count"),
                            1
                        ],
                        [22, sym("lo"), [sym("+"), [sym("+"), sym("ws"), 14], sym("lo")]]
                    ]
                ]
            ]
        ]
    ]

# Compact Group E bytes, vector, and SIMD routines (part 12).
# local
def xa_air_rt_w1d_bgrp_12():
    return [
        [
            sym("routine"),
            "rt_w1d_strbuf_push_i64",
            [[sym("sb"), sym("val")], [sym("value"), sym("val")], [sym("unique"), sym("i64")]],
            sym("val"),
            [
                sym("$x8"),
                [
                    sym("x"),
                    [sym("call"), "rt_w1d_val_to_i64", sym("value")],
                    sym("neg"),
                    [sym("if"), [sym("<"), sym("x"), 0], 1, 0],
                    sym("m"),
                    [sym("if"), [sym("<"), sym("x"), 0], [sym("-"), 0, sym("x")], sym("x")]
                ],
                [
                    sym("if"),
                    [sym("u<"), sym("m"), 100000000],
                    [
                        sym("$x8"),
                        [sym("d"), [-101, sym("m")], sym("count"), [sym("+"), sym("d"), sym("neg")]],
                        [
                            sym("let-mv"),
                            [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
                            [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                            [
                                sym("let"),
                                [[sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]]],
                                [sym("$x12"), sym("neg"), [sym("$x4"), sym("p"), [sym("+"), sym("n"), 19], 45]],
                                [
                                    -102,
                                    [sym("ptr+"), sym("p"), [sym("+"), [sym("+"), sym("n"), 19], sym("neg")]],
                                    sym("m"),
                                    sym("d")
                                ],
                                [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                                [sym("ret"), sym("out")]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("u<"), sym("m"), 10000000000000000],
                        [
                            sym("$x8"),
                            [
                                sym("hi"),
                                [sym("shr"), [sym("umulh"), sym("m"), -6067343680855748867], 26],
                                sym("lo"),
                                [sym("-"), sym("m"), [sym("*"), sym("hi"), 100000000]],
                                sym("hd"),
                                [-101, sym("hi")],
                                sym("count"),
                                [sym("+"), [sym("+"), sym("hd"), 8], sym("neg")]
                            ],
                            [
                                sym("let-mv"),
                                [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
                                [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                                [
                                    sym("let"),
                                    [
                                        [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]],
                                        [
                                            sym("dp"),
                                            sym("ptr"),
                                            [
                                                sym("ptr+"),
                                                [sym("i64->ptr"), [sym("val->i64"), sym("out")]],
                                                [sym("+"), [sym("+"), sym("n"), 19], sym("neg")]
                                            ]
                                        ]
                                    ],
                                    [sym("$x12"), sym("neg"), [sym("$x4"), sym("p"), [sym("+"), sym("n"), 19], 45]],
                                    [-102, sym("dp"), sym("hi"), sym("hd")],
                                    [
                                        sym("let*"),
                                        [-103, sym("lo"), sym("dw_lo")],
                                        [sym("store"), sym("i64"), sym("dp"), sym("hd"), sym("dw_lo")]
                                    ],
                                    [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                                    [sym("ret"), sym("out")]
                                ]
                            ]
                        ],
                        [
                            sym("$x8"),
                            [
                                sym("q1"),
                                [sym("shr"), [sym("umulh"), sym("m"), -6067343680855748867], 26],
                                sym("lo"),
                                [sym("-"), sym("m"), [sym("*"), sym("q1"), 100000000]],
                                sym("top"),
                                [sym("shr"), [sym("umulh"), sym("q1"), -6067343680855748867], 26],
                                sym("mid"),
                                [sym("-"), sym("q1"), [sym("*"), sym("top"), 100000000]],
                                sym("td"),
                                [
                                    sym("if"),
                                    [sym("u<"), sym("top"), 100],
                                    [sym("if"), [sym("u<"), sym("top"), 10], 1, 2],
                                    [sym("if"), [sym("u<"), sym("top"), 1000], 3, 4]
                                ],
                                sym("count"),
                                [sym("+"), [sym("+"), sym("td"), 16], sym("neg")]
                            ],
                            [
                                sym("let-mv"),
                                [[sym("out"), sym("val")], [sym("n"), sym("i64")]],
                                [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                                [
                                    sym("let"),
                                    [
                                        [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]],
                                        [
                                            sym("dp"),
                                            sym("ptr"),
                                            [
                                                sym("ptr+"),
                                                [sym("i64->ptr"), [sym("val->i64"), sym("out")]],
                                                [sym("+"), [sym("+"), sym("n"), 19], sym("neg")]
                                            ]
                                        ]
                                    ],
                                    [sym("$x12"), sym("neg"), [sym("$x4"), sym("p"), [sym("+"), sym("n"), 19], 45]],
                                    [-102, sym("dp"), sym("top"), sym("td")],
                                    [
                                        sym("let*"),
                                        [-103, sym("mid"), sym("dw_mid")],
                                        [sym("store"), sym("i64"), sym("dp"), sym("td"), sym("dw_mid")]
                                    ],
                                    [
                                        sym("let*"),
                                        [-103, sym("lo"), sym("dw_lo")],
                                        [sym("store"), sym("i64"), sym("dp"), [sym("+"), sym("td"), 8], sym("dw_lo")]
                                    ],
                                    [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                                    [sym("ret"), sym("out")]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_i64",
            5,
            sym("x"),
            [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 0]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_i64",
            5,
            sym("x"),
            [
                sym("$x8"),
                [
                    sym("wx"),
                    [sym("val->i64"), sym("x")],
                    sym("wb"),
                    [sym("val->i64"), sym("sb")],
                    sym("mode"),
                    [sym("tc-load"), sym("sandbox")]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wx"), 7], 0],
                        [sym("!="), [sym("and"), sym("wb"), 7], 5],
                        [sym("=="), sym("mode"), 2]
                    ],
                    [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                ],
                [
                    sym("let"),
                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("wb")]]],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("obj"),
                            [sym("-"), sym("wb"), 5],
                            sym("ns"),
                            [sym("tc-load"), sym("nursery-start")],
                            sym("ne"),
                            [sym("tc-load"), sym("nursery-end")],
                            sym("ab"),
                            [sym("tc-load"), sym("arena-base")]
                        ],
                        [
                            sym("if"),
                            [
                                sym("not"),
                                [
                                    sym("or"),
                                    [
                                        sym("and"),
                                        [sym("u>="), sym("obj"), sym("ns")],
                                        [sym("u>="), sym("obj"), sym("ab")],
                                        [sym("u<"), sym("obj"), sym("ne")]
                                    ],
                                    [27, sym("ab"), sym("mode")]
                                ]
                            ],
                            [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                        ]
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("v"),
                            [sym("sar"), sym("wx"), 3],
                            sym("neg"),
                            [sym("if"), [sym("<"), sym("v"), 0], 1, 0],
                            sym("m"),
                            [sym("if"), [sym("<"), sym("v"), 0], [sym("-"), 0, sym("v")], sym("v")],
                            sym("n"),
                            [sym("load"), sym("i64"), sym("p"), 3],
                            sym("cap"),
                            [sym("load"), sym("i64"), sym("p"), 11]
                        ],
                        [
                            sym("if"),
                            [sym("u<"), sym("m"), 100000000],
                            [
                                sym("$x8"),
                                [sym("d"), [-101, sym("m")], sym("count"), [sym("+"), sym("d"), sym("neg")]],
                                [
                                    sym("if"),
                                    [sym("u>"), [sym("+"), sym("n"), sym("count")], sym("cap")],
                                    [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                                ],
                                [sym("$x12"), sym("neg"), [sym("$x4"), sym("p"), [sym("+"), sym("n"), 19], 45]],
                                [
                                    -102,
                                    [sym("ptr+"), sym("p"), [sym("+"), [sym("+"), sym("n"), 19], sym("neg")]],
                                    sym("m"),
                                    sym("d")
                                ],
                                [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                                [sym("ret"), sym("sb")]
                            ],
                            [
                                sym("if"),
                                [sym("u<"), sym("m"), 10000000000000000],
                                [
                                    sym("$x8"),
                                    [
                                        sym("hi"),
                                        [sym("shr"), [sym("umulh"), sym("m"), -6067343680855748867], 26],
                                        sym("lo"),
                                        [sym("-"), sym("m"), [sym("*"), sym("hi"), 100000000]],
                                        sym("hd"),
                                        [-101, sym("hi")],
                                        sym("count"),
                                        [sym("+"), [sym("+"), sym("hd"), 8], sym("neg")]
                                    ],
                                    [
                                        sym("if"),
                                        [sym("u>"), [sym("+"), sym("n"), sym("count")], sym("cap")],
                                        [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                                    ],
                                    [
                                        sym("let"),
                                        [[sym("dp"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), [sym("+"), sym("n"), 19], sym("neg")]]]],
                                        [sym("$x12"), sym("neg"), [sym("$x4"), sym("p"), [sym("+"), sym("n"), 19], 45]],
                                        [-102, sym("dp"), sym("hi"), sym("hd")],
                                        [
                                            sym("let*"),
                                            [-103, sym("lo"), sym("dw_lo")],
                                            [sym("store"), sym("i64"), sym("dp"), sym("hd"), sym("dw_lo")]
                                        ],
                                        [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                                        [sym("ret"), sym("sb")]
                                    ]
                                ],
                                [sym("tailcall"), "rt_w1d_strbuf_push_i64", sym("sb"), sym("x"), 1]
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_to_str",
            17,
            [
                [
                    sym("$x16"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 208],
                    "rt_w1d_strbuf_err",
                    sym("sb")
                ],
                [
                    sym("let"),
                    [[sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], 3]]],
                    [
                        sym("$x16"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        "rt_w1d_strbuf_to_str_slow",
                        sym("sb"),
                        sym("n")
                    ],
                    [sym("if"), [sym("=="), sym("n"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                    [
                        sym("$x8"),
                        [
                            sym("cur"),
                            [sym("hp-get")],
                            sym("totb"),
                            [sym("and"), [sym("+"), sym("n"), 24], -8],
                            sym("nxt"),
                            [sym("+"), sym("cur"), sym("totb")]
                        ],
                        [
                            sym("$x16"),
                            [sym("or"), [sym("u>"), sym("n"), 65536], [sym("u>"), sym("nxt"), [sym("hl-get")]]],
                            "rt_w1d_strbuf_to_str_slow",
                            sym("sb"),
                            sym("n")
                        ],
                        [sym("hp-set"), sym("nxt")],
                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0],
                        [
                            sym("$x3"),
                            [sym("i64->ptr"), sym("cur")],
                            0,
                            [sym("or"), [sym("shl"), sym("totb"), 8], 16],
                            8,
                            sym("n")
                        ],
                        [
                            sym("$x16"),
                            [sym("u>"), sym("n"), 32],
                            "rt_w1d_str_fill_long",
                            sym("cur"),
                            [sym("+"), sym("w"), 19],
                            sym("n")
                        ],
                        [
                            sym("let"),
                            [
                                [sym("dst"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16]]],
                                [sym("src"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("w"), 19]]]
                            ],
                            [20, sym("n")]
                        ],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_clear",
            17,
            [
                [
                    sym("$x16"),
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("w")], -5], 248], 208],
                    "rt_w1d_strbuf_err",
                    sym("sb")
                ],
                [
                    sym("$x9"),
                    [sym("cap"), [sym("$x6"), sym("w"), 11]],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("cap"), 6]]]
                    ],
                    [sym("tailcall"), "rt_w1d_strbuf_alloc", sym("cap"), 0]
                ]
            ]
        ]
    ]

# Compact Group E bytes, vector, and SIMD routines (part 13).
# local
def xa_air_rt_w1d_bgrp_13():
    return [
        [
            sym("routine"),
            "rt_fbip_strbuf_clear",
            17,
            [
                [
                    sym("let"),
                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("w")]]],
                    [
                        sym("$x16"),
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        "rt_w1d_strbuf_err",
                        sym("sb")
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("obj"),
                            [sym("-"), sym("w"), 5],
                            sym("ns"),
                            [sym("tc-load"), sym("nursery-start")],
                            sym("ne"),
                            [sym("tc-load"), sym("nursery-end")],
                            sym("ab"),
                            [sym("tc-load"), sym("arena-base")],
                            sym("mode"),
                            [sym("tc-load"), sym("sandbox")]
                        ],
                        [
                            sym("$x11"),
                            [
                                sym("or"),
                                [
                                    sym("and"),
                                    [sym("u>="), sym("obj"), sym("ab")],
                                    [sym("u<"), [sym("-"), sym("obj"), sym("ns")], [sym("-"), sym("ne"), sym("ns")]]
                                ],
                                [27, sym("ab"), sym("mode")]
                            ],
                            [sym("store"), sym("i64"), sym("p"), 3, 0],
                            [sym("ret"), sym("sb")]
                        ],
                        [sym("tailcall"), "rt_w1d_strbuf_clear_slow", sym("sb")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_bytes_find_byte_full",
            [[sym("s"), sym("val")], [sym("start"), sym("val")], [sym("byte_v"), sym("val")]],
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("ws"),
                    [sym("val->i64"), sym("s")],
                    sym("wstart"),
                    [sym("val->i64"), sym("start")],
                    sym("wb"),
                    [sym("val->i64"), sym("byte_v")]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 2],
                    [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wstart"), 7], 0],
                        [sym("!="), [sym("and"), sym("wb"), 7], 0]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                ],
                [
                    sym("$x9"),
                    [
                        sym("pos"),
                        [sym("sar"), sym("wstart"), 3],
                        sym("slen"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("ws"), 2]], 8],
                        sym("target"),
                        [sym("and"), [sym("sar"), sym("wb"), 3], 255]
                    ],
                    [sym("if"), [sym("<"), sym("pos"), 0], [sym("set!"), sym("pos"), 0]],
                    [
                        sym("if"),
                        [sym(">="), sym("pos"), sym("slen")],
                        [sym("progn"), [sym("call-void"), "rt_w1d_sb_charge", 1], [sym("ret"), [sym("i64->val"), -8]]]
                    ],
                    [
                        sym("let"),
                        [[sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2], 16]]]],
                        [
                            25,
                            [
                                sym("$x11"),
                                [
                                    sym("=="),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                    sym("target")
                                ],
                                [
                                    sym("call-void"),
                                    "rt_w1d_sb_charge",
                                    [sym("+"), 1, [sym("shr"), [sym("-"), sym("pos"), sym("start_pos")], 6]]
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                            ],
                            [sym("ret"), [sym("i64->val"), -8]]
                        ],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                sym("target")
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]],
                        [sym("if"), [sym("=="), sym("pos"), sym("slen")], [sym("ret"), [sym("i64->val"), -8]]],
                        [
                            sym("if"),
                            [
                                sym("=="),
                                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                sym("target")
                            ],
                            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                        ],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]],
                        [
                            sym("if"),
                            [sym("<="), sym("pos"), [sym("-"), sym("slen"), 16]],
                            [sym("tailcall"), "rt_w1d_find_byte_words", sym("sp"), sym("pos"), sym("slen"), sym("target")]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("pos"), sym("slen")],
                            [
                                sym("if"),
                                [
                                    sym("=="),
                                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                                    sym("target")
                                ],
                                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                            ],
                            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                        ],
                        [sym("ret"), [sym("i64->val"), -8]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_bytes_skip_ws_full",
            14,
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("call-void"), "rt_w1d_sb_charge", 1]
            ],
            [
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2], 16]]],
                [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_ws"]]]],
                [sym("lim8"), sym("i64"), [sym("-"), sym("slen"), 7]],
                [sym("lim4"), sym("i64"), [sym("-"), sym("slen"), 3]]
            ],
            [
                sym("let"),
                [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                [
                    sym("$x13"),
                    [sym("$x5"), sym("lut"), sym("c")],
                    [
                        sym("progn"),
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("shr"), [sym("-"), sym("pos"), sym("start_pos")], 6]]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                    ]
                ]
            ],
            [
                [
                    sym("$x13"),
                    [sym("$x5"), sym("lut"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]],
                [
                    sym("while"),
                    [
                        sym("and"),
                        [sym("<"), sym("pos"), sym("lim8")],
                        [
                            sym("=="),
                            [sym("$x6"), [sym("+"), [sym("-"), sym("ws"), 2], [sym("+"), 16, sym("pos")]], 0],
                            2314885530818453536
                        ]
                    ],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 8]]
                ],
                [24, sym("==")],
                [
                    sym("while"),
                    [sym("<"), sym("pos"), sym("slen")],
                    [-65, sym("c"), sym("pos"), sym("==")],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_bytes_scan_atom_full",
            14,
            [sym("call-void"), "rt_w1d_sb_charge", 1],
            [
                [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("-"), sym("ws"), 2], 16]]],
                [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]
            ],
            [
                sym("let"),
                [[sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]]]],
                [
                    sym("$x12"),
                    [sym("$x5"), sym("lut"), sym("c")],
                    [
                        sym("progn"),
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("shr"), [sym("-"), sym("pos"), sym("start_pos")], 6]]
                        ],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3]]]
                    ]
                ]
            ],
            [
                [
                    sym("let"),
                    [[sym("lim4"), sym("i64"), [sym("-"), sym("slen"), 3]]],
                    [24, sym("!=")],
                    [
                        sym("while"),
                        [sym("<"), sym("pos"), sym("slen")],
                        [-65, sym("c"), sym("pos"), sym("!=")],
                        [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1]]
                    ],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3]]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_write_file",
            [[sym("data_v"), sym("val")], [sym("path"), sym("val")], [sym("mode"), sym("val")]],
            sym("->"),
            [sym("val")],
            [sym("call-void"), "rt_sb_chk_cap", 4],
            [
                sym("let"),
                [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
                [
                    sym("$x9"),
                    [
                        sym("wp"),
                        [sym("val->i64"), sym("path")],
                        sym("wd"),
                        [sym("val->i64"), sym("data_v")],
                        sym("wm"),
                        [sym("val->i64"), sym("mode")]
                    ],
                    [
                        sym("if"),
                        [sym("or"), [sym("!="), [sym("and"), sym("wp"), 7], 2], [sym("!="), [sym("and"), sym("wd"), 7], 2]],
                        [sym("progn"), [sym("call-void"), "rt_err_not_str"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("if"),
                        [sym("!="), [sym("and"), sym("wm"), 7], 0],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), [None]]]
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("plen"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wp"), 2]], 8],
                            sym("pbuf"),
                            [sym("+"), [sym("-"), sym("wp"), 2], 16],
                            sym("i"),
                            0
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("i"), sym("plen")],
                            [
                                sym("$x13"),
                                [sym("$x5"), [sym("i64->ptr"), sym("pbuf")], sym("i")],
                                [sym("progn"), [sym("call-void"), "rt_err_nul"], [sym("ret"), [None]]]
                            ],
                            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                        ],
                        [
                            sym("$x8"),
                            [
                                sym("m"),
                                [sym("and"), [sym("sar"), sym("wm"), 3], 4095],
                                sym("oflags"),
                                [sym("if"), [sym("=="), sym("sb"), 2], 526913, 524865],
                                sym("fd"),
                                [sym("sys"), sym("openat"), -100, sym("pbuf"), sym("oflags"), sym("m")]
                            ],
                            [
                                sym("if"),
                                [sym("<"), sym("fd"), 0],
                                [sym("progn"), [sym("call-void"), "rt_err_io"], [sym("ret"), [None]]]
                            ],
                            [
                                sym("let"),
                                [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]],
                                    0,
                                    [sym("+"), sym("fd"), 1]
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("sb"), 2],
                                    [
                                        sym("let*"),
                                        [
                                            [sym("st"), sym("ptr"), [sym("alloca"), 48]],
                                            [
                                                sym("$x2"),
                                                sym("src"),
                                                [sym("call"), "rt_w1s_stat_fd", sym("fd"), sym("st")],
                                                sym("st_mode"),
                                                [sym("if"), [sym("<"), sym("src"), 0], 0, [sym("load"), sym("i64"), sym("st"), 0]]
                                            ]
                                        ],
                                        [
                                            sym("$x11"),
                                            [sym("or"), [sym("<"), sym("src"), 0], [sym("!="), [sym("and"), sym("st_mode"), 61440], 32768]],
                                            [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                            [sym("sys-void"), sym("close"), sym("fd")],
                                            [sym("call-void"), "rt_err_io"],
                                            [sym("ret"), [None]]
                                        ]
                                    ]
                                ],
                                [
                                    sym("$x8"),
                                    [
                                        sym("dlen"),
                                        [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("wd"), 2]], 8],
                                        sym("dbuf"),
                                        [sym("+"), [sym("-"), sym("wd"), 2], 16],
                                        sym("off"),
                                        0
                                    ],
                                    [
                                        sym("while"),
                                        [sym("<"), sym("off"), sym("dlen")],
                                        [
                                            sym("$x9"),
                                            [
                                                sym("rc"),
                                                [
                                                    sym("sys"),
                                                    sym("write"),
                                                    sym("fd"),
                                                    [sym("+"), sym("dbuf"), sym("off")],
                                                    [sym("-"), sym("dlen"), sym("off")]
                                                ]
                                            ],
                                            [sym("if"), [sym("=="), sym("rc"), -4], [sym("continue")]],
                                            [
                                                sym("$x11"),
                                                [sym("<="), sym("rc"), 0],
                                                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                                [sym("sys-void"), sym("close"), sym("fd")],
                                                [sym("call-void"), "rt_err_io"],
                                                [sym("ret"), [None]]
                                            ],
                                            [sym("set!"), sym("off"), [sym("+"), sym("off"), sym("rc")]]
                                        ]
                                    ],
                                    [sym("sys-void"), sym("fchmod"), sym("fd"), sym("m")],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 65520]], 0, 0],
                                    [sym("sys-void"), sym("close"), sym("fd")],
                                    [sym("ret"), [sym("true")]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Compact Group E bytes, vector, and SIMD routines (part 14).
# local
def xa_air_rt_w1d_bgrp_14():
    return [
        [
            sym("routine"),
            "rt_w1d_strbuf_backref_commit",
            [[sym("out"), sym("val")], [sym("$x7"), sym("dist"), sym("count"), sym("n")]],
            sym("val"),
            [
                sym("let*"),
                [
                    [sym("p"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), sym("out")]]],
                    [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19]]],
                    [sym("src"), sym("ptr"), [sym("ptr+"), sym("dst"), [sym("-"), 0, sym("dist")]]]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("dist"), 1],
                    [sym("memset"), sym("dst"), [sym("load"), sym("i8"), sym("src"), 0], sym("count")],
                    [
                        sym("$x9"),
                        [sym("made"), [sym("if"), [sym("<"), sym("count"), sym("dist")], sym("count"), sym("dist")]],
                        [
                            sym("if"),
                            [sym(">="), sym("made"), 16],
                            [sym("memcpy"), sym("dst"), sym("src"), sym("made")],
                            [21, sym("made")]
                        ],
                        [
                            sym("while"),
                            [sym("<"), sym("made"), sym("count")],
                            [
                                sym("$x8"),
                                [
                                    sym("left"),
                                    [sym("-"), sym("count"), sym("made")],
                                    sym("take"),
                                    [sym("if"), [sym("<"), sym("left"), sym("made")], sym("left"), sym("made")]
                                ],
                                [sym("memcpy"), [sym("ptr+"), sym("dst"), sym("made")], sym("dst"), sym("take")],
                                [sym("$x23"), sym("made"), sym("take")]
                            ]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                [sym("ret"), sym("out")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_push_backref",
            [
                [sym("sb"), sym("val")],
                [sym("distance"), sym("val")],
                [sym("length"), sym("val")],
                [sym("unique"), sym("i64")]
            ],
            sym("val"),
            [
                sym("$x8"),
                [
                    sym("w"),
                    [sym("val->i64"), sym("sb")],
                    sym("d"),
                    [sym("val->i64"), sym("distance")],
                    sym("k"),
                    [sym("val->i64"), sym("length")]
                ],
                [sym("$x16"), [sym("!="), [sym("and"), sym("w"), 7], 5], "rt_w1d_strbuf_err", sym("sb")],
                [
                    sym("let"),
                    [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("w")]]],
                    [
                        sym("$x16"),
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                        "rt_w1d_strbuf_err",
                        sym("sb")
                    ],
                    [
                        sym("$x9"),
                        [
                            sym("dist"),
                            [sym("sar"), sym("d"), 3],
                            sym("count"),
                            [sym("sar"), sym("k"), 3],
                            sym("n"),
                            [sym("load"), sym("i64"), sym("p"), 3]
                        ],
                        [
                            sym("if"),
                            [
                                sym("or"),
                                [sym("!="), [sym("and"), [sym("or"), sym("d"), sym("k")], 7], 0],
                                [sym("<="), sym("dist"), 0],
                                [sym("u>"), sym("dist"), sym("n")],
                                [sym("<"), sym("count"), 0]
                            ],
                            [sym("tailcall"), "rt_prim_oob_val"]
                        ],
                        [sym("$x13"), sym("count"), [sym("ret"), sym("sb")]],
                        [
                            sym("$x16"),
                            [
                                sym("and"),
                                [sym("!="), sym("unique"), 0],
                                [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("u<="), [sym("+"), sym("n"), sym("count")], [sym("load"), sym("i64"), sym("p"), 11]],
                                [sym("!="), [sym("call"), "rt_w1d_strbuf_writable", sym("sb")], 0]
                            ],
                            "rt_w1d_strbuf_backref_commit",
                            sym("sb"),
                            sym("dist"),
                            sym("count"),
                            sym("n")
                        ],
                        [
                            sym("let-mv"),
                            [[sym("out"), sym("val")], [sym("used"), sym("i64")]],
                            [sym("call"), "rt_w1d_strbuf_reserve", sym("sb"), sym("count"), sym("unique")],
                            [
                                sym("tailcall"),
                                "rt_w1d_strbuf_backref_commit",
                                sym("out"),
                                sym("dist"),
                                sym("count"),
                                sym("used")
                            ]
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_strbuf_push_backref",
            [[sym("sb"), sym("val")], [sym("distance"), sym("val")], [sym("length"), sym("val")]],
            sym("val"),
            [sym("tailcall"), "rt_w1d_strbuf_push_backref", sym("sb"), sym("distance"), sym("length"), 0]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_backref_short",
            [
                [sym("p"), sym("ptr")],
                [sym("dist"), sym("i64")],
                [sym("count"), sym("i64")],
                [sym("n"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19]]],
                    [sym("src"), sym("ptr"), [sym("ptr+"), sym("dst"), [sym("-"), 0, sym("dist")]]]
                ],
                [
                    sym("if"),
                    [sym("and"), [sym(">="), sym("dist"), 8], [sym(">="), sym("count"), 8]],
                    [
                        sym("progn"),
                        [
                            sym("$x3"),
                            sym("dst"),
                            0,
                            [sym("load"), sym("i64"), sym("src"), 0],
                            [sym("-"), sym("count"), 8],
                            [sym("load"), sym("i64"), sym("src"), [sym("-"), sym("count"), 8]]
                        ]
                    ],
                    [
                        sym("progn"),
                        [sym("store"), sym("i32"), sym("dst"), 0, [sym("load"), sym("i32"), sym("src"), 0]],
                        [
                            sym("store"),
                            sym("i32"),
                            sym("dst"),
                            [sym("-"), sym("count"), 4],
                            [sym("load"), sym("i32"), sym("src"), [sym("-"), sym("count"), 4]]
                        ]
                    ]
                ],
                [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_strbuf_backref_wide",
            [
                [sym("p"), sym("ptr")],
                [sym("dist"), sym("i64")],
                [sym("count"), sym("i64")],
                [sym("n"), sym("i64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("let*"),
                [
                    [sym("dst"), sym("ptr"), [sym("ptr+"), sym("p"), [sym("+"), sym("n"), 19]]],
                    [sym("src"), sym("ptr"), [sym("ptr+"), sym("dst"), [sym("-"), 0, sym("dist")]]]
                ],
                [
                    sym("$x3"),
                    sym("dst"),
                    0,
                    [sym("load"), sym("i64"), sym("src"), 0],
                    8,
                    [sym("load"), sym("i64"), sym("src"), 8]
                ],
                [
                    sym("$x11"),
                    [sym(">"), sym("count"), 16],
                    [
                        sym("$x3"),
                        sym("dst"),
                        16,
                        [sym("load"), sym("i64"), sym("src"), 16],
                        24,
                        [sym("load"), sym("i64"), sym("src"), 24]
                    ]
                ],
                [sym("store"), sym("i64"), sym("p"), 3, [sym("+"), sym("n"), sym("count")]],
                [sym("ret")]
            ]
        ],
        [
            sym("routine"),
            "rt_fbip_strbuf_push_backref",
            [[sym("sb"), sym("val")], [sym("distance"), sym("val")], [sym("length"), sym("val")]],
            sym("val"),
            [
                sym("$x8"),
                [
                    sym("w"),
                    [sym("val->i64"), sym("sb")],
                    sym("d"),
                    [sym("val->i64"), sym("distance")],
                    sym("k"),
                    [sym("val->i64"), sym("length")],
                    sym("dist"),
                    [sym("sar"), sym("d"), 3],
                    sym("count"),
                    [sym("sar"), sym("k"), 3],
                    sym("obj"),
                    [sym("-"), sym("w"), 5]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("u<="), [sym("-"), sym("count"), 4], 28],
                        [sym(">="), sym("dist"), 4],
                        [sym("=="), [sym("and"), sym("w"), 7], 5],
                        [sym("=="), [sym("and"), [sym("or"), sym("d"), sym("k")], 7], 0],
                        [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("or"),
                            [
                                sym("and"),
                                [sym("u>="), sym("obj"), [sym("tc-load"), sym("nursery-start")]],
                                [sym("u>="), sym("obj"), [sym("tc-load"), sym("arena-base")]],
                                [sym("u<"), sym("obj"), [sym("tc-load"), sym("nursery-end")]]
                            ],
                            [27, [sym("tc-load"), sym("arena-base")], [sym("tc-load"), sym("sandbox")]]
                        ]
                    ],
                    [
                        sym("let"),
                        [[sym("p"), sym("ptr"), [sym("i64->ptr"), sym("w")]]],
                        [
                            sym("if"),
                            [sym("=="), [sym("and"), [sym("load"), sym("i64"), sym("p"), -5], 248], 208],
                            [
                                sym("$x8"),
                                [
                                    sym("n"),
                                    [sym("load"), sym("i64"), sym("p"), 3],
                                    sym("cap"),
                                    [sym("load"), sym("i64"), sym("p"), 11],
                                    sym("wide"),
                                    [sym("if"), [sym("<="), sym("count"), 16], 16, 32]
                                ],
                                [
                                    sym("$x11"),
                                    [sym("u<="), sym("dist"), sym("n")],
                                    [
                                        sym("$x11"),
                                        [
                                            sym("and"),
                                            [sym(">="), sym("dist"), 16],
                                            [sym("u<="), [sym("+"), sym("n"), sym("wide")], sym("cap")]
                                        ],
                                        [sym("call-void"), "rt_w1d_strbuf_backref_wide", sym("p"), sym("dist"), sym("count"), sym("n")],
                                        [sym("ret"), sym("sb")]
                                    ],
                                    [
                                        sym("$x11"),
                                        [
                                            sym("and"),
                                            [sym("<="), sym("count"), 16],
                                            [sym("or"), [sym(">="), sym("dist"), 8], [sym("<="), sym("count"), 8]],
                                            [sym("u<="), [sym("+"), sym("n"), sym("count")], sym("cap")]
                                        ],
                                        [sym("call-void"), "rt_w1d_strbuf_backref_short", sym("p"), sym("dist"), sym("count"), sym("n")],
                                        [sym("ret"), sym("sb")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("tailcall"), "rt_w1d_strbuf_push_backref", sym("sb"), sym("distance"), sym("length"), 1]
            ]
        ],
        [
            sym("routine"),
            "rt_b_bytes_crc32c",
            [[sym("src"), sym("val")], [sym("start_v"), sym("val")], [sym("len_v"), sym("val")]],
            sym("val"),
            [
                sym("$x8"),
                [
                    sym("ws"),
                    [sym("val->i64"), sym("src")],
                    sym("w0"),
                    [sym("val->i64"), sym("start_v")],
                    sym("w1"),
                    [sym("val->i64"), sym("len_v")],
                    sym("tg"),
                    [sym("and"), sym("ws"), 7],
                    sym("slen"),
                    0,
                    sym("base"),
                    0
                ],
                [
                    58,
                    sym("ws"),
                    [
                        sym("progn"),
                        [
                            sym("$x10"),
                            sym("slen"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 6],
                            sym("base"),
                            [sym("+"), sym("ws"), 14]
                        ]
                    ],
                    [
                        sym("progn"),
                        [
                            sym("$x10"),
                            sym("slen"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 3],
                            sym("base"),
                            [sym("+"), sym("ws"), 11]
                        ]
                    ]
                ],
                [
                    sym("if"),
                    [sym("or"), [sym("!="), [sym("and"), sym("w0"), 7], 0], [sym("!="), [sym("and"), sym("w1"), 7], 0]],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("$x9"),
                    [sym("st"), [sym("sar"), sym("w0"), 3], sym("n"), [sym("sar"), sym("w1"), 3]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("st"), 0],
                            [sym("<"), sym("n"), 0],
                            [sym(">"), sym("st"), sym("slen")],
                            [sym(">"), sym("n"), [sym("-"), sym("slen"), sym("st")]]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("n"), 6]]]
                    ],
                    [
                        sym("$x9"),
                        [sym("c"), [sym("call"), "rt_crc32c_raw", 0, [sym("+"), sym("base"), sym("st")], sym("n")]],
                        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("and"), sym("c"), 4294967295], 3]]]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_bytes_to_pvec_slow",
            [
                [sym("src"), sym("val")],
                [sym("boff"), sym("i64")],
                [sym("cnt"), sym("i64")],
                [sym("poff"), sym("i64")],
                [sym("subtag"), sym("i64")],
                [sym("nbytes"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("nbytes"), 6]]]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("totb"),
                        [sym("and"), [sym("+"), sym("nbytes"), 23], -8],
                        sym("p"),
                        [sym("call"), "rt_alloc", sym("totb")]
                    ],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], sym("subtag")], 8, sym("cnt")],
                [
                    sym("$x11"),
                    [sym(">"), sym("nbytes"), 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("p"), [sym("-"), sym("totb"), 8]]],
                        0,
                        0
                    ],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), sym("p"), 16]],
                        [sym("i64->ptr"), [sym("$x40"), [sym("val->i64"), sym("src")], sym("poff"), sym("boff")]],
                        sym("nbytes")
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
            ]
        ]
    ]

# Compact Group E bytes, vector, and SIMD routines (part 15).
# local
def xa_air_rt_w1d_bgrp_15():
    return [[
        sym("routine"),
        "rt_w1d_bytes_to_pvec",
        [
            [sym("src"), sym("val")],
            [sym("boff_v"), sym("val")],
            [sym("cnt_v"), sym("val")],
            [sym("$x7"), sym("subtag"), sym("shift"), sym("maxc")]
        ],
        sym("val"),
        [
            sym("$x8"),
            [
                sym("ws0"),
                [sym("val->i64"), sym("src")],
                sym("w0"),
                [sym("val->i64"), sym("boff_v")],
                sym("w1"),
                [sym("val->i64"), sym("cnt_v")],
                sym("tg"),
                [sym("and"), sym("ws0"), 7],
                sym("slen"),
                0,
                sym("poff"),
                14
            ],
            [
                58,
                sym("ws0"),
                [sym("set!"), sym("slen"), [sym("$x6"), sym("ws0"), 6]],
                [sym("progn"), [sym("$x10"), sym("slen"), [sym("$x6"), sym("ws0"), 3], sym("poff"), 11]]
            ],
            [
                sym("if"),
                [sym("or"), [sym("!="), [sym("and"), sym("w0"), 7], 0], [sym("!="), [sym("and"), sym("w1"), 7], 0]],
                [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [
                sym("$x9"),
                [sym("boff"), [sym("sar"), sym("w0"), 3], sym("cnt"), [sym("sar"), sym("w1"), 3]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("<"), sym("boff"), 0],
                        [sym("<"), sym("cnt"), 0],
                        [sym("u>"), sym("cnt"), sym("maxc")]
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("$x9"),
                    [sym("nbytes"), [sym("shl"), sym("cnt"), sym("shift")]],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym(">"), sym("boff"), sym("slen")],
                            [sym(">"), sym("nbytes"), [sym("-"), sym("slen"), sym("boff")]]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("if"),
                        [sym("and"), [sym("!="), [sym("tc-load"), sym("sandbox")], 2], [sym("u<"), sym("nbytes"), 262144]],
                        [
                            sym("$x8"),
                            [
                                sym("totb"),
                                [sym("and"), [sym("+"), sym("nbytes"), 23], -8],
                                sym("cur"),
                                [sym("hp-get")],
                                sym("nxt"),
                                [sym("+"), sym("cur"), sym("totb")]
                            ],
                            [
                                sym("$x11"),
                                [sym("and"), [sym("u>="), sym("nxt"), sym("cur")], [sym("u<="), sym("nxt"), [sym("hl-get")]]],
                                [sym("hp-set"), sym("nxt")],
                                [
                                    sym("let"),
                                    [
                                        [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]],
                                        [sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("cur"), 5]]]
                                    ],
                                    [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], sym("subtag")], 8, sym("cnt")],
                                    [sym("if"), [sym("=="), sym("nbytes"), 0], [sym("ret"), sym("res")]],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0],
                                    [
                                        sym("$x9"),
                                        [sym("sp"), [sym("$x40"), sym("ws0"), sym("poff"), sym("boff")]],
                                        [
                                            sym("impl"),
                                            [
                                                sym("x86-64"),
                                                [
                                                    sym("if"),
                                                    [sym("u<="), sym("nbytes"), 64],
                                                    [
                                                        sym("tailcall"),
                                                        "rt_w1f_u8_copy_short",
                                                        sym("res"),
                                                        [sym("+"), sym("cur"), 16],
                                                        sym("sp"),
                                                        sym("nbytes")
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("u<="), sym("nbytes"), 2048],
                                                        [
                                                            sym("tailcall"),
                                                            "rt_w1f_u8_copy_avx_ret",
                                                            sym("res"),
                                                            [sym("+"), sym("cur"), 16],
                                                            sym("sp"),
                                                            sym("nbytes")
                                                        ],
                                                        [
                                                            sym("memcpy"),
                                                            [sym("i64->ptr"), [sym("+"), sym("cur"), 16]],
                                                            [sym("i64->ptr"), sym("sp")],
                                                            sym("nbytes")
                                                        ]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("aarch64"),
                                                [
                                                    sym("if"),
                                                    [sym("u<="), sym("nbytes"), 64],
                                                    [
                                                        sym("tailcall"),
                                                        "rt_w1f_u8_copy_short",
                                                        sym("res"),
                                                        [sym("+"), sym("cur"), 16],
                                                        sym("sp"),
                                                        sym("nbytes")
                                                    ],
                                                    [
                                                        sym("tailcall"),
                                                        "rt_w1f_u8_copy_avx_ret",
                                                        sym("res"),
                                                        [sym("+"), sym("cur"), 16],
                                                        sym("sp"),
                                                        sym("nbytes")
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("portable"),
                                                [
                                                    sym("memcpy"),
                                                    [sym("i64->ptr"), [sym("+"), sym("cur"), 16]],
                                                    [sym("i64->ptr"), sym("sp")],
                                                    sym("nbytes")
                                                ]
                                            ]
                                        ],
                                        [sym("ret"), sym("res")]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1d_bytes_to_pvec_slow",
                        sym("src"),
                        sym("boff"),
                        sym("cnt"),
                        sym("poff"),
                        sym("subtag"),
                        sym("nbytes")
                    ]
                ]
            ]
        ]
    ], [sym("routine"), "rt_b_bytes_to_i64_vec", 8, 136, 3, 8388608], [sym("routine"), "rt_b_bytes_to_f64_vec", 8, 56, 3, 8388608], [sym("routine"), "rt_b_bytes_to_i32_vec", 8, 184, 2, 16777216], [sym("routine"), "rt_b_bytes_to_f32_vec", 8, 88, 2, 16777216], [
        sym("routine"),
        "rt_w1d_bytes_from_tvec_slow",
        [[sym("v"), sym("val")], [sym("st"), sym("i64")], [sym("cnt"), sym("i64")], [sym("sh"), sym("i64")]],
        sym("->"),
        [sym("val")],
        [
            sym("$x9"),
            [sym("nbytes"), [sym("shl"), sym("cnt"), sym("sh")]],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("nbytes"), 6]]]
            ],
            [
                sym("let"),
                [[sym("out"), sym("val"), [sym("call"), "rt_str_alloc_any", sym("nbytes")]]],
                [
                    sym("if"),
                    [sym(">"), sym("nbytes"), 0],
                    [
                        sym("memcpy"),
                        [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("out")], 14]],
                        [
                            sym("i64->ptr"),
                            [sym("+"), [sym("+"), [sym("val->i64"), sym("v")], 11], [sym("shl"), sym("st"), sym("sh")]]
                        ],
                        sym("nbytes")
                    ]
                ],
                [sym("ret"), sym("out")]
            ]
        ]
    ], [sym("routine"), "rt_b_bytes_from_tvec", [[sym("v"), sym("val")], [sym("start_v"), sym("val")], [sym("cnt_v"), sym("val")]], sym("val"), [sym("$x8"), [
        sym("wv0"),
        [sym("val->i64"), sym("v")],
        sym("w0"),
        [sym("val->i64"), sym("start_v")],
        sym("w1"),
        [sym("val->i64"), sym("cnt_v")]
    ], [
        sym("if"),
        [sym("!="), [sym("and"), sym("wv0"), 7], 5],
        [sym("tailcall"), "rt_w1d_err_len_type_val", sym("v")]
    ], [
        sym("$x8"),
        [sym("sub"), [sym("and"), [sym("$x6"), sym("wv0"), -5], 248], sym("sh"), -1],
        [
            sym("if"),
            [sym("or"), [sym("=="), sym("sub"), 56], [sym("=="), sym("sub"), 136]],
            [sym("set!"), sym("sh"), 3]
        ],
        [
            sym("if"),
            [sym("or"), [sym("=="), sym("sub"), 88], [sym("=="), sym("sub"), 184]],
            [sym("set!"), sym("sh"), 2]
        ],
        [sym("if"), [sym("=="), sym("sub"), 248], [sym("set!"), sym("sh"), 0]],
        [sym("if"), [sym("<"), sym("sh"), 0], [sym("tailcall"), "rt_w1d_err_len_type_val", sym("v")]],
        [
            sym("if"),
            [sym("or"), [sym("!="), [sym("and"), sym("w0"), 7], 0], [sym("!="), [sym("and"), sym("w1"), 7], 0]],
            [sym("tailcall"), "rt_prim_oob_val"]
        ],
        [
            sym("$x9"),
            [
                sym("st"),
                [sym("sar"), sym("w0"), 3],
                sym("cnt"),
                [sym("sar"), sym("w1"), 3],
                sym("vlen"),
                [sym("$x6"), sym("wv0"), 3]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("<"), sym("st"), 0],
                    [sym("<"), sym("cnt"), 0],
                    [sym(">"), sym("st"), sym("vlen")],
                    [sym(">"), sym("cnt"), [sym("-"), sym("vlen"), sym("st")]]
                ],
                [sym("tailcall"), "rt_prim_oob_val"]
            ],
            [
                sym("$x9"),
                [sym("nbytes"), [sym("shl"), sym("cnt"), sym("sh")]],
                [sym("if"), [sym("u>"), sym("nbytes"), 67108864], [sym("tailcall"), "rt_prim_oob_val"]],
                [
                    sym("$x16"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    "rt_w1d_bytes_from_tvec_slow",
                    sym("v"),
                    sym("st"),
                    sym("cnt"),
                    sym("sh")
                ],
                [sym("if"), [sym("=="), sym("nbytes"), 0], [sym("ret"), [sym("data"), "rt_d_empty"]]],
                [
                    sym("$x9"),
                    [sym("sp"), [sym("$x40"), sym("wv0"), 11, [sym("shl"), sym("st"), sym("sh")]]],
                    [
                        sym("if"),
                        [sym("=="), sym("nbytes"), 1],
                        [
                            sym("$x9"),
                            [sym("b"), [sym("$x5"), [sym("i64->ptr"), sym("sp")], 0]],
                            [
                                sym("impl"),
                                [
                                    sym("wasm32"),
                                    [
                                        sym("ret"),
                                        [
                                            sym("i64->val"),
                                            [
                                                sym("or"),
                                                [sym("+"), [sym("val->i64"), [sym("data"), "rt_d_byte_strs"]], [sym("*"), sym("b"), 24]],
                                                2
                                            ]
                                        ]
                                    ]
                                ],
                                [
                                    sym("portable"),
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("tbl"),
                                                sym("i64"),
                                                [sym("load-acq"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_bss_str_cache"]], 0]
                                            ]
                                        ],
                                        [sym("if"), [sym("=="), sym("tbl"), 0], [sym("tailcall"), "rt_w1d_byte_str_init_get", sym("b")]],
                                        [
                                            sym("ret"),
                                            [
                                                sym("i64->val"),
                                                [sym("or"), [sym("+"), [sym("+"), sym("tbl"), 2400], [sym("*"), sym("b"), 24]], 2]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [
                        sym("if"),
                        [sym("u<"), sym("nbytes"), 262144],
                        [
                            sym("$x8"),
                            [
                                sym("totb"),
                                [sym("and"), [sym("+"), sym("nbytes"), 24], -8],
                                sym("cur"),
                                [sym("hp-get")],
                                sym("nxt"),
                                [sym("+"), sym("cur"), sym("totb")]
                            ],
                            [
                                sym("if"),
                                [sym("and"), [sym("u>="), sym("nxt"), sym("cur")], [sym("u<="), sym("nxt"), [sym("hl-get")]]],
                                [
                                    sym("progn"),
                                    [sym("hp-set"), sym("nxt")],
                                    [
                                        sym("let"),
                                        [
                                            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]],
                                            [sym("res"), sym("val"), [sym("i64->val"), [sym("or"), sym("cur"), 2]]]
                                        ],
                                        [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 16], 8, sym("nbytes")],
                                        [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0],
                                        [
                                            sym("impl"),
                                            [
                                                sym("x86-64"),
                                                [
                                                    sym("if"),
                                                    [sym("u<="), sym("nbytes"), 64],
                                                    [
                                                        sym("tailcall"),
                                                        "rt_w1f_u8_copy_short",
                                                        sym("res"),
                                                        [sym("+"), sym("cur"), 16],
                                                        sym("sp"),
                                                        sym("nbytes")
                                                    ],
                                                    [
                                                        sym("if"),
                                                        [sym("u<="), sym("nbytes"), 2048],
                                                        [sym("tailcall"), "rt_w1f_u8_copy_avx_ret", sym("res"), [sym("+"), sym("cur"), 16], sym("sp"), sym("nbytes")],
                                                        [sym("memcpy"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16]], [sym("i64->ptr"), sym("sp")], sym("nbytes")]
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("aarch64"),
                                                [
                                                    sym("if"),
                                                    [sym("u<="), sym("nbytes"), 64],
                                                    [
                                                        sym("tailcall"),
                                                        "rt_w1f_u8_copy_short",
                                                        sym("res"),
                                                        [sym("+"), sym("cur"), 16],
                                                        sym("sp"),
                                                        sym("nbytes")
                                                    ],
                                                    [
                                                        sym("tailcall"),
                                                        "rt_w1f_u8_copy_avx_ret",
                                                        sym("res"),
                                                        [sym("+"), sym("cur"), 16],
                                                        sym("sp"),
                                                        sym("nbytes")
                                                    ]
                                                ]
                                            ],
                                            [
                                                sym("portable"),
                                                [
                                                    sym("memcpy"),
                                                    [sym("i64->ptr"), [sym("+"), sym("cur"), 16]],
                                                    [sym("i64->ptr"), sym("sp")],
                                                    sym("nbytes")
                                                ]
                                            ]
                                        ],
                                        [sym("ret"), sym("res")]
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("tailcall"), "rt_w1d_bytes_from_tvec_slow", sym("v"), sym("st"), sym("cnt"), sym("sh")]
            ]
        ]
    ]]]]

# Compact Group E bytes, vector, and SIMD routines (part 16).
# local
def xa_air_rt_w1d_bgrp_16():
    return [
        [
            sym("routine"),
            "rt_w1d_f64_mul_add1_slow",
            [
                [sym("a"), sym("val")],
                [sym("b"), sym("val")],
                [sym("na"), sym("i64")],
                [sym("alpha"), sym("f64")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("na"), 5]]]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("totb"),
                        [sym("+"), 16, [sym("shl"), sym("na"), 3]],
                        sym("p"),
                        [sym("call"), "rt_alloc", sym("totb")]
                    ],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                    [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("a")], 11]]],
                    [sym("pb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("b")], 11]]],
                    [sym("pd"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("p"), 16]]]
                ],
                [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 56], 8, sym("na")],
                [
                    sym("impl"),
                    [
                        sym("x86-64"),
                        [
                            sym("if"),
                            [
                                sym("!="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                0
                            ],
                            [
                                sym("call-void"),
                                "rt_w1x_f64_mul_add1_avx",
                                sym("pa"),
                                sym("pb"),
                                sym("pd"),
                                sym("na"),
                                sym("alpha"),
                                1.0
                            ],
                            [
                                sym("call-void"),
                                "rt_w1x_f64_mul_add1_sse",
                                sym("pa"),
                                sym("pb"),
                                sym("pd"),
                                sym("na"),
                                sym("alpha"),
                                1.0
                            ]
                        ]
                    ],
                    [
                        sym("aarch64"),
                        [
                            sym("call-void"),
                            "rt_w1x_f64_mul_add1_sse",
                            sym("pa"),
                            sym("pb"),
                            sym("pd"),
                            sym("na"),
                            sym("alpha"),
                            1.0
                        ]
                    ],
                    [
                        sym("portable"),
                        [
                            sym("let"),
                            [[sym("i"), sym("i64"), 0]],
                            [
                                sym("while"),
                                [sym("<"), sym("i"), sym("na")],
                                [
                                    sym("storex"),
                                    sym("f64"),
                                    sym("pd"),
                                    sym("i"),
                                    8,
                                    0,
                                    [
                                        sym("fmul"),
                                        [sym("loadx"), sym("f64"), sym("pa"), sym("i"), 8, 0],
                                        [
                                            sym("fadd"),
                                            1.0,
                                            [sym("fmul"), sym("alpha"), [sym("loadx"), sym("f64"), sym("pb"), sym("i"), 8, 0]]
                                        ]
                                    ]
                                ],
                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                            ]
                        ]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
            ]
        ],
        [
            sym("routine"),
            "rt_b_f64_vec_mul_add1",
            [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("alpha_v"), sym("val")]],
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("wa"),
                    [sym("val->i64"), sym("a")],
                    sym("wb"),
                    [sym("val->i64"), sym("b")],
                    sym("wal"),
                    [sym("val->i64"), sym("alpha_v")]
                ],
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wa"), 7], 5],
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], -5], 248], 56]
                    ],
                    "rt_w1d_err_not_f64v_val",
                    sym("wa")
                ],
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wb"), 7], 5],
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], -5], 248], 56]
                    ],
                    "rt_w1d_err_not_f64v_val",
                    sym("wb")
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("alpha"),
                            sym("f64"),
                            [
                                sym("if"),
                                [
                                    sym("and"),
                                    [sym("=="), [sym("and"), sym("wal"), 7], 5],
                                    [sym("=="), [sym("and"), [sym("$x6"), sym("wal"), -5], 248], 216]
                                ],
                                [sym("load"), sym("f64"), [sym("i64->ptr"), sym("wal")], 3],
                                [sym("call"), "rt_w1d_val_to_f64", sym("alpha_v")]
                            ]
                        ],
                        [
                            sym("$x2"),
                            sym("na"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 3],
                            sym("nb"),
                            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 3]
                        ]
                    ],
                    [sym("if"), [sym("!="), sym("na"), sym("nb")], [sym("tailcall"), "rt_prim_oob_val"]],
                    [
                        sym("$x8"),
                        [
                            sym("totb"),
                            [sym("+"), 16, [sym("shl"), sym("na"), 3]],
                            sym("cur"),
                            [sym("hp-get")],
                            sym("nxt"),
                            [sym("+"), sym("cur"), sym("totb")]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("u<"), sym("totb"), 262144],
                                [sym("u>="), sym("nxt"), sym("cur")],
                                [sym("u<="), sym("nxt"), [sym("hl-get")]]
                            ],
                            [
                                sym("let"),
                                [
                                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]],
                                    [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wa"), 11]]],
                                    [sym("pb"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wb"), 11]]],
                                    [sym("pd"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16]]]
                                ],
                                [sym("hp-set"), sym("nxt")],
                                [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 56], 8, sym("na")],
                                [
                                    sym("impl"),
                                    [
                                        sym("x86-64"),
                                        [
                                            sym("if"),
                                            [
                                                sym("!="),
                                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                                0
                                            ],
                                            [
                                                sym("call-void"),
                                                "rt_w1x_f64_mul_add1_avx",
                                                sym("pa"),
                                                sym("pb"),
                                                sym("pd"),
                                                sym("na"),
                                                sym("alpha"),
                                                1.0
                                            ],
                                            [
                                                sym("call-void"),
                                                "rt_w1x_f64_mul_add1_sse",
                                                sym("pa"),
                                                sym("pb"),
                                                sym("pd"),
                                                sym("na"),
                                                sym("alpha"),
                                                1.0
                                            ]
                                        ]
                                    ],
                                    [
                                        sym("aarch64"),
                                        [
                                            sym("call-void"),
                                            "rt_w1x_f64_mul_add1_sse",
                                            sym("pa"),
                                            sym("pb"),
                                            sym("pd"),
                                            sym("na"),
                                            sym("alpha"),
                                            1.0
                                        ]
                                    ],
                                    [
                                        sym("portable"),
                                        [
                                            sym("let"),
                                            [[sym("i"), sym("i64"), 0]],
                                            [
                                                sym("while"),
                                                [sym("<"), sym("i"), sym("na")],
                                                [
                                                    sym("storex"),
                                                    sym("f64"),
                                                    sym("pd"),
                                                    sym("i"),
                                                    8,
                                                    0,
                                                    [
                                                        sym("fmul"),
                                                        [sym("loadx"), sym("f64"), sym("pa"), sym("i"), 8, 0],
                                                        [
                                                            sym("fadd"),
                                                            1.0,
                                                            [sym("fmul"), sym("alpha"), [sym("loadx"), sym("f64"), sym("pb"), sym("i"), 8, 0]]
                                                        ]
                                                    ]
                                                ],
                                                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                            ]
                                        ]
                                    ]
                                ],
                                [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5]]]
                            ]
                        ],
                        [sym("tailcall"), "rt_w1d_f64_mul_add1_slow", sym("a"), sym("b"), sym("na"), sym("alpha")]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_f64_vec_scatter_add2",
            [
                [sym("idx"), sym("val")],
                [sym("va"), sym("val")],
                [sym("vb"), sym("val")],
                [sym("lo_v"), sym("val")],
                [sym("hi_v"), sym("val")],
                [sym("nb_v"), sym("val")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("$x9"),
                [
                    sym("wi"),
                    [sym("val->i64"), sym("idx")],
                    sym("wa"),
                    [sym("val->i64"), sym("va")],
                    sym("wb"),
                    [sym("val->i64"), sym("vb")],
                    sym("wlo"),
                    [sym("val->i64"), sym("lo_v")],
                    sym("whi"),
                    [sym("val->i64"), sym("hi_v")],
                    sym("wnb"),
                    [sym("val->i64"), sym("nb_v")]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wi"), 7], 5],
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wi")], -5], 248], 184]
                    ],
                    [sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("wi")]
                ],
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wa"), 7], 5],
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], -5], 248], 56]
                    ],
                    "rt_w1d_err_not_f64v_val",
                    sym("wa")
                ],
                [
                    sym("$x16"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wb"), 7], 5],
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], -5], 248], 56]
                    ],
                    "rt_w1d_err_not_f64v_val",
                    sym("wb")
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wlo"), 7], 0],
                        [sym("!="), [sym("and"), sym("whi"), 7], 0],
                        [sym("!="), [sym("and"), sym("wnb"), 7], 0]
                    ],
                    [sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                [
                    sym("$x9"),
                    [
                        sym("ni"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wi")], 3],
                        sym("na"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 3],
                        sym("nbv"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 3],
                        sym("lo"),
                        [sym("sar"), sym("wlo"), 3],
                        sym("hi"),
                        [sym("sar"), sym("whi"), 3],
                        sym("nb"),
                        [sym("sar"), sym("wnb"), 3]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("lo"), 0],
                            [sym("<"), sym("hi"), sym("lo")],
                            [sym(">"), sym("hi"), sym("ni")],
                            [sym(">"), sym("hi"), sym("na")],
                            [sym(">"), sym("hi"), sym("nbv")],
                            [sym("<"), sym("nb"), 0],
                            [sym(">"), sym("nb"), 1048576]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [
                                sym("+"),
                                [sym("+"), 1, [sym("shr"), [sym("-"), sym("hi"), sym("lo")], 5]],
                                [sym("shr"), sym("nb"), 2]
                            ]
                        ]
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("totb"),
                            [sym("+"), 16, [sym("shl"), sym("nb"), 3]],
                            sym("pa"),
                            [sym("call"), "rt_alloc", sym("totb")]
                        ],
                        [-84, sym("pa")],
                        [
                            sym("let*"),
                            [
                                [sym("da_v"), sym("val"), [sym("i64->val"), [sym("or"), sym("pa"), 5]]],
                                [sym("pb"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]]
                            ],
                            [-84, sym("pb")],
                            [
                                sym("let*"),
                                [
                                    [sym("db_v"), sym("val"), [sym("i64->val"), [sym("or"), sym("pb"), 5]]],
                                    [sym("ip"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("idx")], 11]]],
                                    [sym("vap"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("va")], 11]]],
                                    [sym("vbp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("vb")], 11]]],
                                    [sym("dap"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("da_v")], 11]]],
                                    [sym("dbp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("db_v")], 11]]],
                                    [sym("i"), sym("i64"), sym("lo")]
                                ],
                                [
                                    sym("while"),
                                    [sym("<"), sym("i"), sym("hi")],
                                    [
                                        sym("let"),
                                        [
                                            [
                                                sym("g"),
                                                sym("i64"),
                                                [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("ip"), sym("i"), 4, 0]]
                                            ]
                                        ],
                                        [
                                            sym("$x11"),
                                            [sym("u<"), sym("g"), sym("nb")],
                                            [-85, sym("dap"), sym("vap"), sym("dbp"), sym("vbp")]
                                        ],
                                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                                    ]
                                ],
                                [sym("ret"), [sym("call"), "rt_b_cons", sym("da_v"), sym("db_v")]]
                            ]
                        ]
                    ]
                ]
            ]
        ]
    ]

# Compact Group E bytes, vector, and SIMD routines (part 17).
# local
def xa_air_rt_w1d_bgrp_17():
    return [[sym("routine"), "rt_b_i32_vec_filter_sel", [
        [sym("v"), sym("val")],
        [sym("sel"), sym("val")],
        [sym("mn_v"), sym("val")],
        [sym("mx_v"), sym("val")]
    ], sym("->"), [sym("val")], [sym("$x9"), [
        sym("wv"),
        [sym("val->i64"), sym("v")],
        sym("ws"),
        [sym("val->i64"), sym("sel")],
        sym("wmn"),
        [sym("val->i64"), sym("mn_v")],
        sym("wmx"),
        [sym("val->i64"), sym("mx_v")]
    ], [
        sym("if"),
        [
            sym("or"),
            [sym("!="), [sym("and"), sym("wv"), 7], 5],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wv")], -5], 248], 184]
        ],
        [sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("wv")]
    ], [
        sym("if"),
        [
            sym("or"),
            [sym("!="), [sym("and"), sym("ws"), 7], 5],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], -5], 248], 184]
        ],
        [sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("ws")]
    ], [
        sym("if"),
        [
            sym("or"),
            [sym("!="), [sym("and"), sym("wmn"), 7], 0],
            [sym("!="), [sym("and"), sym("wmx"), 7], 0]
        ],
        [sym("tailcall"), "rt_w1d_err_not_num_val"]
    ], [
        sym("$x9"),
        [
            sym("vn"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wv")], 3],
            sym("sn"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 3],
            sym("mn"),
            [sym("sar"), sym("wmn"), 3],
            sym("mx"),
            [sym("sar"), sym("wmx"), 3]
        ],
        [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("sn"), 5]]]
        ],
        [
            sym("if"),
            [sym("or"), [sym("=="), sym("sn"), 0], [sym(">"), sym("mn"), sym("mx")]],
            [
                sym("let*"),
                [
                    [sym("p0"), sym("i64"), [sym("call"), "rt_alloc", 16]],
                    [sym("pp0"), sym("ptr"), [sym("i64->ptr"), sym("p0")]]
                ],
                [sym("store"), sym("i64"), sym("pp0"), 0, [sym("or"), [sym("shl"), 16, 8], 184]],
                [sym("store"), sym("i64"), sym("pp0"), 8, 0],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p0"), 5]]]
            ]
        ],
        [
            sym("let"),
            [[sym("span"), sym("i64"), [sym("-"), sym("mx"), sym("mn")]]],
            [
                sym("if"),
                [sym("<="), sym("sn"), 4096],
                [
                    sym("let*"),
                    [
                        [sym("sbuf"), sym("ptr"), [sym("alloca"), 16388]],
                        [sym("sbuf_i"), sym("i64"), [sym("ptr->i64"), sym("sbuf")]],
                        [sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("v")], 11]]],
                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("sel")], 11]]],
                        [sym("$x2"), sym("j"), 0, sym("k"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), sym("sn")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("r"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 0]]
                                ]
                            ],
                            [sym("if"), [sym("u>="), sym("r"), sym("vn")], [sym("tailcall"), "rt_prim_oob_val"]],
                            [
                                sym("$x9"),
                                [sym("x"), [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("vp"), sym("r"), 4, 0]]],
                                [sym("storex"), sym("i32"), sym("sbuf"), sym("k"), 4, 0, [sym("trunc"), sym("i32"), sym("r")]],
                                [
                                    sym("$x23"),
                                    sym("k"),
                                    [sym("select"), [sym("u<="), [sym("-"), sym("x"), sym("mn")], sym("span")], 1, 0]
                                ],
                                [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                            ]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("nb"), sym("i64"), [sym("shl"), sym("k"), 2]],
                            [sym("totb"), sym("i64"), [sym("and"), [sym("+"), [sym("+"), 16, sym("nb")], 7], -8]],
                            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
                            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                        ],
                        [sym("store"), sym("i64"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 184]],
                        [sym("store"), sym("i64"), sym("pp"), 8, sym("k")],
                        [
                            sym("if"),
                            [sym(">"), sym("nb"), 0],
                            [
                                sym("progn"),
                                [
                                    sym("store"),
                                    sym("i64"),
                                    [sym("i64->ptr"), [sym("+"), sym("p"), [sym("-"), sym("totb"), 8]]],
                                    0,
                                    0
                                ],
                                [
                                    sym("memcpy"),
                                    [sym("i64->ptr"), [sym("+"), sym("p"), 16]],
                                    [sym("i64->ptr"), sym("sbuf_i")],
                                    sym("nb")
                                ]
                            ]
                        ],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                    ]
                ],
                [
                    sym("let"),
                    [
                        [sym("vp0"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("v")], 11]]],
                        [sym("sp0"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("sel")], 11]]],
                        [sym("$x2"), sym("j"), 0, sym("k_tot"), 0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), sym("sn")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("r"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("sp0"), sym("j"), 4, 0]]
                                ]
                            ],
                            [sym("if"), [sym("u>="), sym("r"), sym("vn")], [sym("tailcall"), "rt_prim_oob_val"]],
                            [
                                sym("$x23"),
                                sym("k_tot"),
                                [
                                    sym("select"),
                                    [
                                        sym("u<="),
                                        [
                                            sym("-"),
                                            [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("vp0"), sym("r"), 4, 0]],
                                            sym("mn")
                                        ],
                                        sym("span")
                                    ],
                                    1,
                                    0
                                ]
                            ]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("k_tot"), 0],
                        [
                            sym("let*"),
                            [
                                [sym("p0"), sym("i64"), [sym("call"), "rt_alloc", 16]],
                                [sym("pp0"), sym("ptr"), [sym("i64->ptr"), sym("p0")]]
                            ],
                            [sym("store"), sym("i64"), sym("pp0"), 0, [sym("or"), [sym("shl"), 16, 8], 184]],
                            [sym("store"), sym("i64"), sym("pp0"), 8, 0],
                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("p0"), 5]]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [
                                sym("$x2"),
                                sym("totb"),
                                [sym("and"), [sym("+"), [sym("+"), 16, [sym("shl"), sym("k_tot"), 2]], 7], -8],
                                sym("p"),
                                [sym("call"), "rt_alloc", sym("totb")]
                            ],
                            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                            [sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("v")], 11]]],
                            [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("sel")], 11]]],
                            [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("p"), 16]]],
                            [sym("k"), sym("i64"), 0]
                        ],
                        [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 184], 8, sym("k_tot")],
                        [
                            sym("store"),
                            sym("i64"),
                            [sym("i64->ptr"), [sym("+"), sym("p"), [sym("-"), sym("totb"), 8]]],
                            0,
                            0
                        ],
                        [sym("set!"), sym("j"), 0],
                        [
                            sym("while"),
                            [sym("<"), sym("j"), sym("sn")],
                            [
                                sym("$x8"),
                                [
                                    sym("r"),
                                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 0]],
                                    sym("x"),
                                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("vp"), sym("r"), 4, 0]]
                                ],
                                [sym("storex"), sym("i32"), sym("dp"), sym("k"), 4, 0, [sym("trunc"), sym("i32"), sym("r")]],
                                [
                                    sym("$x23"),
                                    sym("k"),
                                    [sym("select"), [sym("u<="), [sym("-"), sym("x"), sym("mn")], sym("span")], 1, 0]
                                ],
                                [sym("if"), [sym("=="), sym("k"), sym("k_tot")], [sym("break")]]
                            ],
                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                        ],
                        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
                    ]
                ]
            ]
        ]
    ]]], [
        sym("routine"),
        "rt_b_f64_vec_dot_sel",
        [[sym("a"), sym("val")], [sym("b"), sym("val")], [sym("sel"), sym("val")]],
        sym("val"),
        [
            sym("$x9"),
            [
                sym("wa"),
                [sym("val->i64"), sym("a")],
                sym("wb"),
                [sym("val->i64"), sym("b")],
                sym("ws"),
                [sym("val->i64"), sym("sel")]
            ],
            [
                sym("$x16"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), sym("wa"), 7], 5],
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], -5], 248], 56]
                ],
                "rt_w1d_err_not_f64v_val",
                sym("wa")
            ],
            [
                sym("$x16"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), sym("wb"), 7], 5],
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], -5], 248], 56]
                ],
                "rt_w1d_err_not_f64v_val",
                sym("wb")
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 5],
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], -5], 248], 184]
                ],
                [sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("ws")]
            ],
            [
                sym("$x9"),
                [
                    sym("na"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 3],
                    sym("nb"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 3],
                    sym("sn"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 3]
                ],
                [
                    sym("if"),
                    [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                    [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, [sym("shr"), sym("sn"), 5]]]
                ],
                [
                    sym("let"),
                    [
                        [sym("ap"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wa"), 11]]],
                        [sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wb"), 11]]],
                        [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 11]]],
                        [
                            sym("$x2"),
                            sym("lim"),
                            [sym("select"), [sym("<"), sym("na"), sym("nb")], sym("na"), sym("nb")],
                            sym("j"),
                            0
                        ],
                        [sym("acc"), sym("f64"), 0.0]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("j"), sym("sn")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("r"),
                                    sym("i64"),
                                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("sp"), sym("j"), 4, 0]]
                                ]
                            ],
                            [sym("if"), [sym("u>="), sym("r"), sym("lim")], [sym("tailcall"), "rt_prim_oob_val"]],
                            [sym("set!"), sym("acc"), [83, sym("acc"), sym("r")]],
                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                        ]
                    ],
                    [sym("tailcall"), "rt_f64_box", sym("acc")]
                ]
            ]
        ]
    ]]

# Compact Group E bytes, vector, and SIMD routines (part 18).
# local
def xa_air_rt_w1d_bgrp_18():
    return [
        [
            sym("routine"),
            "rt_w1d_i32_mask_range_run",
            [
                [sym("vp"), sym("ptr")],
                [sym("dp"), sym("ptr")],
                [sym("$x7"), sym("lo"), sym("hi"), sym("mn"), sym("mx")],
                [sym("res"), sym("val")]
            ],
            sym("val"),
            [
                sym("$x8"),
                [
                    sym("cnt"),
                    [sym("-"), sym("hi"), sym("lo")],
                    sym("nb"),
                    [sym("shr"), [sym("+"), sym("cnt"), 7], 3]
                ],
                [
                    sym("$x11"),
                    [sym("or"), [sym("=="), sym("cnt"), 0], [sym(">"), sym("mn"), sym("mx")]],
                    [
                        sym("if"),
                        [sym(">"), sym("nb"), 0],
                        [sym("memset"), sym("dp"), [sym("trunc"), sym("i8"), 0], sym("nb")]
                    ],
                    [sym("ret"), sym("res")]
                ],
                [
                    sym("impl"),
                    [
                        sym("x86-64"),
                        [
                            sym("$x11"),
                            [
                                sym("!="),
                                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
                                0
                            ],
                            [
                                sym("call-void"),
                                "rt_w1x_i32_mask_range_avx",
                                sym("vp"),
                                sym("dp"),
                                sym("lo"),
                                sym("hi"),
                                sym("mn"),
                                sym("mx")
                            ],
                            [sym("ret"), sym("res")]
                        ]
                    ],
                    [
                        sym("aarch64"),
                        [
                            sym("call-void"),
                            "rt_w1x_i32_mask_range_avx",
                            sym("vp"),
                            sym("dp"),
                            sym("lo"),
                            sym("hi"),
                            sym("mn"),
                            sym("mx")
                        ],
                        [sym("ret"), sym("res")]
                    ]
                ],
                [
                    sym("$x9"),
                    [sym("span"), [sym("-"), sym("mx"), sym("mn")], sym("bi"), 0, sym("off"), 0],
                    [
                        sym("while"),
                        [sym("<"), sym("off"), sym("cnt")],
                        [
                            sym("$x9"),
                            [
                                sym("b"),
                                0,
                                sym("bit"),
                                0,
                                sym("lim"),
                                [
                                    sym("select"),
                                    [sym("<"), [sym("+"), sym("off"), 8], sym("cnt")],
                                    [sym("+"), sym("off"), 8],
                                    sym("cnt")
                                ]
                            ],
                            [
                                sym("while"),
                                [sym("<"), [sym("+"), sym("off"), sym("bit")], sym("lim")],
                                [
                                    sym("if"),
                                    [
                                        sym("u<="),
                                        [
                                            sym("-"),
                                            [
                                                sym("sext"),
                                                sym("i64"),
                                                [
                                                    sym("loadx"),
                                                    sym("i32"),
                                                    sym("vp"),
                                                    [sym("+"), sym("lo"), [sym("+"), sym("off"), sym("bit")]],
                                                    4,
                                                    0
                                                ]
                                            ],
                                            sym("mn")
                                        ],
                                        sym("span")
                                    ],
                                    [sym("set!"), sym("b"), [sym("or"), sym("b"), [sym("shl"), 1, sym("bit")]]]
                                ],
                                [sym("set!"), sym("bit"), [sym("+"), sym("bit"), 1]]
                            ],
                            [sym("storex"), sym("i8"), sym("dp"), sym("bi"), 1, 0, [sym("trunc"), sym("i8"), sym("b")]],
                            [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1]],
                            [sym("set!"), sym("off"), [sym("+"), sym("off"), 8]]
                        ]
                    ],
                    [sym("ret"), sym("res")]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_i32_mask_range_slow",
            [
                [sym("v"), sym("val")],
                [sym("lo"), sym("i64")],
                [sym("hi"), sym("i64")],
                [sym("mn"), sym("i64")],
                [sym("mx"), sym("i64")],
                [sym("nb"), sym("i64")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [
                    sym("call-void"),
                    "rt_w1d_sb_charge",
                    [sym("+"), 1, [sym("shr"), [sym("-"), sym("hi"), sym("lo")], 5]]
                ]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("totb"),
                        [sym("and"), [sym("+"), sym("nb"), 23], -8],
                        sym("p"),
                        [sym("call"), "rt_alloc", sym("totb")]
                    ],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
                ],
                [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 248], 8, sym("nb")],
                [
                    sym("if"),
                    [sym(">"), sym("nb"), 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("p"), [sym("-"), sym("totb"), 8]]],
                        0,
                        0
                    ]
                ],
                [
                    sym("tailcall"),
                    "rt_w1d_i32_mask_range_run",
                    [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("v")], 11]],
                    [sym("i64->ptr"), [sym("+"), sym("p"), 16]],
                    sym("lo"),
                    sym("hi"),
                    sym("mn"),
                    sym("mx"),
                    [sym("i64->val"), [sym("or"), sym("p"), 5]]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_i32_vec_mask_range",
            [
                [sym("v"), sym("val")],
                [sym("lo_v"), sym("val")],
                [sym("hi_v"), sym("val")],
                [sym("mn_v"), sym("val")],
                [sym("mx_v"), sym("val")]
            ],
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("wv"),
                    [sym("val->i64"), sym("v")],
                    sym("wlo"),
                    [sym("val->i64"), sym("lo_v")],
                    sym("whi"),
                    [sym("val->i64"), sym("hi_v")],
                    sym("wmn"),
                    [sym("val->i64"), sym("mn_v")],
                    sym("wmx"),
                    [sym("val->i64"), sym("mx_v")]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wv"), 7], 5],
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wv")], -5], 248], 184]
                    ],
                    [sym("tailcall"), "rt_w1d_err_not_i32v_val", sym("wv")]
                ],
                [
                    sym("$x12"),
                    [
                        sym("and"),
                        [sym("or"), [sym("or"), sym("wlo"), sym("whi")], [sym("or"), sym("wmn"), sym("wmx")]],
                        7
                    ],
                    [sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                [
                    sym("$x9"),
                    [
                        sym("n"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wv")], 3],
                        sym("lo"),
                        [sym("sar"), sym("wlo"), 3],
                        sym("hi"),
                        [sym("sar"), sym("whi"), 3],
                        sym("mn"),
                        [sym("sar"), sym("wmn"), 3],
                        sym("mx"),
                        [sym("sar"), sym("wmx"), 3]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("lo"), 0],
                            [sym("<"), sym("hi"), sym("lo")],
                            [sym(">"), sym("hi"), sym("n")]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("mn"), -2147483648],
                            [sym(">"), sym("mn"), 2147483647],
                            [sym("<"), sym("mx"), -2147483648],
                            [sym(">"), sym("mx"), 2147483647]
                        ],
                        [sym("tailcall"), "rt_w1d_err_i32_rng_val"]
                    ],
                    [
                        sym("$x8"),
                        [
                            sym("nb"),
                            [sym("shr"), [sym("+"), [sym("-"), sym("hi"), sym("lo")], 7], 3],
                            sym("totb"),
                            [sym("and"), [sym("+"), sym("nb"), 23], -8],
                            sym("cur"),
                            [sym("hp-get")],
                            sym("nxt"),
                            [sym("+"), sym("cur"), sym("totb")]
                        ],
                        [
                            sym("if"),
                            [
                                sym("and"),
                                [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                                [sym("u<"), sym("totb"), 262144],
                                [sym("u>="), sym("nxt"), sym("cur")],
                                [sym("u<="), sym("nxt"), [sym("hl-get")]]
                            ],
                            [
                                sym("let"),
                                [[sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]]],
                                [sym("hp-set"), sym("nxt")],
                                [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 248], 8, sym("nb")],
                                [
                                    sym("if"),
                                    [sym(">"), sym("nb"), 0],
                                    [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0]
                                ],
                                [
                                    sym("tailcall"),
                                    "rt_w1d_i32_mask_range_run",
                                    [sym("i64->ptr"), [sym("+"), sym("wv"), 11]],
                                    [sym("i64->ptr"), [sym("+"), sym("cur"), 16]],
                                    sym("lo"),
                                    sym("hi"),
                                    sym("mn"),
                                    sym("mx"),
                                    [sym("i64->val"), [sym("or"), sym("cur"), 5]]
                                ]
                            ]
                        ],
                        [
                            sym("tailcall"),
                            "rt_w1d_i32_mask_range_slow",
                            sym("v"),
                            sym("lo"),
                            sym("hi"),
                            sym("mn"),
                            sym("mx"),
                            sym("nb")
                        ]
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_f64_mask_range",
            10,
            [
                [sym("vp"), sym("ptr")],
                [sym("mp"), sym("ptr")],
                [sym("dp"), sym("ptr")],
                [sym("lo"), sym("i64")],
                [sym("vn"), sym("i64")],
                [sym("nb"), sym("i64")],
                [sym("mn"), sym("f64")],
                [sym("mx"), sym("f64")]
            ],
            [
                sym("tailcall"),
                "rt_w1x_f64_mask_range_avx",
                sym("vp"),
                sym("mp"),
                sym("dp"),
                sym("lo"),
                sym("vn"),
                sym("nb"),
                sym("mn"),
                sym("mx")
            ],
            [
                sym("let*"),
                [
                    [sym("x"), sym("f64"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0]],
                    [
                        sym("ok"),
                        sym("i64"),
                        [
                            sym("and"),
                            [sym("select"), [sym("f>="), sym("x"), sym("mn")], 1, 0],
                            [sym("select"), [sym("f<="), sym("x"), sym("mx")], 1, 0]
                        ]
                    ]
                ],
                [sym("set!"), sym("ow"), [sym("$x20"), sym("ow"), sym("ok"), sym("tz")]]
            ],
            [
                sym("let"),
                [[sym("x"), sym("f64"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0]]],
                [
                    sym("set!"),
                    sym("ob"),
                    [
                        sym("$x20"),
                        sym("ob"),
                        [
                            sym("and"),
                            [sym("select"), [sym("f>="), sym("x"), sym("mn")], 1, 0],
                            [sym("select"), [sym("f<="), sym("x"), sym("mx")], 1, 0]
                        ],
                        sym("tz")
                    ]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_f64_mask_lt",
            10,
            [
                [sym("vp"), sym("ptr")],
                [sym("mp"), sym("ptr")],
                [sym("dp"), sym("ptr")],
                [sym("lo"), sym("i64")],
                [sym("vn"), sym("i64")],
                [sym("nb"), sym("i64")],
                [sym("mx"), sym("f64")]
            ],
            [
                sym("tailcall"),
                "rt_w1x_f64_mask_lt_avx",
                sym("vp"),
                sym("mp"),
                sym("dp"),
                sym("lo"),
                sym("vn"),
                sym("nb"),
                sym("mx")
            ],
            [
                sym("$x9"),
                [
                    sym("ok"),
                    [
                        sym("select"),
                        [sym("f<"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0], sym("mx")],
                        1,
                        0
                    ]
                ],
                [sym("set!"), sym("ow"), [sym("$x20"), sym("ow"), sym("ok"), sym("tz")]]
            ],
            [
                sym("set!"),
                sym("ob"),
                [
                    sym("$x20"),
                    sym("ob"),
                    [
                        sym("select"),
                        [sym("f<"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0], sym("mx")],
                        1,
                        0
                    ],
                    sym("tz")
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_f64_mask_gt",
            10,
            [
                [sym("vp"), sym("ptr")],
                [sym("mp"), sym("ptr")],
                [sym("dp"), sym("ptr")],
                [sym("lo"), sym("i64")],
                [sym("vn"), sym("i64")],
                [sym("nb"), sym("i64")],
                [sym("mn"), sym("f64")]
            ],
            [
                sym("tailcall"),
                "rt_w1x_f64_mask_gt_avx",
                sym("vp"),
                sym("mp"),
                sym("dp"),
                sym("lo"),
                sym("vn"),
                sym("nb"),
                sym("mn")
            ],
            [
                sym("$x9"),
                [
                    sym("ok"),
                    [
                        sym("select"),
                        [sym("f>"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0], sym("mn")],
                        1,
                        0
                    ]
                ],
                [sym("set!"), sym("ow"), [sym("$x20"), sym("ow"), sym("ok"), sym("tz")]]
            ],
            [
                sym("set!"),
                sym("ob"),
                [
                    sym("$x20"),
                    sym("ob"),
                    [
                        sym("select"),
                        [sym("f>"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0], sym("mn")],
                        1,
                        0
                    ],
                    sym("tz")
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_f64_mask_filter_slow",
            [
                [sym("v"), sym("val")],
                [sym("mask"), sym("val")],
                [sym("lo"), sym("i64")],
                [sym("vn"), sym("i64")],
                [sym("nb"), sym("i64")],
                [sym("op"), sym("i64")],
                [sym("mn"), sym("f64")],
                [sym("mx"), sym("f64")]
            ],
            sym("->"),
            [sym("val")],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, sym("nb")]]
            ],
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("totb"),
                        [sym("and"), [sym("+"), sym("nb"), 23], -8],
                        sym("p"),
                        [sym("call"), "rt_alloc", sym("totb")]
                    ],
                    [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
                    [sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("v")], 11]]],
                    [sym("mp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), [sym("val->i64"), sym("mask")], 11]]],
                    [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("p"), 16]]]
                ],
                [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 248], 8, sym("nb")],
                [
                    sym("if"),
                    [sym(">"), sym("nb"), 0],
                    [
                        sym("store"),
                        sym("i64"),
                        [sym("i64->ptr"), [sym("+"), sym("p"), [sym("-"), sym("totb"), 8]]],
                        0,
                        0
                    ]
                ],
                [
                    sym("if"),
                    [sym("=="), sym("op"), 0],
                    [
                        sym("call-void"),
                        "rt_w1d_f64_mask_range",
                        sym("vp"),
                        sym("mp"),
                        sym("dp"),
                        sym("lo"),
                        sym("vn"),
                        sym("nb"),
                        sym("mn"),
                        sym("mx")
                    ],
                    [
                        sym("if"),
                        [sym("=="), sym("op"), 1],
                        [
                            sym("call-void"),
                            "rt_w1d_f64_mask_lt",
                            sym("vp"),
                            sym("mp"),
                            sym("dp"),
                            sym("lo"),
                            sym("vn"),
                            sym("nb"),
                            sym("mx")
                        ],
                        [
                            sym("call-void"),
                            "rt_w1d_f64_mask_gt",
                            sym("vp"),
                            sym("mp"),
                            sym("dp"),
                            sym("lo"),
                            sym("vn"),
                            sym("nb"),
                            sym("mn")
                        ]
                    ]
                ],
                [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5]]]
            ]
        ]
    ]

# Compact Group E bytes, vector, and SIMD routines (part 19).
# local
def xa_air_rt_w1d_bgrp_19():
    return [[
        sym("routine"),
        "rt_b_f64_vec_mask_filter",
        [
            [sym("v"), sym("val")],
            [sym("mask"), sym("val")],
            [sym("lo_v"), sym("val")],
            [sym("op_v"), sym("val")],
            [sym("mn_v"), sym("val")],
            [sym("mx_v"), sym("val")]
        ],
        sym("val"),
        [
            sym("$x9"),
            [
                sym("wv"),
                [sym("val->i64"), sym("v")],
                sym("wm"),
                [sym("val->i64"), sym("mask")],
                sym("wlo"),
                [sym("val->i64"), sym("lo_v")],
                sym("wop"),
                [sym("val->i64"), sym("op_v")]
            ],
            [
                sym("if"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), sym("wv"), 7], 5],
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wv")], -5], 248], 56]
                ],
                [sym("tailcall"), "rt_w1d_err_not_f64v_val", sym("wv")]
            ],
            [
                sym("$x16"),
                [
                    sym("or"),
                    [sym("!="), [sym("and"), sym("wm"), 7], 5],
                    [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wm")], -5], 248], 248]
                ],
                "rt_w1d_err_not_u8v_val",
                sym("wm")
            ],
            [
                sym("$x12"),
                [sym("and"), [sym("or"), sym("wlo"), sym("wop")], 7],
                [sym("tailcall"), "rt_w1d_err_not_num_val"]
            ],
            [
                sym("let*"),
                [
                    [sym("mn"), sym("f64"), [sym("call"), "rt_w1d_val_to_f64", sym("mn_v")]],
                    [sym("mx"), sym("f64"), [sym("call"), "rt_w1d_val_to_f64", sym("mx_v")]],
                    [
                        sym("$x2"),
                        sym("vn"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wv")], 3],
                        sym("nb"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wm")], 3],
                        sym("lo"),
                        [sym("sar"), sym("wlo"), 3],
                        sym("op"),
                        [sym("sar"), sym("wop"), 3]
                    ]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("<"), sym("lo"), 0],
                        [sym(">"), sym("lo"), sym("vn")],
                        [sym("<"), sym("op"), 0],
                        [sym(">"), sym("op"), 2]
                    ],
                    [sym("tailcall"), "rt_prim_oob_val"]
                ],
                [
                    sym("$x8"),
                    [
                        sym("totb"),
                        [sym("and"), [sym("+"), sym("nb"), 23], -8],
                        sym("cur"),
                        [sym("hp-get")],
                        sym("nxt"),
                        [sym("+"), sym("cur"), sym("totb")]
                    ],
                    [
                        sym("if"),
                        [
                            sym("and"),
                            [sym("!="), [sym("tc-load"), sym("sandbox")], 2],
                            [sym("u<"), sym("totb"), 262144],
                            [sym("u>="), sym("nxt"), sym("cur")],
                            [sym("u<="), sym("nxt"), [sym("hl-get")]]
                        ],
                        [
                            sym("let"),
                            [
                                [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("cur")]],
                                [sym("vp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wv"), 11]]],
                                [sym("mp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wm"), 11]]],
                                [sym("dp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("cur"), 16]]]
                            ],
                            [sym("hp-set"), sym("nxt")],
                            [sym("$x3"), sym("pp"), 0, [sym("or"), [sym("shl"), sym("totb"), 8], 248], 8, sym("nb")],
                            [
                                sym("if"),
                                [sym(">"), sym("nb"), 0],
                                [sym("store"), sym("i64"), [sym("i64->ptr"), sym("nxt")], -8, 0]
                            ],
                            [
                                sym("if"),
                                [sym("=="), sym("op"), 0],
                                [
                                    sym("call-void"),
                                    "rt_w1d_f64_mask_range",
                                    sym("vp"),
                                    sym("mp"),
                                    sym("dp"),
                                    sym("lo"),
                                    sym("vn"),
                                    sym("nb"),
                                    sym("mn"),
                                    sym("mx")
                                ],
                                [
                                    sym("if"),
                                    [sym("=="), sym("op"), 1],
                                    [
                                        sym("call-void"),
                                        "rt_w1d_f64_mask_lt",
                                        sym("vp"),
                                        sym("mp"),
                                        sym("dp"),
                                        sym("lo"),
                                        sym("vn"),
                                        sym("nb"),
                                        sym("mx")
                                    ],
                                    [
                                        sym("call-void"),
                                        "rt_w1d_f64_mask_gt",
                                        sym("vp"),
                                        sym("mp"),
                                        sym("dp"),
                                        sym("lo"),
                                        sym("vn"),
                                        sym("nb"),
                                        sym("mn")
                                    ]
                                ]
                            ],
                            [sym("ret"), [sym("i64->val"), [sym("or"), sym("cur"), 5]]]
                        ]
                    ],
                    [
                        sym("tailcall"),
                        "rt_w1d_f64_mask_filter_slow",
                        sym("v"),
                        sym("mask"),
                        sym("lo"),
                        sym("vn"),
                        sym("nb"),
                        sym("op"),
                        sym("mn"),
                        sym("mx")
                    ]
                ]
            ]
        ]
    ], [sym("routine"), "rt_b_f64_vec_mask_dot", [
        [sym("a"), sym("val")],
        [sym("b"), sym("val")],
        [sym("mask"), sym("val")],
        [sym("lo_v"), sym("val")]
    ], sym("val"), [
        sym("$x9"),
        [
            sym("wa"),
            [sym("val->i64"), sym("a")],
            sym("wb"),
            [sym("val->i64"), sym("b")],
            sym("wm"),
            [sym("val->i64"), sym("mask")],
            sym("wlo"),
            [sym("val->i64"), sym("lo_v")]
        ],
        [
            sym("$x16"),
            [
                sym("or"),
                [sym("!="), [sym("and"), sym("wa"), 7], 5],
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], -5], 248], 56],
                [sym("!="), [sym("and"), sym("wb"), 7], 5],
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], -5], 248], 56]
            ],
            "rt_w1d_err_not_f64v_val",
            sym("wa")
        ],
        [
            sym("$x16"),
            [
                sym("or"),
                [sym("!="), [sym("and"), sym("wm"), 7], 5],
                [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wm")], -5], 248], 248]
            ],
            "rt_w1d_err_not_u8v_val",
            sym("wm")
        ],
        [
            sym("if"),
            [sym("!="), [sym("and"), sym("wlo"), 7], 0],
            [sym("tailcall"), "rt_w1d_err_not_num_val"]
        ],
        [
            sym("$x9"),
            [
                sym("na"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 3],
                sym("nb_v"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 3],
                sym("nb"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wm")], 3],
                sym("lo"),
                [sym("sar"), sym("wlo"), 3]
            ],
            [sym("if"), [sym("<"), sym("lo"), 0], [sym("tailcall"), "rt_prim_oob_val"]],
            [
                sym("if"),
                [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), 1, sym("nb")]]
            ],
            [
                sym("let"),
                [
                    [sym("ap"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wa"), 11]]],
                    [sym("bp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wb"), 11]]],
                    [sym("mp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wm"), 11]]],
                    [
                        sym("$x2"),
                        sym("lim"),
                        [sym("select"), [sym("<"), sym("na"), sym("nb_v")], sym("na"), sym("nb_v")],
                        sym("nb8"),
                        [sym("and"), sym("nb"), -8],
                        sym("bi"),
                        0
                    ],
                    [sym("acc"), sym("f64"), 0.0]
                ],
                [
                    sym("if"),
                    [
                        sym("and"),
                        [sym("<="), sym("lo"), sym("lim")],
                        [sym("<="), [sym("shl"), sym("nb8"), 3], [sym("-"), sym("lim"), sym("lo")]]
                    ],
                    [
                        sym("let"),
                        [[sym("acc0"), sym("f64"), 0.0], [sym("acc1"), sym("f64"), 0.0]],
                        [
                            sym("while"),
                            [sym("<"), sym("bi"), sym("nb8")],
                            [
                                sym("$x9"),
                                [sym("mw"), [sym("$x6"), [sym("+"), [sym("ptr->i64"), sym("mp")], sym("bi")], 0]],
                                [
                                    sym("$x12"),
                                    sym("mw"),
                                    [
                                        sym("$x9"),
                                        [sym("base"), [sym("+"), sym("lo"), [sym("shl"), sym("bi"), 3]]],
                                        [
                                            sym("while"),
                                            [sym("!="), sym("mw"), 0],
                                            [
                                                sym("$x8"),
                                                [
                                                    sym("tz0"),
                                                    [sym("ctz"), sym("mw")],
                                                    sym("m1"),
                                                    [sym("and"), sym("mw"), [sym("-"), sym("mw"), 1]],
                                                    sym("i0"),
                                                    [sym("+"), sym("base"), sym("tz0")]
                                                ],
                                                [sym("set!"), sym("acc0"), [83, sym("acc0"), sym("i0")]],
                                                [sym("$x13"), sym("m1"), [sym("break")]],
                                                [
                                                    sym("$x8"),
                                                    [sym("tz1"), [sym("ctz"), sym("m1")], sym("i1"), [sym("+"), sym("base"), sym("tz1")]],
                                                    [
                                                        sym("$x10"),
                                                        sym("acc1"),
                                                        [83, sym("acc1"), sym("i1")],
                                                        sym("mw"),
                                                        [sym("and"), sym("m1"), [sym("-"), sym("m1"), 1]]
                                                    ]
                                                ]
                                            ]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("$x23"), sym("bi"), 8]
                        ],
                        [sym("set!"), sym("acc"), [sym("fadd"), sym("acc0"), sym("acc1")]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("bi"), sym("nb8")],
                        [
                            sym("$x9"),
                            [sym("mw"), [sym("$x6"), [sym("+"), [sym("ptr->i64"), sym("mp")], sym("bi")], 0]],
                            [
                                sym("$x12"),
                                sym("mw"),
                                [
                                    sym("$x9"),
                                    [sym("base"), [sym("+"), sym("lo"), [sym("shl"), sym("bi"), 3]]],
                                    [
                                        sym("while"),
                                        [sym("!="), sym("mw"), 0],
                                        [
                                            sym("$x8"),
                                            [sym("tz"), [sym("ctz"), sym("mw")], sym("idx"), [sym("+"), sym("base"), sym("tz")]],
                                            [sym("if"), [sym("u>="), sym("idx"), sym("lim")], [sym("tailcall"), "rt_prim_oob_val"]],
                                            [
                                                sym("$x10"),
                                                sym("acc"),
                                                [83, sym("acc"), sym("idx")],
                                                sym("mw"),
                                                [sym("and"), sym("mw"), [sym("-"), sym("mw"), 1]]
                                            ]
                                        ]
                                    ]
                                ]
                            ]
                        ],
                        [sym("$x23"), sym("bi"), 8]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("bi"), sym("nb")],
                    [
                        sym("let"),
                        [
                            [
                                sym("mb"),
                                sym("i64"),
                                [sym("zext"), sym("i64"), [sym("loadx"), sym("i8"), sym("mp"), sym("bi"), 1, 0]]
                            ]
                        ],
                        [
                            sym("$x12"),
                            sym("mb"),
                            [
                                sym("$x9"),
                                [sym("base"), [sym("+"), sym("lo"), [sym("shl"), sym("bi"), 3]]],
                                [
                                    sym("while"),
                                    [sym("!="), sym("mb"), 0],
                                    [
                                        sym("$x8"),
                                        [sym("tz"), [sym("ctz"), sym("mb")], sym("idx"), [sym("+"), sym("base"), sym("tz")]],
                                        [sym("if"), [sym("u>="), sym("idx"), sym("lim")], [sym("tailcall"), "rt_prim_oob_val"]],
                                        [
                                            sym("$x10"),
                                            sym("acc"),
                                            [83, sym("acc"), sym("idx")],
                                            sym("mb"),
                                            [sym("and"), sym("mb"), [sym("-"), sym("mb"), 1]]
                                        ]
                                    ]
                                ]
                            ]
                        ]
                    ],
                    [sym("set!"), sym("bi"), [sym("+"), sym("bi"), 1]]
                ],
                [sym("tailcall"), "rt_f64_box", sym("acc")]
            ]
        ]
    ]]]

# Compact Group E bytes, vector, and SIMD routines (part 20).
# local
def xa_air_rt_w1d_bgrp_20():
    return [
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
                    [sym("$x2"), sym("lim16"), [sym("and"), sym("dim"), -16], sym("j"), 0, sym("k"), 0],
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
                                        sym("fma"),
                                        [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pq"), sym("j"), 4, 0]],
                                        [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pr"), sym("j"), 4, 0]],
                                        [sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8, 0]
                                    ]
                                ]
                            ]
                        ],
                        [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                    ],
                    [sym("$x10"), sym("pq"), [sym("ptr+"), sym("pq"), 64], sym("pr"), [sym("ptr+"), sym("pr"), 64]],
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
                                            sym("fma"),
                                            [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pq"), sym("j"), 4, 0]],
                                            [sym("f32->f64"), [sym("loadx"), sym("f32"), sym("pr"), sym("j"), 4, 0]],
                                            [sym("loadx"), sym("f64"), sym("acc"), sym("j"), 8, 0]
                                        ]
                                    ]
                                ]
                            ],
                            [sym("set!"), sym("j"), [sym("+"), sym("j"), 1]]
                        ],
                        [sym("$x10"), sym("pq"), [sym("ptr+"), sym("pq"), 32], sym("pr"), [sym("ptr+"), sym("pr"), 32]],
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

# Compact Group E bytes, vector, and SIMD routines (part 21).
# local
def xa_air_rt_w1d_bgrp_21():
    return [[sym("routine"), "rt_w1d_f32_dots", [
        [sym("qp"), sym("i64")],
        [sym("fp"), sym("i64")],
        [sym("dim"), sym("i64")],
        [sym("rs"), sym("i64")],
        [sym("idp"), sym("i64")],
        [sym("start"), sym("i64")],
        [sym("cnt"), sym("i64")],
        [sym("op"), sym("i64")]
    ], sym("->"), None, [sym("attrs"), sym("noguard")], [sym("impl"), [sym("x86-64"), [
        sym("$x9"),
        [
            sym("has"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0],
            sym("rb4"),
            [sym("shl"), sym("rs"), 2],
            sym("lim16"),
            [sym("and"), sym("dim"), -16],
            sym("i"),
            0
        ],
        [
            sym("if"),
            [sym("=="), sym("has"), 0],
            [
                sym("progn"),
                [
                    sym("while"),
                    [sym("<"), sym("i"), sym("cnt")],
                    [
                        sym("let"),
                        [
                            [
                                sym("r"),
                                sym("i64"),
                                [
                                    sym("if"),
                                    [sym("=="), sym("idp"), 0],
                                    [sym("+"), sym("start"), sym("i")],
                                    [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("idp")], sym("i"), 4, 0]]
                                ]
                            ]
                        ],
                        [
                            sym("storex"),
                            sym("f64"),
                            [sym("i64->ptr"), sym("op")],
                            sym("i"),
                            8,
                            0,
                            [
                                sym("call"),
                                "rt_w1d_f32_dot32_sc",
                                sym("qp"),
                                [sym("+"), sym("fp"), [sym("*"), sym("r"), sym("rb4")]],
                                sym("dim")
                            ]
                        ]
                    ],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ],
                [sym("ret")]
            ]
        ],
        [
            sym("$x16"),
            [sym("=="), sym("idp"), 0],
            "rt_w1d_f32_dots_seq_x64",
            sym("qp"),
            [sym("+"), sym("fp"), [sym("*"), sym("start"), sym("rb4")]],
            sym("dim"),
            sym("rb4"),
            sym("cnt"),
            sym("op")
        ],
        [
            sym("while"),
            [sym("<"), sym("i"), sym("cnt")],
            [
                sym("let*"),
                [
                    [
                        sym("$x2"),
                        sym("i1"),
                        [sym("select"), [sym("<"), [sym("+"), sym("i"), 1], sym("cnt")], [sym("+"), sym("i"), 1], sym("i")],
                        sym("i2"),
                        [sym("select"), [sym("<"), [sym("+"), sym("i"), 2], sym("cnt")], [sym("+"), sym("i"), 2], sym("i1")],
                        sym("i3"),
                        [sym("select"), [sym("<"), [sym("+"), sym("i"), 3], sym("cnt")], [sym("+"), sym("i"), 3], sym("i2")]
                    ],
                    [-72, sym("r0"), sym("i"), sym("r1"), sym("i1"), sym("r2"), sym("i2"), sym("r3"), sym("i3")],
                    [-73, sym("pa"), sym("r0"), sym("pb"), sym("r1"), sym("pc"), sym("r2"), sym("pd"), sym("r3")],
                    [sym("pq"), sym("ptr"), [sym("i64->ptr"), sym("qp")]],
                    [sym("a0"), [sym("vec"), sym("f32"), 8], [sym("vzero"), [sym("vec"), sym("f32"), 8]]],
                    [sym("a1"), [sym("vec"), sym("f32"), 8], [sym("vzero"), [sym("vec"), sym("f32"), 8]]],
                    [sym("b0"), [sym("vec"), sym("f32"), 8], [sym("vzero"), [sym("vec"), sym("f32"), 8]]],
                    [sym("b1"), [sym("vec"), sym("f32"), 8], [sym("vzero"), [sym("vec"), sym("f32"), 8]]],
                    [sym("c0"), [sym("vec"), sym("f32"), 8], [sym("vzero"), [sym("vec"), sym("f32"), 8]]],
                    [sym("c1"), [sym("vec"), sym("f32"), 8], [sym("vzero"), [sym("vec"), sym("f32"), 8]]],
                    [sym("d0"), [sym("vec"), sym("f32"), 8], [sym("vzero"), [sym("vec"), sym("f32"), 8]]],
                    [sym("d1"), [sym("vec"), sym("f32"), 8], [sym("vzero"), [sym("vec"), sym("f32"), 8]]],
                    [sym("k"), sym("i64"), 0],
                    [sym("da"), sym("f64"), [sym("f"), 0.0]],
                    [sym("db"), sym("f64"), [sym("f"), 0.0]],
                    [sym("dc"), sym("f64"), [sym("f"), 0.0]],
                    [sym("dd"), sym("f64"), [sym("f"), 0.0]]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("k"), sym("lim16")],
                    [
                        sym("let"),
                        [
                            [sym("q0"), [sym("vec"), sym("f32"), 8], [sym("vload"), [sym("vec"), sym("f32"), 8], sym("pq"), 0]],
                            [sym("q1"), [sym("vec"), sym("f32"), 8], [sym("vload"), [sym("vec"), sym("f32"), 8], sym("pq"), 32]]
                        ],
                        [
                            -53,
                            sym("a0"),
                            sym("a1"),
                            sym("pa"),
                            sym("b0"),
                            sym("b1"),
                            sym("pb"),
                            sym("c0"),
                            sym("c1"),
                            sym("pc"),
                            sym("d0"),
                            sym("d1"),
                            sym("pd")
                        ]
                    ],
                    [
                        sym("$x10"),
                        sym("pq"),
                        [sym("ptr+"), sym("pq"), 64],
                        sym("pa"),
                        [sym("ptr+"), sym("pa"), 64],
                        sym("pb"),
                        [sym("ptr+"), sym("pb"), 64],
                        sym("pc"),
                        [sym("ptr+"), sym("pc"), 64],
                        sym("pd"),
                        [sym("ptr+"), sym("pd"), 64]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 16]]
                ],
                [
                    sym("if"),
                    [sym("<="), [sym("+"), sym("k"), 8], sym("dim")],
                    [
                        sym("let"),
                        [[sym("q0"), [sym("vec"), sym("f32"), 8], [sym("vload"), [sym("vec"), sym("f32"), 8], sym("pq"), 0]]],
                        [-76, sym("a0"), sym("pa"), sym("b0"), sym("pb"), sym("c0"), sym("pc"), sym("d0"), sym("pd")],
                        [
                            sym("$x10"),
                            sym("pq"),
                            [sym("ptr+"), sym("pq"), 32],
                            sym("pa"),
                            [sym("ptr+"), sym("pa"), 32],
                            sym("pb"),
                            [sym("ptr+"), sym("pb"), 32],
                            sym("pc"),
                            [sym("ptr+"), sym("pc"), 32],
                            sym("pd"),
                            [sym("ptr+"), sym("pd"), 32]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                    ]
                ],
                [
                    sym("let*"),
                    [
                        [
                            -52,
                            sym("sa"),
                            sym("a0"),
                            sym("a1"),
                            sym("wa"),
                            sym("la"),
                            sym("ha"),
                            sym("sb"),
                            sym("b0"),
                            sym("b1"),
                            sym("wb"),
                            sym("lb"),
                            sym("hb"),
                            sym("sc"),
                            sym("c0"),
                            sym("c1"),
                            sym("wc"),
                            sym("lc"),
                            sym("hc"),
                            sym("sd"),
                            sym("d0"),
                            sym("d1"),
                            sym("wd"),
                            sym("ld"),
                            sym("hd")
                        ]
                    ],
                    [sym("vzeroupper")],
                    [
                        sym("let"),
                        [
                            [sym("hva"), [sym("vec"), sym("f64"), 2], [sym("vadd"), sym("la"), sym("ha")]],
                            [sym("hvb"), [sym("vec"), sym("f64"), 2], [sym("vadd"), sym("lb"), sym("hb")]],
                            [sym("hvc"), [sym("vec"), sym("f64"), 2], [sym("vadd"), sym("lc"), sym("hc")]],
                            [sym("hvd"), [sym("vec"), sym("f64"), 2], [sym("vadd"), sym("ld"), sym("hd")]]
                        ],
                        [-74, sym("da"), sym("hva"), sym("db"), sym("hvb"), sym("dc"), sym("hvc"), sym("dd"), sym("hvd")]
                    ]
                ],
                [
                    sym("while"),
                    [sym("<"), sym("k"), sym("dim")],
                    [
                        sym("let"),
                        [[sym("qv"), sym("f64"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("pq"), 0]]]],
                        [-67, sym("da"), sym("pa"), sym("db"), sym("pb"), sym("dc"), sym("pc"), sym("dd"), sym("pd")]
                    ],
                    [
                        sym("$x10"),
                        sym("pq"),
                        [sym("ptr+"), sym("pq"), 4],
                        sym("pa"),
                        [sym("ptr+"), sym("pa"), 4],
                        sym("pb"),
                        [sym("ptr+"), sym("pb"), 4],
                        sym("pc"),
                        [sym("ptr+"), sym("pc"), 4],
                        sym("pd"),
                        [sym("ptr+"), sym("pd"), 4]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                ],
                [sym("storex"), sym("f64"), [sym("i64->ptr"), sym("op")], sym("i3"), 8, 0, sym("dd")],
                [sym("storex"), sym("f64"), [sym("i64->ptr"), sym("op")], sym("i2"), 8, 0, sym("dc")],
                [sym("storex"), sym("f64"), [sym("i64->ptr"), sym("op")], sym("i1"), 8, 0, sym("db")],
                [sym("storex"), sym("f64"), [sym("i64->ptr"), sym("op")], sym("i"), 8, 0, sym("da")],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 4]]
            ]
        ],
        [sym("ret")]
    ]], [104], [
        sym("aarch64"),
        [
            sym("$x9"),
            [sym("rb4"), [sym("shl"), sym("rs"), 2], sym("lim16"), [sym("and"), sym("dim"), -16], sym("i"), 0],
            [
                sym("while"),
                [sym("<"), sym("i"), sym("cnt")],
                [
                    sym("let*"),
                    [
                        [
                            sym("r"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), sym("idp"), 0],
                                [sym("+"), sym("start"), sym("i")],
                                [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("idp")], sym("i"), 4, 0]]
                            ]
                        ],
                        [sym("pa"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("fp"), [sym("*"), sym("r"), sym("rb4")]]]],
                        [sym("pq"), sym("ptr"), [sym("i64->ptr"), sym("qp")]],
                        [sym("n0"), [sym("vec"), sym("f32"), 4], [sym("vzero"), [sym("vec"), sym("f32"), 4]]],
                        [sym("n1"), [sym("vec"), sym("f32"), 4], [sym("vzero"), [sym("vec"), sym("f32"), 4]]],
                        [sym("n2"), [sym("vec"), sym("f32"), 4], [sym("vzero"), [sym("vec"), sym("f32"), 4]]],
                        [sym("n3"), [sym("vec"), sym("f32"), 4], [sym("vzero"), [sym("vec"), sym("f32"), 4]]],
                        [sym("k"), sym("i64"), 0],
                        [sym("d"), sym("f64"), [sym("f"), 0.0]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("k"), sym("lim16")],
                        [-62, sym("n0"), 0, sym("n1"), 16, sym("n2"), 32, sym("n3"), 48],
                        [sym("$x10"), sym("pq"), [sym("ptr+"), sym("pq"), 64], sym("pa"), [sym("ptr+"), sym("pa"), 64]],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 16]]
                    ],
                    [
                        sym("if"),
                        [sym("<="), [sym("+"), sym("k"), 8], sym("dim")],
                        [
                            sym("progn"),
                            [-62, sym("n0"), 0, sym("n1"), 16],
                            [sym("$x10"), sym("pq"), [sym("ptr+"), sym("pq"), 32], sym("pa"), [sym("ptr+"), sym("pa"), 32]],
                            [sym("set!"), sym("k"), [sym("+"), sym("k"), 8]]
                        ]
                    ],
                    [
                        sym("let*"),
                        [
                            [sym("lo"), [sym("vec"), sym("f32"), 4], [sym("vadd"), sym("n0"), sym("n2")]],
                            [sym("hi"), [sym("vec"), sym("f32"), 4], [sym("vadd"), sym("n1"), sym("n3")]],
                            [
                                sym("w01"),
                                [sym("vec"), sym("f64"), 2],
                                [
                                    sym("vadd"),
                                    [
                                        sym("vwiden"),
                                        [sym("vec"), sym("f64"), 2],
                                        [sym("vget"), [sym("vec"), sym("f32"), 2], sym("lo"), 0]
                                    ],
                                    [
                                        sym("vwiden"),
                                        [sym("vec"), sym("f64"), 2],
                                        [sym("vget"), [sym("vec"), sym("f32"), 2], sym("hi"), 0]
                                    ]
                                ]
                            ],
                            [
                                sym("w23"),
                                [sym("vec"), sym("f64"), 2],
                                [
                                    sym("vadd"),
                                    [
                                        sym("vwiden"),
                                        [sym("vec"), sym("f64"), 2],
                                        [sym("vget"), [sym("vec"), sym("f32"), 2], sym("lo"), 1]
                                    ],
                                    [
                                        sym("vwiden"),
                                        [sym("vec"), sym("f64"), 2],
                                        [sym("vget"), [sym("vec"), sym("f32"), 2], sym("hi"), 1]
                                    ]
                                ]
                            ],
                            [sym("h"), [sym("vec"), sym("f64"), 2], [sym("vadd"), sym("w01"), sym("w23")]]
                        ],
                        [-74, sym("d"), sym("h")]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("k"), sym("dim")],
                        [
                            sym("$x10"),
                            sym("d"),
                            [
                                sym("fadd"),
                                sym("d"),
                                [
                                    sym("fmul"),
                                    [sym("f32->f64"), [sym("load"), sym("f32"), sym("pq"), 0]],
                                    [sym("f32->f64"), [sym("load"), sym("f32"), sym("pa"), 0]]
                                ]
                            ],
                            sym("pq"),
                            [sym("ptr+"), sym("pq"), 4],
                            sym("pa"),
                            [sym("ptr+"), sym("pa"), 4]
                        ],
                        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1]]
                    ],
                    [sym("storex"), sym("f64"), [sym("i64->ptr"), sym("op")], sym("i"), 8, 0, sym("d")],
                    [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                ]
            ],
            [sym("ret")]
        ]
    ], [
        sym("portable"),
        [
            sym("$x9"),
            [sym("rb4"), [sym("shl"), sym("rs"), 2], sym("i"), 0],
            [
                sym("while"),
                [sym("<"), sym("i"), sym("cnt")],
                [
                    sym("let"),
                    [
                        [
                            sym("r"),
                            sym("i64"),
                            [
                                sym("if"),
                                [sym("=="), sym("idp"), 0],
                                [sym("+"), sym("start"), sym("i")],
                                [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("idp")], sym("i"), 4, 0]]
                            ]
                        ]
                    ],
                    [
                        sym("storex"),
                        sym("f64"),
                        [sym("i64->ptr"), sym("op")],
                        sym("i"),
                        8,
                        0,
                        [
                            sym("call"),
                            "rt_w1d_f32_dot32_sc",
                            sym("qp"),
                            [sym("+"), sym("fp"), [sym("*"), sym("r"), sym("rb4")]],
                            sym("dim")
                        ]
                    ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
            ],
            [sym("ret")]
        ]
    ]]]]

# Compact Group E bytes, vector, and SIMD routines (part 22).
# local
def xa_air_rt_w1d_bgrp_22():
    return [
        [
            sym("routine"),
            "rt_w1d_f32_dots_chk",
            [
                [sym("q"), sym("val")],
                [sym("fl"), sym("val")],
                [sym("dim_v"), sym("val")],
                [sym("rs_v"), sym("val")],
                [sym("cnt_v"), sym("val")],
                [sym("out"), sym("val")]
            ],
            sym("->"),
            [sym("i64")],
            [
                sym("$x9"),
                [
                    sym("wq"),
                    [sym("val->i64"), sym("q")],
                    sym("wf"),
                    [sym("val->i64"), sym("fl")],
                    sym("wd"),
                    [sym("val->i64"), sym("dim_v")],
                    sym("wr"),
                    [sym("val->i64"), sym("rs_v")],
                    sym("wc"),
                    [sym("val->i64"), sym("cnt_v")],
                    sym("wo"),
                    [sym("val->i64"), sym("out")]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wq"), 7], 5],
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wq")], -5], 248], 88]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("wq")], [sym("ret"), 0]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wf"), 7], 5],
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wf")], -5], 248], 88]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_f32v", sym("wf")], [sym("ret"), 0]]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wo"), 7], 5],
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wo")], -5], 248], 56]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("wo")], [sym("ret"), 0]]
                ],
                [
                    sym("$x12"),
                    [sym("and"), [sym("or"), sym("wd"), [sym("or"), sym("wr"), sym("wc")]], 7],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0]]
                ],
                [
                    sym("$x9"),
                    [
                        sym("dim"),
                        [sym("sar"), sym("wd"), 3],
                        sym("rs"),
                        [sym("sar"), sym("wr"), 3],
                        sym("cnt"),
                        [sym("sar"), sym("wc"), 3]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("dim"), 0],
                            [sym(">"), sym("dim"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wq")], 3]],
                            [sym("<"), sym("rs"), 0],
                            [sym(">"), sym("rs"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wf")], 3]],
                            [sym("<"), sym("cnt"), 0],
                            [sym(">"), sym("cnt"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wo")], 3]]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0]]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [
                            sym("call-void"),
                            "rt_w1d_sb_charge",
                            [sym("+"), 1, [sym("*"), sym("cnt"), [sym("+"), sym("dim"), 1]]]
                        ]
                    ],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_f32_dot_ids_chk",
            [
                [sym("fl"), sym("val")],
                [sym("dim_v"), sym("val")],
                [sym("rs_v"), sym("val")],
                [sym("ids"), sym("val")],
                [sym("off_v"), sym("val")],
                [sym("cnt_v"), sym("val")]
            ],
            sym("->"),
            [sym("i64")],
            [
                sym("$x9"),
                [sym("wi"), [sym("val->i64"), sym("ids")], sym("wo"), [sym("val->i64"), sym("off_v")]],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wi"), 7], 5],
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wi")], -5], 248], 184]
                    ],
                    [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("wi")], [sym("ret"), 0]]
                ],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("wo"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0]]
                ],
                [
                    sym("let*"),
                    [
                        [
                            sym("$x2"),
                            sym("dim"),
                            [sym("sar"), [sym("val->i64"), sym("dim_v")], 3],
                            sym("rs"),
                            [sym("sar"), [sym("val->i64"), sym("rs_v")], 3],
                            sym("cnt"),
                            [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3],
                            sym("off"),
                            [sym("sar"), sym("wo"), 3],
                            sym("flen"),
                            [sym("$x6"), [sym("val->i64"), sym("fl")], 3]
                        ],
                        [sym("ip"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("wi"), 11]]],
                        [sym("i"), sym("i64"), 0]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("<"), sym("off"), 0],
                            [sym(">"), sym("off"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wi")], 3]],
                            [
                                sym(">"),
                                [sym("+"), sym("off"), sym("cnt")],
                                [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wi")], 3]
                            ]
                        ],
                        [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0]]
                    ],
                    [
                        sym("while"),
                        [sym("<"), sym("i"), sym("cnt")],
                        [
                            sym("let"),
                            [
                                [
                                    sym("id"),
                                    sym("i64"),
                                    [
                                        sym("sext"),
                                        sym("i64"),
                                        [sym("loadx"), sym("i32"), sym("ip"), [sym("+"), sym("off"), sym("i")], 4, 0]
                                    ]
                                ]
                            ],
                            [
                                sym("$x11"),
                                [
                                    sym("or"),
                                    [sym("<"), sym("id"), 0],
                                    [sym(">"), [sym("$x22"), sym("id"), sym("rs"), sym("dim")], sym("flen")]
                                ],
                                [sym("call-void"), "rt_prim_oob"],
                                [sym("ret"), 0]
                            ]
                        ],
                        [sym("set!"), sym("i"), [sym("+"), sym("i"), 1]]
                    ],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_w1d_f32_dot_rows_chk",
            [
                [sym("fl"), sym("val")],
                [sym("dim_v"), sym("val")],
                [sym("rs_v"), sym("val")],
                [sym("start_v"), sym("val")],
                [sym("cnt_v"), sym("val")]
            ],
            sym("->"),
            [sym("i64")],
            [
                sym("$x9"),
                [sym("ws"), [sym("val->i64"), sym("start_v")]],
                [
                    sym("if"),
                    [sym("!="), [sym("and"), sym("ws"), 7], 0],
                    [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0]]
                ],
                [
                    sym("$x9"),
                    [
                        sym("dim"),
                        [sym("sar"), [sym("val->i64"), sym("dim_v")], 3],
                        sym("rs"),
                        [sym("sar"), [sym("val->i64"), sym("rs_v")], 3],
                        sym("cnt"),
                        [sym("sar"), [sym("val->i64"), sym("cnt_v")], 3],
                        sym("start"),
                        [sym("sar"), sym("ws"), 3],
                        sym("flen"),
                        [sym("$x6"), [sym("val->i64"), sym("fl")], 3]
                    ],
                    [
                        sym("$x11"),
                        [
                            sym("or"),
                            [sym("<"), sym("start"), 0],
                            [sym(">"), sym("start"), sym("flen")],
                            [
                                sym("and"),
                                [sym(">"), sym("cnt"), 0],
                                [
                                    sym(">"),
                                    [sym("$x22"), [sym("-"), [sym("+"), sym("start"), sym("cnt")], 1], sym("rs"), sym("dim")],
                                    sym("flen")
                                ]
                            ]
                        ],
                        [sym("call-void"), "rt_prim_oob"],
                        [sym("ret"), 0]
                    ],
                    [sym("ret"), 1]
                ]
            ]
        ],
        [
            sym("routine"),
            "rt_b_f32_vec_dot_batch",
            12,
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
            [
                sym("+"),
                [sym("+"), [sym("val->i64"), sym("ids")], 11],
                [sym("shl"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3], 2]
            ],
            0
        ],
        [
            sym("routine"),
            "rt_fbip_f32_vec_dot_batch",
            13,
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
            [
                sym("+"),
                [sym("+"), [sym("val->i64"), sym("ids")], 11],
                [sym("shl"), [sym("sar"), [sym("val->i64"), sym("off_v")], 3], 2]
            ],
            0,
            [
                sym("tailcall"),
                "rt_b_f32_vec_dot_batch",
                sym("q"),
                sym("fl"),
                sym("dim_v"),
                sym("rs_v"),
                sym("ids"),
                sym("off_v"),
                sym("cnt_v"),
                sym("out")
            ]
        ],
        [
            sym("routine"),
            "rt_b_f32_vec_dot_rows",
            12,
            [
                [sym("q"), sym("val")],
                [sym("fl"), sym("val")],
                [sym("dim_v"), sym("val")],
                [sym("rs_v"), sym("val")],
                [sym("start_v"), sym("val")],
                [sym("cnt_v"), sym("val")],
                [sym("out"), sym("val")]
            ],
            [
                sym("call"),
                "rt_w1d_f32_dot_rows_chk",
                sym("fl"),
                sym("dim_v"),
                sym("rs_v"),
                sym("start_v"),
                sym("cnt_v")
            ],
            0,
            [sym("sar"), [sym("val->i64"), sym("start_v")], 3]
        ],
        [
            sym("routine"),
            "rt_fbip_f32_vec_dot_rows",
            13,
            [
                [sym("q"), sym("val")],
                [sym("fl"), sym("val")],
                [sym("dim_v"), sym("val")],
                [sym("rs_v"), sym("val")],
                [sym("start_v"), sym("val")],
                [sym("cnt_v"), sym("val")],
                [sym("out"), sym("val")]
            ],
            [
                sym("call"),
                "rt_w1d_f32_dot_rows_chk",
                sym("fl"),
                sym("dim_v"),
                sym("rs_v"),
                sym("start_v"),
                sym("cnt_v")
            ],
            0,
            [sym("sar"), [sym("val->i64"), sym("start_v")], 3],
            [
                sym("tailcall"),
                "rt_b_f32_vec_dot_rows",
                sym("q"),
                sym("fl"),
                sym("dim_v"),
                sym("rs_v"),
                sym("start_v"),
                sym("cnt_v"),
                sym("out")
            ]
        ]
    ]

# Compact Group E bytes, vector, and SIMD routines (part 23).
# local
def xa_air_rt_w1d_bgrp_23():
    return [
        [
            sym("routine"),
            "rt_b_f32_vec_dot_at",
            [
                [sym("a"), sym("val")],
                [sym("ao_v"), sym("val")],
                [sym("b"), sym("val")],
                [sym("bo_v"), sym("val")],
                [sym("dim_v"), sym("val")]
            ],
            sym("val"),
            [
                sym("$x9"),
                [
                    sym("wa"),
                    [sym("val->i64"), sym("a")],
                    sym("wb"),
                    [sym("val->i64"), sym("b")],
                    sym("wao"),
                    [sym("val->i64"), sym("ao_v")],
                    sym("wbo"),
                    [sym("val->i64"), sym("bo_v")],
                    sym("wd"),
                    [sym("val->i64"), sym("dim_v")]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wa"), 7], 5],
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], -5], 248], 88]
                    ],
                    [sym("tailcall"), "rt_w1d_err_not_f32v_val", sym("wa")]
                ],
                [
                    sym("if"),
                    [
                        sym("or"),
                        [sym("!="), [sym("and"), sym("wb"), 7], 5],
                        [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], -5], 248], 88]
                    ],
                    [sym("tailcall"), "rt_w1d_err_not_f32v_val", sym("wb")]
                ],
                [
                    sym("$x12"),
                    [sym("and"), [sym("or"), sym("wao"), [sym("or"), sym("wbo"), sym("wd")]], 7],
                    [sym("tailcall"), "rt_w1d_err_not_num_val"]
                ],
                [
                    sym("$x9"),
                    [
                        sym("ao"),
                        [sym("sar"), sym("wao"), 3],
                        sym("bo"),
                        [sym("sar"), sym("wbo"), 3],
                        sym("dim"),
                        [sym("sar"), sym("wd"), 3],
                        sym("na"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wa")], 3],
                        sym("nb"),
                        [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wb")], 3]
                    ],
                    [
                        sym("if"),
                        [
                            sym("or"),
                            [sym("u>"), sym("ao"), sym("na")],
                            [sym("u>"), sym("bo"), sym("nb")],
                            [sym("u>"), sym("dim"), [sym("-"), sym("na"), sym("ao")]],
                            [sym("u>"), sym("dim"), [sym("-"), sym("nb"), sym("bo")]]
                        ],
                        [sym("tailcall"), "rt_prim_oob_val"]
                    ],
                    [
                        sym("if"),
                        [sym("=="), [sym("tc-load"), sym("sandbox")], 2],
                        [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("dim"), 1]]
                    ],
                    [
                        sym("let"),
                        [[sym("ys"), sym("ptr"), [sym("alloca"), 8]]],
                        [
                            sym("call-void"),
                            "rt_w1d_f32_dots",
                            [sym("+"), [sym("+"), sym("wa"), 11], [sym("shl"), sym("ao"), 2]],
                            [sym("+"), [sym("+"), sym("wb"), 11], [sym("shl"), sym("bo"), 2]],
                            sym("dim"),
                            sym("dim"),
                            0,
                            0,
                            1,
                            [sym("ptr->i64"), sym("ys")]
                        ],
                        [sym("$x27"), [sym("load"), sym("f64"), sym("ys"), 0]]
                    ]
                ]
            ]
        ]
    ]

# Compact SIMD mask-f64 routines (part 1).
# local
def xa_air_rt_w1d_mgrp_1():
    return [
        [
            sym("routine"),
            "rt_w1x_f64_mask_range_avx",
            [
                [sym("vp"), sym("ptr")],
                [sym("mp"), sym("ptr")],
                [sym("dp"), sym("ptr")],
                [sym("lo"), sym("i64")],
                [sym("vn"), sym("i64")],
                [sym("nb"), sym("i64")],
                [sym("mn"), sym("f64")],
                [sym("mx"), sym("f64")]
            ],
            sym("->"),
            None,
            [sym("attrs"), sym("noguard")],
            [
                sym("impl"),
                [
                    sym("x86-64"),
                    [
                        37,
                        [
                            [sym("vmn"), [sym("vec"), sym("f64"), 4], [sym("vbcast"), [sym("vec"), sym("f64"), 4], sym("mn")]],
                            [sym("vmx"), [sym("vec"), sym("f64"), 4], [sym("vbcast"), [sym("vec"), sym("f64"), 4], sym("mx")]]
                        ],
                        [[sym("m0"), sym("i64"), [39, sym("x0")]], [sym("m1"), sym("i64"), [39, sym("x1")]]],
                        [
                            sym("let"),
                            [[sym("x"), sym("f64"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0]]],
                            [
                                sym("set!"),
                                sym("ob"),
                                [
                                    sym("$x20"),
                                    sym("ob"),
                                    [
                                        sym("and"),
                                        [sym("select"), [sym("f>="), sym("x"), sym("mn")], 1, 0],
                                        [sym("select"), [sym("f<="), sym("x"), sym("mx")], 1, 0]
                                    ],
                                    sym("tz")
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("aarch64"),
                    [
                        36,
                        [
                            [sym("vmn"), [sym("vec"), sym("f64"), 2], [sym("vbcast"), [sym("vec"), sym("f64"), 2], sym("mn")]],
                            [sym("vmx"), [sym("vec"), sym("f64"), 2], [sym("vbcast"), [sym("vec"), sym("f64"), 2], sym("mx")]]
                        ],
                        [
                            [sym("m0"), sym("i64"), [39, sym("x0")]],
                            [sym("m1"), sym("i64"), [39, sym("x1")]],
                            [sym("m2"), sym("i64"), [39, sym("x2")]],
                            [sym("m3"), sym("i64"), [39, sym("x3")]]
                        ],
                        [
                            sym("let"),
                            [[sym("x"), sym("f64"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0]]],
                            [
                                sym("set!"),
                                sym("ob"),
                                [
                                    sym("$x20"),
                                    sym("ob"),
                                    [
                                        sym("and"),
                                        [sym("select"), [sym("f>="), sym("x"), sym("mn")], 1, 0],
                                        [sym("select"), [sym("f<="), sym("x"), sym("mx")], 1, 0]
                                    ],
                                    sym("tz")
                                ]
                            ]
                        ]
                    ]
                ],
                [
                    sym("windows"),
                    [
                        sym("let"),
                        [[sym("bi"), sym("i64"), 0]],
                        [
                            38,
                            [
                                sym("let"),
                                [[sym("x"), sym("f64"), [sym("loadx"), sym("f64"), sym("vp"), sym("idx"), 8, 0]]],
                                [
                                    sym("set!"),
                                    sym("ob"),
                                    [
                                        sym("$x20"),
                                        sym("ob"),
                                        [
                                            sym("and"),
                                            [sym("select"), [sym("f>="), sym("x"), sym("mn")], 1, 0],
                                            [sym("select"), [sym("f<="), sym("x"), sym("mx")], 1, 0]
                                        ],
                                        sym("tz")
                                    ]
                                ]
                            ]
                        ]
                    ]
                ],
                [sym("portable"), [sym("ret")]]
            ]
        ],
        [
            sym("routine"),
            "rt_w1x_f64_mask_lt_avx",
            11,
            [sym("vgt"), sym("vth"), sym("x0")],
            [sym("vgt"), sym("vth"), sym("x1")],
            [sym("vgt"), sym("vth"), sym("x2")],
            [sym("vgt"), sym("vth"), sym("x3")],
            sym("f<")
        ],
        [
            sym("routine"),
            "rt_w1x_f64_mask_gt_avx",
            11,
            [sym("vgt"), sym("x0"), sym("vth")],
            [sym("vgt"), sym("x1"), sym("vth")],
            [sym("vgt"), sym("x2"), sym("vth")],
            [sym("vgt"), sym("x3"), sym("vth")],
            sym("f>")
        ]
    ]

# Combined numeric template table for w1_data_bytes routines (exported for lazy on-demand expansion).
def xa_air_rt_w1d_bytes_ntbl():
    return append(
        xa_air_rt_w1d_bntmpl_1(),
        append(
            xa_air_rt_w1d_bntmpl_2(),
            append(xa_air_rt_w1d_bntmpl_3(), append(xa_air_rt_w1d_bntmpl_4(), xa_air_rt_w1d_bntmpl_5()))
        )
    )

# Raw compact Group E bytes, typed-vector, and SIMD routine list.
# local
def xa_air_rt_w1d_bgrp_all():
    return append(
        xa_air_rt_w1d_bgrp_1(),
        append(
            xa_air_rt_w1d_bgrp_2(),
            append(
                xa_air_rt_w1d_bgrp_3(),
                append(
                    xa_air_rt_w1d_bgrp_4(),
                    append(
                        xa_air_rt_w1d_bgrp_5(),
                        append(
                            xa_air_rt_w1d_bgrp_6(),
                            append(
                                xa_air_rt_w1d_bgrp_7(),
                                append(
                                    xa_air_rt_w1d_bgrp_8(),
                                    append(
                                        xa_air_rt_w1d_bgrp_9(),
                                        append(
                                            xa_air_rt_w1d_bgrp_10(),
                                            append(
                                                xa_air_rt_w1d_bgrp_11(),
                                                append(
                                                    xa_air_rt_w1d_bgrp_12(),
                                                    append(
                                                        xa_air_rt_w1d_bgrp_13(),
                                                        append(
                                                            xa_air_rt_w1d_bgrp_14(),
                                                            append(
                                                                xa_air_rt_w1d_bgrp_15(),
                                                                append(
                                                                    xa_air_rt_w1d_bgrp_16(),
                                                                    append(
                                                                        xa_air_rt_w1d_bgrp_17(),
                                                                        append(
                                                                            xa_air_rt_w1d_bgrp_18(),
                                                                            append(
                                                                                xa_air_rt_w1d_bgrp_19(),
                                                                                append(
                                                                                    xa_air_rt_w1d_bgrp_20(),
                                                                                    append(xa_air_rt_w1d_bgrp_21(), append(xa_air_rt_w1d_bgrp_22(), xa_air_rt_w1d_bgrp_23()))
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

# Raw compacted SIMD f64 mask routines exported to xa-air-rt-w1d-x64-simd-routines-lazy.
def xa_air_rt_w1d_simd_mask_f64_raw():
    return xa_air_rt_w1d_mgrp_1()

# SIMD f64 mask routines exported to xa-air-rt-w1d-routines.
def xa_air_rt_w1d_simd_mask_f64():
    return xa_air_rt_w1n_expand_list(
        xa_air_rt_w1d_mgrp_1(),
        xa_air_rt_w1d_bytes_ntbl(),
        xa_air_rt_w1n_stmpl(),
        None
    )

# Public export returning the Group E bytes, typed-vector, and SIMD routine bundle (eagerly expanded).
def xa_air_rt_w1d_bytes_routines():
    return xa_air_rt_w1n_expand_list(
        xa_air_rt_w1d_bgrp_all(),
        xa_air_rt_w1d_bytes_ntbl(),
        xa_air_rt_w1n_stmpl(),
        None
    )

# Lazy Group E bytes, typed-vector, and SIMD routines expanded on demand only when reachable.
def xa_air_rt_w1d_bytes_routines_lazy():
    return xa_air_rt_w1n_lazy_list(xa_air_rt_w1d_bgrp_all(), sym("w1d"), xa_air_rt_w1d_bytes_ntbl(), None)

