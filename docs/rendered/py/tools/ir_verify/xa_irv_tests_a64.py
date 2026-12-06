# [Alien pure view (python) | 17 fns, 0 structs | 2 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Build a 5-element AArch64 MIR dump fixture (no jump-table metadata).
# local
def xav_a64_dump(fname: str, insts: list[Any]) -> list[Any]:
    return [sym("xa-air-a64-mir-dump"), "a64-test", None, None, [[fname, 0, 32, True, insts]]]

# Build a 6-element AArch64 MIR dump fixture with explicit ordered jump-table metadata.
# local
def xav_a64_jtbl_dump(fname: str, insts: list[Any], jtbls: list[Any]) -> list[Any]:
    return [sym("xa-air-a64-mir-dump"), "a64-test", None, None, [[fname, 0, 32, True, insts, jtbls]]]

# Positive AArch64 MIR fixtures `(name strict-also-p dump)`.
# local
def xav_a64_pos_cases() -> list[Any]:
    return [
        [
            "a64-pos-frameless-leaf",
            True,
            xav_a64_dump("xfn_a64p1", [[sym("lbl"), "xfn_a64p1"], [sym("add-i"), 0, 0, 8], [sym("dmb-ish")], [sym("ret")]])
        ],
        [
            "a64-pos-framed-cs-call",
            True,
            xav_a64_dump("xfn_a64p2", [
                [sym("lbl"), "xfn_a64p2"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("sub-i"), 31, 31, 32],
                [sym("stp-off"), 20, 19, 29, -3],
                [sym("mov-rr"), 19, 0],
                [sym("mov-rr"), 20, 1],
                [sym("bl"), "rt_b_cons"],
                [sym("ldp-off"), 20, 19, 29, -3],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ])
        ],
        [
            "a64-pos-jtbl-cmp-cs",
            True,
            xav_a64_jtbl_dump("xfn_a64p3", [
                [sym("lbl"), "xfn_a64p3"],
                [sym("cmp-i"), 0, 2],
                [sym("bcond"), "cs", "xjtd_p3"],
                [sym("adr-lbl"), 16, "xjtbl_p3"],
                [sym("ldr-rx"), 16, 16, 0, 1],
                [sym("br"), 16],
                [sym("lbl"), "xjta_p3"],
                [sym("movz"), 0, 7, 0],
                [sym("ret")],
                [sym("lbl"), "xjtd_p3"],
                [sym("movz"), 0, 15, 0],
                [sym("ret")]
            ], [["xjtbl_p3", "xjta_p3", "xjtd_p3"]])
        ],
        [
            "a64-pos-jtbl-and-bm",
            True,
            xav_a64_jtbl_dump("xfn_a64p4", [
                [sym("lbl"), "xfn_a64p4"],
                [sym("and-bm"), 1, 0, 0, 1],
                [sym("adr-lbl"), 16, "xjtbl_p4"],
                [sym("ldr-rx"), 16, 16, 1, 1],
                [sym("br"), 16],
                [sym("lbl"), "xjta_p4"],
                [sym("movz"), 0, 7, 0],
                [sym("ret")],
                [sym("lbl"), "xjtd_p4"],
                [sym("movz"), 0, 15, 0],
                [sym("ret")]
            ], [["xjtbl_p4", "xjta_p4", "xjtd_p4", "xjtd_p4", "xjtd_p4"]])
        ],
        [
            "a64-pos-heap-bump-alloc",
            True,
            xav_a64_dump("xfn_a64p5", [
                [sym("lbl"), "xfn_a64p5"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("sub-i"), 31, 31, 16],
                [sym("add-i"), 16, 27, 24],
                [sym("cmp-r"), 16, 26],
                [sym("bcond"), "hi", ".Lslow"],
                [sym("mov-rr"), 0, 27],
                [sym("mov-rr"), 27, 16],
                [sym("b"), ".Ldone"],
                [sym("lbl"), ".Lslow"],
                [sym("movz"), 0, 24, 0],
                [sym("bl"), "rt_alloc"],
                [sym("lbl"), ".Ldone"],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ])
        ],
        [
            "a64-pos-verified-clo-blr",
            True,
            xav_a64_dump("xfn_a64p6", [
                [sym("lbl"), "xfn_a64p6"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("sub-i"), 31, 31, 16],
                [sym("and-bm"), 17, 0, 0, 2],
                [sym("cmp-i"), 17, 4],
                [sym("bcond"), "ne", ".Lslow"],
                [sym("mov-rr"), 9, 0],
                [sym("ldur-x"), 16, 9, 4],
                [sym("blr"), 16],
                [sym("b"), ".Ldone"],
                [sym("lbl"), ".Lslow"],
                [sym("movz"), 0, 7, 0],
                [sym("lbl"), ".Ldone"],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ])
        ],
        [
            "a64-pos-strict-pure-clo",
            True,
            xav_a64_dump("xfn_a64p7", [[sym("lbl"), "xfn_a64p7"], [sym("adr-lbl-add"), 0, "rt_clo_car", 4], [sym("ret")]])
        ],
        [
            "a64-pos-tierA-ffi",
            None,
            xav_a64_dump("xfn_a64p8", [
                [sym("lbl"), "xfn_a64p8"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("bl"), "rt_ffi_read_u8"],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ])
        ]
    ]

# Negative AArch64 MIR fixtures group 1: privileged/system ops, standalone brk, x18, and unvalidated br/blr.
# local
def xav_a64_neg_priv_cases() -> list[Any]:
    return [
        [
            "a64-neg-priv-svc",
            None,
            xav_a64_dump("xfn_a64n1", [[sym("lbl"), "xfn_a64n1"], [sym("movz"), 8, 93, 0], [sym("svc"), 0], [sym("ret")]]),
            "forbidden privileged/system instruction: svc"
        ],
        [
            "a64-neg-priv-hvc",
            None,
            xav_a64_dump("xfn_a64n2", [[sym("lbl"), "xfn_a64n2"], [sym("hvc"), 0], [sym("ret")]]),
            "forbidden privileged/system instruction: hvc"
        ],
        [
            "a64-neg-priv-smc",
            None,
            xav_a64_dump("xfn_a64n3", [[sym("lbl"), "xfn_a64n3"], [sym("smc"), 0], [sym("ret")]]),
            "forbidden privileged/system instruction: smc"
        ],
        [
            "a64-neg-priv-msr-tpidr",
            None,
            xav_a64_dump("xfn_a64n4", [[sym("lbl"), "xfn_a64n4"], [sym("msr-tpidr"), 0], [sym("ret")]]),
            "forbidden privileged/system instruction: msr-tpidr"
        ],
        [
            "a64-neg-priv-mrs-tpidr",
            None,
            xav_a64_dump("xfn_a64n5", [[sym("lbl"), "xfn_a64n5"], [sym("mrs-tpidr"), 0], [sym("ret")]]),
            "forbidden privileged/system instruction: mrs-tpidr"
        ],
        [
            "a64-neg-priv-dc-cvau",
            None,
            xav_a64_dump("xfn_a64n6", [[sym("lbl"), "xfn_a64n6"], [sym("dc-cvau"), 0], [sym("ret")]]),
            "forbidden privileged/system instruction: dc-cvau"
        ],
        [
            "a64-neg-standalone-brk",
            None,
            xav_a64_dump("xfn_a64n7", [[sym("lbl"), "xfn_a64n7"], [sym("brk"), 0], [sym("ret")]]),
            "forbidden standalone brk"
        ],
        [
            "a64-neg-write-x18",
            None,
            xav_a64_dump("xfn_a64n8", [[sym("lbl"), "xfn_a64n8"], [sym("movz"), 18, 1, 0], [sym("ret")]]),
            "forbidden write to platform register x18"
        ],
        [
            "a64-neg-unvalidated-br",
            None,
            xav_a64_dump("xfn_a64n9", [[sym("lbl"), "xfn_a64n9"], [sym("br"), 0]]),
            "unvalidated indirect branch br x0"
        ],
        [
            "a64-neg-unvalidated-blr",
            None,
            xav_a64_dump("xfn_a64n10", [
                [sym("lbl"), "xfn_a64n10"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("blr"), 0],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "unvalidated indirect call blr x0"
        ]
    ]

# Negative AArch64 MIR fixtures group 2: stack alignment, frame pairing, below-SP writes, x29/x30 & callee-saved.
# local
def xav_a64_neg_frame_cases() -> list[Any]:
    return [
        [
            "a64-neg-unaligned-sp",
            None,
            xav_a64_dump("xfn_a64n11", [
                [sym("lbl"), "xfn_a64n11"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("sub-i"), 31, 31, 8],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "unaligned stack pointer sp"
        ],
        [
            "a64-neg-write-below-sp",
            None,
            xav_a64_dump("xfn_a64n12", [[sym("lbl"), "xfn_a64n12"], [sym("stur-x"), 0, 31, -8], [sym("ret")]]),
            "write below stack pointer sp"
        ],
        [
            "a64-neg-x29-clobber-saved-lr",
            None,
            xav_a64_dump("xfn_a64n13", [
                [sym("lbl"), "xfn_a64n13"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("sub-i"), 31, 31, 16],
                [sym("stur-x"), 0, 29, 8],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "overwrites saved x29/x30"
        ],
        [
            "a64-neg-x29-below-sp",
            None,
            xav_a64_dump("xfn_a64n14", [
                [sym("lbl"), "xfn_a64n14"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("sub-i"), 31, 31, 16],
                [sym("stur-x"), 0, 29, -32],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "write below stack pointer sp"
        ],
        [
            "a64-neg-corrupt-x29",
            None,
            xav_a64_dump("xfn_a64n15", [[sym("lbl"), "xfn_a64n15"], [sym("movz"), 29, 0, 0], [sym("ret")]]),
            "corrupted frame pointer x29"
        ],
        [
            "a64-neg-corrupt-x30",
            None,
            xav_a64_dump("xfn_a64n16", [[sym("lbl"), "xfn_a64n16"], [sym("movz"), 30, 0, 0], [sym("ret")]]),
            "corrupted link register x30"
        ],
        [
            "a64-neg-unbalanced-ret",
            None,
            xav_a64_dump("xfn_a64n17", [
                [sym("lbl"), "xfn_a64n17"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("ret")]
            ]),
            "unbalanced x29/x30 frame"
        ],
        [
            "a64-neg-call-unsaved-x30",
            None,
            xav_a64_dump("xfn_a64n18", [[sym("lbl"), "xfn_a64n18"], [sym("bl"), "rt_b_cons"], [sym("ret")]]),
            "clobbers unsaved link register x30"
        ],
        [
            "a64-neg-unrestored-x19",
            None,
            xav_a64_dump("xfn_a64n19", [
                [sym("lbl"), "xfn_a64n19"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("sub-i"), 31, 31, 16],
                [sym("movz"), 19, 42, 0],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "unrestored callee-saved register"
        ]
    ]

# Negative AArch64 MIR fixtures group 3: heap/TC integrity (x26/x27/x28), Tier A/B call policy, and branches/jtbls.
# local
def xav_a64_neg_policy_cases() -> list[Any]:
    return [
        [
            "a64-neg-clobber-x28",
            None,
            xav_a64_dump("xfn_a64n20", [[sym("lbl"), "xfn_a64n20"], [sym("movz"), 28, 0, 0], [sym("ret")]]),
            "forbidden modification of TC register x28"
        ],
        [
            "a64-neg-private-tc-store",
            None,
            xav_a64_dump("xfn_a64n21", [[sym("lbl"), "xfn_a64n21"], [sym("str-x"), 0, 28, 504], [sym("ret")]]),
            "forbidden write to private TC slot [x28 + 504]"
        ],
        [
            "a64-neg-clobber-x26",
            None,
            xav_a64_dump("xfn_a64n22", [[sym("lbl"), "xfn_a64n22"], [sym("movz"), 26, 0, 0], [sym("ret")]]),
            "forbidden modification of heap-limit register x26"
        ],
        [
            "a64-neg-corrupt-x27",
            None,
            xav_a64_dump("xfn_a64n23", [[sym("lbl"), "xfn_a64n23"], [sym("movz"), 27, 0, 0], [sym("ret")]]),
            "corrupted heap pointer x27"
        ],
        [
            "a64-neg-unaligned-x27",
            None,
            xav_a64_dump("xfn_a64n24", [[sym("lbl"), "xfn_a64n24"], [sym("add-i"), 27, 27, 3], [sym("ret")]]),
            "unaligned or non-positive heap pointer bump on x27"
        ],
        [
            "a64-neg-unguarded-x27-mov",
            None,
            xav_a64_dump("xfn_a64n25", [[sym("lbl"), "xfn_a64n25"], [sym("add-i"), 16, 27, 24], [sym("mov-rr"), 27, 16], [sym("ret")]]),
            "corrupted heap pointer x27"
        ],
        [
            "a64-neg-call-rt-pal",
            None,
            xav_a64_dump("xfn_a64n26", [
                [sym("lbl"), "xfn_a64n26"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("bl"), "rt_pal_mprotect"],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "non-user-callable runtime routine: rt_pal_mprotect"
        ],
        [
            "a64-neg-call-rt-gc-run",
            None,
            xav_a64_dump("xfn_a64n27", [
                [sym("lbl"), "xfn_a64n27"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("bl"), "rt_gc_run"],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "non-user-callable runtime routine: rt_gc_run"
        ],
        [
            "a64-neg-strict-write-file",
            True,
            xav_a64_dump("xfn_a64n28", [
                [sym("lbl"), "xfn_a64n28"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("bl"), "rt_b_write_file"],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "forbidden effectful runtime routine under --strict-unpriv: rt_b_write_file"
        ],
        [
            "a64-neg-strict-ffi",
            True,
            xav_a64_dump("xfn_a64n29", [
                [sym("lbl"), "xfn_a64n29"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("bl"), "rt_ffi_read_u8"],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "forbidden effectful runtime routine under --strict-unpriv: rt_ffi_read_u8"
        ],
        [
            "a64-neg-strict-clo-write",
            True,
            xav_a64_dump("xfn_a64n30", [[sym("lbl"), "xfn_a64n30"], [sym("adr-lbl-add"), 0, "rt_clo_write_file", 4], [sym("ret")]]),
            "forbidden adr-lbl of effectful builtin closure under --strict-unpriv: rt_clo_write_file"
        ],
        [
            "a64-neg-strict-cross-unit",
            True,
            xav_a64_dump("xfn_a64n31", [
                [sym("lbl"), "xfn_a64n31"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("bl"), "xfn_external_unverified"],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "forbidden cross-unit call/jump under --strict-unpriv: xfn_external_unverified"
        ],
        [
            "a64-neg-undef-local-br",
            None,
            xav_a64_dump("xfn_a64n32", [[sym("lbl"), "xfn_a64n32"], [sym("b"), ".Lmissing_target"]]),
            "branch to undefined local label: .Lmissing_target"
        ],
        [
            "a64-neg-jtbl-oob",
            None,
            xav_a64_jtbl_dump("xfn_a64n33", [
                [sym("lbl"), "xfn_a64n33"],
                [sym("cmp-i"), 0, 3],
                [sym("bcond"), "cs", "xjtd_n33"],
                [sym("adr-lbl"), 16, "xjtbl_n33"],
                [sym("ldr-rx"), 16, 16, 0, 1],
                [sym("br"), 16],
                [sym("lbl"), "xjta_n33"],
                [sym("movz"), 0, 7, 0],
                [sym("ret")],
                [sym("lbl"), "xjtd_n33"],
                [sym("movz"), 0, 15, 0],
                [sym("ret")]
            ], [["xjtbl_n33", "xjta_n33", "xjtd_n33"]]),
            "exceeds table span 2"
        ],
        [
            "a64-neg-jtbl-signed-ge",
            None,
            xav_a64_jtbl_dump("xfn_a64n34", [
                [sym("lbl"), "xfn_a64n34"],
                [sym("cmp-i"), 0, 2],
                [sym("bcond"), "ge", "xjtd_n34"],
                [sym("adr-lbl"), 16, "xjtbl_n34"],
                [sym("ldr-rx"), 16, 16, 0, 1],
                [sym("br"), 16],
                [sym("lbl"), "xjta_n34"],
                [sym("movz"), 0, 7, 0],
                [sym("ret")],
                [sym("lbl"), "xjtd_n34"],
                [sym("movz"), 0, 15, 0],
                [sym("ret")]
            ], [["xjtbl_n34", "xjta_n34", "xjtd_n34"]]),
            "not proven in [0, 2)"
        ],
        [
            "a64-neg-jtbl-nometa",
            None,
            xav_a64_dump("xfn_a64n35", [
                [sym("lbl"), "xfn_a64n35"],
                [sym("movz"), 0, 0, 0],
                [sym("adr-lbl"), 16, "xjtbl_n35"],
                [sym("ldr-rx"), 16, 16, 0, 1],
                [sym("br"), 16],
                [sym("lbl"), "xjta_n35"],
                [sym("ret")]
            ]),
            "missing jump-table metadata for xjtbl_n35"
        ],
        [
            "a64-neg-fp-copy-clobber-lr",
            None,
            xav_a64_dump("xfn_a64n36", [
                [sym("lbl"), "xfn_a64n36"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("sub-i"), 31, 31, 16],
                [sym("add-i"), 17, 29, 8],
                [sym("str-x"), 0, 17, 0],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "overwrites saved x29/x30"
        ],
        [
            "a64-neg-fp-copy-below-sp",
            None,
            xav_a64_dump("xfn_a64n37", [
                [sym("lbl"), "xfn_a64n37"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("sub-i"), 31, 31, 16],
                [sym("sub-i"), 17, 29, 512],
                [sym("str-x"), 0, 17, 0],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "write below stack pointer sp"
        ],
        [
            "a64-neg-tc-copy-private-store",
            None,
            xav_a64_dump("xfn_a64n38", [[sym("lbl"), "xfn_a64n38"], [sym("add-i"), 17, 28, 504], [sym("str-x"), 0, 17, 0], [sym("ret")]]),
            "forbidden write to private TC slot [x28 + 504]"
        ],
        [
            "a64-neg-adr-str-rt-global",
            None,
            xav_a64_dump("xfn_a64n39", [[sym("lbl"), "xfn_a64n39"], [sym("adr-str-x"), 0, 17, "rt_sa_main_tc"], [sym("ret")]]),
            "forbidden adr-str-x to non-global/counter label: rt_sa_main_tc"
        ]
    ]

# Negative AArch64 MIR fixtures group 4: adversarial red-team hardening (C1-C4, H1-H3, M1-M4).
# local
def xav_a64_neg_hardening_cases() -> list[Any]:
    return [
        [
            "a64-neg-c1-stp-pre-x28",
            None,
            xav_a64_dump("xfn_a64c1a", [[sym("lbl"), "xfn_a64c1a"], [sym("stp-pre"), 0, 1, 28, 8], [sym("ret")]]),
            "forbidden stp-pre writeback on non-sp base x28"
        ],
        [
            "a64-neg-c1-ldp-post-x28",
            None,
            xav_a64_dump("xfn_a64c1b", [[sym("lbl"), "xfn_a64c1b"], [sym("ldp-post"), 0, 1, 28, 2], [sym("ret")]]),
            "forbidden ldp-post writeback on non-sp base x28"
        ],
        [
            "a64-neg-c2-launder-orr-x28",
            None,
            xav_a64_dump("xfn_a64c2a", [[sym("lbl"), "xfn_a64c2a"], [sym("orr-r"), 0, 31, 28], [sym("str-x"), 1, 0, 504], [sym("ret")]]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        [
            "a64-neg-c2-launder-add-lsl-x28",
            None,
            xav_a64_dump("xfn_a64c2b", [
                [sym("lbl"), "xfn_a64c2b"],
                [sym("movz"), 1, 0, 0],
                [sym("add-r-lsl"), 0, 28, 1, 0],
                [sym("str-x"), 1, 0, 504],
                [sym("ret")]
            ]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        [
            "a64-neg-c2-launder-csel-x29",
            None,
            xav_a64_dump("xfn_a64c2c", [
                [sym("lbl"), "xfn_a64c2c"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("csel"), 0, 29, 1, "eq"],
                [sym("str-x"), 2, 0, 8],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        [
            "a64-neg-c2-launder-fmov-x28",
            None,
            xav_a64_dump("xfn_a64c2d", [
                [sym("lbl"), "xfn_a64c2d"],
                [sym("fmov-dx"), 0, 28],
                [sym("fmov-xd"), 1, 0],
                [sym("str-x"), 2, 1, 504],
                [sym("ret")]
            ]),
            "forbidden move of TC/frame/stack pointer into FP/SIMD"
        ],
        [
            "a64-neg-c2-escape-x28-mem",
            None,
            xav_a64_dump("xfn_a64c2e", [[sym("lbl"), "xfn_a64c2e"], [sym("str-x"), 28, 0, 0], [sym("ret")]]),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        [
            "a64-neg-c2-tc-base-reload",
            None,
            xav_a64_dump("xfn_a64c2f", [[sym("lbl"), "xfn_a64c2f"], [sym("ldr-x"), 0, 28, 0], [sym("str-x"), 1, 0, 504], [sym("ret")]]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        [
            "a64-neg-c3-unframed-sp-alias",
            None,
            xav_a64_dump("xfn_a64c3", [[sym("lbl"), "xfn_a64c3"], [sym("mov-rr"), 0, 31], [sym("stur-x"), 1, 0, -16], [sym("ret")]]),
            "write below stack pointer sp"
        ],
        [
            "a64-neg-c4-onesided-ptr-merge",
            None,
            xav_a64_dump("xfn_a64c4", [
                [sym("lbl"), "xfn_a64c4"],
                [sym("cbz"), 1, ".Lc4_b"],
                [sym("movz"), 0, 0, 0],
                [sym("b"), ".Lc4_m"],
                [sym("lbl"), ".Lc4_b"],
                [sym("mov-rr"), 0, 28],
                [sym("lbl"), ".Lc4_m"],
                [sym("str-x"), 2, 0, 504],
                [sym("ret")]
            ]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        [
            "a64-neg-h1-sp-clobber-saved-fp",
            None,
            xav_a64_dump("xfn_a64h1a", [
                [sym("lbl"), "xfn_a64h1a"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("str-x"), 0, 31, 0],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "overwrites saved x29/x30 or caller frame"
        ],
        [
            "a64-neg-h1-sp-clobber-cs-save",
            None,
            xav_a64_dump("xfn_a64h1b", [
                [sym("lbl"), "xfn_a64h1b"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("sub-i"), 31, 31, 16],
                [sym("stur-x"), 19, 29, -16],
                [sym("movz"), 19, 99, 0],
                [sym("str-x"), 0, 31, 0],
                [sym("ldur-x"), 19, 29, -16],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "unrestored callee-saved register"
        ],
        [
            "a64-neg-h2-unk-x2-store",
            None,
            xav_a64_dump("xfn_a64h2", [[sym("lbl"), "xfn_a64h2"], [sym("orr-r"), 2, 31, 28], [sym("str-x"), 0, 2, 0], [sym("ret")]]),
            "store through unknown-offset frame/TC pointer x2"
        ],
        [
            "a64-neg-h3-flag-sp-escape",
            None,
            xav_a64_dump("xfn_a64h3a", [
                [sym("lbl"), "xfn_a64h3a"],
                [sym("ldr-x"), 9, 28, 208],
                [sym("cbz"), 9, ".Lh3a"],
                [sym("ldr-x"), 29, 9, 8],
                [sym("mov-rr"), 31, 16],
                [sym("ret")],
                [sym("lbl"), ".Lh3a"],
                [sym("ret")]
            ]),
            "corrupted frame pointer x29"
        ],
        [
            "a64-neg-h3-fake-unwind-tail",
            None,
            xav_a64_dump("xfn_a64h3b", [
                [sym("lbl"), "xfn_a64h3b"],
                [sym("ldr-x"), 29, 9, 8],
                [sym("ldr-x"), 16, 9, 16],
                [sym("mov-rr"), 31, 16],
                [sym("ldr-x"), 16, 9, 24],
                [sym("br"), 16]
            ]),
            "catch unwind tail without verified non-null catch-top in x9"
        ],
        [
            "a64-neg-m1-unchecked-x27-bump",
            None,
            xav_a64_dump("xfn_a64m1", [[sym("lbl"), "xfn_a64m1"], [sym("add-i"), 27, 27, 16], [sym("ret")]]),
            "unchecked heap pointer bump on x27 without x26 limit proof"
        ],
        [
            "a64-neg-m3-paciasp",
            None,
            xav_a64_dump("xfn_a64m3a", [[sym("lbl"), "xfn_a64m3a"], [sym("paciasp")], [sym("ret")]]),
            "forbidden privileged/system instruction: paciasp"
        ],
        [
            "a64-neg-m3-autiasp",
            None,
            xav_a64_dump("xfn_a64m3b", [[sym("lbl"), "xfn_a64m3b"], [sym("autiasp")], [sym("ret")]]),
            "forbidden privileged/system instruction: autiasp"
        ],
        [
            "a64-neg-m3-bti",
            None,
            xav_a64_dump("xfn_a64m3c", [[sym("lbl"), "xfn_a64m3c"], [sym("bti")], [sym("ret")]]),
            "forbidden privileged/system instruction: bti"
        ],
        [
            "a64-neg-m3-retaa",
            None,
            xav_a64_dump("xfn_a64m3d", [[sym("lbl"), "xfn_a64m3d"], [sym("retaa")]]),
            "forbidden privileged/system instruction: retaa"
        ],
        [
            "a64-neg-m3-braa",
            None,
            xav_a64_dump("xfn_a64m3e", [[sym("lbl"), "xfn_a64m3e"], [sym("braa"), 0, 1]]),
            "forbidden privileged/system instruction: braa"
        ],
        [
            "a64-neg-m3-dc-zva",
            None,
            xav_a64_dump("xfn_a64m3f", [[sym("lbl"), "xfn_a64m3f"], [sym("dc-zva"), 0], [sym("ret")]]),
            "forbidden privileged/system instruction: dc-zva"
        ],
        [
            "a64-neg-m3-dc-civac",
            None,
            xav_a64_dump("xfn_a64m3g", [[sym("lbl"), "xfn_a64m3g"], [sym("dc-civac"), 0], [sym("ret")]]),
            "forbidden privileged/system instruction: dc-civac"
        ],
        [
            "a64-neg-m3-mrs-cntvct",
            None,
            xav_a64_dump("xfn_a64m3h", [[sym("lbl"), "xfn_a64m3h"], [sym("mrs-cntvct"), 0], [sym("ret")]]),
            "forbidden privileged/system instruction: mrs-cntvct"
        ],
        [
            "a64-neg-m3-sys",
            None,
            xav_a64_dump("xfn_a64m3i", [[sym("lbl"), "xfn_a64m3i"], [sym("sys"), 0, 0, 0, 0], [sym("ret")]]),
            "forbidden privileged/system instruction: sys"
        ],
        [
            "a64-neg-m4-and-bm-sp",
            None,
            xav_a64_dump("xfn_a64m4", [[sym("lbl"), "xfn_a64m4"], [sym("and-bm"), 31, 0, 0, 3], [sym("ret")]]),
            "invalid logical bitmask operand (rd=31 writes sp)"
        ],
        [
            "a64-neg-tc-wide-stp-spill",
            None,
            xav_a64_dump("xfn_a64tw", [[sym("lbl"), "xfn_a64tw"], [sym("stp-q-off"), 0, 1, 28, 16], [sym("ret")]]),
            "forbidden write to private TC slot [x28 + 256]"
        ],
        [
            "a64-neg-clo-self-clobber-and",
            None,
            xav_a64_dump("xfn_a64csc", [
                [sym("lbl"), "xfn_a64csc"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("and-bm"), 0, 0, 0, 2],
                [sym("cmp-i"), 0, 4],
                [sym("bcond"), "ne", ".Lbad"],
                [sym("ldur-x"), 16, 0, 4],
                [sym("blr"), 16],
                [sym("lbl"), ".Lbad"],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "unvalidated indirect call blr x16"
        ]
    ]

# Negative AArch64 MIR fixtures group 5: Round-2 adversarial fixes (A-1..A-3, B-H1, B-H2).
# local
def xav_a64_neg_round2_cases() -> list[Any]:
    return [
        [
            "a64-neg-a1-crec-merge-launder",
            None,
            xav_a64_dump("xfn_a64a1", [
                [sym("lbl"), "xfn_a64a1"],
                [sym("cbz"), 1, ".La1_b"],
                [sym("movz"), 17, 8704, 0],
                [sym("add-r"), 2, 28, 17],
                [sym("b"), ".La1_m"],
                [sym("lbl"), ".La1_b"],
                [sym("movz"), 2, 0, 0],
                [sym("lbl"), ".La1_m"],
                [sym("str-x"), 0, 2, 0],
                [sym("ret")]
            ]),
            "unverified catch record field store at [x28 + 8704]"
        ],
        [
            "a64-neg-a2-adr-str-escape-x28",
            None,
            xav_a64_dump("xfn_a64a2", [[sym("lbl"), "xfn_a64a2"], [sym("adr-str-x"), 28, 17, "xglb_leak"], [sym("ret")]]),
            "forbidden adr-str-x escaping TC/frame/stack pointer"
        ],
        [
            "a64-neg-a3-casal-clobber-x28",
            None,
            xav_a64_dump("xfn_a64a3a", [[sym("lbl"), "xfn_a64a3a"], [sym("casal-x"), 28, 0, 1], [sym("ret")]]),
            "forbidden modification of TC register x28"
        ],
        [
            "a64-neg-a3-casal-clobber-x19",
            None,
            xav_a64_dump("xfn_a64a3c", [[sym("lbl"), "xfn_a64a3c"], [sym("casal-x"), 19, 0, 1], [sym("ret")]]),
            "unrestored callee-saved register"
        ],
        [
            "a64-neg-a3-casal-escape-x28",
            None,
            xav_a64_dump("xfn_a64a3b", [[sym("lbl"), "xfn_a64a3b"], [sym("casal-x"), 0, 28, 1], [sym("ret")]]),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        [
            "a64-neg-bh1-stale-hp-pre",
            None,
            xav_a64_dump("xfn_a64bh1", [
                [sym("lbl"), "xfn_a64bh1"],
                [sym("add-i"), 16, 27, 2048],
                [sym("cmp-r"), 16, 26],
                [sym("bcond"), "hi", ".Lbh1_s"],
                [sym("add-i"), 27, 27, 2048],
                [sym("cmp-r"), 16, 26],
                [sym("bcond"), "hi", ".Lbh1_s"],
                [sym("add-i"), 27, 27, 2048],
                [sym("ret")],
                [sym("lbl"), ".Lbh1_s"],
                [sym("ret")]
            ]),
            "unchecked heap pointer bump on x27 without x26 limit proof"
        ],
        [
            "a64-neg-bh2-clobber-saved-x9",
            None,
            xav_a64_dump("xfn_a64bh2", [
                [sym("lbl"), "xfn_a64bh2"],
                [sym("ldr-x"), 9, 28, 208],
                [sym("cbz"), 9, ".Lbh2_z"],
                [sym("stp-pre"), 9, 30, 31, -2],
                [sym("str-x"), 0, 31, 0],
                [sym("ldp-post"), 9, 30, 31, 2],
                [sym("ldr-x"), 29, 9, 8],
                [sym("ldr-x"), 16, 9, 16],
                [sym("mov-rr"), 31, 16],
                [sym("ldr-x"), 16, 9, 24],
                [sym("br"), 16],
                [sym("lbl"), ".Lbh2_z"],
                [sym("ret")]
            ]),
            "ldp-post reloads x29/x30 from an unverified stack slot"
        ]
    ]

# Negative AArch64 MIR fixtures group 6 (B4 red-team, part 1): the B4-1 ldp-post x29/x30 reload and B4-3 catch
# record head fixes, then LSE/exclusive/indexed stores, TC span edges, sp arithmetic and frame pairing shapes.
# local
def xav_a64_neg_b4_cases_a() -> list[Any]:
    return [
        [
            "a64-neg-b4-ldp-post-x30",
            None,
            xav_a64_dump("xfn_b4n1", [
                [sym("lbl"), "xfn_b4n1"],
                [sym("stp-pre"), 0, 1, 31, -2],
                [sym("ldp-post"), 1, 30, 31, 2],
                [sym("ret")]
            ]),
            "ldp-post reloads x29/x30 from an unverified stack slot"
        ],
        [
            "a64-neg-b4-ldp-post-x29",
            None,
            xav_a64_dump("xfn_b4n2", [
                [sym("lbl"), "xfn_b4n2"],
                [sym("stp-pre"), 0, 1, 31, -2],
                [sym("ldp-post"), 29, 2, 31, 2],
                [sym("ret")]
            ]),
            "ldp-post reloads x29/x30 from an unverified stack slot"
        ],
        [
            "a64-neg-b4-ldp-post-9-30-unverified",
            None,
            xav_a64_dump("xfn_b4n3", [
                [sym("lbl"), "xfn_b4n3"],
                [sym("stp-pre"), 9, 0, 31, -2],
                [sym("ldp-post"), 9, 30, 31, 2],
                [sym("ret")]
            ]),
            "ldp-post reloads x29/x30 from an unverified stack slot"
        ],
        [
            "a64-neg-b4-fps-unframed-clobber-lr",
            True,
            xav_a64_dump("xfn_b4r1", [
                [sym("lbl"), "xfn_b4r1"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("str-x"), 0, 31, 8],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "store overwrites saved x29/x30 or caller frame"
        ],
        [
            "a64-neg-b4-forge-initial-frame-handler",
            True,
            xav_a64_dump("xfn_b4r2", [
                [sym("lbl"), "xfn_b4r2"],
                [sym("add-i12"), 1, 28, 2],
                [sym("add-i"), 1, 1, 512],
                [sym("str-x"), 0, 1, 24],
                [sym("str-x"), 1, 28, 208],
                [sym("ldr-x"), 9, 28, 208],
                [sym("cbz"), 9, ".Lb4r2"],
                [sym("ldr-x"), 29, 9, 8],
                [sym("ldr-x"), 16, 9, 16],
                [sym("mov-rr"), 31, 16],
                [sym("ldr-x"), 16, 9, 24],
                [sym("br"), 16],
                [sym("lbl"), ".Lb4r2"],
                [sym("ret")]
            ]),
            "unverified catch record field store at [x28 + 8728]"
        ],
        [
            "a64-neg-b4-catch-top-integer",
            True,
            xav_a64_dump("xfn_b4r3", [[sym("lbl"), "xfn_b4r3"], [sym("movz"), 0, 4660, 0], [sym("str-x"), 0, 28, 208], [sym("ret")]]),
            "catch top [x28 + 208] set to an unverified catch record"
        ],
        [
            "a64-neg-b4-catch-top-str-w-212",
            True,
            xav_a64_dump("xfn_b4r6", [[sym("lbl"), "xfn_b4r6"], [sym("movz"), 0, 4660, 0], [sym("str-w"), 0, 28, 212], [sym("ret")]]),
            "forbidden write to private TC slot [x28 + 212]"
        ],
        [
            "a64-neg-b4-catch-top-str-b-209",
            True,
            xav_a64_dump("xfn_b4r7", [[sym("lbl"), "xfn_b4r7"], [sym("movz"), 0, 52, 0], [sym("str-b"), 0, 28, 209], [sym("ret")]]),
            "forbidden write to private TC slot [x28 + 209]"
        ],
        [
            "a64-neg-b4-catch-top-stur-204",
            True,
            xav_a64_dump("xfn_b4r8", [[sym("lbl"), "xfn_b4r8"], [sym("movz"), 0, 52, 0], [sym("stur-x"), 0, 28, 204], [sym("ret")]]),
            "forbidden write to private TC slot [x28 + 204]"
        ],
        [
            "a64-neg-b4-crec-handler-integer",
            True,
            xav_a64_dump("xfn_b4r4", [
                [sym("lbl"), "xfn_b4r4"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("sub-i"), 31, 31, 16],
                [sym("ldr-x"), 9, 28, 208],
                [sym("add-i"), 10, 9, 32],
                [sym("movz"), 12, 63392, 0],
                [sym("add-r"), 11, 28, 12],
                [sym("cmp-r"), 10, 11],
                [sym("bcond"), "cs", ".Lb4r4"],
                [sym("movz"), 0, 4660, 0],
                [sym("str-x"), 9, 10, 0],
                [sym("str-x"), 29, 10, 8],
                [sym("mov-rr"), 12, 31],
                [sym("str-x"), 12, 10, 16],
                [sym("str-x"), 0, 10, 24],
                [sym("str-x"), 10, 28, 208],
                [sym("lbl"), ".Lb4r4"],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "unverified catch record field store at offset 24"
        ],
        [
            "a64-neg-b4-stp-head-wrong-field",
            True,
            xav_a64_dump("xfn_b4r5", [
                [sym("lbl"), "xfn_b4r5"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("ldr-x"), 1, 28, 208],
                [sym("add-i12"), 2, 28, 2],
                [sym("add-i"), 2, 2, 528],
                [sym("stp-off"), 1, 29, 2, 0],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "unverified catch record field store at [x28 + 8720]"
        ],
        [
            "a64-neg-b4-crec-stp-head-plain",
            True,
            xav_a64_dump("xfn_b4n4", [
                [sym("lbl"), "xfn_b4n4"],
                [sym("ldr-x"), 1, 28, 208],
                [sym("add-i"), 2, 1, 32],
                [sym("movz"), 12, 63392, 0],
                [sym("add-r"), 11, 28, 12],
                [sym("cmp-r"), 2, 11],
                [sym("bcond"), "cs", ".Lf"],
                [sym("movz"), 0, 5, 0],
                [sym("stp-off"), 0, 29, 2, 0],
                [sym("lbl"), ".Lf"],
                [sym("ret")]
            ]),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        [
            "a64-neg-b4-crec-stp-head-not-fp",
            True,
            xav_a64_dump("xfn_b4n5", [
                [sym("lbl"), "xfn_b4n5"],
                [sym("ldr-x"), 1, 28, 208],
                [sym("add-i"), 2, 1, 32],
                [sym("movz"), 12, 63392, 0],
                [sym("add-r"), 11, 28, 12],
                [sym("cmp-r"), 2, 11],
                [sym("bcond"), "cs", ".Lf"],
                [sym("stp-off"), 1, 29, 2, 1],
                [sym("lbl"), ".Lf"],
                [sym("ret")]
            ]),
            "forbidden store escaping TC/frame/stack pointer to memory"
        ],
        [
            "a64-neg-b4-stlxr-x28",
            None,
            xav_a64_dump("xfn_b4n6", [[sym("lbl"), "xfn_b4n6"], [sym("stlxr-x"), 1, 0, 28], [sym("ret")]]),
            "forbidden indexed/atomic store through frame/stack/TC base x28"
        ],
        [
            "a64-neg-b4-ldaddal-sp",
            None,
            xav_a64_dump("xfn_b4n7", [[sym("lbl"), "xfn_b4n7"], [sym("ldaddal-x"), 0, 1, 31], [sym("ret")]]),
            "forbidden indexed/atomic store through frame/stack/TC base x31"
        ],
        [
            "a64-neg-b4-swpal-x29",
            None,
            xav_a64_dump("xfn_b4n8", [
                [sym("lbl"), "xfn_b4n8"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("swpal-x"), 0, 1, 29],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "forbidden indexed/atomic store through frame/stack/TC base x29"
        ],
        [
            "a64-neg-b4-str-rx-sp",
            None,
            xav_a64_dump("xfn_b4n9", [[sym("lbl"), "xfn_b4n9"], [sym("str-rx"), 0, 31, 1, 0], [sym("ret")]]),
            "forbidden indexed/atomic store through frame/stack/TC base x31"
        ],
        [
            "a64-neg-b4-stur-neg-tc",
            None,
            xav_a64_dump("xfn_b4n10", [[sym("lbl"), "xfn_b4n10"], [sym("stur-x"), 0, 28, -8], [sym("ret")]]),
            "forbidden write to private TC slot [x28 + -8]"
        ],
        [
            "a64-neg-b4-tc-pair-span",
            None,
            xav_a64_dump("xfn_b4n11", [[sym("lbl"), "xfn_b4n11"], [sym("stp-off"), 0, 1, 28, 32], [sym("ret")]]),
            "forbidden write to private TC slot [x28 + 256]"
        ],
        [
            "a64-neg-b4-sp-add-ext-dyn",
            None,
            xav_a64_dump("xfn_b4n12", [[sym("lbl"), "xfn_b4n12"], [sym("add-ext"), 31, 31, 0], [sym("ret")]]),
            "unknown dynamic sp adjustment"
        ],
        [
            "a64-neg-b4-sp-mov-rr",
            None,
            xav_a64_dump("xfn_b4n13", [[sym("lbl"), "xfn_b4n13"], [sym("mov-rr"), 31, 0], [sym("ret")]]),
            "untracked modification of sp"
        ],
        [
            "a64-neg-b4-sp-from-gpr",
            None,
            xav_a64_dump("xfn_b4n14", [[sym("lbl"), "xfn_b4n14"], [sym("add-i"), 31, 0, 16], [sym("ret")]]),
            "sp set from non-sp base register"
        ],
        [
            "a64-neg-b4-sp-unaligned-sub12",
            None,
            xav_a64_dump("xfn_b4n15", [[sym("lbl"), "xfn_b4n15"], [sym("sub-i"), 31, 31, 24], [sym("ret")]]),
            "unaligned stack pointer sp (-24)"
        ],
        [
            "a64-neg-b4-sp-raise-unframed",
            None,
            xav_a64_dump("xfn_b4n16", [[sym("lbl"), "xfn_b4n16"], [sym("add-i"), 31, 31, 16], [sym("ret")]]),
            "stack pointer sp raised above frame base"
        ],
        [
            "a64-neg-b4-stp-pre-positive",
            None,
            xav_a64_dump("xfn_b4n17", [[sym("lbl"), "xfn_b4n17"], [sym("stp-pre"), 0, 1, 31, 2], [sym("ret")]]),
            "unbalanced or out-of-frame stp-pre on sp"
        ],
        [
            "a64-neg-b4-ldp-post-above-entry",
            None,
            xav_a64_dump("xfn_b4n18", [[sym("lbl"), "xfn_b4n18"], [sym("ldp-post"), 0, 1, 31, 2], [sym("ret")]]),
            "unbalanced ldp-post on sp"
        ],
        [
            "a64-neg-b4-x30-adr",
            None,
            xav_a64_dump("xfn_b4n19", [[sym("lbl"), "xfn_b4n19"], [sym("adr-lbl"), 30, ".Lx"], [sym("lbl"), ".Lx"], [sym("ret")]]),
            "corrupted link register x30"
        ],
        [
            "a64-neg-b4-x29-ldp-off",
            None,
            xav_a64_dump("xfn_b4n20", [
                [sym("lbl"), "xfn_b4n20"],
                [sym("stp-pre"), 0, 1, 31, -2],
                [sym("ldp-off"), 29, 0, 31, 0],
                [sym("ldp-post"), 2, 3, 31, 2],
                [sym("ret")]
            ]),
            "corrupted frame pointer x29"
        ],
        [
            "a64-neg-b4-x25-ldp-post",
            None,
            xav_a64_dump("xfn_b4n21", [
                [sym("lbl"), "xfn_b4n21"],
                [sym("stp-pre"), 0, 1, 31, -2],
                [sym("ldp-post"), 25, 0, 31, 2],
                [sym("ret")]
            ]),
            "unrestored callee-saved register"
        ],
        [
            "a64-neg-b4-cs-wrong-slot",
            None,
            xav_a64_dump("xfn_b4n22", [
                [sym("lbl"), "xfn_b4n22"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("sub-i"), 31, 31, 16],
                [sym("stur-x"), 19, 29, -16],
                [sym("movz"), 19, 1, 0],
                [sym("ldur-x"), 19, 29, -8],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "unrestored callee-saved register"
        ],
        [
            "a64-neg-b4-blr-frameless",
            None,
            xav_a64_dump("xfn_b4n23", [
                [sym("lbl"), "xfn_b4n23"],
                [sym("and-bm"), 17, 0, 0, 2],
                [sym("cmp-i"), 17, 4],
                [sym("bcond"), "ne", ".Lx"],
                [sym("ldur-x"), 16, 0, 4],
                [sym("blr"), 16],
                [sym("lbl"), ".Lx"],
                [sym("ret")]
            ]),
            "call clobbers unsaved link register x30"
        ],
        [
            "a64-neg-b4-x18-ldp-off",
            None,
            xav_a64_dump("xfn_b4n24", [
                [sym("lbl"), "xfn_b4n24"],
                [sym("stp-pre"), 0, 1, 31, -2],
                [sym("ldp-off"), 18, 0, 31, 0],
                [sym("ldp-post"), 2, 3, 31, 2],
                [sym("ret")]
            ]),
            "forbidden write to platform register x18"
        ]
    ]

# Negative AArch64 MIR fixtures group 7 (B4 red-team, part 2): reserved registers, provenance laundering into FP and
# global stores, call/branch policy, operand shapes, and the B4-2 and-bm0 jump-table bound fix with table edges.
# local
def xav_a64_neg_b4_cases_b() -> list[Any]:
    return [
        [
            "a64-neg-b4-x28-ldaddal-rt",
            None,
            xav_a64_dump("xfn_b4n25", [[sym("lbl"), "xfn_b4n25"], [sym("ldaddal-x"), 0, 28, 1], [sym("ret")]]),
            "forbidden modification of TC register x28"
        ],
        [
            "a64-neg-b4-x26-csel",
            None,
            xav_a64_dump("xfn_b4n26", [[sym("lbl"), "xfn_b4n26"], [sym("csel"), 26, 0, 1, "eq"], [sym("ret")]]),
            "forbidden modification of heap-limit register x26"
        ],
        [
            "a64-neg-b4-x27-bump-12",
            None,
            xav_a64_dump("xfn_b4n27", [[sym("lbl"), "xfn_b4n27"], [sym("movz"), 1, 12, 0], [sym("add-r"), 27, 27, 1], [sym("ret")]]),
            "unchecked heap pointer bump on x27 without x26 limit proof"
        ],
        [
            "a64-neg-b4-x27-ld-wrong-tc",
            None,
            xav_a64_dump("xfn_b4n28", [[sym("lbl"), "xfn_b4n28"], [sym("ldr-x"), 27, 28, 8], [sym("ret")]]),
            "corrupted heap pointer x27"
        ],
        [
            "a64-neg-b4-adr-str-code",
            None,
            xav_a64_dump("xfn_b4n29", [[sym("lbl"), "xfn_b4n29"], [sym("adr-str-x"), 0, 17, "xfn_b4n29"], [sym("ret")]]),
            "forbidden adr-str-x to non-global/counter label: xfn_b4n"
        ],
        [
            "a64-neg-b4-tc-add-r-unk",
            None,
            xav_a64_dump("xfn_b4n30", [[sym("lbl"), "xfn_b4n30"], [sym("add-r"), 0, 28, 1], [sym("str-x"), 2, 0, 504], [sym("ret")]]),
            "store through unknown-offset frame/TC pointer x0"
        ],
        [
            "a64-neg-b4-fmov-sx-x28",
            None,
            xav_a64_dump("xfn_b4n31", [[sym("lbl"), "xfn_b4n31"], [sym("fmov-sx"), 0, 28], [sym("ret")]]),
            "forbidden move of TC/frame/stack pointer into FP/SIMD register"
        ],
        [
            "a64-neg-b4-scvtf-x29",
            None,
            xav_a64_dump("xfn_b4n32", [
                [sym("lbl"), "xfn_b4n32"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("scvtf-dx"), 0, 29],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "forbidden move of TC/frame/stack pointer into FP/SIMD register"
        ],
        [
            "a64-neg-b4-vdup-x28",
            None,
            xav_a64_dump("xfn_b4n33", [[sym("lbl"), "xfn_b4n33"], [sym("v-dup-gpr"), sym("d2"), 0, 28], [sym("ret")]]),
            "forbidden move of TC/frame/stack pointer into FP/SIMD register"
        ],
        [
            "a64-neg-b4-bl-data",
            None,
            xav_a64_dump("xfn_b4n34", [
                [sym("lbl"), "xfn_b4n34"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("bl"), "xstr_1"],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ]),
            "forbidden transfer to data/closure label: xstr_1"
        ],
        [
            "a64-neg-b4-b-rt-gc",
            None,
            xav_a64_dump("xfn_b4n35", [[sym("lbl"), "xfn_b4n35"], [sym("b"), "rt_gc_run"]]),
            "non-user-callable runtime routine: rt_gc_run"
        ],
        [
            "a64-neg-b4-tail-framed",
            None,
            xav_a64_dump("xfn_b4n36", [
                [sym("lbl"), "xfn_b4n36"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("b"), "xfn_other"]
            ]),
            "tail branch to xfn_other with unbalanced x29/x30 frame still active"
        ],
        [
            "a64-neg-b4-nested-frame",
            None,
            xav_a64_dump("xfn_b4n37", [
                [sym("lbl"), "xfn_b4n37"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("ret")]
            ]),
            "nested stp-pre x29/x30 while frame is active"
        ],
        [
            "a64-neg-b4-cond-fall-off",
            None,
            xav_a64_dump("xfn_b4n38", [[sym("lbl"), "xfn_b4n38"], [sym("cbz"), 0, ".Lx"], [sym("lbl"), ".Lx"], [sym("cbz"), 1, ".Lx"]]),
            "conditional branch falls off end of function"
        ],
        [
            "a64-neg-b4-unknown-op",
            None,
            xav_a64_dump("xfn_b4n39", [[sym("lbl"), "xfn_b4n39"], [sym("frobnicate"), 1, 2], [sym("ret")]]),
            "unknown or disallowed AArch64 opcode: frobnicate"
        ],
        [
            "a64-neg-b4-ldp-post-same-reg",
            None,
            xav_a64_dump("xfn_b4n40", [
                [sym("lbl"), "xfn_b4n40"],
                [sym("stp-pre"), 0, 1, 31, -2],
                [sym("ldp-post"), 0, 0, 31, 2],
                [sym("ret")]
            ]),
            "invalid ldp-post operand"
        ],
        [
            "a64-neg-b4-stlxr-status-alias",
            None,
            xav_a64_dump("xfn_b4n41", [[sym("lbl"), "xfn_b4n41"], [sym("stlxr-x"), 1, 1, 0], [sym("ret")]]),
            "invalid stlxr operand"
        ],
        [
            "a64-neg-b4-orr-bm0-sp",
            None,
            xav_a64_dump("xfn_b4n42", [[sym("lbl"), "xfn_b4n42"], [sym("orr-bm0"), 31, 0, 0, 3], [sym("ret")]]),
            "invalid logical bitmask operand (rd=31 writes sp)"
        ],
        [
            "a64-neg-b4-cbz-xzr",
            None,
            xav_a64_dump("xfn_b4n43", [[sym("lbl"), "xfn_b4n43"], [sym("cbz"), 31, ".Lx"], [sym("lbl"), ".Lx"], [sym("ret")]]),
            "invalid cbz/cbnz operand"
        ],
        [
            "a64-neg-b4-no-entry-label",
            None,
            xav_a64_dump("xfn_b4n44", [[sym("lbl"), "xfn_other"], [sym("ret")]]),
            "AArch64 function must start with (lbl"
        ],
        [
            "a64-neg-b4-add-ext-sp-unaligned",
            None,
            xav_a64_dump("xfn_b4n45", [[sym("lbl"), "xfn_b4n45"], [sym("movz"), 1, 24, 0], [sym("sub-ext"), 31, 31, 1], [sym("ret")]]),
            "unaligned or out-of-range sp ext adjustment"
        ],
        [
            "a64-neg-b4-stp-pre-out-of-frame",
            None,
            xav_a64_dump("xfn_b4n46", [
                [sym("lbl"), "xfn_b4n46"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("stp-pre"), 0, 1, 31, 0],
                [sym("ret")]
            ]),
            "unbalanced or out-of-frame stp-pre on sp"
        ],
        [
            "a64-neg-b4-tc-ffi-slot-strict",
            True,
            xav_a64_dump("xfn_b4n47", [[sym("lbl"), "xfn_b4n47"], [sym("add-i12"), 17, 28, 17], [sym("str-x"), 0, 17, 384], [sym("ret")]]),
            "forbidden write to private TC slot [x28 + 70016]"
        ],
        [
            "a64-neg-b4-x27-ld-ffi-strict",
            True,
            xav_a64_dump("xfn_b4n48", [[sym("lbl"), "xfn_b4n48"], [sym("add-i12"), 17, 28, 17], [sym("ldr-x"), 27, 17, 384], [sym("ret")]]),
            "corrupted heap pointer x27"
        ],
        [
            "a64-neg-b4-jtbl-and-bm0",
            None,
            xav_a64_jtbl_dump("xfn_b4j1", [
                [sym("lbl"), "xfn_b4j1"],
                [sym("and-bm0"), 1, 0, 0, 1],
                [sym("adr-lbl"), 16, "xjtbl_b4j1"],
                [sym("ldr-rx"), 16, 16, 1, 1],
                [sym("br"), 16],
                [sym("lbl"), "xjta_b4j1"],
                [sym("movz"), 0, 7, 0],
                [sym("ret")],
                [sym("lbl"), "xjtd_b4j1"],
                [sym("movz"), 0, 15, 0],
                [sym("ret")]
            ], [["xjtbl_b4j1", "xjta_b4j1", "xjtd_b4j1", "xjtd_b4j1", "xjtd_b4j1"]]),
            "index x1 not proven in [0, 4)"
        ],
        [
            "a64-neg-b4-jtbl-hi-span",
            None,
            xav_a64_jtbl_dump("xfn_b4j2", [
                [sym("lbl"), "xfn_b4j2"],
                [sym("cmp-i"), 0, 3],
                [sym("bcond"), "hi", "xjtd_b4j2"],
                [sym("adr-lbl"), 16, "xjtbl_b4j2"],
                [sym("ldr-rx"), 16, 16, 0, 1],
                [sym("br"), 16],
                [sym("lbl"), "xjta_b4j2"],
                [sym("movz"), 0, 7, 0],
                [sym("ret")],
                [sym("lbl"), "xjtd_b4j2"],
                [sym("movz"), 0, 15, 0],
                [sym("ret")]
            ], [["xjtbl_b4j2", "xjta_b4j2", "xjtd_b4j2", "xjtd_b4j2"]]),
            "bound 4 exceeds table span 3"
        ],
        [
            "a64-neg-b4-jtbl-idx-is-base",
            None,
            xav_a64_jtbl_dump("xfn_b4j3", [
                [sym("lbl"), "xfn_b4j3"],
                [sym("and-bm"), 16, 0, 0, 1],
                [sym("adr-lbl"), 16, "xjtbl_b4j3"],
                [sym("ldr-rx"), 16, 16, 16, 1],
                [sym("br"), 16],
                [sym("lbl"), "xjta_b4j3"],
                [sym("ret")]
            ], [["xjtbl_b4j3", "xjta_b4j3", "xjta_b4j3", "xjta_b4j3", "xjta_b4j3"]]),
            "unvalidated indirect branch br x16"
        ],
        [
            "a64-neg-b4-jtbl-unscaled",
            None,
            xav_a64_jtbl_dump("xfn_b4j4", [
                [sym("lbl"), "xfn_b4j4"],
                [sym("and-bm"), 1, 0, 0, 1],
                [sym("adr-lbl"), 16, "xjtbl_b4j4"],
                [sym("ldr-rx"), 16, 16, 1, 0],
                [sym("br"), 16],
                [sym("lbl"), "xjta_b4j4"],
                [sym("ret")]
            ], [["xjtbl_b4j4", "xjta_b4j4", "xjta_b4j4", "xjta_b4j4", "xjta_b4j4"]]),
            "unvalidated indirect branch br x16"
        ],
        [
            "a64-neg-b4-jtbl-nonlocal-slot",
            None,
            xav_a64_jtbl_dump("xfn_b4j5", [
                [sym("lbl"), "xfn_b4j5"],
                [sym("and-bm"), 1, 0, 0, 0],
                [sym("adr-lbl"), 16, "xjtbl_b4j5"],
                [sym("ldr-rx"), 16, 16, 1, 1],
                [sym("br"), 16],
                [sym("lbl"), "xjta_b4j5"],
                [sym("ret")]
            ], [["xjtbl_b4j5", "xjta_b4j5", "xfn_other"]]),
            "target xfn_other is not a local label"
        ],
        [
            "a64-neg-b4-jtbl-cbz-other-reg",
            None,
            xav_a64_jtbl_dump("xfn_b4j6", [
                [sym("lbl"), "xfn_b4j6"],
                [sym("cbz"), 1, ".Lb4j6"],
                [sym("ret")],
                [sym("lbl"), ".Lb4j6"],
                [sym("adr-lbl"), 16, "xjtbl_b4j6"],
                [sym("ldr-rx"), 16, 16, 0, 1],
                [sym("br"), 16],
                [sym("lbl"), "xjta_b4j6"],
                [sym("ret")]
            ], [["xjtbl_b4j6", "xjta_b4j6"]]),
            "index x0 not proven in [0, 1)"
        ]
    ]

# B4 positive fixtures: the real h.catch.enter record head written as one {previous top, x29} pair (rejected as a
# pointer escape before B4-3) and the verified catch-top spill `stp-pre 9 30` / `ldp-post 9 30` around a call.
# local
def xav_a64_b4_pos_cases() -> list[Any]:
    return [
        [
            "a64-pos-b4-catch-enter-pair",
            True,
            xav_a64_dump("xfn_b4p1", [
                [sym("lbl"), "xfn_b4p1"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("sub-i"), 31, 31, 16],
                [sym("ldr-x"), 1, 28, 208],
                [sym("cbz"), 1, ".Lb4p1i"],
                [sym("add-i"), 2, 1, 32],
                [sym("add-i12"), 0, 28, 15],
                [sym("add-i"), 0, 0, 1952],
                [sym("cmp-r"), 2, 0],
                [sym("bcond"), "cs", ".Lb4p1f"],
                [sym("b"), ".Lb4p1g"],
                [sym("lbl"), ".Lb4p1i"],
                [sym("add-i12"), 2, 28, 2],
                [sym("add-i"), 2, 2, 512],
                [sym("lbl"), ".Lb4p1g"],
                [sym("stp-off"), 1, 29, 2, 0],
                [sym("mov-rr"), 0, 31],
                [sym("str-x"), 0, 2, 16],
                [sym("adr-lbl"), 0, ".Lb4p1h"],
                [sym("str-x"), 0, 2, 24],
                [sym("str-x"), 2, 28, 208],
                [sym("ldr-x"), 16, 28, 208],
                [sym("ldr-x"), 16, 16, 0],
                [sym("str-x"), 16, 28, 208],
                [sym("lbl"), ".Lb4p1h"],
                [sym("lbl"), ".Lb4p1f"],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ])
        ],
        [
            "a64-pos-b4-catch-top-spill",
            True,
            xav_a64_dump("xfn_b4p2", [
                [sym("lbl"), "xfn_b4p2"],
                [sym("stp-pre"), 29, 30, 31, -2],
                [sym("mov-rr"), 29, 31],
                [sym("ldr-x"), 9, 28, 208],
                [sym("cbz"), 9, "rt_unwind_return"],
                [sym("stp-pre"), 9, 30, 31, -2],
                [sym("bl"), "rt_b_cons"],
                [sym("ldp-post"), 9, 30, 31, 2],
                [sym("mov-rr"), 31, 29],
                [sym("ldp-post"), 29, 30, 31, 2],
                [sym("ret")]
            ])
        ]
    ]

# Run all synthetic positive AArch64 fixtures under Tier A (and Tier B where marked).
# local
def xav_a64_run_pos_loop(cases: list[Any], rt_a: list[Any], rt_b: list[Any], cnt: int) -> tuple[bool, int, str | None]:
    if (cases is None):
        return (True, cnt, None)
    else:
        c = head(cases)
        nm = nth(0, c)
        also_b = nth(1, c)
        dump = nth(2, c)
        ok1, m1, _a1, _f1, _i1 = xav_a64_verify_form_rt(dump, rt_a)
        if (ok1 is None):
            return (None, cnt, ("A64 positive failed (Tier A): " + nm + " -> " + m1))
        elif al_truthy(also_b):
            ok2, m2, _a2, _f2, _i2 = xav_a64_verify_form_rt(dump, rt_b)
            if (ok2 is None):
                return (None, cnt, ("A64 positive failed (Tier B): " + nm + " -> " + m2))
            else:
                return xav_a64_run_pos_loop(tail(cases), rt_a, rt_b, al_wrap((cnt + 1)))
        else:
            return xav_a64_run_pos_loop(tail(cases), rt_a, rt_b, al_wrap((cnt + 1)))

# Run all synthetic negative AArch64 fixtures and verify every case fails with its expected substring.
# local
def xav_a64_run_neg_loop(cases: list[Any], rt_a: list[Any], rt_b: list[Any], cnt: int) -> tuple[bool, int, str | None]:
    if (cases is None):
        return (True, cnt, None)
    else:
        c = head(cases)
        nm = nth(0, c)
        strict_only = nth(1, c)
        dump = nth(2, c)
        want = nth(3, c)
        tbls = (rt_b if al_truthy(strict_only) else rt_a)
        ok, msg, _a, _f, _i = xav_a64_verify_form_rt(dump, tbls)
        if al_truthy(ok):
            return (None, cnt, ("A64 negative unexpectedly passed: " + nm))
        elif (not al_truthy(xav_str_contains_p(msg, want))):
            return (None, cnt, ("A64 negative wrong reason: " + nm + " (want \"" + want + "\", got \"" + msg + "\")"))
        else:
            return xav_a64_run_neg_loop(tail(cases), rt_a, rt_b, al_wrap((cnt + 1)))

# Extract the quoted Typed Alien-S module list from `(def xa-os-s-kernel-mod-src () '(...))` in `forms`.
# local
def xav_a64_find_os_s_mod(forms):
    if (not pairp(forms)):
        return None
    elif al_truthy((
        lambda f:
            (
                pairp(f) and
                (
                    al_bool((xav_list_len(f) >= 4)) and
                    (
                        al_equal(xav_air_id(nth(0, f)), "def") and
                        (
                            al_equal(xav_air_id(nth(1, f)), "xa-os-s-kernel-mod-src") and
                            (pairp(nth(3, f)) and al_equal(xav_air_id(head(nth(3, f))), "quote"))
                        )
                    )
                )
            )
    )(head(forms))):
        return nth(1, nth(3, head(forms)))
    else:
        return xav_a64_find_os_s_mod(tail(forms))

# Serialize a list of top-level forms into newline-separated S-expression source text.
# local
def xav_a64_forms_to_src_loop(xs: list[Any], acc: list[Any]) -> str:
    if (xs is None):
        return bytes_concat(reverse(acc))
    else:
        return xav_a64_forms_to_src_loop(tail(xs), cons("\n", cons(format_sexp(head(xs)), acc)))

# Verify real compiled AArch64 MIR dumps of `examples/hello_pure.aln`, `examples/alien_os/os_kernel.aln`
# (Tier B --strict-unpriv), and `tests/alien_s_os_selftest.aln` Layer-0 kernel module (Tier B --strict-unpriv).
# local
# !caps: (!fs !exec !try)
def xav_a64_run_real_dumps(comp: str, td: str, rt_a: list[Any], rt_b: list[Any], verbose) -> tuple[bool, int, int, list[Any], str | None]:
    os_path = "examples/alien_os/os_kernel.aln"
    s_path = "tests/alien_s_os_selftest.aln"
    hp_path = "examples/hello_pure.aln"
    os_bundle = xav_path_join(td, "a64_os_kernel_bundle.aln")
    s_mod_file = xav_path_join(td, "a64_alien_s_os_mod.aln")
    if (not (al_truthy(xav_file_exists_p(hp_path)) and
        al_truthy(xav_file_exists_p(os_path)) and
        al_truthy(xav_file_exists_p(s_path)) and
        al_truthy(xav_file_exists_p("lib/exp/json_scan.aln")) and
        al_truthy(xav_file_exists_p("lib/exp/json.aln")))):
        return (None, 0, 0, None, "missing real AArch64 self-test source file")
    else:
        os_src = bytes_concat([read_file("lib/exp/json_scan.aln"), "\n", read_file("lib/exp/json.aln"), "\n", read_file(os_path)])
        _w1 = write_file(os_bundle, os_src)
        s_parsed = parse_lisp(read_file(s_path))
        s_mod = xav_a64_find_os_s_mod(s_parsed)
        if (not pairp(s_mod)):
            return (None, 0, 0, None, "could not extract xa-os-s-kernel-mod-src from tests/alien_s_os_selftest.aln")
        else:
            _w2 = write_file(s_mod_file, xav_a64_forms_to_src_loop(s_mod, None))
            ok1, m1, _a1, mf1, mi1 = xav_a64_verify_lisp_rt(comp, hp_path, td, "st_a64_hp", None, rt_a)
            if (ok1 is None):
                return (None, 0, 0, None, ("A64 real dump hello_pure -O1 failed: " + m1))
            else:
                ok2, m2, _a2, mf2, mi2 = xav_a64_verify_lisp_rt(comp, os_bundle, td, "st_a64_os_o1", None, rt_b)
                if (ok2 is None):
                    return (None, 0, 0, None, ("A64 real dump os_kernel -O1 (--strict-unpriv) failed: " + m2))
                else:
                    ok3, m3, _a3, mf3, mi3 = xav_a64_verify_lisp_rt(comp, os_bundle, td, "st_a64_os_o2", True, rt_b)
                    if (ok3 is None):
                        return (None, 0, 0, None, ("A64 real dump os_kernel -O2 (--strict-unpriv) failed: " + m3))
                    else:
                        ok4, m4, _a4, mf4, mi4 = xav_a64_verify_s_lisp_rt(comp, s_mod_file, td, "st_a64_s_os", rt_b)
                        if (ok4 is None):
                            return (None, 0, 0, None, ("A64 real dump alien_s_os_selftest (--strict-unpriv) failed: " + m4))
                        else:
                            tot_f = al_wrap((mf1 + al_wrap((mf2 + al_wrap((mf3 + mf4))))))
                            tot_i = al_wrap((mi1 + al_wrap((mi2 + al_wrap((mi3 + mi4))))))
                            logs = (
                                [
                                    ("  [OK] A64 hello_pure -O1: fns=" + str(mf1) + " insts=" + str(mi1)),
                                    ("  [OK] A64 os_kernel -O1 (--strict-unpriv): fns=" + str(mf2) + " insts=" + str(mi2)),
                                    ("  [OK] A64 os_kernel -O2 (--strict-unpriv): fns=" + str(mf3) + " insts=" + str(mi3)),
                                    ("  [OK] A64 alien_s_os_selftest (--strict-unpriv): fns=" + str(mf4) + " insts=" + str(mi4))
                                ]
                                if al_truthy(verbose)
                                else None
                            )
                            return (True, tot_f, tot_i, logs, None)

# Run the complete AArch64 MIR verifier self-test suite (positives + 136 negatives + real compiled dumps).
# Returns a result vector `#(ok-p n-neg n-pos logs err-or-summary)` for the parallel self-test pool.
# !caps: (!fs !exec !try)
def xav_run_a64_selftest(comp: str, td: str, rt_a: list[Any], verbose) -> list[Any]:
    rt_b = xav_make_rt_tables_opts(True)
    negs = append(
        xav_a64_neg_priv_cases(),
        append(
            xav_a64_neg_frame_cases(),
            append(
                xav_a64_neg_policy_cases(),
                append(
                    xav_a64_neg_hardening_cases(),
                    append(xav_a64_neg_round2_cases(), append(xav_a64_neg_b4_cases_a(), xav_a64_neg_b4_cases_b()))
                )
            )
        )
    )
    okp, np, errp = xav_a64_run_pos_loop(append(xav_a64_pos_cases(), xav_a64_b4_pos_cases()), rt_a, rt_b, 0)
    if (okp is None):
        return [None, 0, np, None, errp]
    else:
        okn, nn, errn = xav_a64_run_neg_loop(negs, rt_a, rt_b, 0)
        if (okn is None):
            return [None, nn, np, None, errn]
        else:
            okr, rf, ri, logs, errr = xav_a64_run_real_dumps(comp, td, rt_a, rt_b, verbose)
            if (okr is None):
                return [None, nn, np, logs, errr]
            else:
                return [True, nn, np, logs, ("a64_fns=" + str(rf) + " a64_insts=" + str(ri))]

