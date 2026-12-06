# [Alien pure view (python) | 9 fns, 0 structs | 0 effectful]
from __future__ import annotations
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Build a 6-element MIR dump fixture with explicit jump-table metadata `jtbls`.
# local
def xav_pol_jtbl_dump(fname: str, ngc: int, insts: list[Any], jtbls: list[Any]) -> list[Any]:
    return [sym("xa-air-mir-dump"), "v1pol", None, None, [[fname, ngc, 80, True, insts, jtbls]]]

# Build a 5-element MIR dump fixture (no jump-table metadata).
# local
def xav_pol_dump(fname: str, ngc: int, insts: list[Any]) -> list[Any]:
    return [sym("xa-air-mir-dump"), "v1pol", None, None, [[fname, ngc, 80, True, insts]]]

# Positive Phase V1 policy fixtures: every case MUST pass Tier A (and those marked strict MUST pass Tier B too).
# local
def xav_pol_pos_cases() -> list[Any]:
    return [
        [
            "v1-pos-jtbl-cmp-jae",
            True,
            xav_pol_jtbl_dump("xfn_v1p1", 0, [
                [0, "xfn_v1p1"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [10, 0, 2],
                [5, "ae", "xjtd_v1p1"],
                [15, 11, "xjtbl_v1p1"],
                [44, 11, 11, 0],
                [60, 11],
                [0, "xjta_v1p1"],
                [4, 0, 7],
                [1, 4, 5],
                [19, 5],
                [21],
                [0, "xjtd_v1p1"],
                [4, 0, 15],
                [1, 4, 5],
                [19, 5],
                [21]
            ], [["xjtbl_v1p1", "xjta_v1p1", "xjtd_v1p1"]])
        ],
        [
            "v1-pos-jtbl-and-mask",
            True,
            xav_pol_jtbl_dump("xfn_v1p2", 0, [
                [0, "xfn_v1p2"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [31, 0, 3],
                [15, 11, "xjtbl_v1p2"],
                [44, 11, 11, 0],
                [60, 11],
                [0, "xjta_v1p2"],
                [4, 0, 7],
                [1, 4, 5],
                [19, 5],
                [21],
                [0, "xjtd_v1p2"],
                [4, 0, 15],
                [1, 4, 5],
                [19, 5],
                [21]
            ], [["xjtbl_v1p2", "xjta_v1p2", "xjtd_v1p2", "xjtd_v1p2", "xjtd_v1p2"]])
        ],
        [
            "v1-pos-jtbl-shr-63",
            True,
            xav_pol_jtbl_dump("xfn_v1p3", 0, [
                [0, "xfn_v1p3"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [35, 0, 63],
                [15, 11, "xjtbl_v1p3"],
                [44, 11, 11, 0],
                [60, 11],
                [0, "xjta_v1p3"],
                [4, 0, 7],
                [1, 4, 5],
                [19, 5],
                [21],
                [0, "xjtd_v1p3"],
                [4, 0, 15],
                [1, 4, 5],
                [19, 5],
                [21]
            ], [["xjtbl_v1p3", "xjta_v1p3", "xjtd_v1p3"]])
        ],
        [
            "v1-pos-staged-vec-window",
            True,
            xav_pol_dump("xfn_v1p4", 2, [
                [0, "xfn_v1p4"],
                [18, 5],
                [1, 5, 4],
                [20, 2],
                [12, 4, 16],
                [142, 5, -16, 7],
                [142, 5, -24, 7],
                [4, 7, 2],
                [14, 6, 5, -24],
                [9, "rt_b_vec"],
                [1, 4, 5],
                [19, 5],
                [21]
            ])
        ],
        [
            "v1-pos-strict-pure-clo",
            True,
            xav_pol_dump("xfn_v1p5", 0, [
                [0, "xfn_v1p5"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [15, 0, "rt_clo_car"],
                [11, 0, 4],
                [1, 4, 5],
                [19, 5],
                [21]
            ])
        ],
        [
            "v1-pos-tierA-ffi",
            None,
            xav_pol_dump("xfn_v1p6", 0, [
                [0, "xfn_v1p6"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [4, 7, 0],
                [4, 6, 0],
                [9, "rt_ffi_read_u8"],
                [1, 4, 5],
                [19, 5],
                [21]
            ])
        ]
    ]

# Negative Phase V1.1 jump-table bounds fixtures: `(name strict-only-p dump expected-substr)`.
# local
def xav_pol_neg_jtbl_cases() -> list[Any]:
    return [
        [
            "v1-neg-jtbl-test-ri",
            None,
            xav_pol_jtbl_dump("xfn_v1n1", 0, [
                [0, "xfn_v1n1"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [13, 0, 1],
                [15, 11, "xjtbl_v1n1"],
                [44, 11, 11, 0],
                [60, 11],
                [0, "xjta_v1n1"],
                [4, 0, 7],
                [1, 4, 5],
                [19, 5],
                [21],
                [0, "xjtd_v1n1"],
                [4, 0, 15],
                [1, 4, 5],
                [19, 5],
                [21]
            ], [["xjtbl_v1n1", "xjta_v1n1", "xjtd_v1n1"]]),
            "not proven in [0, 2)"
        ],
        [
            "v1-neg-jtbl-sar-ri",
            None,
            xav_pol_jtbl_dump("xfn_v1n2", 0, [
                [0, "xfn_v1n2"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [36, 0, 63],
                [15, 11, "xjtbl_v1n2"],
                [44, 11, 11, 0],
                [60, 11],
                [0, "xjta_v1n2"],
                [4, 0, 7],
                [1, 4, 5],
                [19, 5],
                [21],
                [0, "xjtd_v1n2"],
                [4, 0, 15],
                [1, 4, 5],
                [19, 5],
                [21]
            ], [["xjtbl_v1n2", "xjta_v1n2", "xjtd_v1n2"]]),
            "not proven in [0, 2)"
        ],
        [
            "v1-neg-jtbl-signed-jge",
            None,
            xav_pol_jtbl_dump("xfn_v1n3", 0, [
                [0, "xfn_v1n3"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [10, 0, 2],
                [5, "ge", "xjtd_v1n3"],
                [15, 11, "xjtbl_v1n3"],
                [44, 11, 11, 0],
                [60, 11],
                [0, "xjta_v1n3"],
                [4, 0, 7],
                [1, 4, 5],
                [19, 5],
                [21],
                [0, "xjtd_v1n3"],
                [4, 0, 15],
                [1, 4, 5],
                [19, 5],
                [21]
            ], [["xjtbl_v1n3", "xjta_v1n3", "xjtd_v1n3"]]),
            "not proven in [0, 2)"
        ],
        [
            "v1-neg-jtbl-oob-span",
            None,
            xav_pol_jtbl_dump("xfn_v1n4", 0, [
                [0, "xfn_v1n4"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [10, 0, 3],
                [5, "ae", "xjtd_v1n4"],
                [15, 11, "xjtbl_v1n4"],
                [44, 11, 11, 0],
                [60, 11],
                [0, "xjta_v1n4"],
                [4, 0, 7],
                [1, 4, 5],
                [19, 5],
                [21],
                [0, "xjtd_v1n4"],
                [4, 0, 15],
                [1, 4, 5],
                [19, 5],
                [21]
            ], [["xjtbl_v1n4", "xjta_v1n4", "xjtd_v1n4"]]),
            "exceeds table span 2"
        ],
        [
            "v1-neg-jtbl-nonadj-cmp",
            None,
            xav_pol_jtbl_dump("xfn_v1n5", 0, [
                [0, "xfn_v1n5"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [10, 0, 2],
                [1, 0, 3],
                [5, "ae", "xjtd_v1n5"],
                [15, 11, "xjtbl_v1n5"],
                [44, 11, 11, 0],
                [60, 11],
                [0, "xjta_v1n5"],
                [4, 0, 7],
                [1, 4, 5],
                [19, 5],
                [21],
                [0, "xjtd_v1n5"],
                [4, 0, 15],
                [1, 4, 5],
                [19, 5],
                [21]
            ], [["xjtbl_v1n5", "xjta_v1n5", "xjtd_v1n5"]]),
            "not proven in [0, 2)"
        ],
        [
            "v1-neg-jtbl-and-too-wide",
            None,
            xav_pol_jtbl_dump("xfn_v1n6", 0, [
                [0, "xfn_v1n6"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [31, 0, 3],
                [15, 11, "xjtbl_v1n6"],
                [44, 11, 11, 0],
                [60, 11],
                [0, "xjta_v1n6"],
                [4, 0, 7],
                [1, 4, 5],
                [19, 5],
                [21],
                [0, "xjtd_v1n6"],
                [4, 0, 15],
                [1, 4, 5],
                [19, 5],
                [21]
            ], [["xjtbl_v1n6", "xjta_v1n6", "xjtd_v1n6"]]),
            "exceeds table span 2"
        ],
        [
            "v1-neg-jtbl-nometa-failclosed",
            None,
            xav_pol_dump("xfn_v1n7", 0, [
                [0, "xfn_v1n7"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [4, 0, 0],
                [15, 11, "xjtbl_v1n7"],
                [44, 11, 11, 0],
                [60, 11],
                [0, "xjta_v1n7"],
                [4, 0, 7],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            "missing jump-table metadata"
        ]
    ]

# Negative Phase V1.2 call.rt allowlist, --strict-unpriv, and argument provenance fixtures.
# local
def xav_pol_neg_call_cases() -> list[Any]:
    return [
        [
            "v1-neg-call-rt-pal-mprotect",
            None,
            xav_pol_dump("xfn_v1n8", 0, [
                [0, "xfn_v1n8"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [4, 7, 0],
                [4, 6, 4096],
                [4, 2, 7],
                [9, "rt_pal_mprotect"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            "non-user-callable runtime routine: rt_pal_mprotect"
        ],
        [
            "v1-neg-call-rt-gc-run",
            None,
            xav_pol_dump("xfn_v1n9", 0, [[0, "xfn_v1n9"], [18, 5], [1, 5, 4], [20, 0], [9, "rt_gc_run"], [1, 4, 5], [19, 5], [21]]),
            "non-user-callable runtime routine: rt_gc_run"
        ],
        [
            "v1-neg-call-rt-acr-reactor",
            None,
            xav_pol_dump("xfn_v1n10", 0, [
                [0, "xfn_v1n10"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [9, "rt_acr_reactor_poll"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            "non-user-callable runtime routine: rt_acr_reactor_poll"
        ],
        [
            "v1-neg-strict-ffi",
            True,
            xav_pol_dump("xfn_v1n11", 0, [
                [0, "xfn_v1n11"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [4, 7, 0],
                [4, 6, 0],
                [9, "rt_ffi_read_u8"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            "forbidden effectful runtime routine under --strict-unpriv: rt_ffi_read_u8"
        ],
        [
            "v1-neg-strict-write-file",
            True,
            xav_pol_dump("xfn_v1n12", 0, [
                [0, "xfn_v1n12"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [4, 7, 7],
                [4, 6, 7],
                [9, "rt_b_write_file"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            "forbidden effectful runtime routine under --strict-unpriv: rt_b_write_file"
        ],
        [
            "v1-neg-strict-clo-write-file",
            True,
            xav_pol_dump("xfn_v1n13", 0, [
                [0, "xfn_v1n13"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [15, 0, "rt_clo_write_file"],
                [11, 0, 4],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            "forbidden lea-rip of effectful builtin closure under --strict-unpriv: rt_clo_write_file"
        ],
        [
            "v1-neg-prov-tc-to-cons",
            None,
            xav_pol_dump("xfn_v1n14", 0, [
                [0, "xfn_v1n14"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [70, 7, 0],
                [4, 6, 7],
                [9, "rt_b_cons"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            "thread-context pointer passed in rdi to rt_b_cons"
        ],
        [
            "v1-neg-prov-frame-to-cons",
            None,
            xav_pol_dump("xfn_v1n15", 1, [
                [0, "xfn_v1n15"],
                [18, 5],
                [1, 5, 4],
                [20, 1],
                [12, 4, 8],
                [142, 5, -16, 7],
                [14, 7, 5, -16],
                [4, 6, 7],
                [9, "rt_b_cons"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            "frame pointer passed in rdi to rt_b_cons"
        ],
        [
            "v1-neg-prov-staged-overrun",
            None,
            xav_pol_dump("xfn_v1n16", 1, [
                [0, "xfn_v1n16"],
                [18, 5],
                [1, 5, 4],
                [20, 1],
                [12, 4, 8],
                [142, 5, -16, 7],
                [4, 7, 2],
                [14, 6, 5, -16],
                [9, "rt_b_vec"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            "overlaps protected frame header for rt_b_vec"
        ],
        [
            "v1-neg-prov-tc-callr",
            None,
            xav_pol_dump("xfn_v1n17", 0, [[0, "xfn_v1n17"], [18, 5], [1, 5, 4], [20, 0], [70, 11, 0], [59, 11], [1, 4, 5], [19, 5], [21]]),
            "forbidden indirect transfer to thread-context pointer in r11"
        ],
        [
            "v1-neg-prov-frame-callr",
            None,
            xav_pol_dump("xfn_v1n17b", 0, [
                [0, "xfn_v1n17b"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [14, 11, 5, -16],
                [59, 11],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            "forbidden indirect transfer to frame pointer in r11"
        ],
        [
            "v1-neg-prov-llbl-r10-callclo",
            None,
            xav_pol_dump("xfn_v1n18", 0, [
                [0, "xfn_v1n18"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [4, 7, 7],
                [4, 6, 0],
                [4, 2, 0],
                [15, 10, 12],
                [9, "rt_call_clo"],
                [1, 4, 5],
                [19, 5],
                [21],
                [0, 12],
                [4, 0, 7],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            "local code label passed in r10 to rt_call_clo"
        ],
        [
            "v1-neg-prov-staged-unbounded-cnt",
            None,
            xav_pol_dump("xfn_v1n19", 1, [
                [0, "xfn_v1n19"],
                [18, 5],
                [1, 5, 4],
                [20, 1],
                [12, 4, 8],
                [142, 5, -16, 7],
                [4, 7, 2147483647],
                [14, 6, 5, -16],
                [9, "rt_b_vec"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            "has no proven upper bound for rt_b_vec"
        ],
        [
            "v1-neg-prov-staged-forged-base",
            None,
            xav_pol_dump("xfn_v1n20", 1, [
                [0, "xfn_v1n20"],
                [18, 5],
                [1, 5, 4],
                [20, 1],
                [12, 4, 8],
                [142, 5, -16, 7],
                [4, 7, 4],
                [4, 6, 4096],
                [9, "rt_b_vec"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            "is not a counted frame pointer for rt_b_vec"
        ],
        [
            "v1-neg-call-rt-arena-unwind",
            None,
            xav_pol_dump("xfn_v1n21", 0, [
                [0, "xfn_v1n21"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [1, 7, 5],
                [70, 6, 0],
                [9, "rt_arena_unwind_to"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            "forbidden standalone call to rt_arena_unwind_to"
        ],
        [
            "v1-neg-strict-par-run",
            True,
            xav_pol_dump("xfn_v1n22", 0, [
                [0, "xfn_v1n22"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [4, 7, 7],
                [9, "rt_b_par_run"],
                [1, 4, 5],
                [19, 5],
                [21]
            ]),
            "forbidden effectful runtime routine under --strict-unpriv: rt_b_par_run"
        ],
        [
            "v1-neg-strict-cross-unit",
            True,
            xav_pol_dump("xfn_v1n23", 0, [[0, "xfn_v1n23"], [18, 5], [1, 5, 4], [20, 0], [9, "std_xfn:print_line"], [1, 4, 5], [19, 5], [21]]),
            "forbidden cross-unit call/jump under --strict-unpriv: std_xfn:print_line"
        ],
        [
            "v1-neg-strict-cross-unit-quad",
            True,
            xav_pol_dump("xfn_v1n24", 0, [[0, "xfn_v1n24"], [18, 5], [1, 5, 4], [20, 0], [1, 4, 5], [19, 5], [21], [47, "xfn_other_unit"]]),
            "quad-label data word names a non-entry code label or forbidden runtime label: xfn_other_unit"
        ],
        [
            "v1-neg-ubnd-post-call",
            None,
            xav_pol_jtbl_dump("xfn_v1n25", 0, [
                [0, "xfn_v1n25"],
                [18, 5],
                [1, 5, 4],
                [20, 0],
                [4, 0, 0],
                [4, 7, 7],
                [9, "rt_b_car"],
                [15, 11, "xjtbl_v1n25"],
                [44, 11, 11, 0],
                [60, 11],
                [0, "xjta_v1n25"],
                [4, 0, 7],
                [1, 4, 5],
                [19, 5],
                [21],
                [0, "xjtd_v1n25"],
                [4, 0, 15],
                [1, 4, 5],
                [19, 5],
                [21]
            ], [["xjtbl_v1n25", "xjta_v1n25", "xjtd_v1n25"]]),
            "not proven in [0, 2)"
        ],
        [
            "v1-neg-escape-xchg-rbp",
            None,
            xav_pol_dump("xfn_v1n26", 0, [[0, "xfn_v1n26"], [18, 5], [1, 5, 4], [20, 0], [73, 7, 0, 5], [1, 4, 5], [19, 5], [21]]),
            "frame-derived address escapes through a memory store"
        ]
    ]

# Unit checks for 19-lane bit-packed rslots (slots 18, 19, 37, 38, 39, unknown tag overflow, ov-merge)
# and standalone `xav-amir-step-inst` call ubnd clearing.
# local
def xav_run_rslots_ubnd_unit_tests(rt_a: list[Any]):
    a18 = xav_rs_put(0, -160, sym("alloc"))
    a19 = xav_rs_put(0, -168, sym("alloc"))
    f19 = xav_rs_put(0, -168, sym("fx"))
    a37 = xav_rs_put(0, -312, sym("alloc"))
    a38 = xav_rs_put(0, -320, sym("alloc"))
    a39 = xav_rs_put(0, -328, sym("alloc"))
    f39 = xav_rs_put(0, -328, sym("fx"))
    c0 = xav_rs_put(0, -16, sym("custom"))
    c39 = xav_rs_put(0, -328, sym("custom"))
    st_pre = xav_amir_mk_st(-16, 0, 3, 4096, 0, 1515543125, 0, None, 0, 0, {}, map_put({}, 0, 2), 1)
    okc, st_post, _errc = xav_amir_step_inst(
    [9, "rt_b_car"],
    None,
    1515543125,
    0,
    0,
    st_pre,
    "u_call",
    0,
    0,
    None,
    {},
    rt_a,
    {}
)
    if (not (al_eq(xav_rs_get(xav_rslots_merge(a18, 0), -160), True) and
        al_eq(xav_rs_get(xav_rslots_merge(a19, 0), -168), True) and
        al_eq(xav_rs_get(xav_rslots_merge(a19, f19), -168), True) and
        al_eq(xav_rs_get(xav_rslots_merge(a19, a19), -168), sym("alloc")) and
        al_eq(xav_rs_get(xav_rslots_merge(a37, 0), -312), True) and
        al_eq(xav_rs_get(xav_rslots_merge(a38, 0), -320), True) and
        al_eq(xav_rs_get(xav_rslots_merge(a39, 0), -328), True) and
        al_eq(xav_rs_get(xav_rslots_merge(a39, f39), -328), True) and
        al_eq(xav_rs_get(xav_rslots_merge(a39, a39), -328), sym("alloc")))):
        return (None, "rslots unit failed: slot 18/19/39 'alloc merge mismatch")
    elif (not (al_eq(xav_rs_get(c0, -16), sym("custom")) and
        al_truthy(xav_amir_rslots_has_gc_p(c0, True, True, 1)) and
        (xav_rs_get(xav_rslots_merge(f39, c39), -328) is None) and
        (xav_rs_get(xav_rslots_drop_fx(f19), -168) is None))):
        return (None, "rslots unit failed: unknown tag overflow or drop-fx mismatch")
    elif (not (al_truthy(okc) and
        al_num_eq(al_at(st_post, 12), 0) and
        al_num_eq(al_len(al_at(st_post, 11)), 0))):
        return (None, "ubnd unit failed: standalone xav-amir-step-inst did not clear rax ubnd on call")
    else:
        return (True, None)

# Run all positive Phase V1 policy checks against Tier A and (where marked) Tier B tables.
# local
def xav_run_pol_pos_loop(cases: list[Any], rt_a: list[Any], rt_b: list[Any], cnt: int):
    if (cases is None):
        return (True, cnt, None)
    else:
        c = head(cases)
        nm = nth(0, c)
        also_b = nth(1, c)
        dump = nth(2, c)
        ok1, m1, _a1, _f1, _i1 = xav_verify_air_form_rt(dump, rt_a)
        if (ok1 is None):
            return (None, cnt, ("V1 policy positive failed (Tier A): " + nm + " -> " + m1))
        elif al_truthy(also_b):
            ok2, m2, _a2, _f2, _i2 = xav_verify_air_form_rt(dump, rt_b)
            if (ok2 is None):
                return (None, cnt, ("V1 policy positive failed (Tier B): " + nm + " -> " + m2))
            else:
                return xav_run_pol_pos_loop(tail(cases), rt_a, rt_b, al_wrap((cnt + 1)))
        else:
            return xav_run_pol_pos_loop(tail(cases), rt_a, rt_b, al_wrap((cnt + 1)))

# Run all negative Phase V1 policy checks, verifying every PoC fails with its pinned diagnostic substring.
# local
def xav_run_pol_neg_loop(cases: list[Any], rt_a: list[Any], rt_b: list[Any], cnt: int):
    if (cases is None):
        return (True, cnt, None)
    else:
        c = head(cases)
        nm = nth(0, c)
        strict_only = nth(1, c)
        dump = nth(2, c)
        want = nth(3, c)
        tbls = (rt_b if al_truthy(strict_only) else rt_a)
        ok, msg, _a, _f, _i = xav_verify_air_form_rt(dump, tbls)
        if al_truthy(ok):
            return (None, cnt, ("V1 policy negative unexpectedly passed: " + nm))
        elif (not al_truthy(xav_str_contains_p(msg, want))):
            return (None, cnt, ("V1 policy negative wrong reason: " + nm + " (want \"" + want + "\", got \"" + msg + "\")"))
        else:
            return xav_run_pol_neg_loop(tail(cases), rt_a, rt_b, al_wrap((cnt + 1)))

# Execute the complete Phase V1 MIR soundness policy self-test suite (positives + negatives + rslots/ubnd units).
def xav_run_v1_policy_tests(rt_a: list[Any]):
    rt_b = xav_make_rt_tables_opts(True)
    negs = append(xav_pol_neg_jtbl_cases(), xav_pol_neg_call_cases())
    oku, erru = xav_run_rslots_ubnd_unit_tests(rt_a)
    if (oku is None):
        return (None, 0, 0, erru)
    else:
        okp, np, errp = xav_run_pol_pos_loop(xav_pol_pos_cases(), rt_a, rt_b, 0)
        if (okp is None):
            return (None, 0, 0, errp)
        else:
            okn, nn, errn = xav_run_pol_neg_loop(negs, rt_a, rt_b, 0)
            if (okn is None):
                return (None, np, nn, errn)
            else:
                return (True, np, nn, None)

